local utils = require("cmantic.utils")
local M = {}

---Check if the symbol under cursor has a definition
---@return boolean, table|nil location
function M.check_definition()
    local params = vim.lsp.util.make_position_params()
    local results, err = vim.lsp.buf_request_sync(0, "textDocument/definition", params, 1000)

    if err or not results then
        return false, nil
    end

    for _, result in pairs(results) do
        if result.result and not vim.tbl_isempty(result.result) then
            return true, result.result
        end
    end

    return false, nil
end

---Get the corresponding source/header file using clangd's extension
---@return string|nil uri
function M.get_source_file()
    local params = vim.lsp.util.make_position_params()
    local results, err = vim.lsp.buf_request_sync(0, "textDocument/switchSourceHeader", params, 1000)

    if err or not results then
        return nil
    end

    for _, result in pairs(results) do
        if result.result then
            return result.result
        end
    end

    return nil
end

return M
