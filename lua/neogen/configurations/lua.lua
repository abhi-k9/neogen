local extractors = require("neogen.utilities.extractors")
local i = require("neogen.types.template").item
local nodes_utils = require("neogen.utilities.nodes")
local locate = require("neogen.locators.default")
local template = require("neogen.template")

-- The locator has already selected one function. Read only its own signature.
local function extract_function(node)
    local nodes = nodes_utils:matching_nodes_from(node, {
        {
            retrieve = "first",
            node_type = "parameters",
            subtree = {
                { retrieve = "all", node_type = "identifier", extract = true, as = i.Parameter },
                { retrieve = "all", node_type = "vararg_expression", extract = true, as = i.Vararg },
            },
        },
    })
    local statement = nodes_utils:first_value_return(node, "lua", {
        function_declaration = true,
        function_definition = true,
    })
    if statement then
        nodes[i.Return] = { statement }
    end
    return extractors:extract_from_matched(nodes)
end

-- Extract from the selected expression, but place the comment above its
-- enclosing assignment or table field, even if the signature starts later.
local function position(node)
    if node:type() ~= "function_definition" then
        return
    end
    local binding = locate({ current = node }, { "assignment_statement", "field" })
    if binding then
        local parent = binding:parent()
        return (parent:type() == "variable_declaration" and parent or binding):start()
    end
end

local extract_from_var = function(node)
    local tree = {
        {
            retrieve = "first",
            node_type = "assignment_statement",
            subtree = {
                {
                    retrieve = "first",
                    node_type = "variable_list",
                    subtree = {
                        { retrieve = "all", node_type = "identifier", extract = true },
                    },
                },
            },
        },
        {
            position = 2,
            extract = true,
        },
    }
    local nodes = nodes_utils:matching_nodes_from(node, tree)
    return nodes
end

return {
    -- Search for these nodes
    parent = {
        func = {
            "function_declaration",
            "function_definition",
            "assignment_statement",
            "variable_declaration",
            "field",
        },
        class = { "local_variable_declaration", "variable_declaration" },
        type = { "local_variable_declaration", "variable_declaration" },
        file = { "chunk" },
    },

    data = {
        func = {
            function_declaration = { ["0"] = { extract = extract_function } },
            function_definition = { ["0"] = { extract = extract_function } },
        },
        class = {
            ["local_variable_declaration|variable_declaration"] = {
                ["0"] = {
                    extract = function(node)
                        local nodes = extract_from_var(node)
                        local res = extractors:extract_from_matched(nodes)
                        return {
                            [i.ClassName] = res.identifier,
                        }
                    end,
                },
            },
        },
        type = {
            ["local_variable_declaration|variable_declaration"] = {
                ["0"] = {
                    extract = function(node)
                        local result = {}
                        result[i.Type] = {}

                        local nodes = extract_from_var(node)
                        local res = extractors:extract_from_matched(nodes, { type = true })

                        -- We asked the extract_from_var function to find the type node at right assignment.
                        -- We check if it found it, or else will put `any` in the type
                        if res["_"] then
                            vim.list_extend(result[i.Type], res["_"])
                        else
                            if res.identifier or res.field_expression then
                                vim.list_extend(result[i.Type], { "any" })
                            end
                        end
                        return result
                    end,
                },
            },
        },
        file = {
            ["chunk"] = {
                ["0"] = {
                    extract = function()
                        return {}
                    end,
                },
            },
        },
    },

    locator = require("neogen.locators.lua"),

    template = template
        :config({ use_default_comment = true, position = position })
        :add_default_annotation("emmylua")
        :add_annotation("ldoc"),
}
