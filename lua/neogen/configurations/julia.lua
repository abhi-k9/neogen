local nodes_utils = require("neogen.utilities.nodes")
local locate = require("neogen.locators.default")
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

local function text(node)
    return (vim.treesitter.get_node_text(node, 0):gsub("%s*\n%s*", " "))
end

local function unwrap_signature(node)
    while node and (node:type() == "where_expression" or node:type() == "typed_expression") do
        node = node:named_child(0)
    end
    return node
end

local function owns_return(body, statement)
    local owner = statement:parent()
    while owner and owner ~= body do
        local kind = owner:type()
        if kind == "function_definition" or kind == "arrow_function_expression" or kind == "do_clause" then
            return false
        end
        -- A short method definition such as f(x) = ... also starts a new scope.
        local lhs = kind == "assignment" and unwrap_signature(owner:named_child(0))
        if lhs and lhs:type() == "call_expression" then
            return false
        end
        owner = owner:parent()
    end
    return owner == body
end

local function extract_function(node)
    -- Only the outer call in the signature owns parameters. A default value
    -- may contain any number of calls with argument lists of their own.
    local signature = nodes_utils:matching_child_nodes(node, "signature")[1]
    local call = signature and unwrap_signature(signature:named_child(0))
    if not call then
        return {}
    end
    if call:type() ~= "call_expression" then
        -- A generic function can be declared without any methods.
        return { signature = { text(call) } }
    end
    local name = call:named_child(0)
    local args = nodes_utils:matching_child_nodes(call, "argument_list")[1]
    if not name or not args then
        return {}
    end

    local params, names, splats, typed = {}, {}, {}, {}
    for _, arg in ipairs(args:named_children()) do
        if not arg:extra() and not arg:missing() then
            table.insert(params, text(arg))
            if arg:type() == "assignment" or arg:type() == "named_argument" then
                arg = arg:named_child(0)
            end
            if arg and arg:type() == "identifier" then
                table.insert(names, text(arg))
            elseif arg and arg:type() == "typed_expression" then
                table.insert(typed, arg)
            elseif arg and arg:type() == "splat_expression" then
                local value = arg:named_child(0)
                if value and value:type() == "identifier" then
                    table.insert(splats, text(value))
                end
            end
        end
    end
    vim.list_extend(names, splats)
    local result = { signature = { text(name) .. "(" .. table.concat(params, ", ") .. ")" } }
    if #names > 0 then
        result[i.Parameter] = names
    end
    if #typed > 0 then
        process_typed_parameters({ typed_expression = typed }, result)
    end
    if #names > 0 or #typed > 0 then
        result[i.HasParameter] = { true }
    end

    local body = nodes_utils:matching_child_nodes(node, "block")[1]
    if body then
        local query = vim.treesitter.query.parse("julia", "(return_statement) @return")
        for _, statement in query:iter_captures(body, 0) do
            if owns_return(body, statement) then
                result[i.Return] = result[i.Return] or {}
                table.insert(result[i.Return], text(statement))
            end
        end
        result[i.HasReturn] = result[i.Return] and { true }
    end
    return result
end

return {
    -- Search for these nodes
    parent = parent,
    locator = function(info, names)
        local node = locate(info, names)
        local previous = node and nodes_utils:preceding_sibling(node)
        if not previous or previous:type() ~= "string_literal" then
            return node
        end
    end,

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
                        results[i.HasParameter] = res.typed_expression and { true }

                        return results
                    end,
                },
            },
        },
        func = { function_definition = { ["0"] = { extract = extract_function } } },
    },

    template = template:add_default_annotation("julia"),
}
