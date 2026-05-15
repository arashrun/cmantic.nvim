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

    -- Internal command for the code action callback
    vim.api.nvim_create_user_command("CmanticAddDefinitionInternal", function()
        actions.add_definition()
    end, { desc = "Internal use only" })

    -- Hijack executeCommand to handle our internal command locally
    local origin_execute = vim.lsp.handlers["workspace/executeCommand"]
    vim.lsp.handlers["workspace/executeCommand"] = function(err, result, ctx, config)
        if ctx.params and ctx.params.command == "CmanticAddDefinitionInternal" then
            actions.add_definition()
            return
        end
        if origin_execute then
            return origin_execute(err, result, ctx, config)
        end
    end

    -- Use LspAttach to ensure our handler is applied
    vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("CmanticLsp", { clear = true }),
        callback = function(args)
            local bufnr = args.buf
            local ft = vim.bo[bufnr].filetype
            if ft ~= "c" and ft ~= "cpp" then return end

            -- Hijack the handler for this buffer specifically if possible, 
            -- or just ensure global is set.
            local client = vim.lsp.get_client_by_id(args.data.client_id)
            if client and client.name == "clangd" then
                -- utils.info("Cmantic attached to clangd on buffer " .. bufnr)
            end
        end
    })

    -- Universal Hijack
    local origin_handler = vim.lsp.handlers["textDocument/codeAction"]
    vim.lsp.handlers["textDocument/codeAction"] = function(err, result, ctx, config)
        local bufnr = ctx.bufnr or vim.api.nvim_get_current_buf()
        local ft = vim.bo[bufnr].filetype
        
        if not err and (ft == "c" or ft == "cpp") then
            local ts = require("cmantic.ts")
            local cursor = vim.api.nvim_win_get_cursor(0)
            local row = cursor[1] - 1
            
            local info = ts.get_function_info(bufnr, row)
            if info and info.name ~= "" then
                result = result or {}
                -- Add our action to the beginning of the list
                table.insert(result, 1, {
                    title = "Add Definition (cmantic)",
                    kind = "quickfix",
                    command = {
                        title = "Add Definition",
                        command = "CmanticAddDefinitionInternal",
                    }
                })
            end
        end
        
        if origin_handler then
            return origin_handler(err, result, ctx, config)
        else
            return vim.lsp.with(vim.lsp.handlers.code_action, {})(err, result, ctx, config)
        end
    end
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
