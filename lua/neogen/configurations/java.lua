local extractors = require("neogen.utilities.extractors")
local nodes_utils = require("neogen.utilities.nodes")
local template = require("neogen.template")
local i = require("neogen.types.template").item

-- Constructors and methods share parameter and exception rules. Only methods
-- forward the return statements to Javadoc.
local function_tree = {
    {
        retrieve = "first",
        node_type = "formal_parameters",
        subtree = {
            {
                retrieve = "all",
                node_type = "formal_parameter",
                subtree = {
                    { retrieve = "all", node_type = "identifier", extract = true, as = i.Parameter },
                },
            },
        },
    },
    {
        retrieve = "all",
        node_type = "throws",
        subtree = {
            { retrieve = "all", node_type = "type_identifier", extract = true, as = i.Throw },
        },
    },
    {
        retrieve = "first",
        node_type = "block|constructor_body",
        subtree = {
            { retrieve = "first", node_type = "return_statement", extract = true },
            { retrieve = "all",   recursive = true,               node_type = "throw_statement", extract = true },
            {
                retrieve = "first",
                node_type = "try_statement",
                subtree = {
                    {
                        retrieve = "first",
                        node_type = "block",
                        subtree = {
                            {
                                retrieve = "first",
                                node_type = "return_statement",
                                extract = true,
                            },
                        },
                    },
                },
            },
        },
    },
}

local function extract_function(node)
    local nodes = nodes_utils:matching_nodes_from(node, function_tree)
    if node:type() == "constructor_declaration" then
        nodes[i.Return] = nil
    end
    return extractors:extract_from_matched(nodes)
end

local function extract_class(node)
    local nodes = nodes_utils:matching_nodes_from(node, {
        { retrieve = "all", node_type = "identifier", extract = true, as = i.ClassName },
    })
    return extractors:extract_from_matched(nodes)
end

return {
    parent = {
        class = { "class_declaration", "interface_declaration", "record_declaration" },
        func = { "method_declaration", "constructor_declaration" },
        type = { "field_declaration", "enum_constant", "formal_parameter" },
    },

    data = {
        -- Separate rule keys let users override one declaration without affecting the others.
        func = {
            constructor_declaration = { ["0"] = { extract = extract_function } },
            method_declaration = { ["0"] = { extract = extract_function } },
        },
        class = {
            class_declaration = { ["0"] = { extract = extract_class } },
            interface_declaration = { ["0"] = { extract = extract_class } },
            record_declaration = { ["0"] = { extract = extract_class } },
        },
        type = {
            ["field_declaration|enum_constant|formal_parameter"] = {
                ["0"] = {
                    extract = function()
                        return {}
                    end,
                },
            },
        },
    },

    template = template:add_default_annotation("javadoc"),
}
