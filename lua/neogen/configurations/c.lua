local extractors = require("neogen.utilities.extractors")
local nodes_utils = require("neogen.utilities.nodes")
local default_locator = require("neogen.locators.default")
local template = require("neogen.template")
local i = require("neogen.types.template").item

-- Follow the declarator itself. Searching all descendants also finds
-- identifiers in callback signatures, type arguments and default values.
local function inner_declarator(node)
    local kind = node:type()
    if kind == "parenthesized_declarator" or kind == "reference_declarator" or kind == "variadic_declarator" then
        return node:named_child(0)
    end
    return node:field("declarator")[1]
end

local function function_parameters(signature)
    local parameters = signature:field("parameters")[1]
    if not parameters then
        return
    end
    local names = {}
    for parameter in parameters:iter_children() do
        local name = parameter:field("declarator")[1]
        while name and name:type() ~= "identifier" do
            name = inner_declarator(name)
        end
        if name and not name:missing() then
            table.insert(names, vim.treesitter.get_node_text(name, 0))
        end
    end
    if #names > 0 then
        return names
    end
end

local function c_function_extractor(node)
    local result = {}
    if node:type() == "template_declaration" then
        local parameters = node:field("parameters")[1]
        if parameters then
            local types = {}
            for param in parameters:iter_children() do
                if
                    param:type() == "type_parameter_declaration"
                    or param:type() == "variadic_type_parameter_declaration"
                then
                    local name = nodes_utils:matching_child_nodes(param, "type_identifier")[1]
                    if name then
                        table.insert(types, vim.treesitter.get_node_text(name, 0))
                    end
                end
            end
            if #types > 0 then
                result[i.Tparam] = types
            end
        end
        node = nodes_utils:matching_child_nodes(node, "function_definition|declaration|field_declaration")[1]
        if not node then
            return result
        end
    end

    -- The function nearest the name owns the parameters, even when its
    -- return type is itself a pointer to a function.
    local declarator = node:field("declarator")[1]
    local signature
    while declarator do
        if declarator:type() == "function_declarator" then
            signature = declarator
        end
        declarator = inner_declarator(declarator)
    end
    if not signature then
        return result
    end
    result[i.Parameter] = function_parameters(signature)

    local trailing = nodes_utils:matching_child_nodes(signature, "trailing_return_type")[1]
    local return_type = trailing and trailing:named_child(0) or node:field("type")[1]
    local name = return_type and vim.treesitter.get_node_text(return_type, 0)
    if not name or (name == "void" and signature:parent():type() ~= "pointer_declarator") then
        return result
    end

    -- Retain return statement text for custom templates when available.
    local body = node:field("body")[1]
    local statements = body and nodes_utils:matching_child_nodes(body, "return_statement")
    if statements and #statements > 0 then
        result[i.Return] = extractors:extract_from_matched({ statements = statements }).statements
    elseif name ~= "auto" then
        result[i.Return] = { true }
    end
    return result
end

local c_config = {
    parent = {
        func = {
            "function_declaration",
            "function_definition",
            "declaration",
            "field_declaration",
            "template_declaration",
        },
        file = { "translation_unit" },
        type = { "type_definition" },
    },

    data = {
        func = {
            ["function_declaration|function_definition|declaration|field_declaration|template_declaration"] = {
                ["0"] = {
                    extract = c_function_extractor,
                },
            },
        },
        file = {
            ["translation_unit"] = {
                ["0"] = {
                    extract = function()
                        return {}
                    end,
                },
            },
        },
        type = {
            ["type_definition"] = {
                ["1"] = {
                    extract = function(node)
                        local tree = {
                            { retrieve = "first", node_type = "type_identifier", extract = true, as = i.Type },
                        }
                        local nodes = nodes_utils:matching_nodes_from(node, tree)
                        local res = extractors:extract_from_matched(nodes)
                        return res
                    end,
                },
            },
        },
    },

    locator = function(node_info, nodes_to_match)
        local result = default_locator(node_info, nodes_to_match)
        if not result then
            return nil
        end

        if not node_info.current then
            return result
        end

        -- if the function happens to be a function template we want to place
        -- the annotation before the template statement and extract the
        -- template parameters names as well
        if not node_info.current:parent() then
            return result
        end
        if node_info.current:parent():type() == "template_declaration" then
            return result:parent()
        end
        return result
    end,

    template = template:add_default_annotation("doxygen"),
}

return c_config
