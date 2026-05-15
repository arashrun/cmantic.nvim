local M = {}
local actions = require("cmantic.actions")

M.config = {
    log_level = "info",
}

function M.setup(opts)
    -- VITAL: Check if this message appears on startup!
    -- vim.notify("[cmantic] Setup called!", vim.log.levels.INFO)
    
    M.config = vim.tbl_deep_extend("force", M.config, opts or {})

    -- Register commands
    vim.api.nvim_create_user_command("CmanticAddDefinition", function()
        actions.add_definition()
    end, { desc = "Add missing definition for C/C++ function/method" })

    vim.api.nvim_create_user_command("CmanticAddDefinitionInternal", function()
        actions.add_definition()
    end, { desc = "Internal use only" })

    -- Brute force hijack all client requests
    local function hijack_client(client)
        if not client or client._cmantic_hijacked then return end
        client._cmantic_hijacked = true

        local origin_request = client.request
        client.request = function(method, params, handler, bnr)
            if method == "textDocument/codeAction" then
                local origin_handler = handler or client.handlers[method] or vim.lsp.handlers[method]
                local wrapped_handler = function(err, result, ctx, config)
                    if not err then
                        result = result or {}
                        table.insert(result, 1, {
                            title = "Add Definition (cmantic)",
                            kind = "quickfix",
                            command = {
                                title = "Add Definition",
                                command = "CmanticAddDefinitionInternal",
                            }
                        })
                    end
                    if origin_handler then
                        return origin_handler(err, result, ctx, config)
                    end
                end
                return origin_request(method, params, wrapped_handler, bnr)
            end
            return origin_request(method, params, handler, bnr)
        end
    end

    -- Immediately hijack everything
    for _, client in ipairs(vim.lsp.get_clients()) do
        hijack_client(client)
    end

    -- And watch for future ones
    vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("CmanticLsp", { clear = true }),
        callback = function(args)
            local client = vim.lsp.get_client_by_id(args.data.client_id)
            hijack_client(client)
        end
    })
    
    -- Local command interceptor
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
