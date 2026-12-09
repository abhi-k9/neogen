-- Decode inline cursor markers in source fixtures before loading the scratch buffer.

local _CURSOR_MARKER = "|cursor|"

local M = {}

---@class Cursor
---    A fixture position passed to nvim_win_set_cursor by the test helper.
---@field [1] number
---    A 1-or-more value indicating the buffer line value.
---@field [2] number
---    A 1-or-more value indicating the buffer column value.

--- Find all lines marked with `"|cursor|"` and return their row / column positions.
---
---@param source string Fixture text containing literal |cursor| markers.
---@return table # A pair containing the cursor list and the source with markers removed.
function M.extract_cursors(source)
  local index = 1
  local count = #source
  local cursors = {}
  local cursor_marker_offset = #_CURSOR_MARKER - 1
  local code = ""

  local current_row = 1
  local current_column = 1

  while index <= count do
    local character = source:sub(index, index)

    if character == "\n" then
      current_row = current_row + 1
      current_column = 1
    else
      current_column = current_column + 1
    end

    if character == "|" then
      if source:sub(index, index + cursor_marker_offset) == _CURSOR_MARKER then
        index = index + cursor_marker_offset
        table.insert(cursors, { current_row, current_column })
      else
        code = code .. character
      end
    else
      code = code .. character
    end

    index = index + 1
  end

  if index <= count then
    -- Preserve any unscanned suffix if the loop exits early.
    local remainder = source:sub(index, #source)
    code = code .. remainder
  end

  return { cursors, code }
end

return M
