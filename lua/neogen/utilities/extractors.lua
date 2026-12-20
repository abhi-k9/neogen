local function node_type(node)
    return node:type()
end

-- Some matches span a complete declaration. Read just the first line when
-- the template only needs its header. Tree-sitter columns are byte offsets.
local function first_line(node)
    local row, col, last_row, last_col = node:range()
    return vim.api.nvim_buf_get_text(0, row, col, row, row == last_row and last_col or -1, {})[1]
end

return {
    -- Preserve the whole expression when rendering a multiline signature inline.
    inline_text = function(node)
        return (vim.treesitter.get_node_text(node, 0):gsub("%s*\n%s*", " "))
    end,

    ---@param data table<string, TSNode[]> Matches grouped by field.
    ---@param opts? table Set type to true to extract node kinds instead of text.
    ---@return table<string, string[]>
    extract_from_matched = function(_, data, opts)
        local extract = opts and opts.type and node_type or first_line
        local result = {}
        for key, matches in pairs(data) do
            result[key] = vim.tbl_map(extract, matches)
        end
        return result
    end,
}
