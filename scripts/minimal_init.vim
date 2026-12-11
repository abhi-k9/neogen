set rtp+=.

" The docgen workflow checks out mini.nvim here for the headless help build.
set rtp+=./mini.nvim

set noswapfile

lua require('mini.doc').setup()
