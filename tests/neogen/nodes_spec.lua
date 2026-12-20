local nodes = require("neogen.utilities.nodes")
local scratch = require("tests.utils.specs").scratch_buffer

describe("node matching", function()
    it("distinguishes first and all at every depth in source order", function()
        scratch("lua", { "local function choose(a, b) return a, b end" })
        local root = vim.treesitter.get_parser(0):parse()[1]:root()
        local params = root:named_child(0):field("parameters")[1]
        local function names(parent, recursive, retrieve)
            local matched = nodes:matching_nodes_from(parent, {
                { node_type = "identifier", extract = true, recursive = recursive, retrieve = retrieve },
            })
            return require("neogen.utilities.extractors"):extract_from_matched(matched).identifier
        end
        assert.same({ "a" }, names(params, false, "first"))
        assert.same({ "a", "b" }, names(params, false, "all"))
        assert.same({ "choose" }, names(root, true, "first"))
        assert.same({ "choose", "a", "b", "a", "b" }, names(root, true, "all"))
    end)
end)
