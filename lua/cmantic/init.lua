local M = {}
local actions = require("cmantic.actions")

M.config = {
    log_level = "info",
}

local function get_visual_range()
    local start_pos = vim.api.nvim_buf_get_mark(0, "<")
    local end_pos = vim.api.nvim_buf_get_mark(0, ">")
    if start_pos[1] == 0 or end_pos[1] == 0 then
        return nil
    end

    return {
        start_line = math.min(start_pos[1], end_pos[1]),
        end_line = math.max(start_pos[1], end_pos[1]),
    }
end

local function resolve_range(args)
    if args and args.range > 0 then
        return { start_line = args.line1, end_line = args.line2 }
    end

    return get_visual_range()
end

function M.setup(opts)
    M.config = vim.tbl_deep_extend("force", M.config, opts or {})

    -- 1. Direct command to add definition
    vim.api.nvim_create_user_command("CmanticAddDefinition", function(args)
        local range = resolve_range(args)
        if range then
            actions.add_definitions_batch(range.start_line, range.end_line)
        else
            actions.add_definition()
        end
    end, { desc = "Add missing definition for C/C++ function/method", range = true })

    vim.api.nvim_create_user_command("CmanticAddDefinitionVisual", function()
        local range = get_visual_range()
        if range then
            actions.add_definitions_batch(range.start_line, range.end_line)
        else
            actions.add_definition()
        end
    end, { desc = "Add missing definition from visual selection" })

    -- 2. Command to show available actions in a menu
    vim.api.nvim_create_user_command("CmanticCodeAction", function(args)
        M.show_code_actions(resolve_range(args))
    end, { desc = "Show cmantic code actions menu", range = true })

    vim.api.nvim_create_user_command("CmanticCodeActionVisual", function()
        M.show_code_actions(get_visual_range())
    end, { desc = "Show cmantic code actions menu from visual selection" })
end

---Get list of available code actions for current position/range
---@param range table|nil {start_line, end_line}
---@return table
function M.get_code_actions(range)
    local bufnr = vim.api.nvim_get_current_buf()
    local ft = vim.bo[bufnr].filetype
    local fname = vim.api.nvim_buf_get_name(bufnr)
    local ext = vim.fn.fnamemodify(fname, ":e"):lower()
    
    local is_cpp = vim.tbl_contains({ "c", "cpp", "objc", "objcpp", "cuda" }, ft)
        or vim.tbl_contains({ "h", "hpp", "hxx", "hh", "cxx", "cc" }, ext)

    if not is_cpp then return {} end

    local items = {}
    
    if range then
        -- Batch mode
        local ts = require("cmantic.ts")
        local funcs = ts.get_functions_in_range(bufnr, range.start_line, range.end_line)
        if #funcs > 0 then
            table.insert(items, {
                title = string.format("Add Definitions for %d functions", #funcs),
                action = function()
                    actions.add_definitions_batch(range.start_line, range.end_line)
                end
            })
        end
    else
        -- Single mode
        local lsp = require("cmantic.lsp")
        if not lsp.has_clangd(bufnr) then
            return {}
        end
        local ok, has_def = pcall(lsp.check_definition)
        
        if ok and not has_def then
            table.insert(items, {
                title = "Add Definition",
                action = function()
                    actions.add_definition()
                end
            })
        end
    end
    
    return items
end

---Show code actions in a UI menu (vim.ui.select)
---@param range table|nil {start_line, end_line}
function M.show_code_actions(range)
    local items = M.get_code_actions(range)
    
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
