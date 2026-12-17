local neogen = require("neogen")
local specs = require("tests.utils.specs")

-- A preview must use exactly the same declaration as insertion, without
-- changing the buffer or moving the cursor to the start of the declaration.
local function preview(source, at, opts)
    local lines = vim.split(source, "\n", { plain = true })
    specs.scratch_buffer("lua", lines)
    local pos
    for row, line in ipairs(lines) do
        local col = line:find(at, 1, true)
        if col then
            pos = { row, col - 1 }
            break
        end
    end
    assert.is_not_nil(pos)
    vim.api.nvim_win_set_cursor(0, pos)
    local output, row = neogen.generate(vim.tbl_extend("force", { return_snippet = true }, opts or {}))
    assert.same(lines, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    assert.same(pos, vim.api.nvim_win_get_cursor(0))
    return output, row
end

local function signature(name)
    return {
        "--- ${1:[TODO:description]}",
        "---@param " .. name .. " ${2:[TODO:parameter]}",
        "---@return ${3:[TODO:return]}",
    }
end

describe("Lua function declarations", function()
    it("emits one return for all value paths, including early exits and loops", function()
        for _, body in ipairs({
            "if x then return 1 else return 2 end",
            "if x then return nil end",
            "if x then return end return x",
            "while x do if x.ok then return x, true end end",
            "repeat do return x end until x",
            "for _, item in ipairs(x) do return item end",
        }) do
            local lines = preview("local function foo(x) " .. body .. " end", "foo")
            assert.same(signature("x"), lines)
        end
    end)

    it("does not promote bare exits, local helpers or callbacks to the outer signature", function()
        local source = [[local outer = function(x)
    local function inner(a) return a end
    local other = function(b) return b end
    visit(x, function(c) return c end)
    if x then return end
    return;
end]]
        local lines = preview(source, "outer")
        assert.same({ "--- ${1:[TODO:description]}", "---@param x ${2:[TODO:parameter]}" }, lines)
        assert.same({ "--- ${1:[TODO:description]}" }, (preview("local function stop() return end", "stop")))
        assert.is_nil((preview(source, "function(c)")))
    end)

    it("pairs each target and value by position for local and ordinary assignments", function()
        for _, prefix in ipairs({ "local ", "" }) do
            local source = prefix .. "x,y = function(aa) return aa end, function(bb) return bb end"
            for _, at in ipairs({ "x,", "function(aa)", "return aa" }) do
                assert.same(signature("aa"), (preview(source, at)))
            end
            for _, at in ipairs({ "y =", "function(bb)", "return bb" }) do
                assert.same(signature("bb"), (preview(source, at, { type = "func" })))
            end
        end
    end)

    it("skips ambiguous or unbound functions in both preview and insertion", function()
        local source = "local x,y = function(a) end, function(b) end"
        for _, at in ipairs({ "local", ",", "=" }) do
            assert.is_nil((preview(source, at)))
            neogen.generate()
            assert.same({ source }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
        end
        assert.is_nil((preview("local x = wrap(function(a) return a end)", "function(a)")))
        assert.is_nil((preview("x = 1, function(a) end", "function(a)")))
    end)

    it("uses the assigned value even with attributes, parenthesized expressions and comments", function()
        local source = [[local count <const>, read = 1,
    -- Keep this binding separate.
    (function(input)
        if input then return input end
    end)]]
        for _, at in ipairs({ "read", "input" }) do
            local lines, row = preview(source, at)
            assert.equal(0, row)
            assert.same(signature("input"), lines)
        end
    end)

    it("preserves tab indentation, method parameters, varargs and jump order", function()
        local lines, row = preview(
            [[do
	function Api:fetch(
		name,
		count,
		...
	)
		if name then return count end
	end
end]],
            "count,"
        )
        assert.equal(1, row)
        assert.same({
            "\t--- ${1:[TODO:description]}",
            "\t---@param name ${2:[TODO:parameter]}",
            "\t---@param count ${3:[TODO:parameter]}",
            "\t---@vararg ${4:[TODO:varargs]}",
            "\t---@return ${5:[TODO:return]}",
        }, lines)
    end)

    it("anchors an assigned table method to its field and respects LDoc", function()
        local result = specs.make_docstring(
            [[local M = {
    read = function(|cursor|path)
        if path then return path end
    end,
}]],
            "lua",
            { annotation_convention = { lua = "ldoc" } }
        )
        assert.matches("^local M = {\n    %-%-%- %[TODO:description%]", result)
        assert.matches("@tparam .- path ", result)
        assert.matches("@treturn .-\n    read = function", result)
    end)

    it("leaves an attached annotation intact on a repeated request", function()
        local source = [[--- Keep this summary.
---@param x string
---@return string
local function f(x) return x end]]
        assert.is_nil((preview(source, "f(x)")))
        neogen.generate()
        assert.equal(source, table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"))
    end)
end)
