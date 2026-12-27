local generate = require("tests.utils.specs").make_docstring

-- Match the filetype mapping supplied by parser managers.
vim.treesitter.language.register("tsx", "typescriptreact")

describe("TypeScript declaration comments", function()
    it("lists direct fields once and leaves methods and nested signatures to their own declarations", function()
        local source = [[export interface |cursor|Options<T extends Item, K = string> {
    readonly data: { nested: T }
    change?: (key: K) => void
    read(key: K): T
    [key: string]: unknown
}]]
        local expected = [[/**
 * [TODO:description]
 *
 * - `data` - [TODO:attribute]
 * - `change?` - [TODO:attribute]
 *
 * @typeParam T - [TODO:tparam]
 * @typeParam K - [TODO:tparam]
 */
]]
        assert.equal(expected .. source:gsub("|cursor|", ""), generate(source, "typescript"))
    end)

    it("uses JSDoc optional names for an exported TSX object alias", function()
        local source = [[|cursor|export type Props<T> = { readonly id: T; title?: string }
const el = <Card />]]
        local result = generate(source, "typescriptreact", { annotation_convention = { typescriptreact = "jsdoc" } })
        assert.matches("@template T .-@property id .-@property %[%s*title%] .-%*/\nexport type", result)
    end)

    it("does not merge alternatives or expand other declarations", function()
        for _, value in ipairs({ "{ a: string } | { b: number }", "A & { b: number }", "Other", "string" }) do
            local source = "type |cursor|Value = " .. value
            assert.equal("/**\n * [TODO:description]\n */\ntype Value = " .. value, generate(source, "typescript"))
        end
        assert.matches("@typeParam T ", generate("type |cursor|Value<T> = T | null", "typescript"))
    end)

    it("skips documented fields and can select the enclosing alias from a nested field", function()
        local source = [[type Options = {
    /** Already documented. */
    data: number
    nested: { |cursor|child: string }
}]]
        local result = generate(source, "typescript", { type = "declaration" })
        assert.matches("`nested`", result)
        assert.is_nil(result:match("`child`"))
        assert.is_nil(result:match("`data`"))
    end)

    it("leaves existing documentation in place for either convention", function()
        for _, convention in ipairs({ "tsdoc", "jsdoc" }) do
            local source = "/** Public API. */\nexport type |cursor|A = { a: string }"
            assert.equal(
                source:gsub("|cursor|", ""),
                generate(source, "typescript", {
                    annotation_convention = { typescript = convention },
                })
            )
        end
    end)
end)
