local neogen = require("neogen")
local scratch_buffer = require("tests.utils.specs").scratch_buffer

local function configure(rows, opts, extract)
    local config = opts or {}
    local language = {
        template = {
            annotation_convention = "custom",
            custom = rows,
            use_default_comment = false,
        },
    }
    if extract then
        language.data = { func = { function_declaration = { ["0"] = { extract = extract } } } }
    end
    config.languages = { lua = language }
    neogen.setup(config)
    scratch_buffer("lua", { "function foo(value) end" })
end

describe("template rendering", function()
    it("keeps dollar-prefixed text produced by format directives literal", function()
        configure({ { "parameters", "arg $%s $1 $1" } }, {}, function()
            return { parameters = { "1", "1suffix", "10" } }
        end)
        local lines = neogen.generate({ return_snippet = true })
        assert.same({
            [[arg \$1 ${1:[TODO:parameter]} ${2:[TODO:description]}]],
            [[arg \$1suffix ${3:[TODO:parameter]} ${4:[TODO:description]}]],
            [[arg \$10 ${5:[TODO:parameter]} ${6:[TODO:description]}]],
        }, lines)
        assert.equal("function foo(value) end", vim.api.nvim_get_current_line())
    end)

    it("keeps adjacent marks and literal suffixes at the expected byte offsets", function()
        configure({ { "parameters", "%s é$1$1suffix" } })
        local lines = neogen.generate({ return_snippet = true })
        assert.same({ "value é${1:[TODO:parameter]}${2:[TODO:description]}suffix" }, lines)
    end)

    it("uses fallback text only when jumps are disabled", function()
        configure({ { "parameters", "%s $1|any $1" } }, { input_after_comment = false })
        neogen.generate()
        assert.equal("value any ", vim.api.nvim_buf_get_lines(0, 0, 1, false)[1])
        assert.is_false(neogen.jumpable())
    end)

    it("delimits an empty tabstop before a digit from the source", function()
        configure({ { "parameters", "$1%s" } }, { enable_placeholders = false }, function()
            return { parameters = { "42" } }
        end)
        local lines = neogen.generate({ return_snippet = true })
        assert.same({ "${1}42" }, lines)
    end)

    it("leaves the buffer untouched if no template rows apply", function()
        configure({ { nil, "unreachable", { type = { "class" } } } }, { snippet_engine = "nvim" })
        neogen.generate()
        assert.same({ "function foo(value) end" }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    end)

    it("assigns each missing field its own placeholder even after a description", function()
        configure(
            {
                { { "parameters", "type" }, "$1 %s: %s", { required = "records", after_each = "%s $1" } },
            },
            { snippet_engine = "nvim", placeholders_text = { type = "T", parameter = "name", description = "doc" } },
            function()
                return { records = { {}, { parameters = { "é" } } } }
            end
        )
        local lines = neogen.generate({ return_snippet = true })
        assert.same({
            "${1:doc} ${2:name}: ${3:T}",
            "${4:name} ${5:doc}",
            "${6:doc} é: ${7:T}",
            "é ${8:doc}",
        }, lines)
        neogen.generate()
        assert.same({ "doc name: T", "name doc", "doc é: T", "é doc" }, vim.api.nvim_buf_get_lines(0, 0, 4, false))
    end)
end)
