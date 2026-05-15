local M = {}
local actions = require("cmantic.actions")

M.config = {
    log_level = "info",
}

function M.setup(opts)
    M.config = vim.tbl_deep_extend("force", M.config, opts or {})

    -- Register commands
    vim.api.nvim_create_user_command("CmanticAddDefinition", function()
        actions.add_definition()
    end, { desc = "Add missing definition for C/C++ function/method" })

    -- Hijack code action handler to inject our custom action
    local origin_handler = vim.lsp.handlers["textDocument/codeAction"]
    vim.lsp.handlers["textDocument/codeAction"] = function(err, result, ctx, config)
        -- print("[cmantic] CodeAction handler triggered") -- Debug
        local bufnr = vim.api.nvim_get_current_buf()
        local ft = vim.bo[bufnr].filetype
        
        if not err and (ft == "c" or ft == "cpp") then
            -- We avoid sync LSP calls inside handler if possible, or use pcall
            local ok, has_def = pcall(function()
                return require("cmantic.lsp").check_definition()
            end)
            
            -- print("[cmantic] check_definition result:", ok, has_def) -- Debug

            if ok and not has_def then
                result = result or {}
                table.insert(result, {
                    title = "Add Definition (cmantic)",
                    kind = "quickfix",
                    -- We use a data structure that Neovim's default handler can understand
                    -- but we need to handle the execution locally.
                    command = {
                        title = "Add Definition",
                        command = "CmanticAddDefinitionInternal",
                        arguments = { bufnr }
                    }
                })
            end
        end
        
        -- Fallback to original handler
        if origin_handler then
            return origin_handler(err, result, ctx, config)
        else
            -- If for some reason origin_handler is nil, use default
            return vim.lsp.with(vim.lsp.handlers.code_action, {})(err, result, ctx, config)
        end
    end

    -- We also need to hijack executeCommand to handle our internal command locally
    local origin_execute = vim.lsp.handlers["workspace/executeCommand"]
    vim.lsp.handlers["workspace/executeCommand"] = function(err, result, ctx, config)
        if ctx.params and ctx.params.command == "CmanticAddDefinitionInternal" then
            -- print("[cmantic] Executing local command") -- Debug
            actions.add_definition()
            return
        end
        if origin_execute then
            return origin_execute(err, result, ctx, config)
        end
    end

    -- Internal command for the code action callback
    vim.api.nvim_create_user_command("CmanticAddDefinitionInternal", function()
        actions.add_definition()
    end, { desc = "Internal use only" })
end

---Show code actions in a UI menu
function M.show_code_actions()
    local items = M.get_code_actions()
    if #items == 0 then
        vim.notify("[cmantic] No actions available", vim.log.levels.INFO)
        return
    end

    vim.ui.select(items, {
        prompt = "Cmantic Actions:",
        format_item = function(item)
            return item.title
        end,
    }, function(choice)
        if choice then
            choice.action()
        end
    end)
end

---Get code actions for the current cursor position
---@return table
function M.get_code_actions()
    local bufnr = vim.api.nvim_get_current_buf()
    local ft = vim.bo[bufnr].filetype
    if ft ~= "c" and ft ~= "cpp" then return {} end

    -- This check is expensive if done on every cursor move/action request,
    -- but for MVP it's acceptable.
    local lsp = require("cmantic.lsp")
    local has_def, _ = lsp.check_definition()
    
    if not has_def then
        return {
            {
                title = "Add Definition (cmantic)",
                action = function()
                    actions.add_definition()
                end
            }
        }
    end

    return {}
end

return M
