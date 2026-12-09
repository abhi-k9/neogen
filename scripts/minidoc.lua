local minidoc = require("mini.doc")

if _G.MiniDoc == nil then
    minidoc.setup()
end

-- The docs build loads this project script via MiniDoc.generate(). The explicit
-- input order sets the help sections and the output path fixes the help filename.
minidoc.generate({ "lua/neogen/init.lua", "lua/neogen/snippet.lua", "lua/neogen/template.lua" }, "doc/neogen.txt")
