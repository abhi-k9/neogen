local neogen = require("neogen")
local scratch_buffer = require("tests.utils.specs").scratch_buffer

describe("setup and language selection", function()
    before_each(function()
        neogen.setup({})
    end)

    it("keeps lazy filetypes out of defaults and isolates shared templates on each setup", function()
        local js = neogen.get_template("javascript")
        local jsx = neogen.get_template("javascriptreact")
        assert.is_nil(rawget(neogen.configuration.languages, "javascript"))
        assert.is_not.equal(js, jsx)
        assert.is_not.equal(js.jsdoc[1], jsx.jsdoc[1])
        assert.is_not.equal(neogen.get_template("cpp").doxygen, neogen.get_template("c").doxygen)
        neogen.setup({})
        assert.is_not.equal(js, neogen.get_template("javascript"))
    end)

    it("does not change the caller's rows or lose custom callbacks", function()
        local rows = { { nil, "- custom" } }
        local function position()
            return 0, 0
        end
        local template = { annotation_convention = "mine", mine = rows, position = position }
        neogen.setup({ languages = { lua = { template = template } } })
        local active = neogen.get_template("lua")
        assert.is_not.equal(rows, active.mine)
        assert.equal(position, active.position)
        scratch_buffer("lua", { "", "function example(name) end" })
        vim.api.nvim_win_set_cursor(0, { 2, 0 })
        local lines, row = neogen.generate({ return_snippet = true })
        assert.same({ "--- custom" }, lines)
        assert.equal(0, row)
    end)

    it("never substitutes the current language for an explicit unknown filetype", function()
        scratch_buffer("lua", { "function example() end" })
        assert.equal("emmylua", neogen.get_template().annotation_convention)
        assert.is_nil(neogen.get_template("neogen_unknown"))
    end)

    it("completes only supported types that match the command prefix", function()
        scratch_buffer("lua", { "" })
        local function complete(prefix)
            return vim.fn.getcompletion("Neogen " .. prefix, "cmdline")
        end
        assert.same({ "class", "file", "func", "type" }, complete(""))
        assert.same({ "file", "func" }, complete("f"))
        assert.same({}, complete("["))
        neogen.setup({ languages = { lua = false } })
        assert.same({}, complete(""))
        assert.is_nil(neogen.get_template())
    end)

    it("allows previews but leaves a nonmodifiable buffer untouched with either engine", function()
        local source = { "local function read(value) return value end" }
        scratch_buffer("lua", source)
        vim.bo.modifiable = false
        for _, opts in ipairs({ {}, { snippet_engine = "nvim" } }) do
            neogen.setup(opts)
            local lines, row = neogen.generate({ return_snippet = true })
            assert.equal(0, row)
            assert.matches("@param value", lines[2])
            neogen.generate()
            assert.same(source, vim.api.nvim_buf_get_lines(0, 0, -1, false))
            assert.is_false(neogen.jumpable())
            assert.is_false(vim.snippet.active())
        end
    end)

    it("stops its own jump session and removes only its own command when disabled", function()
        scratch_buffer("lua", { "function example(name) end" })
        neogen.generate()
        assert.is_true(neogen.jumpable())
        neogen.setup({ enabled = false })
        assert.is_false(neogen.jumpable())
        assert.equal(0, vim.fn.exists(":Neogen"))
        neogen.setup({})
        assert.equal(2, vim.fn.exists(":Neogen"))
        vim.cmd("command! Neogen echo 42")
        neogen.setup({ enabled = false })
        assert.equal("echo 42", vim.api.nvim_get_commands({}).Neogen.definition)
    end)

    it("leaves unsupported, incomplete and parserless languages untouched", function()
        neogen.setup({
            languages = {
                ["lua.incomplete"] = { template = neogen.get_template("lua") },
                neogen_parserless = require("neogen.configurations.lua"),
            },
        })
        for _, ft in ipairs({ "", "neogen_unknown", "lua.incomplete", "neogen_parserless" }) do
            local source = { "function example() end" }
            scratch_buffer(ft, source)
            assert.is_nil((neogen.generate({ return_snippet = true })))
            neogen.generate()
            assert.same(source, vim.api.nvim_buf_get_lines(0, 0, -1, false))
        end
    end)
end)
