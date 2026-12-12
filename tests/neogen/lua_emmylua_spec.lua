-- This minimal fixture exercises the empty-data fallback in the EmmyLua template.

local specs = require('tests.utils.specs')

local function make_emmylua(source)
    return specs.make_docstring(source, 'lua', { annotation_convention = { lua = 'emmylua' } })
end

describe("lua: emmylua", function()
    it("distinguishes functions from other local values", function()
        local fn = make_emmylua("local |cursor|greet = function(name) end")
        local value = make_emmylua("local |cursor|count = 1")
        assert.matches("%-%-%-@param name ", fn)
        assert.matches("^%-%-%-@type ", value)
    end)

    describe("func", function()
        it("works with an empty function", function()
            local source = [[
    function foo()|cursor|end
    ]]

            local expected = [[
    --- [TODO:description]
    function foo()end
    ]]

            local result = make_emmylua(source)

            assert.equal(expected, result)
        end)
    end)
end)
