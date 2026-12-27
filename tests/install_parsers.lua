-- Neovim supplies C and Lua. Keep other grammars at reviewed revisions so
-- the parser fixtures and the extractors use the same node names and fields.
local checkout = dofile("tests/checkout.lua")
local grammars = {
    cpp = { revision = "f41e1a044c8a84ea9fa8577fdd2eab92ec96de02" }, -- v0.23.4
    cuda = { revision = "d58080a327756e4d1d16ec329ba7cb2048f6c6cd", repo = "tree-sitter-grammars/tree-sitter-cuda" }, -- v0.21.2
    c_sharp = { revision = "3db5b2b504ca9d7d2122d7b6867427960285e30b", repo = "tree-sitter/tree-sitter-c-sharp" }, -- v0.25.0
    java = { revision = "94703d5a6bed02b98e438d7cad1136c01a60ba2c" }, -- v0.23.5
    javascript = { revision = "44c892e0be055ac465d5eeddae6d3e194424e7de" }, -- v0.25.0
    julia = { revision = "e0f9dcd180fdcfcfa8d79a3531e11d99e79321d3" }, -- v0.25.0
    kotlin = { revision = "d6af96d2e23ef0a8ff5ab512864378cf08fba311", repo = "fwcd/tree-sitter-kotlin" },
    php = { revision = "c1e13490bd656b8869cd47e6f74997ed46750a08", subdir = "php" }, -- v0.25.2
    python = { revision = "293fdc02038ee2bf0e2e206711b69c90ac0d413f" }, -- v0.25.0
    ruby = { revision = "ad907a69da0c8a4f7a943a7fe012712208da6dee" },
    tsx = {
        revision = "f975a621f4e7f532fe322e13c4f79495e0a7b2e7",
        repo = "tree-sitter/tree-sitter-typescript",
        subdir = "tsx",
    },
    typescript = { revision = "f975a621f4e7f532fe322e13c4f79495e0a7b2e7", subdir = "typescript" }, -- v0.23.2
}

local parser_dir = vim.fs.joinpath(vim.fn.stdpath("data"), "neogen", "test-parsers", "parser")
vim.fn.mkdir(parser_dir, "p")
for name, grammar in pairs(grammars) do
    local source = vim.fn.tempname()
    checkout(grammar.repo or "tree-sitter/tree-sitter-" .. name, grammar.revision, source)
    local output = vim.fs.joinpath(parser_dir, name .. ".so")
    local path = vim.fs.joinpath(source, grammar.subdir or "")
    local result = vim.system({ "tree-sitter", "build", "--output", output, path }, { text = true }):wait()
    assert(result.code == 0, result.stderr .. result.stdout)
    assert(vim.treesitter.language.add(name, { path = output }))
end
