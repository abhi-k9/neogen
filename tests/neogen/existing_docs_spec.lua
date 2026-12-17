local neogen = require("neogen")
local scratch_buffer = require("tests.utils.specs").scratch_buffer

local function unchanged(ft, source, line, kind)
    local lines = vim.split(source, "\n")
    scratch_buffer(ft, lines)
    vim.api.nvim_win_set_cursor(0, { line, 0 })
    assert.is_nil((neogen.generate({ type = kind, return_snippet = true })))
    neogen.generate({ type = kind })
    assert.same(lines, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    assert.same({ line, 0 }, vim.api.nvim_win_get_cursor(0))
end

describe("attached documentation", function()
    it("keeps existing Python module, class and function docstrings", function()
        unchanged("python", '#!/usr/bin/python\n"""Module."""\nvalue = 1', 3, "file")
        unchanged("python", 'class C:\n    # note\n    "Class."', 1)
        unchanged("python", 'def f(x):\n    """Documented."""\n    return x', 1, "func")
    end)

    it("does not insert an indented Python docstring above an inline body", function()
        unchanged("python", "def f(): pass", 1)
        unchanged("python", "def g(\n    x\n): return x", 1)
    end)

    it("keeps Python bytes and formatted expressions eligible for a docstring", function()
        for _, value in ipairs({ 'b"data"', 'f"{x}"', '"prefix" f"{x}"' }) do
            scratch_buffer("python", { "def show(x):", "    " .. value })
            local snippet, row = neogen.generate({ return_snippet = true })
            assert.is_not_nil(snippet)
            assert.equal(1, row)
        end
    end)

    it("respects a Julia docstring immediately above the definition", function()
        unchanged("julia", '"""Documented."""\nfunction f() end', 2)
    end)

    it("checks for documentation above an export or template wrapper", function()
        unchanged("javascript", "/** Documented. */\nexport function f(x) {}", 2)
        unchanged("typescript", "/**\n * Documented.\n */\nexport const f = (x: number) => x", 4, "func")
        unchanged("cpp", "/** Documented. */\ntemplate<class T>\nT id(T x);", 3)
        unchanged("cpp", "/// Documented.\nint id(int x);", 2)
    end)

    it("still documents code after ordinary comments and detached blocks", function()
        for _, comment in ipairs({ "// note", "/** Previous. */\n" }) do
            local lines = vim.split(comment .. "\nfunction f() {}", "\n")
            scratch_buffer("javascript", lines)
            vim.api.nvim_win_set_cursor(0, { #lines, 0 })
            local snippet, row = neogen.generate({ return_snippet = true })
            assert.is_not_nil(snippet)
            assert.equal(#lines - 1, row)
        end
    end)
end)
