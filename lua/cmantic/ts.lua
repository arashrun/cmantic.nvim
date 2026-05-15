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

    -- Get actual cursor column for precision
    local col = 0
    if bufnr == vim.api.nvim_get_current_buf() then
        col = vim.api.nvim_win_get_cursor(0)[2]
    end

    -- Find the most precise node at cursor
    local node = root:named_descendant_for_range(row, col, row, col)
    
    local utils = require("cmantic.utils")
    -- utils.debug(string.format("Initial node type: %s", node:type()))

    -- If the node is a list or container, try to find a child on the same row
    if node:type():find("_list$") then
        for child in node:iter_children() do
            local srow, _, erow, _ = child:range()
            if row >= srow and row <= erow then
                node = child
                break
            end
        end
    end

    while node do
        local ntype = node:type()
        -- utils.debug(string.format("Checking node type: %s", ntype))
        if ntype == "function_declaration" or ntype == "declaration" or ntype == "field_declaration" then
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

    -- Find the declarator (the part that has the name and params)
    local function find_func_declarator(n)
        if n:type() == "function_declarator" then
            return n
        end
        for child in n:iter_children() do
            local found = find_func_declarator(child)
            if found then return found end
        end
        return nil
    end

    local func_decl = find_func_declarator(node)
    if not func_decl then return nil end

    -- Extract name and params from function_declarator
    local id_node = func_decl:field("declarator")[1]
    if id_node then
        -- Handle nested declarators like *func() or Class::func()
        while id_node:child_count() > 0 and id_node:type() ~= "field_identifier" and id_node:type() ~= "identifier" do
            local next_id = id_node:field("declarator")[1] or id_node:child(0)
            if not next_id then break end
            id_node = next_id
        end
        info.name = get_text(id_node)
    end

    local params_node = func_decl:field("parameters")[1]
    if params_node then
        info.params = get_text(params_node)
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
