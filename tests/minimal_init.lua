-- Resolve the plugin from this file so each Plenary subprocess tests the checkout.
local tests_directory = vim.fn.fnamemodify(vim.fn.expand("<sfile>"), ":h")
vim.opt.runtimepath:append(vim.fn.fnamemodify(tests_directory, ":h"))

local plenary = os.getenv("PLENARY_DIRECTORY")
if not plenary then
    -- A failed fetch must not leave a partial checkout for the next run.
    local revision = "50012918b2fc8357b87cff2a7f7f0446e47da174" -- v0.1.4, also pinned in CI
    plenary = vim.fs.joinpath(vim.fn.stdpath("cache"), "neogen", "plenary-" .. revision)
    if vim.fn.isdirectory(plenary) == 0 then
        local checkout = dofile(vim.fs.joinpath(tests_directory, "checkout.lua"))
        local staging = plenary .. "." .. vim.fn.getpid()
        checkout("nvim-lua/plenary.nvim", revision, staging)
        assert(vim.uv.fs_rename(staging, plenary))
    end
end
assert(vim.fn.isdirectory(plenary) == 1, "Missing Plenary checkout: " .. plenary)
vim.opt.runtimepath:append(vim.fs.normalize(plenary))
vim.cmd("runtime plugin/plenary.vim")
require("plenary.busted")

-- tests/install_parsers.lua builds the extra parsers here for every test process.
vim.opt.runtimepath:prepend(vim.fs.joinpath(vim.fn.stdpath("data"), "neogen", "test-parsers"))
require("neogen").setup({ snippet_engine = "nvim" })
