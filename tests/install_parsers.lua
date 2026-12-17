-- Run with nvim -l from the checkout root. Neovim supplies the Lua parser and
-- matching queries. The other language specs only need the compiled grammars.
local grammars = {
    { name = "cpp", tag = "v0.23.4" },
    { name = "java", tag = "v0.23.5" },
    { name = "javascript", tag = "v0.25.0" },
    { name = "julia", tag = "v0.25.0" },
    { name = "php", tag = "v0.25.2", subdir = "php" },
    { name = "python", tag = "v0.25.0" },
    { name = "typescript", tag = "v0.23.2", subdir = "typescript" },
}

local function run(command)
    local result = vim.system(command, { text = true }):wait()
    assert(result.code == 0, result.stderr .. result.stdout)
end

local parser_dir = vim.fs.joinpath(vim.fn.stdpath("data"), "neogen", "test-parsers", "parser")
vim.fn.mkdir(parser_dir, "p")
for _, grammar in ipairs(grammars) do
    local source = vim.fn.tempname()
    local url = "https://github.com/tree-sitter/tree-sitter-" .. grammar.name
    run({ "git", "clone", "--depth", "1", "--branch", grammar.tag, url, source })
    local output = vim.fs.joinpath(parser_dir, grammar.name .. ".so")
    run({ "tree-sitter", "build", "--output", output, vim.fs.joinpath(source, grammar.subdir or "") })
    -- Load the actual binary so a compiler or parser ABI mismatch fails setup.
    assert(vim.treesitter.language.add(grammar.name, { path = output }))
end
