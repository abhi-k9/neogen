# Neogen

Generate documentation from the Tree-sitter syntax tree under your cursor.
Neogen identifies the declaration, reads its signature and inserts a comment
or docstring with editable jump positions.

## Requirements

Use Neovim 0.12.0 or later. CI tests Neovim 0.12.0 and 0.13.0. Install the Tree-sitter parser for each language you want to annotate. Run `:InspectTree` in a source buffer to check the active parser.

If Neogen reports that it cannot inspect a declaration, check the parser
version and the node names used by custom extraction rules. Rebuild an
incompatible parser and restart Neovim before retrying. A failed extraction
leaves the buffer unchanged.

## Installation

Choose one way to load Neogen. Both examples use Neovim's built-in snippets.

### vim.pack

```lua
vim.pack.add({ "https://github.com/abhi-k9/neogen" })
require("neogen").setup({ snippet_engine = "nvim" })
```

### lazy.nvim

```lua
{ "abhi-k9/neogen", cmd = "Neogen", opts = { snippet_engine = "nvim" } }
```

Open a Lua buffer, put the cursor on this function and run `:Neogen func`.

```lua
local function greet(name)
    if name then return "Hello " .. name end
end
```

The comment appears above the function. Replace the selected description,
then use Tab to move to the parameter and return value. Shift-Tab moves
back. Press Escape and `u` to undo a fresh insertion.

## Usage

Place the cursor inside a declaration and run `:Neogen`. It annotates the nearest supported syntax node. To select a particular enclosing declaration, use `:Neogen func`, `:Neogen class`, or `:Neogen type`. Use `:Neogen file` for a file header. The [language table](#supported-languages) lists the available types for each filetype.

Neogen preserves attached documentation for Lua functions, Python modules, classes and functions, Julia definitions, and declarations with JSDoc, TSDoc, KDoc, C# XML or Doxygen comments. A blank line separates a preceding comment from the declaration. For a one-line Python class or function, move the body onto an indented line before generating a docstring.

```lua
local neogen = require("neogen")
vim.keymap.set("n", "<leader>nf", function() neogen.generate() end)
vim.keymap.set("n", "<leader>nc", function() neogen.generate({ type = "class" }) end)
```

### Lua declarations

Put the cursor on a function name, signature or body. Neogen adds one `@return` when the function returns a value on any path, including inside a loop or conditional. A bare `return` exits without values. `return nil` returns one value. Nested functions and callbacks own their own parameters and returns.

```lua
local x, y = function(aa) return aa end, function(bb) return bb end
```

Select `x` or the first function for `aa`, and `y` or the second for `bb`. The comment goes above the assignment. Split the assignment into separate declarations if both need their own comments. Shared punctuation, unbound callbacks and functions with an attached documentation block are left alone. In those cases `generate({ return_snippet = true })` returns `nil`.

### Snippet support

Set `snippet_engine` in `setup()` to expand annotations with Neovim's built-in snippets (`"nvim"`), LuaSnip (`"luasnip"`), Snippy (`"snippy"`), vim-vsnip (`"vsnip"`), or mini.snippets (`"mini"`). Use the engine's mappings to move between placeholders.

```lua
require("neogen").setup({ snippet_engine = "nvim" })
```

To preview the LSP snippet, even in a nonmodifiable buffer, pass `return_snippet` to `generate()`. On success it returns a list of snippet lines and the zero-based insertion row. Join the lines if your engine expects a string.

```lua
local lines, row = require("neogen").generate({ return_snippet = true })
if lines then
    local snippet = table.concat(lines, "\n")
    -- Pass snippet and row to your integration.
end
```

### Default cycling support

With the default settings, Neogen inserts jump positions and enters Insert mode. Map the jump functions to move between them.

```lua
local neogen = require("neogen")
vim.keymap.set("i", "<C-l>", neogen.jump_next, { silent = true })
vim.keymap.set("i", "<C-h>", neogen.jump_prev, { silent = true })
```

For a shared key, call `neogen.jumpable()` before consuming it. At either
end of the list, the next jump returns to the original cursor. Leaving the
comment, changing windows or removing the annotation ends the session.

## Configuration

Set a default convention per language in `setup()`. Set `input_after_comment = false` to leave the cursor in place when using Neogen's built-in jumps.

```lua
require("neogen").setup({
    languages = {
        python = { template = { annotation_convention = "numpydoc" } },
    },
})
```

To choose a convention for a single annotation, pass it to `generate()`.

```lua
require("neogen").generate({ annotation_convention = { python = "reST" } })
```

A custom filetype can reuse an existing configuration. Register its parser with Neovim if it uses a different parser name.

```lua
vim.treesitter.language.register("cpp", "cpp.doxygen")
require("neogen").setup({
    languages = { ["cpp.doxygen"] = require("neogen.configurations.cpp") },
})
```

## Supported Languages

Use the filetype name as the key in `languages`. The first convention in each row is the default. Use command completion after `:Neogen ` to list the annotation types available in the current buffer.

| Filetype | Annotation conventions | Annotation types |
| --- | --- | --- |
| sh | [Google Style Guide](https://google.github.io/styleguide/shellguide.html) (`"google_bash"`) | `func`, `file` |
| c | [Doxygen](https://www.doxygen.nl/manual/commands.html) (`"doxygen"`) | `func`, `file`, `type` |
| cs | [Doxygen](https://www.doxygen.nl/manual/commands.html) (`"doxygen"`) <br> [XML documentation](https://learn.microsoft.com/en-us/dotnet/csharp/language-reference/xmldoc/) (`"xmldoc"`) | `func`, `class`, `type` |
| cpp | [Doxygen](https://www.doxygen.nl/manual/commands.html) (`"doxygen"`) | `func`, `class`, `type`, `file` |
| cuda | [Doxygen](https://www.doxygen.nl/manual/commands.html) (`"doxygen"`) | `func`, `class`, `type`, `file` |
| go | [GoDoc](https://go.dev/blog/godoc) (`"godoc"`) | `func`, `type`, `file` |
| java | [Javadoc](https://docs.oracle.com/en/java/javase/25/docs/specs/javadoc/doc-comment-spec.html) (`"javadoc"`) | `func`, `class`, `type` |
| javascript | [JSDoc](https://jsdoc.app) (`"jsdoc"`) | `func`, `class`, `type`, `file`, `property` |
| javascriptreact | [JSDoc](https://jsdoc.app) (`"jsdoc"`) | `func`, `class`, `type`, `file`, `property` |
| julia | [Julia](https://docs.julialang.org/en/v1/manual/documentation/#Writing-Documentation) (`"julia"`) | `func`, `class` |
| kotlin | [KDoc](https://kotlinlang.org/docs/kotlin-doc.html) (`"kdoc"`) | `func`, `class` |
| lua | [EmmyLua](https://emmylua.github.io/) (`"emmylua"`)<br> [LDoc](https://stevedonovan.github.io/ldoc/manual/doc.md.html) (`"ldoc"`) | `func`, `class`, `type`, `file` |
| php | [PHPDoc](https://docs.phpdoc.org/guide/references/phpdoc/index.html) (`"phpdoc"`) | `func`, `type`, `class` |
| python | [Google docstrings](https://google.github.io/styleguide/pyguide.html) (`"google_docstrings"`) <br> [NumPy](https://numpydoc.readthedocs.io/en/latest/format.html) (`"numpydoc"`) <br> [reST](https://sphinx-rtd-tutorial.readthedocs.io/en/latest/docstrings.html) (`"reST"`) | `func`, `class`, `type`, `file` |
| ruby | [YARD](https://yardoc.org/index.html) (`"yard"`) <br> [RDoc](https://github.com/ruby/rdoc) (`"rdoc"`) <br> [Tomdoc](https://github.com/mojombo/tomdoc) (`"tomdoc"`) | `func`, `type`, `class` |
| rust | [Alternative](https://stackoverflow.com/questions/30009650/how-to-document-rust-function-arguments) (`"rust_alternative"`) <br> [RustDoc](https://doc.rust-lang.org/rustdoc/what-is-rustdoc.html) (`"rustdoc"`) | `func`, `file`, `class` |
| typescript | [TSDoc](https://tsdoc.org) (`"tsdoc"`) <br> [JSDoc](https://jsdoc.app) (`"jsdoc"`) | `func`, `class`, `type`, `file`, `property`, `declaration` |
| typescriptreact | [TSDoc](https://tsdoc.org) (`"tsdoc"`) <br> [JSDoc](https://jsdoc.app) (`"jsdoc"`) | `func`, `class`, `type`, `file`, `property`, `declaration` |
| vue | [JSDoc](https://jsdoc.app) (`"jsdoc"`) | `func`, `class`, `type`, `file`, `property` |

For CUDA, install the `cuda` parser. Kernels, device functions and ordinary functions use the same Doxygen rules as C++. If the parser is missing, Neogen warns and leaves the buffer alone.

In JavaScript and TypeScript, `:Neogen` recognizes functions assigned to variables, including arrow functions. In a declaration with multiple bindings, put the cursor on the name or function you want to document. A callback passed to a call is left alone. Use `:Neogen property` on a field or `:Neogen declaration` on a TypeScript interface, type alias, or enum. To select JSDoc for one TypeScript function, run this command.

```vim
:lua require("neogen").generate({ type = "func", annotation_convention = { typescript = "jsdoc" } })
```

For TypeScript and TSX, `:Neogen declaration` lists generic parameters and undocumented, directly named fields of interfaces and object aliases. TSDoc uses a short list with `name?` for optional fields. JSDoc uses `@property [name]`. A nested object or callback gets one entry. Document methods separately with `:Neogen func`. Unions and intersections keep the summary and any generic parameters.

In Python, `numpydoc` uses class and instance attribute type hints. Fields with no hint get an editable type placeholder. The Google style documents yields and exceptions from the selected function and skips nested declarations.

In C#, Neogen uses the declared result type and omits returns on constructors and void methods. A readable indexer gets one return entry. Use `:Neogen class` on a class, struct, record or enum and `:Neogen type` on an enum member. XML documentation lists generic parameters before primary constructor parameters.

In Kotlin, KDoc distinguishes constructor properties from parameters and omits returns for explicit `Unit` and block bodies without a result type. An expression body without a declared type gets an editable return entry.

## Adding Languages

Start with the [language guide](./docs/adding-languages.md) to connect a Tree-sitter declaration to a template. See [advanced integration](./docs/advanced-integration.md) for custom locators and placement rules.

See `:help neogen-develop` for the extension API.

## Contributing

Run Neogen from a local checkout, trace a Lua annotation through the source, and try a change with a focused test. See the [contributor guide](CONTRIBUTING.md).

## Tests

From the repository root, run `make test`. For the initial parser install and a single-spec command, see [Run the checkout](CONTRIBUTING.md#run-the-checkout) and [Test a change](CONTRIBUTING.md#test-a-change).

## Credits

This fork builds on [danymat/neogen](https://github.com/danymat/neogen).
Binx designed the original logo.
You can [sponsor the original author](https://github.com/sponsors/danymat).
