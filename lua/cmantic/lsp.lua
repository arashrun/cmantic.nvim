local utils = require("cmantic.utils")
local M = {}

function M.has_clangd(bufnr)
    return #vim.lsp.get_clients({ bufnr = bufnr or 0, name = "clangd" }) > 0
end

---Check if the symbol under cursor has a definition
---@return boolean, table|nil location
function M.check_definition()
    if not M.has_clangd(0) then
        return false, nil
    end

    local client = vim.lsp.get_clients({ bufnr = 0 })[1]
    local offset_encoding = client and client.offset_encoding or "utf-16"
    local params = vim.lsp.util.make_position_params(0, offset_encoding)
    local results, err = vim.lsp.buf_request_sync(0, "textDocument/definition", params, 1000)

    if err or not results then
        return false, nil
    end

    local current_uri = vim.uri_from_bufnr(0)
    local current_row = params.position.line
    local current_col = params.position.character

    for _, result in pairs(results) do
        local res = result.result
        if res and not vim.tbl_isempty(res) then
            -- LSP can return a single Location or a list of Locations
            local locations = vim.islist(res) and res or { res }
            
            for _, loc in ipairs(locations) do
                -- If the definition found is NOT the current declaration
                local is_same_file = loc.uri == current_uri
                local start = loc.range.start
                local is_same_pos = start.line == current_row -- simplified column check
                
                -- In C++, if clangd returns a location in a different file, 
                -- or significantly different position in same file, it's likely the definition.
                -- Note: This might need refinement for definitions in the same header file.
                if not (is_same_file and is_same_pos) then
                    return true, loc
                end
            end
        end
    end

    return false, nil
end

---Get the corresponding source/header file using clangd's extension
---@return string|nil uri
function M.get_source_file()
    local clients = vim.lsp.get_clients({ bufnr = 0, name = "clangd" })
    if #clients == 0 then
        return nil
    end

    local uri = vim.uri_from_bufnr(0)
    
    for _, client in ipairs(clients) do
        -- Clangd's switchSourceHeader extension typically just needs the URI
        local results, err = vim.lsp.buf_request_sync(0, "textDocument/switchSourceHeader", { uri = uri }, 1000)

        if not err and results then
            for _, result in pairs(results) do
                if result.result and result.result ~= "" then
                    return result.result
                end
            end
        end
    end

    return nil
end

return M
