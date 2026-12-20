return {
    -- A blank line separates an earlier block from this declaration.
    preceding_sibling = function(_, declaration)
        local previous = declaration:prev_named_sibling()
        if previous then
            -- Some grammars include the newline in a comment. Tree-sitter
            -- reports an exclusive end at column zero on the following row.
            local first_row, _, last_row, last_col = previous:range()
            if last_col == 0 and last_row > first_row then
                last_row = last_row - 1
            end
            if last_row + 1 == declaration:start() then
                return previous
            end
        end
    end,

    has_doc_comment = function(self, declaration, doxygen)
        local previous = self:preceding_sibling(declaration)
        if previous and previous:type() == "documentation_comment" then
            return true
        end
        if previous and (previous:type() == "comment" or previous:type() == "multiline_comment") then
            local comment = vim.treesitter.get_node_text(previous, 0)
            return vim.startswith(comment, "/**")
                or (doxygen and (vim.startswith(comment, "///") or comment:match("^/[*/]!")))
        end
    end,

    --- Find one value-bearing return owned by this declaration. Query only
    --- return operands so bare exits do not count. A callback or local method
    --- between the operand and the declaration owns its own returns.
    ---@param declaration TSNode
    ---@param lang string Parser language
    ---@param scopes table<string, boolean|fun(node: TSNode): boolean> Nested scope boundaries
    ---@param statement_type? string Grammar name for the return statement
    ---@return TSNode?
    first_value_return = function(_, declaration, lang, scopes, statement_type)
        local body = declaration:field("body")[1]
        if not body then
            return
        end
        local query = vim.treesitter.query.parse(lang, "(" .. (statement_type or "return_statement") .. " (_) @value)")
        for _, value in query:iter_captures(body, 0) do
            if not value:extra() then
                local statement = value:parent()
                local owner = statement:parent()
                while owner and owner ~= body do
                    local boundary = scopes[owner:type()]
                    if boundary == true or (boundary and boundary(owner)) then
                        break
                    end
                    owner = owner:parent()
                end
                if owner == body then
                    return statement
                end
            end
        end
    end,

    --- Get a list of child nodes that match the provided node name
    --- @param _ any
    --- @param parent TSNode the parent's node
    --- @param node_type? string Node names separated by "|". Omit to select all named children.
    --- @param first? boolean Stop after the first matching child.
    --- @return table a table of nodes that matched the name
    matching_child_nodes = function(_, parent, node_type, first)
        local results = {}
        local types = node_type and vim.split(node_type, "|", { plain = true })
        for child in parent:iter_children() do
            if (types and vim.tbl_contains(types, child:type())) or (not types and child:named()) then
                table.insert(results, child)
                if first then
                    break
                end
            end
        end

        return results
    end,

    --- Collect matching named descendants in a shared list during a depth-first walk.
    --- @param parent TSNode
    --- @param node_name string
    --- @param opts table
    ---   - opts.first (bool): stop the traversal after the first match.
    --- @return table
    recursive_find = function(_, parent, node_name, opts)
        opts = opts or {}
        local results = opts.results or {}

        local function visit(node)
            for child in node:iter_children() do
                if child:named() and child:type() == node_name then
                    table.insert(results, child)
                    if opts.first then
                        return true
                    end
                end
                if child:child_count() > 0 and visit(child) then
                    return true
                end
            end
        end
        visit(parent)
        return results
    end,

    --- Apply a language configuration's matching rules to a declaration.
    --- @param parent TSNode the parent node
    --- @param tree table a nested table : { retrieve = "all|first", node_type = node_name, subtree = tree, recursive = true }
    --- Leaf rules collect TSNodes under the rule's "as" alias or node_type (default "_").
    --- Nested rules share the result table, so different paths can feed one template item.
    --- Optional: you can specify position = number instead of retrieve, and it will fetch the child node at position number
    --- @param result? table the table of results
    --- @return table result a table of k,v where k are node_types and v all matched nodes
    matching_nodes_from = function(self, parent, tree, result)
        result = result or {}

        for _, subtree in pairs(tree) do
            assert(
                not subtree.retrieve or vim.tbl_contains({ "all", "first" }, subtree.retrieve),
                "Supported nodes matching: all|first"
            )

            local matched
            if subtree.recursive then
                local first = subtree.retrieve == "first"
                matched = self:recursive_find(parent, subtree.node_type, { first = first })
            else
                matched = self:matching_child_nodes(parent, subtree.node_type, subtree.retrieve == "first")
                -- Position is one-based within the filtered direct children.
                if not subtree.retrieve then
                    assert(type(subtree.position) == "number", "please require position if retrieve is nil")
                    matched = { matched[subtree.position] }
                end
            end

            for _, child in ipairs(matched) do
                if subtree.extract then
                    local name = subtree.as or subtree.node_type or "_"
                    if not result[name] then
                        result[name] = {}
                    end
                    table.insert(result[name], child)
                else
                    self:matching_nodes_from(child, subtree.subtree, result)
                end
            end
        end
        return result
    end,
}
