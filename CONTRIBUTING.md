# Developing Neogen

## Run the checkout

Use Git, Make, a C compiler, the Tree-sitter CLI (CI uses 0.26.3), and Neovim 0.12 or later. CI tests both the minimum supported release (0.12.0) and 0.13.0.

```sh
git clone https://github.com/abhi-k9/neogen.git
cd neogen
nvim -l tests/install_parsers.lua
make test
```

Neovim supplies the C and Lua parsers. The installer fetches exact Git revisions and builds the other test grammars under `neogen/test-parsers` in Neovim's data directory. The test init loads the checkout, enables built-in snippets, and downloads Plenary v0.1.4 into Neovim's cache on first use. Set `PLENARY_DIRECTORY` to reuse an existing Plenary checkout.

To try a change, start a fresh editor from the repository root.

```sh
nvim -u tests/minimal_init.lua lua/neogen/generator.lua
```

Search for `/^local function todo_text`, press Enter, and run `:Neogen func`. An EmmyLua comment with a parameter entry for `item` appears above the function. Use `:q!` to discard the sample edit. If generation picks an unexpected declaration, run `:InspectTree` on the source line and compare its ancestors with the filetype's `parent.func` list.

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

For parser changes, exercise the missing-language case in `setup_spec.lua`
and the failed parse in `generator_spec.lua`. Restore the parser before
checking that the next preview succeeds on the same declaration.

The language specs create a scratch buffer, put the cursor at each `|cursor|` marker in the fixture, and compare the complete edited buffer to the expected text. The [EmmyLua spec](tests/neogen/lua_emmylua_spec.lua) is a short example. Run just that spec while iterating.

```sh
nvim --headless --noplugin -u tests/minimal_init.lua -c "lua require('plenary.busted').run('tests/neogen/lua_emmylua_spec.lua')"
```

Run `make test` for the full suite. When introducing a spec for a new parser, pin its grammar in [the parser installer](tests/install_parsers.lua) and rerun the setup command.

### Formatting

Run `stylua --check lua tests` from the checkout root with StyLua 2.7.0. The Linux job verifies the release checksum and checks the plugin and tests against [stylua.toml](stylua.toml) once per test matrix.

For multiline examples, use local `source` and `expected` strings as in the [EmmyLua spec](tests/neogen/lua_emmylua_spec.lua). Keep the indentation inside each string intact because the tests compare the entire generated buffer.

### Hosted verification

[Tests](.github/workflows/test.yml) run on Linux and Windows for changes to code, tests or the test build in PRs and pushes to `main`. Weekly macOS runs use Intel runners for both Neovim versions. Each job can finish independently. The parser cache includes OS, architecture, Neovim, the grammar installer, its checkout helper and the workflow that selects the compiler tool. A miss rebuilds the parsers and checks that Neovim can load them.

If a macOS run ends without a runner or steps, inspect its annotations for a capacity warning. Use **Actions → test → Run workflow** to run just the affected version. Select Apple silicon to try the other runner pool. For example, to check 0.13.0 on Intel from the fork checkout, run

```sh
gh workflow run test.yml --repo abhi-k9/neogen --ref main -f neovim=v0.13.0 -f arm=false
```

An assigned job with a failed compile or test step needs its logs examined. A job timeout limits execution after assignment. It cannot guarantee a runner. Use `actionlint` from the checkout root to validate workflow edits.

## Update Neovim help

MiniDoc builds `doc/neogen.txt` from annotated Lua comments in the three modules listed in [the generation script](scripts/minidoc.lua). Ordinary implementation comments use `--`. Public help uses `---` blocks with tags such as `---@tag`.

To preview help changes locally, make mini.nvim available on the documentation init's runtime path. These commands reproduce the CI layout from the repository root.

```sh
git init mini.nvim
git -C mini.nvim fetch --depth 1 https://github.com/nvim-mini/mini.nvim.git 40384662369322a4f7dfa9323f91e8b0b17b33f0
git -C mini.nvim checkout --detach FETCH_HEAD
make documentation
git diff -- doc/neogen.txt
```

The nested `mini.nvim` checkout is a build dependency. Stage the changed help sources and generated help file by name.

The [help check](.github/workflows/docgen.yml) compares the generated file on PRs and pushes that touch its inputs. Keep the MiniDoc commit above in sync with that workflow. CI never commits changes or pushes tags. The local `make tag` target publishes a tag and is outside routine verification.

## Stabilization checklist

- [ ] Compare the supported-language table with the actual filetype rules, defaults and completion choices.
- [ ] Exercise preview and insertion with a real parser. Include missing fields, an existing comment and a nested declaration.
- [ ] Check native snippet navigation and undo, then repeat with the default jump mappings after a buffer switch.
- [ ] Run the full suite on both supported Neovim releases, check formatting, rebuild help and run `actionlint`.
- [ ] Review `git status --short` and `git diff --check`. Keep personal examples, downloads and logs out of commits.
