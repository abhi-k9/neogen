-- TypeScript extends the JavaScript grammar with signatures and type declarations.
-- Copy the rules before extending them so loading TS cannot change JS or JSX.
local config = vim.deepcopy(require("neogen.configurations.javascript"))
local i = require("neogen.types.template").item
vim.list_extend(config.parent.func, { "function_signature", "method_signature" })
config.data.func["function_signature|method_signature"] = config.data.func["method_definition|function_declaration"]
config.parent.declaration = { "type_alias_declaration", "interface_declaration", "enum_declaration" }
config.data.declaration = {}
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
