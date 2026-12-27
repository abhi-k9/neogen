local i = require("neogen.types.template").item

return {
    { nil, "/** $1 */", { no_results = true, type = { "func", "class" } } },
    { nil, "/** @type $1 */", { no_results = true, type = { "type" } } },
    { nil, "/** @type $1 */", { type = { "type" } } },

    { nil, "/**", { no_results = true, type = { "file" } } },
    { nil, " * @module $1", { no_results = true, type = { "file" } } },
    { nil, " */", { no_results = true, type = { "file" } } },

    { nil, "/**", { type = { "class", "func" } } },
    { i.ClassName, " * $1", { type = { "class" } } },
    -- TypeScript carries parameter types in its signature. TSDoc uses their names and documents generics separately.
    { i.Type, " * @template %s - $1", { type = { "func" } } },
    { i.Parameter, " * @param %s - $1", { type = { "func" } } },
    {
        { i.Parameter },
        " * @param %s - $1",
        { required = i.Tparam, type = { "func" } },
    },
    { i.Return, " * @returns $1", { type = { "func" } } },
    { nil, " */", { type = { "class", "func" } } },

    { nil, "/**", { type = { "declaration" } } },
    { nil, " * $1", { type = { "declaration" } } },
    { i.ClassAttribute, " * - `%s` - $1", { type = { "declaration" }, before_first_item = { " *" } } },
    { i.Tparam, " * @typeParam %s - $1", { type = { "declaration" }, before_first_item = { " *" } } },
    { nil, " */", { type = { "declaration" } } },

    { nil, "/**", { no_results = true, type = { "property", "declaration" } } },
    { nil, " * $1", { no_results = true, type = { "property", "declaration" } } },
    { nil, " */", { no_results = true, type = { "property", "declaration" } } },
}
