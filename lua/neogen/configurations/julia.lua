local nodes_utils = require("neogen.utilities.nodes")
local extractors = require("neogen.utilities.extractors")
local template = require("neogen.template")
local i = require("neogen.types.template").item

local parent = {
    func = { "function_definition" },
    class = { "struct_definition" },
}

--- Keep each name and type together for the template row that renders x::T.
---@param nodes table<string, TSNode[]> Matched fields or function arguments.
---@param results table Extraction results to extend.
---@return table results
local function process_typed_parameters(nodes, results)
    if nodes["typed_expression"] then
        results["typed_parameters"] = {}
        for _, n in pairs(nodes["typed_expression"]) do
            local type_subtree = {
                { position = 1, extract = true, as = i.Parameter },
                { position = 2, extract = true, as = i.Type },
            }
            local typed_parameters = nodes_utils:matching_nodes_from(n, type_subtree)
            typed_parameters = extractors:extract_from_matched(typed_parameters)
            table.insert(results["typed_parameters"], typed_parameters)
        end
    end
    return results
end

return {
    -- Search for these nodes
    parent = parent,

    -- Traverse down these nodes and extract the information as necessary
    data = {
        class = {

            ["struct_definition"] = {
                ["0"] = {
                    extract = function(node)
                        local results = {}

                        local field = { retrieve = "all", node_type = "typed_expression", extract = true }
                        local tree = {
                            -- Get the name of the struct
                            {
                                retrieve = "first",
                                node_type = "identifier",
                                extract = true,
                                as = "name",
                            },
                            -- Get type parameters
                            {
                                retrieve = "first",
                                recursive = true,
                                node_type = "type_parameter_list",
                                subtree = {
                                    {
                                        retrieve = "all",
                                        node_type = "identifier",
                                        extract = true,
                                        as = "type_params",
                                    },
                                },
                            },
                            -- Grammars expose fields directly or inside the struct's body block.
                            field,
                            { retrieve = "first", node_type = "block", subtree = { field } },
                        }
                        local nodes = nodes_utils:matching_nodes_from(node, tree)
                        results = process_typed_parameters(nodes, results)
                        local res = extractors:extract_from_matched(nodes)

                        local head = nodes_utils:matching_child_nodes(node, "type_head")[1]
                        local signature
                        if head then
                            signature = vim.treesitter.get_node_text(head, 0):gsub("%s*\n%s*", " ")
                        elseif res.name then
                            -- Older parsers expose the identifier and type parameters directly.
                            signature = res.name[1]
                            if res.type_params then
                                signature = signature .. "{" .. table.concat(res.type_params, ", ") .. "}"
                            end
                        else
                            return {}
                        end

                        results.signature = { signature }
                        results[i.HasParameter] = (res.typed_expression or res.identifier) and { true } or nil
                        results[i.Type] = res.type
                        results[i.Parameter] = res.identifier or nil

                        return results
                    end,
                },
            },
        },
        func = {

            ["function_definition"] = {

                ["0"] = {
                    extract = function(node)
                        local results = {}

                        local tree = {
                            {
                                retrieve = "first",
                                node_type = "signature",
                                recursive = true,
                                subtree = {
                                    {
                                        retrieve = "first",
                                        node_type = "call_expression",
                                        recursive = true,
                                        subtree = {
                                            -- Get the name of the function
                                            {
                                                position = 1,
                                                node_type = "identifier",
                                                extract = true,
                                                as = "f_name",
                                            },
                                            -- ... this considers cases like 'Base.add(...)'
                                            {
                                                position = 1,
                                                node_type = "field_expression",
                                                extract = true,
                                                as = "f_name",
                                            },
                                        },
                                    },
                                    {
                                        retrieve = "first",
                                        node_type = "argument_list",
                                        recursive = true,
                                        subtree = {
                                            {
                                                retrieve = "all",
                                                as = "param_list",
                                                extract = true,
                                            },
                                        },
                                    },
                                },
                            },
                            {
                                retrieve = "first",
                                node_type = "argument_list",
                                recursive = true,
                                subtree = {
                                    -- Parameters without type definition
                                    {
                                        retrieve = "all",
                                        node_type = "identifier",
                                        extract = true,
                                    },
                                    -- Typed parameters
                                    {
                                        retrieve = "all",
                                        node_type = "typed_expression",
                                        extract = true,
                                    },
                                    -- Match the left operand only. A default value can itself be an identifier.
                                    {
                                        retrieve = "all",
                                        node_type = "assignment|named_argument",
                                        subtree = { { position = 1, extract = true, as = "optional_parameter" } },
                                    },
                                    -- Splat parameters
                                    {
                                        retrieve = "all",
                                        node_type = "splat_expression",
                                        subtree = { { retrieve = "all", node_type = "identifier", extract = true } },
                                    },
                                },
                            },
                            {
                                retrieve = "first",
                                node_type = "block",
                                subtree = {
                                    {
                                        retrieve = "all",
                                        node_type = "return_statement",
                                        recursive = true,
                                        extract = true,
                                    },
                                },
                            },
                        }
                        local nodes = nodes_utils:matching_nodes_from(node, tree)

                        for _, parameter in ipairs(nodes.optional_parameter or {}) do
                            local kind = parameter:type()
                            nodes[kind] = nodes[kind] or {}
                            table.insert(nodes[kind], parameter)
                        end

                        -- Add table with {params, types}
                        results = process_typed_parameters(nodes, results)

                        local res = extractors:extract_from_matched(nodes)
                        -- Make the signature
                        local signature
                        if res.param_list then
                            signature = res.f_name[1] .. "(" .. table.concat(res.param_list, ", ") .. ")"
                        else
                            signature = res.f_name[1] .. "()"
                        end

                        results[i.HasParameter] = (res.typed_expression or res.identifier) and { true } or nil
                        results[i.Type] = res.type
                        results.signature = { signature }
                        results.params = res.params
                        results[i.Parameter] = res.identifier
                        results[i.Return] = res.return_statement
                        results[i.ReturnTypeHint] = res[i.ReturnTypeHint]
                        results[i.HasReturn] = (res.return_statement or res.anonymous_return or res[i.ReturnTypeHint]) and
                            { true }
                            or nil

                        return results
                    end,
                },
            },
        },
    },

    -- Use default granulator and generator
    locator = nil,
    granulator = nil,
    generator = nil,

    template = template:add_default_annotation("julia"),
}
