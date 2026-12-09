local helpers = require("neogen.utilities.helpers")

return {
    --- Extract the content from each node from data
    --- @param _ any self
    --- @param data table a list of k,v values where k is the node_type and v a table of nodes
    --- @param opts? table configurations (supported: type = true will get node's type instead of node's text)
    --- @return table result Lists under the original keys, containing node type names
    --- or the first line of each node's source text.
    extract_from_matched = function(_, data, opts)
        opts = opts or {}
        local result = {}
        for k, v in pairs(data) do
            local get_type = function(node)
                return node:type()
            end
            local get_text = function(node)
                return helpers.get_node_text(node)[1]
            end
            if opts.type then
                result[k] = vim.tbl_map(get_type, v)
            else
                result[k] = vim.tbl_map(get_text, v)
            end
        end
        return result
    end,
}
