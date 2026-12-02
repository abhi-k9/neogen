# Advanced integration

Each [language configuration](../lua/neogen/configurations) maps annotation types to Tree-sitter nodes, extracts data from those nodes, and selects a template. Use `:InspectTree` in a source buffer to see the node names and fields exposed by the installed parser.

## Locating a declaration

The `parent` table maps each supported annotation type to a list of node names. For example, Python maps `func` to `{ "function_definition" }`. The default locator walks from the node under the cursor to its ancestors and returns the first match. For `:Neogen` it considers every supported type. For `:Neogen func` it considers only the entries for `func`.

A language can provide a `locator(node_info, nodes_to_match)` function that returns a matching node or `nil`. The `node_info` table contains the current node and the tree root. See the [Lua locator](../lua/neogen/locators/lua.lua) for an example.

## Extracting data

The generator selects `data[annotation_type]` and passes it to the [granulator](../lua/neogen/granulator.lua). Each rule is keyed by parent node name. A rule at `["0"]` extracts from the parent itself. For example, this fragment retrieves a Python function's name.

```lua
data = {
    func = {
        function_definition = {
            ["0"] = {
                extract = function(node)
                    local name = node:field("name")[1]
                    return { function_name = { vim.treesitter.get_node_text(name, 0) } }
                end,
            },
        },
    },
}
```

For rules that traverse children, the [node utilities](../lua/neogen/utilities/nodes.lua) match nodes and the [extractors](../lua/neogen/utilities/extractors.lua) convert matches into text. Use the [Python configuration](../lua/neogen/configurations/python.lua) for a complete example.

## Rendering a template

A template entry such as `{ "function_name", "Function %s: $1" }` renders one line per extracted name. The generator substitutes the name at `%s` and creates a jump position at `$1`. Configure `template.position` to choose the zero-based insertion row and indentation column. See `:help neogen-annotation` for the template fields and the [language guide](adding-languages.md) for examples.
