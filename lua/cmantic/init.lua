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
        local bufnr = vim.api.nvim_get_current_buf()
        local ft = vim.bo[bufnr].filetype
        
        if not err and (ft == "c" or ft == "cpp") then
            result = result or {}
            -- Only add if it doesn't exist and our condition is met
            -- We do a quick check to see if we should offer the action
            local lsp = require("cmantic.lsp")
            local has_def, _ = lsp.check_definition()
            
            if not has_def then
                table.insert(result, {
                    title = "Add Definition (cmantic)",
                    kind = "quickfix",
                    command = {
                        title = "Add Definition",
                        command = "CmanticAddDefinitionInternal", -- We'll register this
                    }
                })
            end
        end
        origin_handler(err, result, ctx, config)
    end

    -- Internal command for the code action callback
    vim.api.nvim_create_user_command("CmanticAddDefinitionInternal", function()
        actions.add_definition()
    end, { desc = "Internal use only" })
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
