-- TypeScript extends the JavaScript grammar with signatures and type declarations.
-- Copy the rules before extending them so loading TS cannot change JS or JSX.
local config = vim.deepcopy(require("neogen.configurations.javascript"))
vim.list_extend(config.parent.func, { "function_signature", "method_signature" })
config.data.func["function_signature|method_signature"] = config.data.func["method_definition|function_declaration"]
config.parent.declaration = { "type_alias_declaration", "interface_declaration", "enum_declaration" }
config.data.declaration = {}
config.template = config.template:add_default_annotation("tsdoc")

return config
