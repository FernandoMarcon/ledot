-- Mesmo tema do vim: habamax (embutido no nvim) + ajustes de config/vim/customcolors.vim
local function custom_colors()
  local hl = function(name, opts) vim.api.nvim_set_hl(0, name, opts) end
  hl("Normal", { bg = "NONE" }) -- fundo transparente
  hl("CursorLine", { bg = "#202130" })
  hl("ColorColumn", { bg = "#202130" })
  hl("Comment", vim.tbl_extend("force", vim.api.nvim_get_hl(0, { name = "Comment", link = false }), { italic = true }))
  hl("WinSeparator", { fg = "#2c324d", bg = "NONE", ctermfg = 7 })
  hl("TabLine", { fg = "#9192a0", bg = "#2c324d" })
  hl("TabLineSel", { fg = "#a1a2b0", bg = "NONE", bold = true })
  hl("TabLineFill", { fg = "#9192a0", bg = "#2c324d" })
  hl("Visual", { bg = "#303140" })
  hl("Folded", { fg = "#505160", bg = "NONE", italic = true })
end

vim.api.nvim_create_autocmd("ColorScheme", {
  pattern = "habamax",
  callback = custom_colors,
})

return {
  { "folke/tokyonight.nvim", enabled = false },
  { "LazyVim/LazyVim", opts = { colorscheme = "habamax" } },
}
