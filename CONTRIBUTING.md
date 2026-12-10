# Developing Neogen

## Run the checkout

Use Git, Make, a C compiler, and Neovim. The fork's test matrix uses Neovim 0.10.0. The first run downloads two pinned test dependencies and compiles the Tree-sitter parsers used by the suite.

```sh
git clone https://github.com/abhi-k9/neogen.git
cd neogen
nvim --headless -u tests/minimal_init.lua -c 'TSInstallSync python lua julia java php' -c 'qa!'
make test
```

The test init adds this checkout to Neovim's runtime path, loads Plenary and nvim-treesitter from Neovim's cache, and enables the built-in snippet engine. The compiled parsers live under `neogen/parsers-v0.10.0` in Neovim's data directory so the installer and each test process can find them. To reuse existing dependency checkouts, set `PLENARY_DIRECTORY` and `NVIM_TREESITTER_DIRECTORY` to their paths. Use the revisions listed in [the test init](tests/minimal_init.lua).

To try a change, start a fresh editor from the repository root.

```sh
nvim -u tests/minimal_init.lua lua/neogen/generator.lua
```

Search for `/^local function todo_text`, press Enter, and run `:Neogen func`. An EmmyLua comment with a parameter entry for `type` appears above the function. Use `:q!` to discard the sample edit. If generation picks an unexpected declaration, run `:InspectTree` on the source line and compare its ancestors with the filetype's `parent.func` list.

## Follow one annotation

| Stage | Where to look | What happens for the Lua example |
| --- | --- | --- |
| Dispatch | [Public API](lua/neogen/init.lua) and [configuration](lua/neogen/config.lua) | `:Neogen func` calls `generate` with the current filetype. The Lua configuration loads on first access. |
| Locate | [Generator](lua/neogen/generator.lua) and [Lua locator](lua/neogen/locators/lua.lua) | The locator walks up from the cursor to a node listed under `parent.func`. |
| Extract | [Granulator](lua/neogen/granulator.lua) and [Lua configuration](lua/neogen/configurations/lua.lua) | The rule for `function_declaration` runs on the whole declaration. It collects parameter identifiers under the shared `i.Parameter` key. |
| Render | [EmmyLua template](lua/neogen/templates/emmylua.lua) | The generator visits the template rows in order. The parameter row substitutes the identifier at `%s` and leaves a jump target at `$1`. |
| Insert | [Snippet adapters](lua/neogen/snippet.lua) and [jump marks](lua/neogen/mark.lua) | The test init sends the result to Neovim's snippet engine. With the default setup, Neogen inserts plain lines and tracks jumps with buffer extmarks. |

For a wording or layout change, start in the convention's template. For missing names or incorrect declaration selection, inspect the filetype configuration first. The [language guide](docs/adding-languages.md) walks through a small configuration, and [advanced integration](docs/advanced-integration.md) covers custom locators and placement.

## Test a change

The language specs create a scratch buffer, put the cursor at each `|cursor|` marker in the fixture, and compare the complete edited buffer to the expected text. The [EmmyLua spec](tests/neogen/lua_emmylua_spec.lua) is a short example. Run just that spec while iterating.

```sh
nvim --headless --noplugin -u tests/minimal_init.lua -c "lua require('plenary.busted').run('tests/neogen/lua_emmylua_spec.lua')"
```

Run `make test` for the full suite. When introducing a spec for a new parser, add its name to the parser installation step in [the test workflow](.github/workflows/test.yml) and the setup command above.

The test workflow runs the suite on Linux and Windows for pull requests and pushes to `main` that change code, tests, or the test build. CI reuses compiled parsers across runs. macOS runs weekly and can also be started from **Actions → test → Run workflow**.

## Update Neovim help

MiniDoc builds `doc/neogen.txt` from annotated Lua comments in the three modules listed in [the generation script](scripts/minidoc.lua). Ordinary implementation comments use `--`. Public help uses `---` blocks with tags such as `---@tag`.

To preview help changes locally, make mini.nvim available on the documentation init's runtime path. These commands reproduce the CI layout from the repository root.

```sh
git clone --depth 1 https://github.com/nvim-mini/mini.nvim.git mini.nvim
make documentation
git diff -- doc/neogen.txt
```

The nested `mini.nvim` checkout is a build dependency. Stage the changed help sources and generated help file by name.

To refresh the source tree diagram in the README, select **Actions → Create diagram → Run workflow** on `main`.
