return {
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      vim.list_extend(opts.servers.clangd.root_markers, { ".clangd", ".clang-format", "masterconfig.xml" })
      -- Keep the full reference index, but leave CPU capacity for editing/builds.
      opts.servers.clangd.cmd = {
        "clangd",
        "--background-index",
        "--background-index-priority=background",
        "-j=2",
        "--clang-tidy=false",
        "--header-insertion=never",
        "--completion-style=detailed",
        "--function-arg-placeholders",
        "--fallback-style=llvm",
      }
    end,
  },
  -- Native LSP already supplies navigation, hints, and source/header switching.
  { "p00f/clangd_extensions.nvim", enabled = false },
}
