return {
    -- RDoc emits a free-form comment block. The extracted data selects which literal rows appear.
    { nil, "##", { type = { "class", "func" } } },
    { nil, "# $1", { type = { "class", "func" } } },
    { nil, "", { type = { "class", "func" } } },
    { nil, "# $1", { type = { "type" } } },

    { nil, "#1", { no_results = true, type = { "class", "func" } } },
    { nil, "# $1", { no_results = true, type = { "class", "func" } } },
    { nil, "", { no_results = true, type = { "class", "func" } } },
    { nil, "# $1", { no_results = true, type = { "type" } } },
}
