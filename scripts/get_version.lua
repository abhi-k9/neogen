-- The tag script runs Neovim without an init file and from the checkout root.
vim.opt.runtimepath:prepend(".")
io.write(require("neogen").version)
