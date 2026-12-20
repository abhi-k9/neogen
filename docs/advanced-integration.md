# Advanced integration

Each [language configuration](../lua/neogen/configurations) maps annotation types to Tree-sitter nodes, extracts data from those nodes, and selects a template. Use `:InspectTree` in a source buffer to see the node names and fields exposed by the installed parser.

## Locating a declaration

The `parent` table maps each supported annotation type to a list of node names. For example, Python maps `func` to `{ "function_definition" }`. The default locator walks from the node under the cursor to its ancestors and returns the first match. For `:Neogen` it considers every supported type. For `:Neogen func` it considers only the entries for `func`.

A language can provide a `locator(node_info, nodes_to_match)` function that returns a matching node or `nil`. The `node_info` table contains `current`, `root`, and `annotation_type` (the requested command type or `"any"`). When a node supports several annotation types, the locator can return the preferred type as its second result. For example, the [Lua locator](../lua/neogen/locators/lua.lua) selects `func` for a local function value and `type` for other local values. An explicit command such as `:Neogen class` takes precedence.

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

For rules that traverse children, the [node utilities](../lua/neogen/utilities/nodes.lua) match nodes and the [extractors](../lua/neogen/utilities/extractors.lua) convert matches into text. See the [Java configuration](../lua/neogen/configurations/java.lua) for a complete example. The [Python configuration](../lua/neogen/configurations/python.lua) uses a Tree-sitter query to collect returns, yields, and raises in one pass, then checks which scope owns each match.

The [Lua configuration](../lua/neogen/configurations/lua.lua) separates selection from placement. Its locator picks a single `function_definition` by matching the cursor to a name or value. Its position callback places the comment above the enclosing assignment or table field. Recursively matching all definitions under an assignment would combine unrelated signatures.

Use `retrieve = "first"` for a single match or `"all"` for every matching child in source order. With `recursive = true`, the search visits descendants depth first. A first match ends the whole search for that rule.

When a template needs one return row, use `first_value_return` in [the node helpers](../lua/neogen/utilities/nodes.lua) for declarations with a `body` field. Pass nested function node types as scope boundaries. Lua, Java and PHP use the default `return_statement` node name. [Ruby](../lua/neogen/configurations/ruby.lua) passes `"return"` and checks whether a call creates a lambda. An ordinary Ruby block can return from the surrounding method.

## Rendering a template

A template entry such as `{ "function_name", "Function %s: $1" }` renders one line per extracted name. The generator substitutes the name at `%s` and creates a jump position at `$1`. Neogen resolves jump markers before substituting extracted values. For example, `{ "index", "# Argument $%d: $1" }` renders a literal `$1` for index 1 and creates one editable description after it. Use `$1|any` to supply the word `any` when `input_after_comment` is disabled.

A row with several field names reads records from the list specified by `required`. The [NumPy template](../lua/neogen/templates/numpydoc.lua) pairs attribute names and type hints this way. Missing fields become jump targets. Use `before_first_item` to insert a heading once and `after_each` to add a description after each record.

Configure `template.position` to choose the zero-based insertion row and indentation column. See `:help neogen-annotation` for the template fields and the [language guide](adding-languages.md) for examples.
