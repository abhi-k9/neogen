local i = require("neogen.types.template").item
local locate = require("neogen.locators.typescript")
local nodes = require("neogen.utilities.nodes")
local template = require("neogen.template")

local function is_function_expression(node)
    return node:type() == "arrow_function" or node:type() == "function_expression"
end

local function binding(node)
    if node:type() == "expression_statement" or node:named_child_count() == 1 then
        return node:named_child(0)
    end
    -- Shared punctuation does not select one variable in a list.
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local count, only = 0, nil
    for child in node:iter_children() do
        if child:type() == "variable_declarator" then
            if vim.treesitter.is_in_node_range(child, row - 1, col) then
                return child
            end
            count, only = count + 1, child
        end
    end
    if count == 1 then
        return only
    end
end

-- Follow only the assigned value. A callback passed to a call expression
-- belongs to the call, not to the variable receiving its result.
local function assigned_function(declaration)
    if not declaration then
        return
    end
    local value = declaration:field("value")[1] or declaration:field("right")[1]
    while value and value:type() == "parenthesized_expression" do
        value = value:named_child(0)
    end
    if value and is_function_expression(value) then
        return value
    end
end

local function select_declaration(info, names)
    local current = info.current
    local node = locate(info, names)
    while node do
        local kind = node:type()
        local variable = kind == "lexical_declaration" or kind == "variable_declaration"
        local assignment = variable or kind == "expression_statement"
        local declaration = assignment and binding(node)
        local fn = declaration and assigned_function(declaration)
        if info.annotation_type == "any" or info.annotation_type == "func" then
            -- A callback between the cursor and the candidate owns its own
            -- signature. Only cross the expression bound to this declaration.
            while current and current ~= node do
                if is_function_expression(current) and current ~= fn then
                    return
                end
                current = current:parent()
            end
        end
        if not assignment then
            return node, kind == "function_declaration" and "func" or nil
        end
        if not declaration then
            return
        end
        if fn then
            return node, "func"
        end
        if variable and info.annotation_type ~= "func" then
            return node, "type"
        end
        -- A call or a local constant inside a function is not its declaration.
        current = node:parent()
        info.current = current
        node = locate(info, names)
    end
end

local function text(node)
    return (vim.treesitter.get_node_text(node, 0):gsub("%s*\n%s*", " "))
end

local function type_text(annotation)
    if annotation then
        return (text(annotation):gsub("^:%s*", ""))
    end
end

local function add_parameter(result, parameter)
    local pattern = parameter:field("pattern")[1] or parameter
    if pattern:type() == "assignment_pattern" then
        pattern = pattern:field("left")[1]
    elseif pattern:type() == "rest_pattern" then
        pattern = pattern:named_child(0)
    end
    if not pattern or pattern:extra() or pattern:missing() or pattern:type() == "ERROR" then
        return
    end

    local name = text(pattern)
    if parameter:type() == "required_parameter" or parameter:type() == "optional_parameter" then
        -- Keep one record per TS parameter, including untyped parameters.
        local record = { [i.Parameter] = { name } }
        local annotation = type_text(parameter:field("type")[1])
        if annotation then
            record[i.Type] = { annotation }
        end
        result[i.Tparam] = result[i.Tparam] or {}
        table.insert(result[i.Tparam], record)
    else
        result[i.Parameter] = result[i.Parameter] or {}
        table.insert(result[i.Parameter], name)
    end
end

-- Descend through control flow only. Expressions and nested declarations
-- cannot contribute a return statement to the enclosing function.
local statement_groups = {
    statement_block = true,
    else_clause = true,
    switch_body = true,
    switch_case = true,
    switch_default = true,
    catch_clause = true,
    finally_clause = true,
}

local function has_value_return(block)
    for child in block:iter_children() do
        local kind = child:type()
        if kind == "return_statement" then
            for _, value in ipairs(child:named_children()) do
                if value:type() ~= "comment" then
                    return true
                end
            end
        elseif statement_groups[kind] or kind:match("_statement$") then
            if has_value_return(child) then
                return true
            end
        end
    end
    return false
end

local function returns_value(node)
    local annotation = type_text(node:field("return_type")[1])
    if annotation then
        return annotation ~= "void" and annotation ~= "never"
    end
    local body = node:field("body")[1]
    if not body then
        return false
    end
    if body:type() == "statement_block" then
        return has_value_return(body)
    end
    return node:type() == "arrow_function"
end

local function extract_function(node)
    local result = {}
    local parameters = node:field("parameters")[1]
    if parameters then
        for _, parameter in ipairs(parameters:named_children()) do
            add_parameter(result, parameter)
        end
    else
        -- A single arrow parameter can omit parentheses.
        local parameter = node:field("parameter")[1]
        if parameter then
            add_parameter(result, parameter)
        end
    end
    local generics = node:field("type_parameters")[1]
    if generics then
        for _, parameter in ipairs(generics:named_children()) do
            local name = parameter:field("name")[1]
            if name then
                result[i.Type] = result[i.Type] or {}
                table.insert(result[i.Type], text(name))
            end
        end
    end
    if returns_value(node) then
        result[i.Return] = { true }
    end
    return result
end

local function extract_assignment(node)
    local fn = assigned_function(binding(node))
    return fn and extract_function(fn) or {}
end

local function annotation_target(node)
    local parent = node:parent()
    if parent and (parent:type() == "export_statement" or node:type() == "property_identifier") then
        return parent
    end
    return node
end

local function locator(info, names)
    local node, kind = select_declaration(info, names)
    if node and not nodes:has_doc_comment(annotation_target(node)) then
        return node, kind
    end
end

local function position(node)
    local target = annotation_target(node)
    if target ~= node then
        return target:start()
    end
end

return {
    parent = {
        func = {
            "function_declaration",
            "expression_statement",
            "variable_declaration",
            "lexical_declaration",
            "method_definition",
        },
        class = { "function_declaration", "expression_statement", "variable_declaration", "class_declaration" },
        file = { "program" },
        type = { "variable_declaration", "lexical_declaration" },
        property = { "property_signature", "property_identifier" },
    },
    data = {
        func = {
            ["method_definition|function_declaration"] = { ["0"] = { extract = extract_function } },
            ["expression_statement|variable_declaration"] = { ["0"] = { extract = extract_assignment } },
            lexical_declaration = { ["0"] = { extract = extract_assignment } },
        },
        class = {
            ["function_declaration|class_declaration|expression_statement|variable_declaration"] = {
                ["0"] = {
                    extract = function()
                        return { [i.ClassName] = { "" } }
                    end,
                },
            },
        },
        file = {},
        property = {},
        type = {},
    },
    locator = locator,
    template = template:config({ position = position }):add_default_annotation("jsdoc"),
}
