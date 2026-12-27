local neogen = require("neogen")
local generate = require("tests.utils.specs").make_docstring

describe("CUDA Doxygen", function()
    it("uses the CUDA parser and isolates the C++ template", function()
        assert.is_not.equal(neogen.get_template("cuda").doxygen, neogen.get_template("cpp").doxygen)
        local source = "__global__ void |cursor|add(float *out, const float *in, int n) {}"
        local result = generate(source, "cuda")
        assert.same({ "class", "file", "func", "type" }, vim.fn.getcompletion("Neogen ", "cmdline"))
        assert.matches("@brief .-@param out .-@param in .-@param n ", result)
        assert.is_nil(result:match("@return"))
        assert.is_true(vim.snippet.active({ direction = 1 }))
        vim.snippet.jump(1)
        assert.equal(4, vim.fn.line("."))
        vim.snippet.jump(-1)
        assert.equal(2, vim.fn.line("."))
        vim.snippet.stop()
        vim.api.nvim_win_set_cursor(0, { vim.fn.line("$"), 0 })
        neogen.generate()
        assert.equal(result, table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"))
    end)

    it("resolves functions in namespaces and keeps template parameters with the signature", function()
        for _, qualifier in ipairs({ "__device__ ", "__host__ ", "__host__ __device__ ", "" }) do
            local result = generate(
                "namespace math {\ntemplate<class T>\n"
                    .. qualifier
                    .. "T |cursor|read(const T& value) { return value; }\n}",
                "cuda"
            )
            assert.matches("@tparam T .-@param value .-@return .-%*/\ntemplate", result)
        end
    end)

    it("shares class and struct rules and preserves adjacent documentation", function()
        for _, kind in ipairs({ "class", "struct" }) do
            assert.matches("@class Point", generate(kind .. " |cursor|Point {};", "cuda"))
        end
        local source = "/// Add.\n__global__ void |cursor|add() {}"
        assert.equal(source:gsub("|cursor|", ""), generate(source, "cuda"))
    end)
end)
