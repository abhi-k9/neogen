local generate = require("tests.utils.specs").make_docstring

describe("JavaScript and TypeScript declarations", function()
    it("keeps exported classes anchored to the export", function()
        local result = generate("export class |cursor|Point {}", "javascript")
        assert.matches("^/%*%*", result)
        assert.matches("@classdesc ", result)
        assert.matches(" %*/\nexport class Point {}$", result)
    end)

    it("documents assigned functions and skips default value expressions", function()
        local source = [[const |cursor|sum = function(a, b = fallback) {
    if (a) return a + b
}]]
        local expected = [[/**
 * @param {[TODO:parameter]} a - [TODO:description]
 * @param {[TODO:parameter]} b - [TODO:description]
 * @returns {[TODO:return]} - [TODO:description]
 */
const sum = function(a, b = fallback) {
    if (a) return a + b
}]]
        assert.equal(expected, generate(source, "javascript"))
    end)

    it("detects single-argument arrows and implicit returns", function()
        for _, source in ipairs({ "var |cursor|twice = x => x * 2", "obj.|cursor|twice = x => x * 2" }) do
            local result = generate(source, "javascript")
            assert.matches("@param .- x %- ", result)
            assert.matches("@returns ", result)
        end
    end)

    it("ignores returns in nested functions and bare exits", function()
        local source = [[function |cursor|outer(x) {
    const inner = () => { return x }
    if (x) return
}]]
        local result = generate(source, "javascript")
        assert.matches("@param .- x %- ", result)
        assert.is_nil(result:find("@returns"))
    end)

    it("preserves the order and types of optional, default and rest parameters", function()
        local result = generate(
            "export const |cursor|run = (x: number = 0, name?: string | null, ...rest: Array<T>) => x",
            "typescript",
            { annotation_convention = { typescript = "jsdoc" } }
        )
        local expected = [[/**
 * @param {number} x - [TODO:description]
 * @param {string | null} name - [TODO:description]
 * @param {Array<T>} rest - [TODO:description]
 * @returns {[TODO:return]} - [TODO:description]
 */
export const run = (x: number = 0, name?: string | null, ...rest: Array<T>) => x]]
        assert.equal(expected, result)
    end)

    it("documents methods from their name and respects typed return signatures", function()
        local source = [[interface Reader {
    |cursor|read(input: string): number
    |cursor|reset(): void
}]]
        local expected = [[interface Reader {
    /**
     * @param input - [TODO:description]
     * @returns [TODO:return]
     */
    read(input: string): number
    /** [TODO:description] */
    reset(): void
}]]
        assert.equal(expected, generate(source, "typescript"))
    end)

    it("defaults to a type annotation for non-function variables", function()
        local result = generate("const |cursor|count: number = 1", "typescript")
        assert.equal("/** @type [TODO:description] */\nconst count: number = 1", result)
    end)

    it("finds the enclosing function from calls and non-function locals", function()
        for _, line in ipairs({ "console.|cursor|log(x)", "const |cursor|count = 2" }) do
            local result = generate("function log(x) {\n    " .. line .. "\n}", "javascript", { type = "func" })
            assert.matches("^/%*%*\n %* @param .- x %- ", result)
            assert.matches("%*/\nfunction log", result)
        end
    end)

    it("supports the JSDoc convention for exported type declarations", function()
        local result = generate("export |cursor|interface Reader {}", "typescript", {
            annotation_convention = { typescript = "jsdoc" },
        })
        assert.equal("/**\n * [TODO:description]\n */\nexport interface Reader {}", result)
    end)
end)
