-- Resolve the plugin from this file so each Plenary subprocess tests the checkout.
local tests_directory = vim.fn.fnamemodify(vim.fn.expand("<sfile>"), ":h")
vim.opt.runtimepath:append(vim.fn.fnamemodify(tests_directory, ":h"))

local plenary = os.getenv("PLENARY_DIRECTORY") or vim.fs.joinpath(vim.fn.stdpath("cache"), "neogen", "plenary.nvim")
if vim.fn.isdirectory(plenary) == 0 then
    vim.fn.mkdir(vim.fs.dirname(plenary), "p")
    local result = vim.system({
        "git",
        "clone",
        "--depth",
        "1",
        "--branch",
        "v0.1.4",
        "https://github.com/nvim-lua/plenary.nvim",
        plenary,
    }, { text = true }):wait()
    assert(result.code == 0, result.stderr)
end
vim.opt.runtimepath:append(vim.fs.normalize(plenary))
vim.cmd("runtime plugin/plenary.vim")
require("plenary.busted")

-- tests/install_parsers.lua builds the extra parsers here for every test process.
vim.opt.runtimepath:prepend(vim.fs.joinpath(vim.fn.stdpath("data"), "neogen", "test-parsers"))
require("neogen").setup({ snippet_engine = "nvim" })
