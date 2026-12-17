--- Table of contents:
---@toc
---@text

--- Neogen generates annotations from the syntax tree of the current buffer.
--- It requires Neovim 0.12 or later and a Tree-sitter parser for the language.
--- Run `:InspectTree` to check the parsed declaration.
---
--- See |neogen-usage| for commands and |neogen-configuration| for defaults.
---@tag neogen
---@toc_entry Neogen's purpose
-- Requires ===================================================================
local neogen = {}

local conf
local config = require("neogen.config")
local helpers = require("neogen.utilities.helpers")
local mark = require("neogen.mark")
local notify = helpers.notify
local command_body = [[lua require("neogen").generate({ type = <q-args>})]]

-- Module definition ==========================================================

--- Module setup
---
---@param opts table Config table (see |neogen-configuration|)
---
---@usage `require('neogen').setup({})` (replace `{}` with your `config` table)
---@toc_entry The setup function
neogen.setup = function(opts)
    assert(vim.fn.has("nvim-0.12") == 1, "Neogen requires Neovim 0.12 or later")
    local was_enabled = conf and conf.enabled
    conf = config.setup(neogen.configuration, opts)
    if mark.started then
        mark:stop()
    end
    if conf.enabled then
        neogen.generate_command()
    elseif was_enabled then
        local command = vim.api.nvim_get_commands({}).Neogen
        if command and command.definition == command_body then
            vim.api.nvim_del_user_command("Neogen")
        end
    end
end

--- Place the cursor in a declaration and run `:Neogen` to annotate the nearest
--- supported node. Use a specific type to select an enclosing declaration.
--- For example, inside a Python method, `:Neogen func` documents the method
--- and `:Neogen class` documents its class.
---
--- Neogen skips existing Python docstrings, adjacent Julia docstrings,
--- documented Lua functions and attached JSDoc, TSDoc and Doxygen comments.
--- Move an inline Python body onto its own line before generating a docstring.
---
--- Use command completion after `:Neogen ` to see the types for this buffer.
--- Depending on the filetype, these can include `func`, `class`, `type`, `file`,
--- `property` and `declaration`. See the full list of languages and conventions at
--- https://github.com/abhi-k9/neogen#supported-languages
---
--- With the default setup, use these Insert mode mappings to cycle through
--- jump positions. Snippet engines provide their own navigation.
--- >
---  local neogen = require("neogen")
---  vim.keymap.set("i", "<C-l>", neogen.jump_next)
---  vim.keymap.set("i", "<C-h>", neogen.jump_prev)
--- <
---@tag neogen-usage
---@toc_entry Usage

--- Pass overrides to `require("neogen").setup()`. The defaults are shown below.
---@eval return MiniDoc.afterlines_to_code(MiniDoc.current.eval_section)
---@text # Language settings~
---
--- Use a filetype key under `languages` to change its default convention.
--- Each call to `setup()` starts with fresh language settings and ends any
--- active Neogen jump session. Set `enabled = false` to remove Neogen's command.
--- >
---  require("neogen").setup({
---      languages = {
---          python = { template = { annotation_convention = "numpydoc" } },
---      },
---  })
--- <
--- See |neogen-snippet-integration| for snippet engines and
--- |neogen-annotation| for custom templates.
---@toc_entry Configure the setup
---@tag neogen-configuration
neogen.configuration = {
    -- Enables Neogen capabilities
    enabled = true,

    -- Go to annotation after insertion, and change to insert mode
    input_after_comment = true,

    -- Configuration for default languages
    languages = {},

    -- Use a snippet engine to generate annotations.
    snippet_engine = nil,

    -- Enables placeholders when inserting annotation
    enable_placeholders = true,

    -- Placeholders used during annotation expansion
    placeholders_text = {
        ["description"] = "[TODO:description]",
        ["tparam"] = "[TODO:tparam]",
        ["parameter"] = "[TODO:parameter]",
        ["return"] = "[TODO:return]",
        ["class"] = "[TODO:class]",
        ["throw"] = "[TODO:throw]",
        ["varargs"] = "[TODO:varargs]",
        ["type"] = "[TODO:type]",
        ["attribute"] = "[TODO:attribute]",
        ["args"] = "[TODO:args]",
        ["kwargs"] = "[TODO:kwargs]",
    },

    -- Placeholders highlights to use. If you don't want custom highlight, pass "None"
    placeholders_hl = "DiagnosticHint",
}
--minidoc_afterlines_end

-- Basic API ===================================================================

--- Generate an annotation using the current buffer and cursor.
---
---@param opts? table Options for this call.
---  - {opts.type} `string` Select an annotation type. Defaults to `"any"`.
---  - {opts.annotation_convention} `table` Override the convention by filetype,
---    for example `{ python = "numpydoc" }`.
---  - {opts.return_snippet} `boolean` Return LSP snippet lines and the zero-based
---    insertion row without editing the buffer. If no annotation applies, the
---    function returns no values.
--- >
---  local lines, row = require("neogen").generate({ return_snippet = true })
---  if lines then
---      local snippet = table.concat(lines, "\n")
---      -- Pass snippet and row to your integration.
---  end
--- <
---@toc_entry Generate annotations
neogen.generate = function(opts)
    if not conf or not conf.enabled then
        notify("Neogen not enabled. Please enable it.", vim.log.levels.WARN)
        return
    end

    opts = opts or {}
    return require("neogen.generator")(vim.bo.filetype, opts.type, opts.return_snippet, opts.annotation_convention)
end

-- Expose more API  ============================================================

-- Expose match_commands for `:Neogen` completion
neogen.match_commands = helpers.match_commands

--- Get a template for a particular filetype
---@param filetype? string
---@return neogen.TemplateConfig?
---@private
neogen.get_template = function(filetype)
    local language = conf and conf.languages[filetype or vim.bo.filetype]
    if language then
        return language.template
    end
end

-- Required for use with completion engine =====================================

--- Jumps to the next cursor template position
---@private
function neogen.jump_next()
    mark:jump()
end

--- Jumps to the previous cursor template position
---@private
function neogen.jump_prev()
    mark:jump(true)
end

--- Checks if the cursor can jump backwards or forwards
--- @param reverse number? if `-1` or true, will try to see if can be jumped backwards
---@private
function neogen.jumpable(reverse)
    return mark:jumpable(reverse == -1 or reverse == true)
end

-- Command and autocommands ====================================================

--- Generates the `:Neogen` command, which calls `neogen.generate()`
---@private
function neogen.generate_command()
    vim.api.nvim_create_user_command("Neogen", command_body, {
        nargs = "?",
        complete = "customlist,v:lua.require'neogen'.match_commands",
        range = true,
        bar = true,
    })
end

--- Run the tests and follow a Lua annotation through the source code.
--- https://github.com/abhi-k9/neogen/blob/main/CONTRIBUTING.md
---
--- To add a language, start with its parser and a template.
--- https://github.com/abhi-k9/neogen/blob/main/docs/adding-languages.md
---
--- To customize declaration selection, extraction or placement, see
--- https://github.com/abhi-k9/neogen/blob/main/docs/advanced-integration.md
---@tag neogen-develop
---@toc_entry Contributing

--- We use semantic versioning ! (https://semver.org)
--- Here is the current Neogen version:
---@eval return MiniDoc.afterlines_to_code(MiniDoc.current.eval_section)
---@text # Changelog~
---
--- Note: We will only document `major` and `minor` versions, not `patch` ones. (only X and Y in X.Y.z)
---
--- ## 2.20.0~
---   - Add support for `mini` snippet engine  ! (see |neogen-snippet-integration|)
--- ## 2.19.0~
---   - Add support for julia (`julia`) ! (#185)
--- ## 2.18.0~
---   - Add tests cases to tests/ for annotation generation with basic support for python (#174)
--- ## 2.17.1~
---   - Python raises now supports `raise foo.Bar()` syntax
--- ## 2.17.0~
---   - Python now supports dataclass attributes (#126)
--- ## 2.16.0~
---   - Add support for `nvim` snippet engine (default nvim snippet engine) ! (see |neogen-snippet-integration|)
--- ## 2.15.0~
---   - Google docstrings now include "Yields:", whenever possible
--- ## 2.14.0~
---   - Google docstrings now include "Raises:", whenever possible
--- ## 2.13.0~
---   - Improve google docstrings template (#124)
---   - Fix minor python retriever issues (#124)
--- ## 2.12.0~
---   - Fetch singleton methods in ruby (#121)
--- ## 2.11.0~
---   - Calling `:Neogen` will try to find the best type used to generate annotations (#116)
---     It'll recursively go up the syntax tree from the cursor position.
---     For example, if a function is defined inside class and the cursor is inside the function,
---     the annotation will be generated for the function.
--- ## 2.10.0~
---   - Add support for Throw statements in python
---     Note: only active for reST template as of right now (please open an issue request for more templates)
--- ## 2.9.0~
---   - Add support for `vsnip` snippet engine ! (see |neogen-snippet-integration|)
--- ## 2.8.0~
---   - Specify annotation convention on `generate()` method (see |neogen.generate()|)
--- ## 2.7.0~
---   - Add support for `snippy` snippet engine ! (see |neogen-snippet-integration|)
--- ## 2.6.0~
---   - Add support for placeholders in snippet insertion !
---     None: placeholders are automatically set when using a bundled snippet engine.
---     - Add `enable_placeholders` option (see |neogen-configuration|)
---     - Add `placeholders_text` option (see |neogen-configuration|)
---     - Add `placeholders_hl` option (see |neogen-configuration|)
---
---   Example placeholders:
--- >
---  --- [TODO:description]
---  ---@param param1 [TODO:parameter] [TODO:description]
---  function test(param1) end
--- <
--- ## 2.5.0~
---   - Ruby: Add support for `tomdoc` (http://tomdoc.org)
--- ## 2.4.0~
---   - Improve godoc template (#75)
--- ## 2.3.0~
---   - Added bundled support with snippet engines !
---     Check out |neogen-snippet-integration| for basic setup
--- ## 2.2.0~
---   ### Python~
---     - Add support for `*args` and `**kwargs`
---     - Fix python return annotations being inconsistent in numpydoc template
--- ## 2.1.0~
---   - Add basic support for `kotlin` (`kdoc`).
--- ## 2.0.0~
---   - We made the template API private, only for initial template configuration.
---     If you want to make a change to a template, please see:
---     |neogen-template-configuration| and |neogen-annotation|
--- ## 1.0.0~
---   - Neogen is officially out ! We support 16 languages as of right now,
---     with multiple annotation conventions.
---@tag neogen-changelog
---@toc_entry Changes in neogen plugin
neogen.version = "2.20.0"
--minidoc_afterlines_end

return neogen
