local generate = require("tests.utils.specs").make_docstring

for _, ft in ipairs({ "javascript", "typescript" }) do
    describe(ft .. " function selection", function()
        it("does not jump out of an unbound callback", function()
            for _, statement in ipairs({
                "items.map(|cursor|x => x + 1)",
                "const results = items.map(function(x) { return |cursor|x })",
                "return items.map(x => |cursor|x)",
            }) do
                local source = "function outer(items) {\n    " .. statement .. "\n}"
                local expected = source:gsub("|cursor|", "")
                assert.equal(expected, generate(source, ft))
                assert.equal(expected, generate(source, ft, { type = "func" }))
            end
        end)

        it("documents just the selected binding and leaves shared punctuation alone", function()
            local source = "const a = (first) => first, flag = false, b = (other) => other"
            for _, at in ipairs({ "b =", "other" }) do
                local marked = source:gsub(at, "|cursor|%0", 1)
                local result = generate(marked, ft)
                assert.matches("@param .-other %- ", result)
                assert.is_nil(result:find("@param .-first %- "))
            end
            assert.equal(source, generate("|cursor|" .. source, ft))
        end)

        it("skips empty parameters and parser recovery nodes", function()
            local result = generate("function |cursor|run(,x, /* note */ ) {}", ft)
            local _, count = result:gsub("@param ", "")
            assert.equal(1, count)
            assert.matches("@param .-x %- ", result)
        end)
    end)
end
