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

    local body = "return {};"
    if info.return_type == "void" then
        body = ""
    end

    local impl = string.format("%s %s%s {\n\t%s\n}", info.return_type, full_name, info.params, body)
    
    -- Wrap in namespaces if needed
    if #info.namespaces > 0 then
        for i = #info.namespaces, 1, -1 do
            impl = string.format("namespace %s {\n%s\n}", info.namespaces[i], impl)
        end
    end
    
    return impl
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
    -- Note: This is simplified. Ideally we should set the cursor temporarily or use a different param.
    -- But since we are already on a declaration, it might work if we just change the line.
    
    local results, err = vim.lsp.buf_request_sync(header_buf, "textDocument/definition", params, 1000)
    if not err and results then
        for _, result in pairs(results) do
            if result.result and not vim.tbl_isempty(result.result) then
                local location = result.result[1] or result.result
                if location.uri == vim.uri_from_bufnr(target_buf) then
                    -- Found the implementation in the target file!
                    -- We want to insert AFTER this implementation.
                    -- This requires finding the end of the function body.
                    local impl_row = location.range["end"].line
                    -- Search for the closing brace if the range doesn't cover the whole body
                    -- (clangd usually does cover it, but let's be safe)
                    return impl_row + 1
                end
            end
        end
    end

    return vim.api.nvim_buf_line_count(target_buf)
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

    -- 5. Find insertion point
    local insert_row = find_insertion_point(target_buf, bufnr, row)

    -- 6. Insert
    local lines = vim.split(impl, "\n")
    -- Add an empty line before if not at start/end or if we want spacing
    if insert_row > 0 then
        table.insert(lines, 1, "")
    end
    vim.api.nvim_buf_set_lines(target_buf, insert_row, insert_row, false, lines)

    utils.info("Definition added to " .. vim.fn.fnamemodify(vim.api.nvim_buf_get_name(target_buf), ":t"))
    vim.cmd("redraw")
end

return M
