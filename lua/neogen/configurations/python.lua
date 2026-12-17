local template = require("neogen.template")
local locate = require("neogen.locators.default")
local i = require("neogen.types.template").item

local function text(node)
    return (vim.treesitter.get_node_text(node, 0):gsub("%s*\n%s*", " "))
end

local function has_docstring(body)
    local statement = body:named_child(0)
    while statement and statement:extra() do
        statement = statement:next_named_sibling()
    end
    if not statement or statement:type() ~= "expression_statement" then
        return false
    end
    local value = statement:named_child(0)
    while value and value:type() == "parenthesized_expression" do
        value = value:named_child(0)
    end
    if not value or (value:type() ~= "string" and value:type() ~= "concatenated_string") then
        return false
    end
    -- Bytes and interpolated strings are expressions, not docstrings.
    local strings = value:type() == "string" and { value } or value:named_children()
    for _, part in ipairs(strings) do
        local prefix = part:named_child(0)
        if prefix and text(prefix):find("[bBfFtT]") then
            return false
        end
    end
    return true
end

local function locator(info, names)
    local node = locate(info, names)
    if not node then
        return
    end
    local body = node:type() == "module" and node or node:field("body")[1]
    if body then
        -- Inserting whole lines above an inline suite would split the header
        -- or put an indented string outside the declaration.
        local previous = body:prev_sibling()
        if (previous and previous:start() == body:start()) or has_docstring(body) then
            return
        end
    end
    return node
end

local function append(result, key, value)
    result[key] = result[key] or {}
    table.insert(result[key], value)
end

-- A decorated definition wraps the function. Inspect all its decorators and
-- stop at the nearest lexical scope so a helper inside a method keeps its args.
local function is_method(node)
    local parent = node:parent()
    if parent and parent:type() == "decorated_definition" then
        for child in parent:iter_children() do
            if child:type() == "decorator" and text(child) == "@staticmethod" then
                return false
            end
        end
        parent = parent:parent()
    end
    while parent do
        if parent:type() == "class_definition" then
            return true
        elseif parent:type() == "function_definition" then
            return false
        end
        parent = parent:parent()
    end
    return false
end

local function parameter_name(parameter)
    local kind = parameter:type()
    if kind == "typed_parameter" then
        -- Keep the splat node intact for *args and **kwargs.
        return parameter:named_child(0)
    elseif kind == "default_parameter" or kind == "typed_default_parameter" then
        return parameter:field("name")[1]
    elseif kind == "identifier" or kind == "list_splat_pattern" or kind == "dictionary_splat_pattern" then
        return parameter
    end
end

local function receiver(node)
    local parameters = node:field("parameters")[1]
    if parameters and is_method(node) then
        for _, parameter in ipairs(parameters:named_children()) do
            if parameter:type() ~= "comment" then
                local name = parameter_name(parameter)
                if name and name:type() == "identifier" then
                    return parameter
                end
                break
            end
        end
    end
end

local function extract_parameters(node, result)
    local parameters = node:field("parameters")[1]
    if not parameters then
        return
    end
    local implicit = receiver(node)
    for _, parameter in ipairs(parameters:named_children()) do
        local name = parameter_name(parameter)
        if name and parameter ~= implicit then
            local annotation = parameter:field("type")[1]
            if annotation then
                append(result, i.Tparam, { [i.Parameter] = { text(name) }, [i.Type] = { text(annotation) } })
            elseif name:type() == "list_splat_pattern" then
                append(result, i.ArbitraryArgs, text(name))
            elseif name:type() == "dictionary_splat_pattern" then
                append(result, i.Kwargs, text(name))
            else
                append(result, i.Parameter, text(name))
            end
        end
    end
    if not vim.tbl_isempty(result) then
        result[i.HasParameter] = { true }
    end
end

local function belongs_to(node, declaration)
    local parent = node:parent()
    while parent and parent ~= declaration do
        local kind = parent:type()
        if kind == "function_definition" or kind == "class_definition" or kind == "lambda" then
            return false
        end
        parent = parent:parent()
    end
    return parent == declaration
end

local function exception_name(statement)
    -- The first expression is the exception. A later "from" clause is its cause.
    local exception = statement:named_child(0)
    if exception and exception:type() == "call" then
        exception = exception:field("function")[1]
    end
    if exception and (exception:type() == "identifier" or exception:type() == "attribute") then
        return text(exception)
    end
end

local function extract_function(node)
    local result = {}
    extract_parameters(node, result)
    local body = node:field("body")[1]
    if not body then
        return result
    end

    -- One cached query collects all three statement kinds in source order.
    -- Only the matching nodes need a scope check or a source text lookup.
    local query = vim.treesitter.query.parse(
        "python",
        [[
        (return_statement (_) @value)
        (yield) @yield
        (raise_statement) @raise
    ]]
    )
    local seen = {}
    local hint_node = node:field("return_type")[1]
    local hint = hint_node and text(hint_node)
    for id, match in query:iter_captures(body, 0) do
        if belongs_to(match, node) then
            local capture = query.captures[id]
            if capture == "yield" then
                result[i.HasYield] = { true }
            elseif capture == "raise" then
                local name = exception_name(match)
                if name and not seen[name] then
                    seen[name] = true
                    append(result, i.Throw, name)
                end
            elseif not hint and match:type() ~= "comment" then
                append(result, i.Return, text(match:parent()))
            end
        end
    end

    if result[i.Throw] then
        result[i.HasThrow] = { true }
    end
    if result[i.HasYield] then
        result[i.Return] = nil
    elseif hint and hint ~= "None" then
        result[i.ReturnTypeHint] = { hint }
        result[i.HasReturn] = { true }
    elseif result[i.Return] then
        result[i.HasReturn] = { true }
    end
    return result
end

local function extract_class(node)
    local result, seen = {}, {}
    local body = node:field("body")[1]
    if not body then
        return result
    end

    local function add_attribute(name, assignment)
        -- Keep the plain name list for Google, reST and existing custom rows.
        -- NumPy also needs a type paired with each name, including untyped fields.
        local record = seen[name]
        if not record then
            record = { [i.ClassAttribute] = { name } }
            seen[name] = record
            append(result, i.ClassAttribute, name)
            append(result, "attribute_details", record)
        end
        local hint = assignment:field("type")[1]
        if hint and not record[i.Type] then
            record[i.Type] = { text(hint) }
        end
    end

    -- Class fields come first. Keep method assignments only when the receiver
    -- itself owns the attribute, as in self.x.
    local methods = {}
    for child in body:iter_children() do
        if child:type() == "decorated_definition" then
            child = child:field("definition")[1]
        end
        if child and child:type() == "function_definition" then
            table.insert(methods, child)
        elseif child and child:type() == "expression_statement" then
            local assignment = child:named_child(0)
            if assignment and assignment:type() == "assignment" then
                local left = assignment:field("left")[1]
                if left and left:type() == "identifier" then
                    add_attribute(text(left), assignment)
                end
            end
        end
    end

    local query = vim.treesitter.query.parse(
        "python",
        [[
        (assignment left: (attribute object: (identifier) attribute: (identifier))) @assignment
    ]]
    )
    for _, method in ipairs(methods) do
        local implicit = receiver(method)
        local block = method:field("body")[1]
        if implicit and block then
            local owner = text(parameter_name(implicit))
            for _, assignment in query:iter_captures(block, 0) do
                local target = assignment:field("left")[1]
                if text(target:field("object")[1]) == owner and belongs_to(assignment, method) then
                    local name = text(target:field("attribute")[1])
                    if not vim.startswith(name, "_") then
                        add_attribute(name, assignment)
                    end
                end
            end
        end
    end
    return result
end

return {
    locator = locator,
    parent = {
        func = { "function_definition" },
        class = { "class_definition" },
        file = { "module" },
        type = { "expression_statement" },
    },
    data = {
        func = { function_definition = { ["0"] = { extract = extract_function } } },
        class = { class_definition = { ["0"] = { extract = extract_class } } },
        -- File and type annotations use the template's empty-data fallback.
        file = {},
        type = {},
    },
    template = template
        :config({
            position = function(node, kind)
                if kind == "file" then
                    local first_line = vim.api.nvim_buf_get_lines(0, 0, 1, false)[1]
                    return vim.startswith(first_line, "#!") and 1 or 0, 0
                end
                if kind == "func" or kind == "class" then
                    local body = node:field("body")[1]
                    if body then
                        return body:start()
                    end
                end
            end,
        })
        :add_default_annotation("google_docstrings")
        :add_annotation("numpydoc")
        :add_annotation("reST"),
}
