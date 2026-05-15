local lsp = require("cmantic.lsp")
local ts = require("cmantic.ts")
local utils = require("cmantic.utils")
local M = {}

---Generate implementation string from TS info
---@param info table
---@return string
local function generate_impl(info)
    local full_name = info.name
    if info.class_name then
        full_name = info.class_name .. "::" .. full_name
    end

    local impl = string.format("%s %s%s {\n\treturn {};\n}", info.return_type, full_name, info.params)
    
    -- Wrap in namespaces if needed
    if #info.namespaces > 0 then
        for i = #info.namespaces, 1, -1 do
            impl = string.format("namespace %s {\n%s\n}", info.namespaces[i], impl)
        end
    end
    
    return impl
end

---Main action to add missing definition
function M.add_definition()
    local bufnr = vim.api.nvim_get_current_buf()
    local row = vim.api.nvim_win_get_cursor(0)[1] - 1

    -- 1. Check if definition already exists
    local has_def, _ = lsp.check_definition()
    if has_def then
        utils.info("Definition already exists.")
        return
    end

    -- 2. Extract function info
    local info = ts.get_function_info(bufnr, row)
    if not info or info.name == "" then
        utils.warn("Could not find function declaration under cursor.")
        return
    end

    -- 3. Get target source file
    local source_uri = lsp.get_source_file()
    local target_buf
    if source_uri then
        local target_path = vim.uri_to_fname(source_uri)
        target_buf = vim.uri_to_bufnr(source_uri)
        if not vim.api.nvim_buf_is_loaded(target_buf) then
            vim.fn.bufload(target_buf)
        end
    else
        utils.info("No corresponding source file found. Adding to current file.")
        target_buf = bufnr
    end

    -- 4. Generate implementation
    local impl = generate_impl(info)

    -- 5. Insert (Simple append for now, anchor logic in next iteration)
    local lines = vim.split(impl, "\n")
    local last_line = vim.api.nvim_buf_line_count(target_buf)
    vim.api.nvim_buf_set_lines(target_buf, last_line, last_line, false, lines)

    utils.info("Definition added to " .. vim.api.nvim_buf_get_name(target_buf))
    
    -- Optional: Jump to the new definition
    -- vim.api.nvim_set_current_buf(target_buf)
    -- vim.api.nvim_win_set_cursor(0, {last_line + 1, 0})
end

return M
