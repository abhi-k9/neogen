local default_locator = require("neogen.locators.default")

-- Only parentheses are transparent. A function passed to a call or stored in
-- a table is not the function assigned to the variable receiving that value.
local function unwrap(value)
    while value and value:type() == "parenthesized_expression" do
        value = value:named_child(0)
    end
    return value
end

local function assigned_value(assignment)
    local names, values = {}, {}
    for child in assignment:iter_children() do
        if child:type() == "variable_list" then
            names = child:field("name")
        elseif child:type() == "expression_list" then
            values = child:field("value")
        end
    end
    if #names == 1 and #values == 1 then
        return values[1]
    end

    -- Pair syntax fields, not arbitrary children (which include comments and
    -- attributes). Shared punctuation and unmatched values select no binding.
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    for index, name in ipairs(names) do
        local value = values[index]
        if
            vim.treesitter.is_in_node_range(name, row - 1, col)
            or (value and vim.treesitter.is_in_node_range(value, row - 1, col))
        then
            return value
        end
    end
end

local function has_docs(declaration)
    local row = declaration:start()
    if row == 0 then
        return false
    end
    local above = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1]
    return above:match("^%s*%-%-%-") or above:match("^%s*%-%- +@")
end

return function(info, names)
    -- Re-enter the host tree when a comment parser owns the cursor.
    if info.current and info.current:type() == "source" then
        local row, col = info.current:start()
        info.current = vim.treesitter.get_node({ pos = { row, col }, ignore_injections = true })
    end

    local node = default_locator(info, names)
    if not node or (info.annotation_type ~= "any" and info.annotation_type ~= "func") then
        return node
    end

    -- From inside a function expression, only climb through a direct binding.
    -- In particular, don't cross a callback boundary to document its caller.
    if node:type() == "function_definition" then
        local parent = node:parent()
        while parent:type() == "parenthesized_expression" do
            parent = parent:parent()
        end
        if parent:type() == "expression_list" and parent:parent():type() == "assignment_statement" then
            node = parent:parent()
        elseif parent:type() == "field" then
            node = parent
        else
            return
        end
    end

    if node:type() == "assignment_statement" and node:parent():type() == "variable_declaration" then
        node = node:parent()
    end
    local kind = node:type()
    if kind == "function_declaration" then
        if not has_docs(node) then
            return node, "func"
        end
        return
    end
    if kind ~= "assignment_statement" and kind ~= "variable_declaration" and kind ~= "field" then
        return node
    end

    local value
    if kind == "field" then
        value = node:field("value")[1]
    else
        local assignment = kind == "variable_declaration" and node:named_child(0) or node
        if assignment and assignment:type() == "assignment_statement" then
            value = assigned_value(assignment)
            if not value then
                return
            end
        end
    end
    value = unwrap(value)
    if value and value:type() == "function_definition" then
        if not has_docs(node) then
            return value, "func"
        end
    elseif kind == "variable_declaration" and info.annotation_type == "any" then
        return node, "type"
    end
end
