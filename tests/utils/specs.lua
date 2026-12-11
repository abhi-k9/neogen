local neogen = require("neogen")

local M = {}

--- Make a docstring for given language and return the `neogen` result.
---@param source string Buffer contents with |cursor| marking each generation site.
---@param filetype string Buffer filetype.
---@param neogen_opts table? Custom Neogen opts passed during generate command.
---@return string # The same source code, after calling neogen.
function M.make_docstring(source, filetype, neogen_opts)
    local lines = vim.split(source, "\n", { plain = true })
    local cursors = {}
    for row, line in ipairs(lines) do
        -- Neovim takes one-based rows and zero-based byte columns. Remove each
        -- marker before locating the next one so earlier markers don't shift it.
        local first, last = line:find("|cursor|", 1, true)
        while first do
            table.insert(cursors, { row, first - 1 })
            line = line:sub(1, first - 1) .. line:sub(last + 1)
            first, last = line:find("|cursor|", first, true)
        end
        lines[row] = line
    end
    assert(#cursors > 0, "Expected at least one |cursor| marker in the fixture")

    local buffer = vim.api.nvim_create_buf(true, true)
    vim.bo[buffer].filetype = filetype
    vim.cmd.buffer(buffer)
    vim.api.nvim_buf_set_lines(buffer, 0, -1, false, lines)

    -- Work upwards so each new docstring leaves the remaining cursor positions intact.
    for index = #cursors, 1, -1 do
        vim.api.nvim_win_set_cursor(0, cursors[index])
        neogen.generate(neogen_opts)
    end

    return table.concat(vim.api.nvim_buf_get_lines(buffer, 0, -1, false), "\n")
end

return M
