return {
  { "akinsho/bufferline.nvim", enabled = false },
  { "folke/noice.nvim", enabled = false },
  { "catppuccin/nvim", name = "catppuccin", enabled = false }, -- the name is needed, or it won't match
  {
    "folke/snacks.nvim",
    opts = {
      dashboard = { enabled = false },
      scroll = { enabled = false },
      -- indent = { enabled = false },
      -- words = { enabled = false },
    },
  },
}
