-- An explicit class request from inside a method should document the enclosing interface.

local specs = require('tests.utils.specs')

local function make_javadoc(source, type)
    return specs.make_docstring(source, 'java', { type = type, annotation_convention = { java = 'javadoc' } })
end

describe("java: javadoc", function()
    describe("class", function()
        it("works with a basic interface", function()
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
