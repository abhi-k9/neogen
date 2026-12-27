-- TypeScript extends the JavaScript grammar with signatures and type declarations.
-- Copy the rules before extending them so loading TS cannot change JS or JSX.
local config = vim.deepcopy(require("neogen.configurations.javascript"))
local i = require("neogen.types.template").item
local nodes = require("neogen.utilities.nodes")

-- Only an interface body or a literal object owns a list of properties.
-- Following nested types or combining union arms would invent members.
local function declaration(node)
    local result = {}
    local generics = node:field("type_parameters")[1]
    if generics then
        for parameter in generics:iter_children() do
            local name = parameter:field("name")[1]
            if name and not name:missing() then
                result[i.Tparam] = result[i.Tparam] or {}
                table.insert(result[i.Tparam], vim.treesitter.get_node_text(name, 0))
            end
        end
    end

    local body = node:field("body")[1] or node:field("value")[1]
    if body and (body:type() == "interface_body" or body:type() == "object_type") then
        for _, member in ipairs(nodes:matching_child_nodes(body, "property_signature")) do
            local name = member:field("name")[1]
            if
                name
                and name:type() == "property_identifier"
                and not name:missing()
                and not nodes:has_doc_comment(member)
            then
                local text = vim.treesitter.get_node_text(name, 0)
                local optional = nodes:matching_child_nodes(member, "?", true)[1]
                result[i.ClassAttribute] = result[i.ClassAttribute] or {}
                result.jsdoc_properties = result.jsdoc_properties or {}
                table.insert(result[i.ClassAttribute], optional and text .. "?" or text)
                table.insert(result.jsdoc_properties, optional and "[" .. text .. "]" or text)
            end
        end
    end
    return result
end

vim.list_extend(config.parent.func, { "function_signature", "method_signature" })
config.data.func["function_signature|method_signature"] = config.data.func["method_definition|function_declaration"]
config.parent.declaration = { "type_alias_declaration", "interface_declaration", "enum_declaration" }
config.data.declaration = {
    ["type_alias_declaration|interface_declaration"] = { ["0"] = { extract = declaration } },
}
-- Keep the declared variable name available to custom type templates.
config.data.type["variable_declaration|lexical_declaration"] = {
    ["1"] = {
        extract = function(node)
            local name = node:field("name")[1]
            if name and name:type() == "identifier" then
                return { [i.Type] = { vim.treesitter.get_node_text(name, 0) } }
            end
            return {}
        end,
    },
}
config.template = config.template:add_default_annotation("tsdoc")

return config
