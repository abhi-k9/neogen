---
--- Each filetype selects a default annotation convention and can supply
--- alternative templates and a placement callback.
---@type neogen.TemplateConfig
---
--- Default values:
---@tag neogen-template-configuration
---@signature
---@toc_entry Configurations for the template table
---@eval return MiniDoc.afterlines_to_code(MiniDoc.current.eval_section)
local neogen_template = {
    annotation_convention = nil,
    use_default_comment = false,
}
--- # neogen.TemplateConfig~
---
---@class neogen.TemplateConfig
---@field annotation_convention string Name of the default template.
---@field use_default_comment boolean Prepend the buffer's comment prefix.
---@field append? neogen.TemplateConfig.Append Child-based placement options.
---@field position? fun(node: TSNode, kind: string): integer?,integer? Return nil to use the default placement.
---
---@class neogen.TemplateConfig.Append
---@field child_name string Child node to use as the insertion point.
---@field fallback? string Alternative child when the first one is absent.
---@field position string Set to `"after"` to insert at the start of the selected child.
---@field disabled? string[] Annotation types that use standard placement.
---
--- For example, Python uses the start of the definition's body for docstrings.
--- A position callback returns the zero-based insertion row and indentation column.
--- >
---  position = function(node, kind)
---      if kind == "func" or kind == "class" then
---          local body = node:field("body")[1]
---          if body then return body:start() end
---      end
---  end
--- <

--- Updates a template configuration
---@signature <template_obj>:config(tbl)
---@param tbl neogen.TemplateConfig Override the template with provided config
---@tag neogen-template-api.config()
---@private
neogen_template.config = function(self, tbl)
    self = vim.tbl_extend("force", self, tbl)
    return self
end

--- Add an annotation convention to the template
---@signature <template_obj>:add_annotation(name)
---@param name string The name of the annotation convention
---@tag neogen-template-api.add_annotation()
---@private
neogen_template.add_annotation = function(self, name)
    local ok, _t = pcall(require, "neogen.templates." .. name)

    if not ok then
        return
    end

    self[name] = _t
    return self
end

--- Add an annotation convention to the template and make it the default
---@signature <template_obj>:add_default_annotation(name)
---@param name string The name of the annotation convention
---@tag neogen-template-api.add_default_annotation()
---@private
neogen_template.add_default_annotation = function(self, name)
    -- Start a separate configuration when a language extends the shared defaults.
    if self == neogen_template then
        self = self:config({})
    end
    self.annotation_convention = name
    self = self:add_annotation(name)
    return self
end

--- Add a custom annotation convention to the template
---@param name string The name of the annotation convention
---@param annotation table The annotation template (see |neogen-annotation|)
---@param default? boolean Marks the annotation as default one
---@tag neogen-template-api.add_custom_annotation()
---@private
neogen_template.add_custom_annotation = function(self, name, annotation, default)
    if default == true then
        self.annotation_convention = name
    end

    self[name] = annotation
    return self
end

---
--- A convention is an ordered list of rows. Each row contains an extraction
--- key, a format string, and an optional table of rendering options.
--- >
---  local item = require("neogen.types.template").item
---  local compact = {
---      { nil, "- $1", { no_results = true } },
---      { nil, "- $1" },
---      { item.Parameter, "-@param %s $1|any" },
---  }
---  require("neogen").setup({
---      languages = {
---          lua = {
---              template = { annotation_convention = "compact", compact = compact },
---          },
---      },
---  })
--- <
--- A nil key supplies a literal line. The first row above applies when the
--- extractor has no data, the second when it has data. The third row repeats
--- for every parameter. Lua adds the comment prefix before each nonempty line.
---
--- In a format string, `%s` inserts a value and `$1` creates a jump target.
--- With `input_after_comment = false`, `$1|any` inserts the fallback word `any`.
--- Values are substituted after marker processing, so a dollar sign in an
--- extracted name stays literal.
---
--- For records with several fields, use a list of keys and specify the source
--- list with `required`. The following row pairs each name with its type.
--- >
---  { { item.Parameter, item.Type }, "%s : %s", {
---      required = item.Tparam,
---      before_first_item = { "Parameters", "----------" },
---      after_each = "    $1",
---  } }
--- <
--- Each missing field gets its own placeholder from `placeholders_text`.
--- For example, a missing `item.Type` uses `type` even when a description
--- precedes it. See `lua/neogen/templates/` for the bundled conventions.
---@tag neogen-annotation
---@toc_entry How to create/customize an annotation

--- # neogen.AnnotationLine~
---
---@class neogen.AnnotationLine.Opts
---@field no_results? boolean Render this literal row when extraction returns an empty table.
---@field type? string[] Limit the row to the listed annotation types.
---@field before_first_item? string[] Insert these lines once before a nonempty list.
---@field after_each? string Render an additional line after each item.
---@field required? string Name of the list of records used by a multi-field row.

return neogen_template
