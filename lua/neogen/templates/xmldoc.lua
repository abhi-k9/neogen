local i = require("neogen.types.template").item

return {
    { nil, "/// <summary>", { no_results = true } },
    { nil, "/// $1", { no_results = true } },
    { nil, "/// </summary>", { no_results = true } },

    { nil, "/// <summary>", {} },
    { nil, "/// $1", {} },
    { nil, "/// </summary>", {} },
    -- C# indexers use the type category and can supply parameters just like methods.
    { i.Tparam, '/// <typeparam name="%s">$1</typeparam>', { type = { "func", "class" } } },
    { i.Parameter, '/// <param name="%s">$1</param>', { type = { "func", "class", "type" } } },
    { i.Return, "/// <returns>$1</returns>", { type = { "func", "type" } } },
}
