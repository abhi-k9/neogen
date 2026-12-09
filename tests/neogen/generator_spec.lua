local neogen = require("neogen")

describe("annotation generation", function()
    it("keeps the default annotation convention local to each language", function()
        local php = neogen.get_template("php")
        local java = neogen.get_template("java")
        assert.equal("javadoc", java.annotation_convention)
        assert.equal("phpdoc", php.annotation_convention)
    end)

    it("keeps literal snippet characters and adjacent tabstops at their original columns", function()
        -- The accented character occupies two bytes. Both tabstops belong just before "!".
        local snippet = require("neogen.snippet").to_snippet({ [[$x\y:é!]] }, {
            { row = 4, col = 7, text = [[$}\]] },
            { row = 4, col = 7, text = "two" },
        }, { 4, 0 })
        assert.same({ [[\$x\\y:é${1:\$\}\\}${2:two}!]] }, snippet)
        vim.cmd("enew!")
        vim.snippet.expand(snippet[1])
        assert.equal([[$x\y:é$}\two!]], vim.api.nvim_get_current_line())
    end)

    it("creates native jump marks for a file annotation before an empty line", function()
        neogen.setup({})
        vim.cmd("enew!")
        vim.bo.filetype = "python"
        vim.api.nvim_buf_set_lines(0, 0, -1, false, { "", "x = 1" })
        vim.api.nvim_win_set_cursor(0, { 2, 0 })
        vim.cmd("Neogen file")
        assert.equal('"""', vim.api.nvim_buf_get_lines(0, 0, 1, false)[1])
        assert.is_true(neogen.jumpable())
        neogen.jump_next()
    end)
end)
