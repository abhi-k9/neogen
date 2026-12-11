local config = require("neogen.config")
return {
    notify = function(msg, log_level)
        vim.notify(msg, log_level, { title = "Neogen" })
    end,

    --- Generates a list of possible types in the current language
    ---@private
    match_commands = function()
        if vim.bo.filetype == "" then
            return {}
        end

        local language = config.get().languages[vim.bo.filetype]

        if not language or not language.parent then
            return {}
        end

        return vim.tbl_keys(language.parent)
    end,

    --- Gets the text from the node
    ---@private
    ---@param node TSNode node to fetch text from
    ---@param bufnr? number originated buffer number. Defaults to 0
    ---@return table newline separated list of text
    get_node_text = function(node, bufnr)
        return vim.split(vim.treesitter.get_node_text(node, bufnr or 0), "\n")
    end,
}
