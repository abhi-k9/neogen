local nodes_utils = require("neogen.utilities.nodes")
local helpers = require("neogen.utilities.helpers")
local extractors = require("neogen.utilities.extractors")
local locator = require("neogen.locators.default")
local template = require("neogen.template")
local i = require("neogen.types.template").item

local parent = {
    func = { "function_definition" },
    class = { "class_definition" },
    file = { "module" },
    type = { "expression_statement" },
}

--- Keep the first raise node for each exception type.
---
---@param nodes table<string, TSNode[]> The nodes to simplify / reduce.
local deduplicate_throw_nodes = function(nodes)
    if not nodes[i.Throw] then
        return
    end

    local output = {}

    local seen = {}

    for _, node in ipairs(nodes[i.Throw]) do
        local text = helpers.get_node_text(node)[1]

        if not seen[text] then
            seen[text] = true
            table.insert(output, node)
        end
    end

    nodes[i.Throw] = output
end

-- A generator documents yields. For other functions, ignore bare exits and
-- values returned by nested functions when deciding whether to show Returns.
local function value_returns(nodes, declaration)
    if nodes[i.Yield] or not nodes[i.Return] then
        return
    end

    local returns = {}
    for _, node in ipairs(nodes[i.Return]) do
        if node:child_count() > 1 and locator({ current = node }, parent.func) == declaration then
            table.insert(returns, node)
        end
    end
    if #returns > 0 then
        return returns
    end
end

-- Typed *args and **kwargs wrap the identifier in a splat node. Keep the
-- whole node so the annotation includes the stars.
local typed_parameter = {
    {
        retrieve = "all",
        node_type = "identifier|list_splat_pattern|dictionary_splat_pattern",
        extract = true,
        as = i.Parameter,
    },
    { retrieve = "all", node_type = "type", extract = true, as = i.Type },
}

local function extract_typed_parameter(node)
    local parts = nodes_utils:matching_nodes_from(node, typed_parameter)
    return extractors:extract_from_matched(parts)
end

return {
    -- Search for these nodes
    parent = parent,
    -- Traverse down these nodes and extract the information as necessary
    data = {
        func = {
            ["function_definition"] = {
                ["0"] = {
                    extract = function(node)
                        local tree = {
                            {
                                retrieve = "all",
                                node_type = "parameters",
                                subtree = {
                                    { retrieve = "all", node_type = "identifier", extract = true, as = i.Parameter },
                                    {
                                        retrieve = "all",
                                        node_type = "default_parameter",
                                        subtree = {
                                            {
                                                position = 1,
                                                node_type = "identifier",
                                                extract = true,
                                                as = i.Parameter,
                                            },
                                        },
                                    },
                                    {
                                        retrieve = "all",
                                        node_type = "typed_parameter",
                                        extract = true,
                                        as = i.Tparam,
                                    },
                                    {
                                        retrieve = "all",
                                        node_type = "typed_default_parameter",
                                        as = i.Tparam,
                                        extract = true,
                                    },
                                    {
                                        retrieve = "first",
                                        node_type = "list_splat_pattern",
                                        extract = true,
                                        as = i.ArbitraryArgs,
                                    },
                                    {
                                        retrieve = "first",
                                        node_type = "dictionary_splat_pattern",
                                        extract = true,
                                        as = i.Kwargs,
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
                                        as = i.Return,
                                    },
                                    {
                                        retrieve = "all",
                                        node_type = "expression_statement",
                                        recursive = true,
                                        subtree = {
                                            {
                                                retrieve = "first",
                                                node_type = "yield",
                                                recursive = true,
                                                extract = true,
                                                as = i.Yield,
                                            },
                                        },
                                    },
                                    {
                                        retrieve = "all",
                                        node_type = "raise_statement",
                                        recursive = true,
                                        subtree = {
                                            {
                                                retrieve = "first",
                                                node_type = "call",
                                                recursive = true,
                                                subtree = {
                                                    {
                                                        retrieve = "first",
                                                        node_type = "identifier",
                                                        extract = true,
                                                        as = i.Throw,
                                                    }
                                                }
                                            },
                                        },
                                    },
                                    {
                                        retrieve = "all",
                                        node_type = "raise_statement",
                                        recursive = true,
                                        subtree = {
                                            {
                                                retrieve = "first",
                                                node_type = "call",
                                                recursive = true,
                                                subtree = {
                                                    {
                                                        retrieve = "first",
                                                        node_type = "attribute",
                                                        extract = true,
                                                        as = i.Throw,
                                                    }
                                                }
                                            },
                                        },
                                    },
                                },
                            },
                            {
                                retrieve = "all",
                                node_type = "type",
                                as = i.ReturnTypeHint,
                                extract = true,
                            },
                        }
                        local nodes = nodes_utils:matching_nodes_from(node, tree)
                        nodes[i.Return] = value_returns(nodes, node)
                        deduplicate_throw_nodes(nodes)

                        -- Typed parameters need a name/type pair instead of the full source text.
                        local typed = nodes[i.Tparam]
                        nodes[i.Tparam] = nil
                        local res = extractors:extract_from_matched(nodes)
                        if typed then
                            res[i.Tparam] = vim.tbl_map(extract_typed_parameter, typed)
                        end

                        if res[i.ReturnTypeHint] and res[i.ReturnTypeHint][1] == "None" then
                            res[i.ReturnTypeHint] = nil
                        end

                        -- Check if the function is inside a class
                        -- If so, remove reference to the first parameter (that can be `self`, `cls`, or a custom name)
                        if res[i.Parameter] and locator({ current = node }, parent.class) then
                            local remove_identifier = true
                            -- Check if function is a static method. If so, will not remove the first parameter
                            if node:parent():type() == "decorated_definition" then
                                local decorator = nodes_utils:matching_child_nodes(node:parent(), "decorator")
                                decorator = helpers.get_node_text(decorator[1])[1]
                                if decorator == "@staticmethod" then
                                    remove_identifier = false
                                end
                            elseif node:parent():parent():type() == "function_definition" then
                                remove_identifier = false
                            end

                            if remove_identifier then
                                table.remove(res[i.Parameter], 1)
                                if vim.tbl_isempty(res[i.Parameter]) then
                                    res[i.Parameter] = nil
                                end
                            end
                        end

                        -- An explicit return type takes precedence over an inferred return.
                        if res[i.ReturnTypeHint] then
                            res[i.Return] = nil
                        end

                        -- Each flag produces one heading regardless of the number of entries.
                        local params = res[i.Parameter] or res[i.Tparam] or res[i.ArbitraryArgs] or res[i.Kwargs]
                        res[i.HasParameter] = params and { true }
                        res[i.HasThrow] = res[i.Throw] and { true }
                        if res[i.Yield] then
                            res[i.HasYield] = { true }
                            res[i.Yield] = nil
                        elseif res[i.ReturnTypeHint] or res[i.Return] then
                            res[i.HasReturn] = { true }
                        end
                        return res
                    end,
                },
            },
        },
        class = {
            ["class_definition"] = {
                ["0"] = {
                    extract = function(node)
                        local results = {}
                        local tree = {
                            {
                                retrieve = "first",
                                node_type = "block",
                                subtree = {
                                    {
                                        retrieve = "first",
                                        node_type = "function_definition",
                                        subtree = {
                                            {
                                                retrieve = "first",
                                                node_type = "block",
                                                subtree = {
                                                    {
                                                        retrieve = "all",
                                                        node_type = "expression_statement",
                                                        subtree = {
                                                            {
                                                                retrieve = "first",
                                                                node_type = "assignment",
                                                                extract = true,
                                                            },
                                                        },
                                                    },
                                                },
                                            },
                                        },
                                    },
                                    {
                                        retrieve = "all",
                                        node_type = "expression_statement",
                                        subtree = {
                                            {
                                                retrieve = "first",
                                                node_type = "assignment",
                                                extract = true,
                                                as = i.ClassAttribute,
                                            },
                                        },
                                    },
                                },
                            },
                        }

                        local nodes = nodes_utils:matching_nodes_from(node, tree)

                        if vim.tbl_isempty(nodes) then
                            return {}
                        end

                        -- Initialize results
                        results[i.ClassAttribute] = {}
                        local seen = {}
                        local function add_attribute(name)
                            if not seen[name] then
                                seen[name] = true
                                table.insert(results[i.ClassAttribute], name)
                            end
                        end

                        -- Extracting left field for the ones already marked as attributes
                        if nodes[i.ClassAttribute] then
                            for _, assignment in ipairs(nodes[i.ClassAttribute]) do
                                local left = assignment:field("left")
                                left = left and helpers.get_node_text(left[1])[1]
                                add_attribute(left)
                            end
                        end

                        -- Also collect public attribute targets from assignments inside methods.
                        if nodes["assignment"] then
                            for _, assignment in ipairs(nodes["assignment"]) do
                                -- Getting left side in assignment
                                local left = assignment:field("left")
                                -- Checking if left side is an "attribute", which means assigning to an attribute to the function
                                if not vim.tbl_isempty(left) and not vim.tbl_isempty(left[1]:field("attribute")) then
                                    --Adding it to the list
                                    local left_attribute = assignment:field("left")[1]:field("attribute")[1]
                                    left_attribute = helpers.get_node_text(left_attribute)[1]

                                    if not vim.startswith(left_attribute, "_") then
                                        add_attribute(left_attribute)
                                    end
                                end
                            end
                        end
                        if vim.tbl_isempty(results[i.ClassAttribute]) then
                            results[i.ClassAttribute] = nil
                        end

                        return results
                    end,
                },
            },
        },
        file = {
            ["module"] = {
                ["0"] = {
                    extract = function()
                        return {}
                    end,
                },
            },
        },
        -- Type annotations use the template's empty-data fallback.
        type = {},
    },
    template = template
        :config({
            position = function(node, type)
                if type == "file" then
                    local first_line = vim.api.nvim_buf_get_lines(0, 0, 1, false)[1]
                    return vim.startswith(first_line, "#!") and 1 or 0, 0
                end
                if type == "func" or type == "class" then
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
