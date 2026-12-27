local neogen = require("neogen")
local scratch = require("tests.utils.specs").scratch_buffer

-- Standalone Plenary processes do not load a parser manager's filetype aliases.
vim.treesitter.language.register("c_sharp", "cs")

local function preview(ft, lines, row, convention)
    scratch(ft, lines)
    vim.api.nvim_win_set_cursor(0, { row, 4 })
    local result = neogen.generate({ return_snippet = true, annotation_convention = { [ft] = convention } })
    return result and table.concat(result, "\n")
end

describe("C# declaration fields", function()
    local function member(line, convention)
        return preview("cs", { "class C {", "    " .. line, "}" }, 2, convention)
    end

    it("skips modifiers and types, and drops return tags on constructors and void methods", function()
        local doc = member("public void F<T>(ref T item, params int[] rest) {}")
        assert.matches("@tparam T ", doc)
        assert.matches("@param item ", doc)
        assert.matches("@param rest ", doc)
        assert.is_nil(doc:match("@return"))
        local constructor = member("public C(int x) {}", "xmldoc")
        assert.matches('<param name="x">', constructor)
        assert.is_nil(constructor:match("<returns>"))
    end)

    it("documents a readable indexer once and ignores the key's type", function()
        local doc = member("public int this[Key key] { get { if (key == null) return 0; return 1; } }")
        assert.matches("@param key ", doc)
        assert.is_nil(doc:match("@param Key"))
        assert.equal(1, select(2, doc:gsub("@return", "")))
        assert.matches("<returns>", member("public int this[int i] => i;", "xmldoc"))
        assert.is_nil(member("public int this[int i] { set {} }"):match("@return"))
    end)

    it("uses the declared return type even for an expression body or a delegate", function()
        assert.matches("@return", member("public static int F() => 42;"))
        assert.matches("<returns>", member("public delegate string D<T>(T item);", "xmldoc"))
        assert.matches("@brief", member("public int Count { get; set; }"))
    end)

    it("orders generic and primary constructor parameters without copying attributes", function()
        for _, kind in ipairs({ "class", "struct", "record", "record struct" }) do
            local line = "public " .. kind .. " Box<T>([A] T item, int count)" .. (kind:find("record") and ";" or " {}")
            local doc = preview("cs", { line }, 1, "xmldoc")
            assert.matches('<typeparam name="T">.-<param name="item">.-<param name="count">', doc)
            assert.is_nil(doc:match("<returns>"))
            assert.matches("@tparam T .-@param item .-@param count ", preview("cs", { line }, 1))
        end
    end)

    it("targets enum members independently of the enum", function()
        local lines = { "enum State {", "    Ready,", "    Done", "}" }
        assert.matches("^/// <summary>", preview("cs", lines, 1, "xmldoc"))
        assert.matches("^    /// <summary>", preview("cs", lines, 2, "xmldoc"))
    end)

    it("preserves attached XML documentation", function()
        assert.is_nil(
            preview("cs", { "class C {", "    /// <summary>Read</summary>", "    public int F() => 1;", "}" }, 3)
        )
    end)

    it("allows a new comment after a blank line", function()
        local doc = preview("cs", { "class C {", "    /// Previous", "", "    public int F() => 1;", "}" }, 4)
        assert.matches("@return", doc)
    end)
end)

describe("KDoc declaration lists", function()
    it("keeps generics and value parameters without flattening the callback signature", function()
        local doc = preview("kotlin", { "fun <T> read(", "    cb: (T) -> Int,", "    x: T", "): Int = cb(x)" }, 1)
        assert.matches("@param T .-@param cb .-@param x .-@return", doc)
    end)

    it("uses the declared or inferred result and omits Unit", function()
        for _, declaration in ipairs({ "fun read(x: Int): Unit = println(x)", "fun read(x: Int) { println(x) }" }) do
            local doc = preview("kotlin", { declaration }, 1)
            assert.matches("@param x ", doc)
            assert.is_nil(doc:match("@return"))
        end
        assert.matches("@return", preview("kotlin", { "fun read(x: Int) = x" }, 1))
    end)

    it("distinguishes constructor properties from ordinary parameters", function()
        local doc = preview("kotlin", { "class Box<T>(val value: T, size: Int)" }, 1)
        assert.matches("@param T ", doc)
        assert.matches("@param size ", doc)
        assert.matches("@property value ", doc)
    end)

    it("preserves attached KDoc", function()
        assert.is_nil(preview("kotlin", { "/** Read. */", "fun read(x: Int) = x" }, 2))
    end)
end)
