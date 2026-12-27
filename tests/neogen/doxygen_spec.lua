local generate = require("tests.utils.specs").make_docstring

describe("Doxygen function signatures", function()
    it("documents a callback by its own name and skips unnamed parameters", function()
        for _, ft in ipairs({ "c", "cpp" }) do
            local source = "void |cursor|visit(void (*callback)(int x, int y), void (*)(int hidden), int count);"
            local result = generate(source, ft)
            assert.equal(
                [[/**
 * @brief [TODO:description]
 *
 * @param callback [TODO:parameter]
 * @param count [TODO:parameter]
 */
void visit(void (*callback)(int x, int y), void (*)(int hidden), int count);]],
                result
            )
        end
    end)

    it("keeps the return type after a C++ attribute", function()
        local result = generate("[[nodiscard]] int |cursor|read(int key);", "cpp")
        assert.matches("@param key .-@return ", result)
    end)

    it("uses the declared C++ name instead of names inside a type or default", function()
        local result = generate("void |cursor|run(std::function<int(int arg)> cb, int = fallback);", "cpp")
        assert.matches("@param cb ", result)
        assert.is_nil(result:find("@param arg "))
        assert.is_nil(result:find("@param fallback "))
    end)

    it("keeps the template, reference and pointer return on their own declaration", function()
        local result = generate("template<class T>\nvoid *|cursor|address(const T& value);", "cpp")
        assert.matches("^/%*%*", result)
        assert.matches("@tparam T ", result)
        assert.matches("@param value ", result)
        assert.matches("@return ", result)
    end)

    it("keeps an empty parameter list empty even with a nested declaration", function()
        local result = generate("void |cursor|empty() { int nested(int arg); }", "cpp")
        assert.is_nil(result:find("@param"))
        assert.is_nil(result:find("@return"))
        assert.is_nil(generate("auto |cursor|reset() -> void;", "cpp"):find("@return"))
    end)

    it("uses the parameters nearest the function name when returning a callback", function()
        local result = generate("int (*|cursor|choose(int input))(int output);", "cpp")
        assert.matches("@param input ", result)
        assert.is_nil(result:find("@param output "))
    end)
end)
