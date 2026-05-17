local lsp = require("cmantic.lsp")
local ts = require("cmantic.ts")
local utils = require("cmantic.utils")
local M = {}

---Generate implementation string from TS info
local function generate_impl(info)
    local full_name = info.name
    if info.class_name then
        full_name = info.class_name .. "::" .. full_name
    end

    local body = "return {};"
    if info.return_type == "void" then
        body = ""
    end

    local impl = string.format("%s %s%s {\n\t%s\n}", info.return_type, full_name, info.params, body)
    
    -- Wrap in namespaces if needed
    if info.namespaces and #info.namespaces > 0 then
        for i = #info.namespaces, 1, -1 do
            impl = string.format("namespace %s {\n%s\n}", info.namespaces[i], impl)
        end
    end
    
    return impl
end

local function buffer_contains_text(bufnr, text)
    local content = table.concat(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false), "\n")
    return content:find(text, 1, true) ~= nil
end

---Check if a specific position lacks a definition
local function is_missing_definition(bufnr, row, col)
    local client = vim.lsp.get_clients({ bufnr = bufnr })[1]
    local offset_encoding = client and client.offset_encoding or "utf-16"
    local params = vim.lsp.util.make_position_params(0, offset_encoding)
    params.position.line = row
    if col then
        params.position.character = col
    end
    
    local results, err = vim.lsp.buf_request_sync(bufnr, "textDocument/definition", params, 1000)
    if err or not results then return true end

    local current_uri = vim.uri_from_bufnr(bufnr)
    for _, result in pairs(results) do
        local res = result.result
        if res and not vim.tbl_isempty(res) then
            local locations = vim.islist(res) and res or { res }
            for _, loc in ipairs(locations) do
                if not (loc.uri == current_uri and loc.range.start.line == row) then
                    return false
                end
            end
        end
    end
    return true
end

---Find the insertion point in the target buffer
---@param target_buf number
---@param header_buf number
---@param header_row number
---@return number line_idx
local function find_insertion_point(target_buf, header_buf, header_row)
    local prev_decl = ts.find_previous_declaration(header_buf, header_row)
    if not prev_decl then
        return vim.api.nvim_buf_line_count(target_buf)
    end

    local start_row, _, _, _ = prev_decl:range()
    
    -- Request definition of the previous function
    local client = vim.lsp.get_clients({ bufnr = header_buf })[1]
    local offset_encoding = client and client.offset_encoding or "utf-16"
    local params = vim.lsp.util.make_position_params(0, offset_encoding)
    params.position.line = start_row
    
    local results, err = vim.lsp.buf_request_sync(header_buf, "textDocument/definition", params, 1000)
    if not err and results then
        for _, result in pairs(results) do
            if result.result and not vim.tbl_isempty(result.result) then
                local location = result.result[1] or result.result
                if location.uri == vim.uri_from_bufnr(target_buf) then
                    -- Found the implementation in the target file!
                    local impl_row = location.range["end"].line
                    return impl_row + 1
                end
            end
        end
    end

    return vim.api.nvim_buf_line_count(target_buf)
end

---Batch add missing definitions
---@param start_line number
---@param end_line number
function M.add_definitions_batch(start_line, end_line)
    local bufnr = vim.api.nvim_get_current_buf()
    
    -- 1. Get all functions in range
    local funcs = ts.get_functions_in_range(bufnr, start_line, end_line)
    if #funcs == 0 then
        utils.warn("No function declarations found in selection.")
        return
    end

    -- 2. Filter out those that already have definitions
    local missing_funcs = {}
    for _, info in ipairs(funcs) do
        if is_missing_definition(bufnr, info.row, info.col) then
            table.insert(missing_funcs, info)
        end
    end

    if #missing_funcs == 0 then
        utils.info("All selected functions already have definitions.")
        return
    end

    -- 3. Get target source file (assume same for all in range for now)
    local source_uri = lsp.get_source_file()
    local target_buf
    if source_uri then
        target_buf = vim.uri_to_bufnr(source_uri)
        if not vim.api.nvim_buf_is_loaded(target_buf) then
            vim.fn.bufload(target_buf)
        end
    else
        utils.info("No corresponding source file found. Adding to current file.")
        target_buf = bufnr
    end

    -- 4. Find insertion point (based on the first missing function)
    local insert_row = find_insertion_point(target_buf, bufnr, missing_funcs[1].row)

    -- 5. Generate and concatenate all implementations
    local all_lines = {}
    for i, info in ipairs(missing_funcs) do
        local impl = generate_impl(info)
        if buffer_contains_text(target_buf, impl) then
            utils.info(string.format("Definition already exists in %s.", vim.fn.fnamemodify(vim.api.nvim_buf_get_name(target_buf), ":t")))
            goto continue
        end
        local lines = vim.split(impl, "\n")
        if i > 1 then
            table.insert(all_lines, "") -- Spacing between functions
        end
        for _, line in ipairs(lines) do
            table.insert(all_lines, line)
        end
        ::continue::
    end

    -- 6. Insert into target buffer
    if #all_lines == 0 then
        utils.info("All selected functions already have definitions.")
        return
    end
    vim.api.nvim_buf_set_lines(target_buf, insert_row, insert_row, false, all_lines)

    utils.info(string.format("Added %d definitions to %s", #missing_funcs, vim.fn.fnamemodify(vim.api.nvim_buf_get_name(target_buf), ":t")))
    vim.cmd("redraw")
end

---Main action to add missing definition
function M.add_definition()
    local bufnr = vim.api.nvim_get_current_buf()
    local cursor = vim.api.nvim_win_get_cursor(0)
    local row = cursor[1] - 1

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

    if buffer_contains_text(target_buf, impl) then
        utils.info("Definition already exists in " .. vim.fn.fnamemodify(vim.api.nvim_buf_get_name(target_buf), ":t"))
        return
    end

    -- 5. Find insertion point
    local insert_row = find_insertion_point(target_buf, bufnr, row)

    -- 6. Insert
    local lines = vim.split(impl, "\n")
    if insert_row > 0 then
        table.insert(lines, 1, "")
    end
    vim.api.nvim_buf_set_lines(target_buf, insert_row, insert_row, false, lines)

    utils.info("Definition added to " .. vim.fn.fnamemodify(vim.api.nvim_buf_get_name(target_buf), ":t"))
    vim.cmd("redraw")
end

return M
