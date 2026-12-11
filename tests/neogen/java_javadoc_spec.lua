local specs = require('tests.utils.specs')

local function make_javadoc(source, type)
    return specs.make_docstring(source, 'java', { type = type, annotation_convention = { java = 'javadoc' } })
end

describe("java: javadoc", function()
    it("shares parameter and exception rules but omits constructor returns", function()
        local method = make_javadoc("class Foo {\n    |cursor|int get(int n) throws Error { return n; }\n}", "func")
        local constructor = make_javadoc("class Foo {\n    |cursor|Foo(int n) throws Error { return; }\n}", "func")
        for _, result in ipairs({ method, constructor }) do
            assert.matches("@param n ", result)
            assert.matches("@throws Error ", result)
        end
        assert.matches("@return ", method)
        assert.is_nil(constructor:find("@return "))
    end)

    describe("class", function()
        it("finds the enclosing interface from inside a method", function()
            local source = [[
        public interface Entity {
            @NonNull UUID getId();|cursor|
        }
        ]]

            local expected = [[
        /**
         * [TODO:description]
         *
         */
        public interface Entity {
            @NonNull UUID getId();
        }
        ]]

            local result = make_javadoc(source, "class")

            assert.equal(expected, result)
        end)
    end)
end)
