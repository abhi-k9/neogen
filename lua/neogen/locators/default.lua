---@class Neogen.node_info
---@field current TSNode the current node from cursor
---@field root? TSNode the root node
---@field annotation_type? string Requested command type, or "any" for automatic selection.

--- Select the nearest matching declaration, starting at the cursor. An empty
--- cursor node can still resolve to the root for a file annotation.
---@param node_info Neogen.node_info Cursor node and optional root for file annotations.
---@param nodes_to_match string[] Tree-sitter node type names allowed by the language.
---@return TSNode? node one of the nodes to match directly above the given node
return function(node_info, nodes_to_match)
    if not node_info.current then
        if node_info.root and vim.tbl_contains(nodes_to_match, node_info.root:type()) then
            return node_info.root
        end

        return
    end

    while node_info.current and not vim.tbl_contains(nodes_to_match, node_info.current:type()) do
        node_info.current = node_info.current:parent()
    end

    return node_info.current
end
