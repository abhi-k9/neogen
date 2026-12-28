local notify = require("neogen.utilities.helpers").notify
local config = require("neogen.config")
local granulator = require("neogen.granulator")

local mark = require("neogen.mark")
local nodes = require("neogen.utilities.nodes")
local default_locator = require("neogen.locators.default")
local snippet = require("neogen.snippet")
-- A pair of NULs delimits a jump. A missing record field carries its key
-- between them so it keeps its own placeholder wherever %s renders it.
local JUMP_MARKER = "\0\0"
local ANY_TYPE = "any"

-- Templates identify the extracted item. Users configure placeholder text by role.
local i = require("neogen.types.template").item
local placeholder_roles = {
    [i.Tparam] = "tparam",
    [i.Parameter] = "parameter",
    [i.Return] = "return",
    [i.Yield] = "yield",
    [i.ReturnTypeHint] = "return",
    [i.ReturnAnonym] = "return",
    [i.ClassName] = "class",
    [i.Throw] = "throw",
    [i.Vararg] = "varargs",
    [i.Type] = "type",
    [i.ClassAttribute] = "attribute",
    [i.HasParameter] = "parameter",
    [i.HasReturn] = "return",
    [i.HasThrow] = "throw",
    [i.HasYield] = "yield",
    [i.ArbitraryArgs] = "args",
    [i.Kwargs] = "kwargs",
}

local function todo_text(item)
    local todo = config.get().placeholders_text
    return todo[placeholder_roles[item]] or todo.description
end

-- Resolve both the declaration and the annotation type that selects its extraction rules.
local function get_parent_node(filetype, node_type, language)
    local parser, err = vim.treesitter.get_parser(0, vim.treesitter.language.get_lang(filetype))
    if not parser then
        notify(err, vim.log.levels.WARN)
        return
    end
    local trees = parser:parse()
    if not trees or not trees[1] then
        notify("No syntax tree available for " .. filetype, vim.log.levels.WARN)
        return
    end
    local tree = trees[1]:root()
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    local current_node = parser:named_node_for_range({ row - 1, col, row - 1, col }, { ignore_injections = false })
    local locator = language.locator or default_locator

    -- Locators receive both the node under the cursor and the host tree root.
    local function get_node(type)
        return locator({
            root = tree,
            current = current_node,
            annotation_type = node_type,
        }, type)
    end

    if node_type ~= ANY_TYPE then
        return get_node(language.parent[node_type]), node_type
    end

    -- An unqualified :Neogen needs every candidate and its annotation type.
    -- Build these from the current rules because setup() can replace a language.
    local candidates, annotation_types = {}, {}
    for annotation, names in pairs(language.parent) do
        for _, name in ipairs(names) do
            table.insert(candidates, name)
            annotation_types[name] = annotation
        end
    end
    -- A declaration can support several commands, e.g. a variable may hold a
    -- function. Let the locator disambiguate it for an unqualified :Neogen.
    local target, preferred = get_node(candidates)
    if target then
        if preferred and vim.tbl_contains(language.parent[preferred] or {}, target:type()) then
            return target, preferred
        end
        return target, annotation_types[target:type()]
    end
end

--- Generates the prefix according to `template` options.
--- Preserve the indentation up to the target node's byte column.
local function prefix_generator(template, row, col)
    local line = vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1] or ""
    local prefix = line:sub(1, col):gsub("[^ \t]", " ")
    if #prefix < col then
        prefix = prefix .. (" "):rep(col - #prefix)
    end

    -- Do not append the comment string if not wanted
    if template.use_default_comment ~= false then
        prefix = prefix .. vim.trim(vim.bo.commentstring:format(""))
    end
    return prefix
end

local function get_place_pos(parent, position, append, typ)
    local row, col
    -- You can use a custom position placement
    if type(position) == "function" then
        row, col = position(parent, typ)
    end

    -- With no custom position, file headers start at the top and other annotations
    -- inherit the start of the declaration.
    if not row and not col then
        if typ == "file" then
            row, col = 0, 0
        else
            row, col = vim.treesitter.get_node_range(parent)
        end
    end

    -- Languages with in-body annotations can anchor them at a child such as a block.
    append = append or {}

    if append.position == "after" and not vim.tbl_contains(append.disabled or {}, typ) then
        local child_node = nodes:matching_child_nodes(parent, append.child_name)[1]
        if not child_node and append.fallback then
            child_node = nodes:matching_child_nodes(parent, append.fallback)[1]
        end
        if child_node then
            row, col = child_node:range()
        end
    end

    return row, col
end

-- Reserve NUL for jump targets before formatting. Values inserted by %s or
-- %d can then contain literal "$1" without being parsed as template syntax.
local function prepare_format(format, jumps)
    local fallback = jumps and JUMP_MARKER or "%1"
    local result = format:gsub("%$1|([%w_]*)", fallback)
    return (result:gsub("%$1", jumps and JUMP_MARKER or ""))
end

--- Render the template and record jump targets in the final buffer coordinates.
---@return integer row Zero-based insertion row.
---@return string[] lines Indented, marker-free text.
---@return table[] marks Jump targets in template order.
local function generate_content(parent, data, template, required_type, convention)
    local row, col = get_place_pos(parent, template.position, template.append, required_type)
    local prefix = prefix_generator(template, row, col)
    local jumps = config.get().input_after_comment
    local no_data = vim.tbl_isempty(data)
    local lines, marks = {}, {}

    local function append(line, role)
        if line ~= "" then
            line = prefix .. line
        end
        if not line:find("\0", 1, true) then
            lines[#lines + 1] = line
            return
        end
        local removed = 0
        lines[#lines + 1] = line:gsub("()%z(.-)%z", function(offset, field)
            table.insert(marks, {
                row = row + #lines,
                col = offset - 1 - removed,
                text = todo_text(field ~= "" and field or role),
            })
            -- The first marker uses the item's role. The rest describe the item.
            role = nil
            removed = removed + #field + 2
            return ""
        end)
    end

    local function render_items(key, format, opts, items)
        for _, heading in ipairs(opts.before_first_item or {}) do
            append(prepare_format(heading, jumps))
        end
        local after = opts.after_each and prepare_format(opts.after_each, jumps)
        for _, item in ipairs(items) do
            if type(key) == "table" then
                -- Multi-field rows use the first value of each named field.
                local args = {}
                for _, field in ipairs(key) do
                    local value = item[field] and item[field][1]
                    if value == nil then
                        value = jumps and ("\0" .. field .. "\0") or ""
                    end
                    table.insert(args, value)
                end
                append(format:format(unpack(args)))
                if after then
                    append(after:format(unpack(args)))
                end
            else
                append(format:format(item), key)
                if after then
                    append(after:format(item))
                end
            end
        end
    end

    for _, entry in ipairs(template[convention]) do
        local key, format, opts = unpack(entry)
        opts = opts or {}
        if type(opts.type) ~= "table" or vim.tbl_contains(opts.type, required_type) then
            if key == nil then
                if (opts.no_results or false) == no_data then
                    append(prepare_format(format, jumps))
                end
            else
                local source = type(key) == "table" and opts.required or key
                local items = data[source]
                if type(items) == "table" and #items > 0 then
                    render_items(key, prepare_format(format, jumps), opts, items)
                end
            end
        end
    end

    return row, lines, marks
end

-- Locate and inspect the syntax tree before touching the buffer or snippet
-- session. An incompatible parser can fail while parsing or compiling a query.
local function extract(filetype, node_type, language)
    local parent, selected = get_parent_node(filetype, node_type, language)
    if parent and language.data[selected] then
        return parent, selected, granulator(parent, language.data[selected])
    end
end

return setmetatable({}, {
    __call = function(_, filetype, node_type, return_snippet, annotation_convention)
        if filetype == "" then
            notify("No filetype detected", vim.log.levels.WARN)
            return
        end
        if not return_snippet and not vim.bo.modifiable then
            notify("Cannot insert an annotation in a nonmodifiable buffer", vim.log.levels.WARN)
            return
        end
        local conf = config.get()
        local language = config.language(filetype)
        if not language or type(language.parent) ~= "table" or type(language.data) ~= "table" then
            notify("Language " .. filetype .. " not supported.", vim.log.levels.WARN)
            return
        end
        node_type = (type(node_type) ~= "string" or node_type == "") and ANY_TYPE or node_type -- Default type

        local template = language.template
        if type(template) ~= "table" or not template.annotation_convention then
            notify("Language " .. filetype .. " does not support any annotation convention", vim.log.levels.WARN)
            return
        end

        local convention = (annotation_convention or {})[filetype] or template.annotation_convention
        if type(template[convention]) ~= "table" then
            notify(
                ("Annotation convention %s not supported for language %s"):format(convention, filetype),
                vim.log.levels.WARN
            )
            return
        end

        if node_type ~= ANY_TYPE then
            if not language.parent[node_type] or not language.data[node_type] then
                notify("Type `" .. node_type .. "` not supported", vim.log.levels.WARN)
                return
            end
        end

        local ok, parent_node, selected_type, data = pcall(extract, filetype, node_type, language)
        if not ok then
            notify(
                ("Cannot inspect %s. Check the Tree-sitter parser and extraction rules. %s"):format(
                    filetype,
                    tostring(parent_node)
                ),
                vim.log.levels.WARN
            )
            return
        end
        if not data then
            return
        end

        local row, content, marks_pos = generate_content(parent_node, data, template, selected_type, convention)
        if #content == 0 then
            return
        end

        local snippet_engine = conf.snippet_engine
        if return_snippet or snippet_engine then
            local pos = { row, 0 }
            local lines = snippet.to_snippet(content, marks_pos, pos)
            if return_snippet then
                return lines, row
            end

            local expand = snippet.engines[snippet_engine]
            if not expand then
                notify(string.format("Snippet engine '%s' not supported", snippet_engine), vim.log.levels.ERROR)
                return
            end
            expand(lines, pos)
            return
        end

        -- Without a snippet engine, Neogen tracks its own jump targets.
        vim.api.nvim_buf_set_lines(0, row, row, true, content)
        mark:start(marks_pos, row, content)
    end,
})
