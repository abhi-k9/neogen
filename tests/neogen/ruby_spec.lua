local specs = require("tests.utils.specs")

local function document(source, convention)
    return specs.make_docstring(source, "ruby", {
        type = "func",
        annotation_convention = { ruby = convention or "yard" },
    })
end

describe("Ruby signatures", function()
    it("orders named parameters and ignores their default expressions", function()
        local doc = document("def self.|cursor|read(x, y, z=other, *xs, key: fallback, **opts, &block)\nend")
        local names = {}
        for name in doc:gmatch("@param (%w+)") do
            table.insert(names, name)
        end
        assert.same({ "x", "y", "z", "xs", "key", "opts", "block" }, names)
    end)

    it("counts explicit returns once across branches and ordinary blocks", function()
        local doc = document([[def |cursor|find(xs)
  xs.each { |x| return x if x }
  return nil
end]])
        assert.equal(1, select(2, doc:gsub("@return ", "")))
        assert.matches("# Returns ", document("def |cursor|find(xs)\n xs.each { |x| return x }\nend", "tomdoc"))
    end)

    it("skips bare returns and values from nested methods and lambdas", function()
        local doc = document([[def |cursor|run
  def inner
    return 2
  end
  callback = -> { return 3 }
  handler = lambda do
    return 4
  end
  return
end]])
        assert.is_nil(doc:match("@return"))
    end)

    it("uses the same RDoc header with or without parameters", function()
        assert.matches("^##\n", document("def |cursor|run\nend", "rdoc"))
        assert.matches("^##\n", document("def |cursor|run(x)\nend", "rdoc"))
    end)
end)
