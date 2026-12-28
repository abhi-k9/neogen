local neogen = require("neogen")
local scratch_buffer = require("tests.utils.specs").scratch_buffer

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
        scratch_buffer("", { "" })
        vim.snippet.expand(snippet[1])
        assert.equal([[$x\y:é$}\two!]], vim.api.nvim_get_current_line())
    end)

    it("uses the latest placeholder and parent rules after setup runs again", function()
        scratch_buffer("lua", { "local function greet() end" })
        local function first_line()
            local lines = neogen.generate({ return_snippet = true })
            return lines[1]
        end

        neogen.setup({})
        assert.equal("--- ${1:[TODO:description]}", first_line())
        neogen.setup({ placeholders_text = { description = "Updated" } })
        assert.equal("--- ${1:Updated}", first_line())

        -- Without function_declaration in the parent list, the nearest match is the file.
        neogen.setup({
            enable_placeholders = false,
            languages = { lua = { parent = { func = { "function_definition" } } } },
        })
        assert.equal("---@module $1", first_line())
    end)

    it("leaves the buffer alone when an extraction rule needs a missing child", function()
        local source = "local function greet() end"
        scratch_buffer("lua", { source })
        local rule = {
            extract = function()
                error("missing child reached the extractor")
            end,
        }
        neogen.setup({
            languages = {
                lua = { data = { func = { function_declaration = { ["99"] = rule } } } },
            },
        })
        neogen.generate({ type = "func" })
        assert.same({ source }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    end)

    it("reports a broken parser without changing the declaration or starting a snippet", function()
        local source = "local function greet(name) end"
        neogen.setup({ snippet_engine = "nvim" })
        scratch_buffer("lua", { source })
        local get_parser, notify = vim.treesitter.get_parser, vim.notify
        local warning
        vim.notify = function(message)
            warning = message
        end
        vim.treesitter.get_parser = function()
            return {
                parse = function()
                    error("incompatible parser")
                end,
            }
        end
        local ok, err = pcall(neogen.generate)
        vim.treesitter.get_parser, vim.notify = get_parser, notify
        assert(ok, err)
        assert.matches("incompatible parser", warning)
        assert.same({ source }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
        assert.is_false(vim.snippet.active())
        assert.is_table(neogen.generate({ return_snippet = true }))
    end)

    it("creates native jump marks for a file annotation before an empty line", function()
        neogen.setup({})
        scratch_buffer("python", { "", "x = 1" })
        vim.api.nvim_win_set_cursor(0, { 2, 0 })
        vim.cmd("Neogen file")
        assert.equal('"""', vim.api.nvim_buf_get_lines(0, 0, 1, false)[1])
        assert.is_true(neogen.jumpable())
        neogen.jump_next()
    end)
end)
