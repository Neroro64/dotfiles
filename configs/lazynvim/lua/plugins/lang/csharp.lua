-- C# / .NET: Roslyn language server (mason pkg `roslyn-language-server`,
-- nvim-lspconfig config `roslyn_ls`). The old lazyvim `lang.dotnet` extra
-- (OmniSharp-based) is gone from lazyvim.json; mason's `omnisharp` package is
-- broken upstream (404 on the release zip), so do NOT register that server.
--
-- This file:
--   * enables roslyn_ls (nvim-lspconfig ships its cmd/root_dir/settings)
--   * ensures csharpier (formatter) + netcoredbg (DAP) via mason
--   * provides launch/attach DAP configurations
return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        -- nvim-lspconfig's roslyn_ls config provides cmd, root_dir
        -- (*.slnx/*.sln/*.csproj), handlers and tuned settings already.
        roslyn_ls = {},
      },
    },
  },

  -- Formatting: csharpier via conform.
  {
    "stevearc/conform.nvim",
    optional = true,
    opts = {
      formatters_by_ft = {
        cs = { "csharpier" },
      },
    },
  },

  {
    "mason-org/mason.nvim",
    optional = true,
    opts = function(_, opts)
      opts.registries = opts.registries or { "github:mason-org/mason-registry" }
      if not vim.tbl_contains(opts.registries, "github:Crashdummyy/mason-registry") then
        table.insert(opts.registries, "github:Crashdummyy/mason-registry")
      end
      opts.ensure_installed = vim.list_extend(opts.ensure_installed or {}, { "csharpier", "netcoredbg" })
    end,
  },

  -- Debugging: the dotnet extra registers the `netcoredbg` adapter; these
  -- configurations reference it (NOTE: config `type` must match the adapter
  -- name, i.e. "netcoredbg", not "coreclr").
  {
    "mfussenegger/nvim-dap",
    optional = true,
    opts = function()
      local dap = require("dap")

      local netcoredbg = vim.fn.exepath("netcoredbg")
      if netcoredbg == "" then
        netcoredbg = vim.fn.stdpath("data") .. "/mason/bin/netcoredbg"
      end
      dap.adapters.netcoredbg = {
        type = "executable",
        command = netcoredbg,
        args = { "--interpreter=vscode" },
      }

      dap.configurations.cs = {
        {
          type = "netcoredbg",
          name = "Launch .NET Executable",
          request = "launch",
          program = function()
            return vim.fn.input("Path to dll: ", vim.fn.getcwd() .. "/bin/Debug/", "file")
          end,
          cwd = "${workspaceFolder}",
          env = {
            DOTNET_ENVIRONMENT = "Development",
            ASPNETCORE_ENVIRONMENT = "Development",
          },
          justMyCode = false,
        },
        {
          type = "netcoredbg",
          name = "Launch with Arguments",
          request = "launch",
          program = function()
            return vim.fn.input("Path to dll: ", vim.fn.getcwd() .. "/bin/Debug/", "file")
          end,
          args = function()
            local input = vim.fn.input("Arguments: ")
            if input == "" then
              return {}
            end
            return vim.split(input, " ")
          end,
          cwd = "${workspaceFolder}",
          env = {
            DOTNET_ENVIRONMENT = "Development",
            ASPNETCORE_ENVIRONMENT = "Development",
          },
          justMyCode = false,
        },
        {
          type = "netcoredbg",
          name = "Attach to Process",
          request = "attach",
          processId = require("dap.utils").pick_process,
          cwd = "${workspaceFolder}",
          justMyCode = false,
        },
      }
    end,
  },
}
