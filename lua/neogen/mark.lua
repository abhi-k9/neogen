-- The default engine owns one jump session. Snippet adapters manage their own.
local api = vim.api
local ns = api.nvim_create_namespace("neogen")
local mark = {}

function mark:stop()
    if self.bufnr and api.nvim_buf_is_loaded(self.bufnr) then
        api.nvim_buf_clear_namespace(self.bufnr, ns, 0, -1)
    end
    self.bufnr, self.winid, self.index = nil, nil, nil
    self.ids, self.range_id, self.last_cursor_id = nil, nil, nil
end

-- The declaration and the jump positions move as the user edits the comment.
-- Leaving either end of the list returns to the original cursor.
local function move_to(self, id)
    local pos = api.nvim_buf_get_extmark_by_id(self.bufnr, ns, id, {})
    if not pos[1] then
        self:stop()
        return
    end
    api.nvim_win_set_cursor(self.winid, { pos[1] + 1, pos[2] })
end

---@param marks table[] Jump positions in template order, in bytes.
---@param row number First inserted row, zero-based.
---@param lines string[] Inserted annotation.
function mark:start(marks, row, lines)
    self:stop()
    if #marks == 0 then
        return
    end
    self.bufnr = api.nvim_get_current_buf()
    self.winid = api.nvim_get_current_win()
    local cursor = api.nvim_win_get_cursor(self.winid)
    self.last_cursor_id = api.nvim_buf_set_extmark(self.bufnr, ns, cursor[1] - 1, cursor[2], {})
    self.ids = {}
    for index, pos in ipairs(marks) do
        self.ids[index] = api.nvim_buf_set_extmark(self.bufnr, ns, pos.row, pos.col, {})
    end
    -- Include typing at both edges. Undoing the entire insertion ends the session.
    self.range_id = api.nvim_buf_set_extmark(self.bufnr, ns, row, 0, {
        end_row = row + #lines - 1,
        end_col = #lines[#lines],
        right_gravity = false,
        end_right_gravity = true,
        invalidate = true,
        undo_restore = false,
    })
    self.index = 1
    vim.cmd("startinsert")
    move_to(self, self.ids[1])
end

-- Never pull the cursor back into a comment after a buffer or window change,
-- manual movement, undo, or deletion of the range by another integration.
function mark:jumpable()
    if not self.bufnr then
        return false
    end
    if self.bufnr == api.nvim_get_current_buf() and self.winid == api.nvim_get_current_win() then
        local range = api.nvim_buf_get_extmark_by_id(self.bufnr, ns, self.range_id, { details = true })
        local last = range[3]
        if last and not last.invalid then
            local cursor = api.nvim_win_get_cursor(self.winid)
            local row, col = cursor[1] - 1, cursor[2]
            if
                (row > range[1] or row == range[1] and col >= range[2])
                and (row < last.end_row or row == last.end_row and col <= last.end_col)
            then
                return true
            end
        end
    end
    self:stop()
    return false
end

function mark:jump(reverse)
    if not self:jumpable() then
        return
    end
    self.index = self.index + (reverse and -1 or 1)
    local target = self.ids[self.index]
    if target then
        move_to(self, target)
    else
        move_to(self, self.last_cursor_id)
        self:stop()
    end
end

return mark
