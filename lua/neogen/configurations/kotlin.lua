local template = require("neogen.template")
local locate = require("neogen.locators.default")
local i = require("neogen.types.template").item
local nodes = require("neogen.utilities.nodes")

-- Only inspect the declaration's own lists. A default argument can contain
-- lambdas and calls with identifiers that do not belong in the signature.
local function parameter(result, node)
    local role = i.Parameter
    if node:type() == "class_parameter" and nodes:matching_child_nodes(node, "binding_pattern_kind")[1] then
        role = i.ClassAttribute
    end
    local name = nodes:matching_child_nodes(node, "simple_identifier|type_identifier")[1]
    if name then
        result[role] = result[role] or {}
        table.insert(result[role], vim.treesitter.get_node_text(name, 0))
    end
end

local function extract(node)
    local result = {}
    local returns
    for child in node:iter_children() do
        local kind = child:type()
        if kind == "function_value_parameters" or kind == "type_parameters" or kind == "primary_constructor" then
            for item in child:iter_children() do
                local item_kind = item:type()
                if item_kind == "parameter" or item_kind == "type_parameter" or item_kind == "class_parameter" then
                    parameter(result, item)
                end
            end
        elseif kind == "parameter" then
            parameter(result, child)
        elseif kind == ":" and node:type() == "function_declaration" then
            local value = child:next_named_sibling()
            local text = value and vim.treesitter.get_node_text(value, 0)
            returns = text and text ~= "Unit" and text ~= "kotlin.Unit"
        elseif kind == "function_body" and child:child(0) and child:child(0):type() == "=" and returns == nil then
            -- Expression bodies can infer a result. An explicit Unit still wins.
            returns = true
        end
    end
    if returns then
        result[i.Return] = { true }
    end
    return result
end

return {
    parent = {
        class = { "class_declaration" },
        func = { "function_declaration" },
    },
    locator = function(info, types)
        local node = locate(info, types)
        if node and not nodes:has_doc_comment(node) then
            return node
        end
    end,
    data = {
        func = { function_declaration = { ["0"] = { extract = extract } } },
        class = { class_declaration = { ["0"] = { extract = extract } } },
    },
    template = template:add_default_annotation("kdoc"),
}
