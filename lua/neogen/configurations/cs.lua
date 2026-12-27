local locate = require("neogen.locators.default")
local nodes = require("neogen.utilities.nodes")
local template = require("neogen.template")
local i = require("neogen.types.template").item

local parent = {
    func = {
        "method_declaration",
        "constructor_declaration",
        "operator_declaration",
        "delegate_declaration",
        "conversion_operator_declaration",
    },
    class = {
        "class_declaration",
        "interface_declaration",
        "record_declaration",
        "struct_declaration",
        "enum_declaration",
    },
    type = {
        "field_declaration",
        "property_declaration",
        "event_field_declaration",
        "indexer_declaration",
        "enum_member_declaration",
    },
}

-- Attributes, modifiers and user-defined types make positional matches ambiguous.
-- A trailing params array has its name directly on the parameter list.
local function names(list)
    local result = {}
    for child, field in list:iter_children() do
        local name
        if child:type() == "parameter" or child:type() == "type_parameter" then
            name = child:field("name")[1]
        elseif field == "name" then
            name = child
        end
        if name and not name:missing() then
            table.insert(result, vim.treesitter.get_node_text(name, 0))
        end
    end
    if #result > 0 then
        return result
    end
end

-- A readable indexer returns one value, regardless of the getter's control flow.
local function readable_indexer(node)
    if node:field("value")[1] then
        return true
    end
    local accessors = node:field("accessors")[1]
    if accessors then
        for accessor in accessors:iter_children() do
            local name = accessor:field("name")[1]
            if name and name:type() == "get" then
                return true
            end
        end
    end
    return false
end

local function extract(node)
    local result = {}
    for child in node:iter_children() do
        local kind = child:type()
        if kind == "type_parameter_list" then
            result[i.Tparam] = names(child)
        elseif kind == "parameter_list" or kind == "bracketed_parameter_list" then
            result[i.Parameter] = names(child)
        end
    end

    local kind = node:type()
    local returns = node:field("returns")[1] or node:field("type")[1]
    if
        returns and (vim.tbl_contains(parent.func, kind) or kind == "indexer_declaration" and readable_indexer(node))
    then
        local text = vim.treesitter.get_node_text(returns, 0)
        if text ~= "void" then
            result[i.Return] = { text }
        end
    end
    return result
end

local data = {}
for kind, declarations in pairs(parent) do
    data[kind] = { [table.concat(declarations, "|")] = { ["0"] = { extract = extract } } }
end

return {
    parent = parent,
    data = data,
    locator = function(info, types)
        local node = locate(info, types)
        if node and not nodes:has_doc_comment(node, true) then
            return node
        end
    end,
    template = template:add_default_annotation("doxygen"):add_annotation("xmldoc"),
}
