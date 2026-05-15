local M = {}
local actions = require("cmantic.actions")

M.config = {
    log_level = "info",
}

function M.setup(opts)
    M.config = vim.tbl_deep_extend("force", M.config, opts or {})

    -- 1. Direct command to add definition
    vim.api.nvim_create_user_command("CmanticAddDefinition", function()
        actions.add_definition()
    end, { desc = "Add missing definition for C/C++ function/method" })

    -- 2. Command to show available actions in a menu
    vim.api.nvim_create_user_command("CmanticCodeAction", function()
        M.show_code_actions()
    end, { desc = "Show cmantic code actions menu" })
end

---Get list of available code actions for current position
---@return table
function M.get_code_actions()
    local bufnr = vim.api.nvim_get_current_buf()
    local ft = vim.bo[bufnr].filetype
    local fname = vim.api.nvim_buf_get_name(bufnr)
    local ext = vim.fn.fnamemodify(fname, ":e"):lower()
    
    local is_cpp = vim.tbl_contains({ "c", "cpp", "objc", "objcpp", "cuda" }, ft)
        or vim.tbl_contains({ "h", "hpp", "hxx", "hh", "cxx", "cc" }, ext)

    if not is_cpp then return {} end

    -- Check if definition is actually missing
    local lsp = require("cmantic.lsp")
    local ok, has_def = pcall(lsp.check_definition)
    
    local items = {}
    if ok and not has_def then
        table.insert(items, {
            title = "Add Definition",
            action = function()
                actions.add_definition()
            end
        })
    end
    
    return items
end

---Show code actions in a UI menu (vim.ui.select)
function M.show_code_actions()
    local items = M.get_code_actions()
    
    if #items == 0 then
        vim.notify("[cmantic] No actions available at current position", vim.log.levels.INFO)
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

return M
