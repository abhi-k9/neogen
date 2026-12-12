local default_locator = require("neogen.locators.default")

-- JavaScript and TypeScript share the same declaration wrappers. Extract from
-- the declaration itself and let template.position place the comment above export.
return function(node_info, nodes_to_match)
    local current = node_info.current
    if current and current:type() == "export_statement" then
        node_info.current = current:field("declaration")[1] or current
    end

    local node = default_locator(node_info, nodes_to_match)
    if node and node:type() == "property_identifier" then
        local parent = node:parent()
        -- Only a member declaration is a property target. A name in obj.method()
        -- or obj.method = ... belongs to the enclosing statement.
        if parent and parent:type() ~= "field_definition" and parent:type() ~= "public_field_definition" then
            node_info.current = parent
            return default_locator(node_info, nodes_to_match)
        end
    end
    return node
end
