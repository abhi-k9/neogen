local i = require("neogen.types.template").item

return {
    { nil, "- $1", { no_results = true, type = { "func", "class" } } },
    { nil, "- $1", { type = { "func", "class" } } },

    -- LDoc places the editable type before the extracted parameter name.
    { i.Parameter, " @tparam $1|any %s " },
    { i.Return, " @treturn $1|any" },
}
