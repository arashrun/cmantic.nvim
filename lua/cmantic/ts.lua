local M = {}

---Get the function signature info using Tree-sitter
---@param bufnr number
---@param row number
---@return table|nil
function M.get_function_info(bufnr, row)
    local ft = vim.bo[bufnr].filetype
    if ft ~= "c" and ft ~= "cpp" then return nil end

    local ok, parser = pcall(vim.treesitter.get_parser, bufnr, ft)
    if not ok then
        local utils = require("cmantic.utils")
        utils.error(string.format("Treesitter parser for %s not found. Please install it (e.g. :TSInstall %s)", ft, ft))
        return nil
    end
    local tree = parser:parse()[1]
    local root = tree:root()

    -- Find the function declaration node at the current line
    local node = root:named_descendant_for_range(row, 0, row, 1000)
    
    while node do
        if node:type() == "function_declaration" or node:type() == "declaration" or node:type() == "field_declaration" then
            break
        end
        node = node:parent()
    end

    if not node then return nil end

    local info = {
        name = "",
        params = "",
        return_type = "",
        class_name = nil,
        namespaces = {},
    }

    -- Helper to get text from node
    local get_text = function(n)
        return vim.treesitter.get_node_text(n, bufnr)
    end

    -- Extract info based on node structure
    -- This is a simplified version, needs to handle complex signatures
    local declarator = node:field("declarator")[1]
    if not declarator then return nil end

    -- Handle C++ member functions and complex declarators
    local current = declarator
    while current do
        if current:type() == "function_declarator" then
            local id = current:field("declarator")[1]
            if id then
                info.name = get_text(id)
            end
            local params = current:field("parameters")[1]
            if params then
                info.params = get_text(params)
            end
        elseif current:type() == "field_identifier" then
            info.name = get_text(current)
        end
        current = current:child(0) -- Oversimplified descent
    end

    -- Extract return type (usually the first child of the declaration node that isn't a declarator)
    for child in node:iter_children() do
        if child:field("declarator")[1] == nil and child:type() ~= ";" then
            local text = get_text(child)
            -- Filter out static, virtual, etc.
            if not vim.tbl_contains({"static", "virtual", "explicit", "inline"}, text) then
                info.return_type = info.return_type .. (info.return_type == "" and "" or " ") .. text
            end
        end
    end

    -- Find Class/Namespace context
    local parent = node:parent()
    while parent do
        if parent:type() == "class_specifier" or parent:type() == "struct_specifier" then
            local name_node = parent:field("name")[1]
            if name_node then
                info.class_name = get_text(name_node)
            end
        elseif parent:type() == "namespace_definition" then
            local name_node = parent:field("name")[1]
            if name_node then
                table.insert(info.namespaces, 1, get_text(name_node))
            end
        end
        parent = parent:parent()
    end

    return info
end

---Find the previous function declaration in the header
---@param bufnr number
---@param row number
---@return table|nil node
function M.find_previous_declaration(bufnr, row)
    local ft = vim.bo[bufnr].filetype
    local parser = vim.treesitter.get_parser(bufnr, ft)
    local tree = parser:parse()[1]
    local root = tree:root()

    local current_node = root:named_descendant_for_range(row, 0, row, 1000)
    while current_node and not vim.tbl_contains({"function_declaration", "declaration", "field_declaration"}, current_node:type()) do
        current_node = current_node:parent()
    end

    if not current_node then return nil end

    local prev = current_node:prev_named_sibling()
    while prev do
        if vim.tbl_contains({"function_declaration", "declaration", "field_declaration"}, prev:type()) then
            return prev
        end
        prev = prev:prev_named_sibling()
    end

    return nil
end

return M
