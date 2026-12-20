local neogen = require("neogen")
local scratch_buffer = require("tests.utils.specs").scratch_buffer
local api = vim.api
local ns = api.nvim_get_namespaces().neogen

describe("default jump session", function()
    local buf
    before_each(function()
        neogen.setup({})
        buf = scratch_buffer("lua", { "local function example(x) return x end" })
        api.nvim_win_set_cursor(0, { 1, 6 })
        neogen.generate()
        assert.is_true(neogen.jumpable())
    end)

    after_each(function()
        vim.cmd.stopinsert()
        neogen.setup({})
    end)

    it("tracks edits and restores the original cursor past either boundary", function()
        api.nvim_buf_set_text(buf, 0, 4, 0, 4, { "Read", "a value" })
        neogen.jump_next()
        assert.equal(3, api.nvim_win_get_cursor(0)[1])
        neogen.jump_prev()
        assert.equal(2, api.nvim_win_get_cursor(0)[1])
        neogen.jump_prev()
        assert.same({ 5, 6 }, api.nvim_win_get_cursor(0))
        assert.is_false(neogen.jumpable())
        assert.same({}, api.nvim_buf_get_extmarks(buf, ns, 0, -1, {}))
    end)

    it("leaves the cursor in place if the namespace disappears", function()
        local pos = api.nvim_win_get_cursor(0)
        api.nvim_buf_clear_namespace(buf, ns, 0, -1)
        assert.is_false(neogen.jumpable())
        neogen.jump_next()
        assert.same(pos, api.nvim_win_get_cursor(0))
    end)

    it("cancels a jump to a deleted target", function()
        for _, pos in ipairs(api.nvim_buf_get_extmarks(buf, ns, { 1, 0 }, { 1, -1 }, {})) do
            api.nvim_buf_del_extmark(buf, ns, pos[1])
        end
        neogen.jump_next()
        assert.is_false(neogen.jumpable())
    end)

    it("does not jump back after the annotation is deleted", function()
        api.nvim_buf_set_lines(buf, 0, 3, false, {})
        assert.is_false(neogen.jumpable())
    end)

    it("ends when a new window shows the same buffer", function()
        vim.cmd.split()
        local active = neogen.jumpable()
        vim.cmd.close()
        assert.is_false(active)
        assert.is_false(neogen.jumpable())
    end)

    it("survives a wiped buffer", function()
        api.nvim_buf_delete(buf, { force = true })
        assert.is_false(neogen.jumpable())
    end)
end)
