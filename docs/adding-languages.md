# Add support for a language

A filetype configuration tells Neogen which declaration to annotate, how to extract its data, and which template to render. Start with one declaration you can identify in `:InspectTree`. For example, put the cursor on `name` in this Lua buffer and look for the enclosing `function_declaration`.

```lua
local function greet(name)
    print(name)
end
```

## Connect a declaration to a template

Keep locators and extractors read-only. A failed parser query stops
generation before insertion. Check the query against the grammar pinned
in [the fixture installer](../tests/install_parsers.lua) and compare
`:InspectTree` with the fields the extractor reads.

Neogen loads `lua/neogen/configurations/<filetype>.lua` when it first encounters that filetype. The following module shows the subset of the [Lua configuration](../lua/neogen/configurations/lua.lua) needed to document the parameters in this example.

```lua
local nodes = require("neogen.utilities.nodes")
local extractors = require("neogen.utilities.extractors")
local item = require("neogen.types.template").item
local template = require("neogen.template")

local function extract_parameters(declaration)
    local matches = nodes:matching_nodes_from(declaration, {
        {
            retrieve = "first",
            node_type = "parameters",
            subtree = {
                { retrieve = "all", node_type = "identifier", extract = true, as = item.Parameter },
            },
        },
    })
    return extractors:extract_from_matched(matches)
end

return {
    parent = { func = { "function_declaration" } },
    data = {
        func = {
            function_declaration = {
                ["0"] = { extract = extract_parameters },
            },
        },
    },
    template = template:config({ use_default_comment = true }):add_default_annotation("emmylua"),
}
```

1. The default locator searches the cursor node and its ancestors for a name in `parent.func`. Use the node names from your parser.
2. The granulator selects the matching entry in `data.func`. Rule `["0"]` passes the declaration itself to the extractor. Positive indices select its named children, counting from one. A single entry under `data.func` can match several declaration names joined by `|`.
3. The extractor collects the identifiers inside the parameter list. For `greet(name)` it returns `{ parameters = { "name" } }`. The `as` field lets the template refer to the same key across languages.
4. The [EmmyLua template](../lua/neogen/templates/emmylua.lua) has a row beginning with `item.Parameter` (called `i.Parameter` in the file). It substitutes `name` at `%s`. The generator adds Lua's comment prefix and creates a jump position at `$1`. If extraction returns an empty table, the template's `no_results` rows supply the fallback.

## Reuse rules across parsers

[CUDA](../lua/neogen/configurations/cuda.lua) returns the C++ configuration. The language loader copies the rules per filetype, so a CUDA template override stays local. The parser still comes from the buffer filetype. Check the `declarator`, `parameters` and `type` fields against the pinned CUDA grammar before changing the shared C extractor. See [the upstream CUDA proposal](https://github.com/danymat/neogen/pull/232).

For [TypeScript declarations](https://github.com/danymat/neogen/issues/213), inspect only the interface body or the object directly in the alias value. Read the optional marker on the property itself. Skip methods, computed names, documented fields and index signatures. An empty result selects the existing summary template. TSX shares these rules and needs the `tsx` parser mapped to `typescriptreact`.

The [C# cases](https://github.com/danymat/neogen/pull/231) use direct parameter lists and name fields. Both record forms parse as `record_declaration`. Test both XML documentation and Doxygen when adding a declaration kind.

## Add a convention or placement rule

To share a convention, use its existing name with `add_default_annotation`. To define one, put the ordered rows in `lua/neogen/templates/<convention>.lua` and register that name in the filetype configuration. Chain `add_annotation` to offer an additional convention. Set `use_default_comment = true` when the template expects Neogen to supply the filetype's comment prefix.

A row's `type` option limits it to annotation kinds such as `func` or `class`. Use `before_first_item` for a section heading that precedes a list. For docstrings inside a declaration, use a placement callback. See the [advanced guide](advanced-integration.md) and `:help neogen-annotation` for these options.

Add a fixture for the new filetype and run it against the installed parser. The [contributor guide](../CONTRIBUTING.md#test-a-change) shows the test command. Update the [language table](../README.md#supported-languages) with the supported kinds and conventions.
