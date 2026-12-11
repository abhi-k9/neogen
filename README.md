<div align="center">
<img src="https://user-images.githubusercontent.com/5306901/141127528-ddff21bb-8da3-43da-8efe-9494a4f231d2.png" width=250><br>

# Neogen - Your Annotation Toolkit

[![Neovim](https://img.shields.io/badge/Neovim%200.12.0+-green.svg?style=for-the-badge&logo=neovim)](https://neovim.io)
[![Lua](https://img.shields.io/badge/Lua-blue.svg?style=for-the-badge&logo=lua)](http://www.lua.org)

</div>

# Table Of Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Usage](#usage)
- [Configuration](#configuration)
- [Supported Languages](#supported-languages)
- [Adding Languages](#adding-languages)
- [Contributing](#contributing)
- [Tests](#tests)
- [GIFS](#gifs)
- [Credits](#credits)
- [Support](#support)

## Features

- Create annotations with one keybind, and jump your cursor in the inserted annotation
- Defaults for multiple languages and annotation conventions
- Extremely customizable and extensible
- Written in lua (and uses Tree-sitter)

![screen2](https://user-images.githubusercontent.com/5306901/135055065-08def797-e5af-49c9-b530-dd5973045c4e.gif)

## Requirements

Use Neovim 0.12.0 or later. CI tests Neovim 0.12.0 and 0.13.0. Install the Tree-sitter parser for each language you want to annotate. Run `:InspectTree` in a source buffer to check the active parser.

## Installation

This fork is maintained at [abhi-k9/neogen](https://github.com/abhi-k9/neogen). It was forked from [danymat/neogen](https://github.com/danymat/neogen).

### lazy.nvim

```lua
{ "abhi-k9/neogen", opts = {} }
```

### Packer

```lua
use {
    "abhi-k9/neogen",
    config = function()
        require("neogen").setup({})
    end,
}
```

## Usage

Place the cursor inside a declaration and run `:Neogen`. It annotates the nearest supported syntax node. To select a particular enclosing declaration, use `:Neogen func`, `:Neogen class`, or `:Neogen type`. Use `:Neogen file` for a file header. The [language table](#supported-languages) lists the available types for each filetype.

```lua
local neogen = require("neogen")
vim.keymap.set("n", "<leader>nf", function() neogen.generate() end)
vim.keymap.set("n", "<leader>nc", function() neogen.generate({ type = "class" }) end)
```

### Snippet support

Set `snippet_engine` in `setup()` to expand annotations with Neovim's built-in snippets (`"nvim"`), LuaSnip (`"luasnip"`), Snippy (`"snippy"`), vim-vsnip (`"vsnip"`), or mini.snippets (`"mini"`). Use the engine's mappings to move between placeholders.

```lua
require("neogen").setup({ snippet_engine = "nvim" })
```

To get the LSP snippet without inserting it, pass `return_snippet` to `generate()`. On success it returns a list of snippet lines and the zero-based insertion row. Join the lines if your engine expects a string.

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

For keys shared with completion, call `jumpable()` before consuming the key.

<details>
   <summary>nvim-cmp</summary>

```lua
local cmp = require('cmp')
local neogen = require('neogen')

cmp.setup {

    mapping = {
        ["<Tab>"] = cmp.mapping(function(fallback)
            if neogen.jumpable() then
                neogen.jump_next()
            else
                fallback()
            end
        end, {
            "i",
            "s",
        }),
        ["<S-tab>"] = cmp.mapping(function(fallback)
            if neogen.jumpable(true) then
                neogen.jump_prev()
            else
                fallback()
            end
        end, {
            "i",
            "s",
        }),
    },
}
```

  </details>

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

There is a list of supported languages and fields, with their annotation style

| Languages       | Annotation Conventions                                                                                                                                                                                                                                                           | Supported annotation types      |
| --------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------- |
| sh              | [Google Style Guide](https://google.github.io/styleguide/shellguide.html) (`"google_bash"`)                                                                                                                                                                                      | `func`, `file`                  |
| c               | [Doxygen](https://www.doxygen.nl/manual/commands.html) (`"doxygen"`)                                                                                                                                                                                                             | `func`, `file`, `type`          |
| cs              | [Xmldoc](https://docs.microsoft.com/fr-fr/dotnet/csharp/language-reference/xmldoc/) (`"xmldoc"`) <br> [Doxygen](https://www.doxygen.nl/manual/commands.html) (`"doxygen"`)                                                                                                       | `func`, `file`, `class`         |
| cpp             | [Doxygen](https://www.doxygen.nl/manual/commands.html) (`"doxygen"`)                                                                                                                                                                                                             | `func`, `file`, `class`         |
| go              | [GoDoc](https://go.dev/blog/godoc) (`"godoc"`)                                                                                                                                                                                                                                   | `func`, `type`                  |
| java            | [Javadoc](https://docs.oracle.com/javase/1.5.0/docs/tooldocs/windows/javadoc.html#documentationcomments) (`"javadoc"`)                                                                                                                                                            | `func`, `class`, `type`         |
| javascript      | [JSDoc](https://jsdoc.app) (`"jsdoc"`)                                                                                                                                                                                                                                           | `func`, `class`, `type`, `file` |
| javascriptreact | [JSDoc](https://jsdoc.app) (`"jsdoc"`)                                                                                                                                                                                                                                           | `func`, `class`, `type`, `file` |
| julia             | [Julia](https://docs.julialang.org/en/v1/manual/documentation/#Writing-Documentation) (`"julia"`)                                                                                                                                                                                                                                            | `func`, `class` |
| kotlin          | [KDoc](https://kotlinlang.org/docs/kotlin-doc.html) (`"kdoc"`)                                                                                                                                                                                                                   | `func`, `class`                 |
| lua             | [Emmylua](https://emmylua.github.io/) (`"emmylua"`)<br> [Ldoc](https://stevedonovan.github.io/ldoc/manual/doc.md.html) (`"ldoc"`)                                                                                                                                                | `func`, `class`, `type`, `file` |
| php             | [Php-doc](https://docs.phpdoc.org/3.0/guide/references/phpdoc/index.html) (`"phpdoc"`)                                                                                                                                                                                           | `func`, `type`, `class`         |
| python          | [Google docstrings](https://google.github.io/styleguide/pyguide.html) (`"google_docstrings"`) <br> [Numpydoc](https://numpydoc.readthedocs.io/en/latest/format.html) (`"numpydoc"`) <br> [reST](https://sphinx-rtd-tutorial.readthedocs.io/en/latest/docstrings.html) (`"reST"`) | `func`, `class`, `type`, `file` |
| ruby            | [YARD](https://yardoc.org/index.html) (`"yard"`) <br> [Rdoc](https://github.com/ruby/rdoc) (`"rdoc"`) <br> [Tomdoc](http://tomdoc.org) (`"tomdoc"`)                                                                                                                              | `func`, `type`, `class`         |
| rust            | [RustDoc](https://doc.rust-lang.org/rustdoc/what-is-rustdoc.html) (`"rustdoc"`) <br> [Alternative](https://stackoverflow.com/questions/30009650/how-do-you-document-function-arguments) (`"rust_alternative"`)                                                                   | `func`, `file`, `class`         |
| typescript      | [JSDoc](https://jsdoc.app) (`"jsdoc"`) <br> [TSDoc](https://tsdoc.org) (`"tsdoc"`)                                                                                                                                                                                               | `func`, `class`, `type`, `file` |
| typescriptreact | [JSDoc](https://jsdoc.app) (`"jsdoc"`) <br> [TSDoc](https://tsdoc.org) (`"tsdoc"`)                                                                                                                                                                                               | `func`, `class`, `type`, `file` |
| vue             | [JSDoc](https://jsdoc.app) (`"jsdoc"`)                                                                                                                                                                                                                                           | `func`, `class`, `type`, `file` |

## Adding Languages

1. Using the defaults to generate a new language support: [Adding Languages](./docs/adding-languages.md)
2. (advanced) Only if the defaults aren't enough, please see here: [Advanced Integration](./docs/advanced-integration.md)

See `:help neogen-develop` for the extension API.

![Visualization of this repo](./diagram.svg)

## Contributing

Run Neogen from a local checkout, trace a Lua annotation through the source, and try a change with a focused test. See the [contributor guide](CONTRIBUTING.md).

## Tests

From the repository root, run `make test`. For the initial parser install and a single-spec command, see [Run the checkout](CONTRIBUTING.md#run-the-checkout) and [Test a change](CONTRIBUTING.md#test-a-change).

## GIFS

![screen1](https://user-images.githubusercontent.com/5306901/135055052-6ee6a5e8-3f30-4c41-872e-e624e21a1e98.gif)

![screen3](https://user-images.githubusercontent.com/5306901/135055174-2a9d8b88-7b23-4513-af91-135d885783ec.gif)

![screen4](https://user-images.githubusercontent.com/5306901/135056308-9808c231-b1fd-4c41-80bd-85a08d7286dd.gif)

## Credits

- Binx, for making that gorgeous logo for free!
  - [Github](https://github.com/Binx-Codes/)
  - [Reddit](https://www.reddit.com/u/binxatmachine)

## Support

To support the original author, visit [danymat's sponsorship page](https://github.com/sponsors/danymat).
