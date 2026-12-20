local i = require("neogen.types.template").item
return {
    { nil, "/**", { no_results = true, type = { "func", "file", "class", "type" } } },
    { nil, " * @file", { no_results = true, type = { "file" } } },
    { nil, " * @brief $1", { no_results = true, type = { "func", "file", "class", "type" } } },
    { nil, " */", { no_results = true, type = { "func", "file", "class", "type" } } },
    { nil, "", { no_results = true, type = { "file" } } },

    -- Populated declarations get a full block. File headers use the empty-data block above.
    { nil, "/**", { type = { "func", "class", "type" } } },
    { i.ClassName, " * @class %s", { type = { "class" } } },
    { i.Type, " * @typedef %s", { type = { "type" } } },
    { nil, " * @brief $1", { type = { "func", "class", "type" } } },
    { nil, " *", { type = { "func", "class", "type" } } },
    { i.Tparam, " * @tparam %s $1" },
    { i.Parameter, " * @param %s $1" },
    { i.Return, " * @return $1" },
    { nil, " */", { type = { "func", "class", "type" } } },
}
