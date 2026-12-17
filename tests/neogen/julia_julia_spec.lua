-- The expected docstrings check the rendered signature as well as the argument or field list.

local specs = require("tests.utils.specs")

local function make_julia(source)
    return specs.make_docstring(source, "julia", { annotation_convention = { julia = "julia" } })
end

describe("julia: julia", function()
    describe("func", function()
        it("keeps calls in defaults and comments out of the parameter list", function()
            local result = make_julia([[function |cursor|foo(a=bar(x), # optional
    b::T=convert(y)) where T
end]])
            assert.matches("    foo(a=bar(x), b::T=convert(y))\n", result, 1, true)
            assert.matches("- `a`: [TODO:parameter]", result, 1, true)
            assert.matches("- `b::T`: [TODO:description]", result, 1, true)
            assert.is_nil(result:find("`x`"))
            assert.is_nil(result:find("`y`"))
        end)

        it("handles a generic with no methods, operators and callable objects", function()
            for _, signature in ipairs({ "foo", "+(x, y)", "(f::Functor)(x)" }) do
                local result = make_julia("function |cursor|" .. signature .. " end")
                assert.matches("    " .. signature .. "\n", result, 1, true)
            end
        end)

        it("keeps nested returns out of custom templates", function()
            require("neogen").setup({
                languages = {
                    julia = {
                        template = {
                            annotation_convention = "compact",
                            compact = { { "signature", "%s" }, { "return_statement", "%s" } },
                        },
                    },
                },
            })
            local source = [[function |cursor|outer()
    function inner(x)
        return x
    end
    helper(y) = (return y)
    map(xs) do v
        return v
    end
    return 1
end]]
            local result = specs.make_docstring(source, "julia")
            require("neogen").setup({ snippet_engine = "nvim" })
            assert.matches("^outer%(%)\nreturn 1\nfunction outer", result)
        end)

        it("works with an empty function", function()
            local source = [[
function foo() |cursor|end
        ]]

            local expected = [[
"""
    foo()

[TODO:description]

"""
function foo() end
        ]]

            local result = make_julia(source)

            assert.equal(expected, result)
        end)

        it("works with arguments", function()
            local source = [[
function foo(a, b)
|cursor|
end
        ]]

            local expected = [[
"""
    foo(a, b)

[TODO:description]

# Arguments
- `a`: [TODO:parameter]
- `b`: [TODO:parameter]
"""
function foo(a, b)

end
        ]]

            local result = make_julia(source)

            assert.equal(expected, result)
        end)

        it("works with arguments in a new line", function()
            local source = [[
function foo(
    a, b
    )
|cursor|
end
        ]]

            local expected = [[
"""
    foo(a, b)

[TODO:description]

# Arguments
- `a`: [TODO:parameter]
- `b`: [TODO:parameter]
"""
function foo(
    a, b
    )

end
        ]]

            local result = make_julia(source)

            assert.equal(expected, result)
        end)

        it("works with typed arguments", function()
            local source = [[
function foo(a::Int, b::Float64)
|cursor|
end
        ]]

            local expected = [[
"""
    foo(a::Int, b::Float64)

[TODO:description]

# Arguments
- `a::Int`: [TODO:description]
- `b::Float64`: [TODO:description]
"""
function foo(a::Int, b::Float64)

end
        ]]

            local result = make_julia(source)

            assert.equal(expected, result)
        end)

        it("works with typed and untyped arguments", function()
            local source = [[
function foo(a::Int, b)
|cursor|
end
        ]]

            local expected = [[
"""
    foo(a::Int, b)

[TODO:description]

# Arguments
- `a::Int`: [TODO:description]
- `b`: [TODO:parameter]
"""
function foo(a::Int, b)

end
        ]]

            local result = make_julia(source)

            assert.equal(expected, result)
        end)

        it("works with splat arguments", function()
            local source = [[
function foo(x..., b)
|cursor|
end
        ]]

            local expected = [[
"""
    foo(x..., b)

[TODO:description]

# Arguments
- `b`: [TODO:parameter]
- `x`: [TODO:parameter]
"""
function foo(x..., b)

end
        ]]

            local result = make_julia(source)

            assert.equal(expected, result)
        end)

        it("documents the optional argument when its default is an identifier", function()
            local source = [[
function foo(a, b=default_b)
|cursor|
end
        ]]

            local expected = [[
"""
    foo(a, b=default_b)

[TODO:description]

# Arguments
- `a`: [TODO:parameter]
- `b`: [TODO:parameter]
"""
function foo(a, b=default_b)

end
        ]]

            local result = make_julia(source)

            assert.equal(expected, result)
        end)

        it("works when extinding a methods (e.g. from Base)", function()
            local source = [[
function Base.foo(a, b)
|cursor|
end
        ]]

            local expected = [[
"""
    Base.foo(a, b)

[TODO:description]

# Arguments
- `a`: [TODO:parameter]
- `b`: [TODO:parameter]
"""
function Base.foo(a, b)

end
        ]]

            local result = make_julia(source)

            assert.equal(expected, result)
        end)
    end)

    describe("class", function()
        it("works with an empty struct", function()
            local source = [[
struct Foo |cursor|end
        ]]

            local expected = [[
"""
    Foo

[TODO:description]

"""
struct Foo end
        ]]

            local result = make_julia(source)

            assert.equal(expected, result)
        end)

        it("works with a struct with typed fields", function()
            local source = [[
struct Foo
    a::Int|cursor|
    b::Float64
end
        ]]

            local expected = [[
"""
    Foo

[TODO:description]

# Fields
- `a::Int`: [TODO:description]
- `b::Float64`: [TODO:description]
"""
struct Foo
    a::Int
    b::Float64
end
        ]]

            local result = make_julia(source)

            assert.equal(expected, result)
        end)

        it("works with a parametric struct with typed fields", function()
            local source = [[
struct Foo{T}
    a::Vector{T}|cursor|
    b::Float64
end
        ]]

            local expected = [[
"""
    Foo{T}

[TODO:description]

# Fields
- `a::Vector{T}`: [TODO:description]
- `b::Float64`: [TODO:description]
"""
struct Foo{T}
    a::Vector{T}
    b::Float64
end
        ]]

            local result = make_julia(source)

            assert.equal(expected, result)
        end)
    end)
end)

-- vim: set shiftwidth=4:
