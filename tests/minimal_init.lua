local cache = vim.fn.stdpath("cache")
local plugins = {
    {
        url = "https://github.com/nvim-treesitter/nvim-treesitter",
        directory = os.getenv("NVIM_TREESITTER_DIRECTORY") or cache .. "/neogen/nvim-treesitter-v0.10.0",
        -- TSInstallSync and the parser lockfile belong to the legacy API.
        revision = "v0.10.0",
    },
    {
        url = "https://github.com/nvim-lua/plenary.nvim",
        directory = os.getenv("PLENARY_DIRECTORY") or cache .. "/neogen/plenary.nvim",
        revision = "v0.1.4",
    },
}

-- Resolve the plugin from this file so each Plenary subprocess tests the checkout.
local tests_directory = vim.fn.fnamemodify(vim.fn.expand("<sfile>"), ":h")
local plugin_root = vim.fn.fnamemodify(tests_directory, ":h")
vim.opt.runtimepath:append(plugin_root)

-- Existing override directories are used as-is. Fresh clones use the revisions above.
for _, plugin in ipairs(plugins) do
    if vim.fn.isdirectory(plugin.directory) == 0 then
        vim.fn.mkdir(vim.fn.fnamemodify(plugin.directory, ":h"), "p")
        local output = vim.fn.system({
            "git", "clone", "--depth", "1", "--branch", plugin.revision, plugin.url, plugin.directory,
        })
        assert(vim.v.shell_error == 0, output)
    end
    vim.opt.runtimepath:append(vim.fs.normalize(plugin.directory))
end

vim.cmd("runtime plugin/plenary.vim")
require("plenary.busted")

-- The installer and Plenary child processes must agree on the parser runtime
-- directory. Use the data directory across sessions, including on Windows.
local parser_root = vim.fs.normalize(vim.fn.stdpath("data") .. "/neogen/parsers-v0.10.0")
vim.opt.runtimepath:prepend(parser_root)
require("nvim-treesitter.configs").setup({ parser_install_dir = parser_root })
vim.cmd("runtime plugin/nvim-treesitter.lua")

require("neogen").setup({ snippet_engine = "nvim" })
