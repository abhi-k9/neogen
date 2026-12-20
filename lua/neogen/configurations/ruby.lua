local template = require("neogen.template")
local i = require("neogen.types.template").item
local nodes = require("neogen.utilities.nodes")
local extractors = require("neogen.utilities.extractors")

-- In Ruby, return inside an ordinary block exits its enclosing method.
-- Lambdas have their own return scope, with both -> and lambda syntax.
local scopes = {
    method = true,
    singleton_method = true,
    lambda = true,
    call = function(node)
        local method = node:field("method")[1]
        return method ~= nil and vim.treesitter.get_node_text(method, 0) == "lambda"
    end,
}

local function extract_method(node)
    local matches = {}
    local parameters = node:field("parameters")[1]
    if parameters then
        -- Walk once in signature order. In x = default, only x belongs to
        -- the signature even when the default is another identifier.
        for parameter in parameters:iter_children() do
            local name = parameter:type() == "identifier" and parameter or parameter:field("name")[1]
            if name and not name:missing() then
                matches[i.Parameter] = matches[i.Parameter] or {}
                table.insert(matches[i.Parameter], name)
            end
        end
    end
    local statement = nodes:first_value_return(node, "ruby", scopes, "return")
    if statement then
        matches[i.Return] = { statement }
    end
    return extractors:extract_from_matched(matches)
end

local function empty()
    return {}
end

return {
    parent = {
        func = { "method", "singleton_method" },
        class = { "class", "module" },
        type = { "call" },
    },
    data = {
        func = { ["method|singleton_method"] = { ["0"] = { extract = extract_method } } },
        class = { ["class|module"] = { ["0"] = { extract = empty } } },
        type = { call = { ["0"] = { extract = empty } } },
    },
    template = template:add_default_annotation("yard"):add_annotation("rdoc"):add_annotation("tomdoc"),
}
