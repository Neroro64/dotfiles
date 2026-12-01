return {
  {
    "folke/snacks.nvim",
    opts = {
      bigfile = {
        enabled = true,
        size = 1024 * 1024,
        setup = function(ctx)
          -- Do not replace Treesitter with expensive regex syntax on generated files.
          vim.b[ctx.buf].completion = false
          vim.b[ctx.buf].minianimate_disable = true
          vim.b[ctx.buf].minihipatterns_disable = true
          vim.bo[ctx.buf].syntax = ""
          Snacks.util.wo(0, { foldmethod = "manual", statuscolumn = "", conceallevel = 0 })
        end,
      },
      terminal = { enabled = false },
      scroll = { enabled = false },
      indent = { animate = { enabled = false } },
      words = { debounce = 300 },
      picker = {
        sources = {
          recent = {
            filter = { cwd = true },
          },
        },
      },
    },
  },
  {
    "LazyVim/LazyVim",
    opts = { colorscheme = "emberbox" },
  },
  -- The local emberbox theme does not depend on these fallback themes.
  { "folke/tokyonight.nvim", enabled = false },
  { "catppuccin/nvim", enabled = false },
  {
    "neovim/nvim-lspconfig",
    opts = {
      inlay_hints = { enabled = false },
      folds = { enabled = false },
    },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = { "c", "cpp", "c_sharp" },
      indent = { disable = { "c", "cpp", "c_sharp" } },
      folds = { disable = { "c", "cpp", "c_sharp" } },
    },
  },
}
