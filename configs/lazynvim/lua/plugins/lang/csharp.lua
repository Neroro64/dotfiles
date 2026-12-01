-- C# / .NET: Roslyn LSP (roslyn-language-server via Mason), dncdbg DAP
-- (manual install, see dncdbg_bin), csharpier formatter, and a neotest adapter
-- (xUnit/NUnit/MSTest discovery across the solution, runs via `dotnet test`,
-- TRX results, debugging through the VSTest testhost).

local TEST_ATTRS = { "Fact", "Theory", "Test", "TestMethod", "TestCase" }
local SKIP_DIRS = {
  bin = true, obj = true, [".git"] = true, [".vs"] = true, [".idea"] = true,
  [".vscode"] = true, packages = true, TestResults = true, node_modules = true,
}

local TEST_QUERY = [[
(namespace_declaration name: (_) @namespace.name) @namespace.definition
(class_declaration name: (identifier) @namespace.name) @namespace.definition
(method_declaration
  (attribute_list
    (attribute name: [(identifier) (qualified_name name: (identifier))] @_attr))
  name: (identifier) @test.name
  (#any-of? @_attr "Fact" "Theory" "Test" "TestMethod" "TestCase")) @test.definition
]]

local function find_upward(from, matcher)
  return vim.fs.find(matcher, { upward = true, path = from, limit = 1 })[1]
end

local function is_sln(name)
  return name:match("%.slnx?$") ~= nil
end

local function is_csproj(name)
  return name:match("%.csproj$") ~= nil
end

local function dir_of(path)
  return vim.fn.isdirectory(path) == 1 and path or vim.fs.dirname(path)
end

local function solution_for(path)
  local sln = find_upward(dir_of(path), is_sln)
  return sln
end

local function project_for(path)
  return find_upward(dir_of(path), is_csproj)
end

local function read_file(path)
  local f = io.open(path, "rb")
  if not f then
    return nil
  end
  local text = f:read("*a")
  f:close()
  return text
end

local function tail(text, n)
  local lines = vim.split(vim.trim(text or ""), "\n", { plain = true })
  return table.concat(vim.list_slice(lines, math.max(1, #lines - n + 1)), "\n")
end

local function xml_unescape(s)
  return (s:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&"))
end

-- DAP: dncdbg (viewizard/dncdbg). Not in Mason; install the release from
-- https://github.com/viewizard/dncdbg/releases into stdpath("data")/dncdbg/
-- (Windows: dncdbg.exe next to dbgshim.dll), or put dncdbg on PATH.
local function dncdbg_bin()
  local bin = vim.fn.stdpath("data") .. "/dncdbg/dncdbg" .. (vim.fn.has("win32") == 1 and ".exe" or "")
  if vim.fn.executable(bin) == 1 then
    return bin
  end
  local on_path = vim.fn.exepath("dncdbg")
  if on_path ~= "" then
    return on_path
  end
  vim.notify("[dotnet] dncdbg not found at " .. bin, vim.log.levels.WARN)
  return bin
end

local function current_project_file()
  local buf = vim.api.nvim_buf_get_name(0)
  local from = buf ~= "" and vim.fs.dirname(buf) or vim.fn.getcwd()
  local csproj = find_upward(from, is_csproj) or find_upward(vim.fn.getcwd(), is_csproj)
  if not csproj then
    error("no .csproj found above " .. from, 0)
  end
  return csproj
end

local function project_dir()
  return vim.fs.dirname(current_project_file())
end

local function launch_profile()
  local text = read_file(project_dir() .. "/Properties/launchSettings.json")
  if not text then
    return { args = {}, env = {} }
  end
  local ok, data = pcall(vim.json.decode, text)
  if not ok or type(data) ~= "table" or type(data.profiles) ~= "table" then
    return { args = {}, env = {} }
  end
  local names = vim.tbl_keys(data.profiles)
  table.sort(names)
  for _, name in ipairs(names) do
    local p = data.profiles[name]
    if type(p) == "table" and p.commandName == "Project" then
      local env = vim.tbl_extend("force", {}, p.environmentVariables or {})
      if p.applicationUrl then
        env.ASPNETCORE_URLS = p.applicationUrl
      end
      return {
        args = vim.split(vim.trim(p.commandLineArgs or ""), "%s+", { trimempty = true }),
        env = env,
      }
    end
  end
  return { args = {}, env = {} }
end

local function launch_env()
  return vim.tbl_extend("force", {
    DOTNET_ENVIRONMENT = "Development",
    ASPNETCORE_ENVIRONMENT = "Development",
  }, launch_profile().env)
end

-- Builds the nearest project in Debug and returns the absolute path of its DLL.
local function build_target()
  local csproj = current_project_file()
  local build = vim.system({ "dotnet", "build", csproj, "-c", "Debug", "--nologo", "-v", "q" }, { text = true }):wait()
  if build.code ~= 0 then
    error("dotnet build failed:\n" .. tail(build.stdout .. build.stderr, 30), 0)
  end
  local msbuild = vim.system({
    "dotnet", "msbuild", csproj, "-nologo", "-getProperty:TargetPath", "-p:Configuration=Debug",
  }, { text = true }):wait()
  local lines = vim.split(vim.trim(msbuild.stdout or ""), "\n", { plain = true, trimempty = true })
  local dll = lines[#lines]
  if msbuild.code ~= 0 or not dll or vim.fn.filereadable(dll) == 0 then
    error("could not resolve TargetPath for " .. csproj, 0)
  end
  return dll
end

local function dap_configurations()
  return {
    {
      type = "dncdbg",
      name = "Launch (build, launchSettings)",
      request = "launch",
      program = build_target,
      cwd = project_dir,
      args = function()
        return launch_profile().args
      end,
      env = launch_env,
      console = "integratedTerminal",
      stopAtEntry = false,
      justMyCode = false,
    },
    {
      type = "dncdbg",
      name = "Launch (build, prompt args)",
      request = "launch",
      program = build_target,
      cwd = project_dir,
      args = function()
        local input = vim.fn.input("Arguments: ")
        return vim.split(vim.trim(input), "%s+", { trimempty = true })
      end,
      env = launch_env,
      console = "integratedTerminal",
      stopAtEntry = false,
      justMyCode = false,
    },
    {
      type = "dncdbg",
      name = "Attach to process",
      request = "attach",
      processId = function()
        return require("dap.utils").pick_process()
      end,
      cwd = project_dir,
      justMyCode = false,
    },
  }
end

local function dap_adapter()
  return { type = "executable", command = dncdbg_bin(), args = {} }
end

-- Neotest adapter ------------------------------------------------------------

local adapter = { name = "neotest-dotnet" }

function adapter.root(dir)
  local sln = find_upward(dir, is_sln)
  if sln then
    return vim.fs.dirname(sln)
  end
  local csproj = find_upward(dir, is_csproj)
  return csproj and vim.fs.dirname(csproj) or nil
end

function adapter.filter_dir(name)
  return not SKIP_DIRS[name]
end

function adapter.is_test_file(path)
  if not path:match("%.cs$") then
    return false
  end
  local text = read_file(path)
  if not text then
    return false
  end
  for _, attr in ipairs(TEST_ATTRS) do
    if text:find("%[%s*[%w_%.]*" .. attr .. "%f[^%w_]") then
      return true
    end
  end
  return false
end

function adapter.discover_positions(path)
  -- In-process parse: the neotest subprocess does not run our `cs` -> `c_sharp` registration.
  -- Position ids must use the same form as neotest's lookup (lib.file.path.real = fnamemodify ':p').
  path = vim.fn.fnamemodify(path, ":p")
  return require("neotest.lib").treesitter._parse_positions(path, TEST_QUERY, { nested_tests = false })
end

-- File-scoped namespaces (`namespace X;`) are not position nodes (their range
-- collides with the file node), so they are read from the source instead.
local function file_namespace(path)
  local text = read_file(path) or ""
  return text:match("^%s*namespace%s+([%w_%.]+)%s*;") or text:match("\n%s*namespace%s+([%w_%.]+)%s*;")
end

-- "path::Namespace::Class::Method" -> "Namespace.Class.Method"
local function fqn_of(pos, ns_cache)
  local rest = pos.id:sub(#pos.path + 3):gsub("::", ".")
  if ns_cache[pos.path] == nil then
    ns_cache[pos.path] = file_namespace(pos.path) or false
  end
  local ns = ns_cache[pos.path]
  return ns and (ns .. "." .. rest) or rest
end

local start_testhost

function adapter.build_spec(args)
  local tree = args.tree
  local pos = tree:data()
  local tests, filters, ns_cache = {}, {}, {}
  for _, node in tree:iter_nodes() do
    local p = node:data()
    if p.type == "test" then
      tests[#tests + 1] = p
      filters[#filters + 1] = "FullyQualifiedName=" .. fqn_of(p, ns_cache)
    end
  end
  if #tests == 0 then
    return nil
  end

  local target
  if pos.type == "dir" then
    target = solution_for(pos.path) or project_for(pos.path)
  else
    target = project_for(pos.path) or solution_for(pos.path)
  end
  if not target then
    return nil
  end

  local results_dir = vim.fn.tempname()
  vim.fn.mkdir(results_dir, "p")
  local command = {
    "dotnet", "test", target, "--nologo",
    "--filter", table.concat(filters, "|"),
    "--logger", "trx",
    "--results-directory", results_dir,
  }
  local cwd = vim.fs.dirname(target)

  local by_fqn, by_name = {}, {}
  for _, p in ipairs(tests) do
    local fqn = fqn_of(p, ns_cache)
    by_fqn[fqn] = p.id
    local short = fqn:match("([^%.]+)$")
    by_name[short] = by_name[short] or {}
    table.insert(by_name[short], p.id)
  end

  local spec = {
    command = command,
    cwd = cwd,
    context = { results_dir = results_dir, by_fqn = by_fqn, by_name = by_name, tests = tests },
  }

  if args.strategy == "dap" then
    spec.strategy = {
      type = "dncdbg",
      name = "Debug test",
      request = "attach",
      cwd = cwd,
      justMyCode = false,
      processId = function()
        return start_testhost(command, cwd)
      end,
    }
  end
  return spec
end

-- Starts `dotnet test` with VSTEST_HOST_DEBUG=1 and returns the PID of the
-- testhost it prints; the testhost waits for a debugger before running tests.
function start_testhost(command, cwd)
  local pid, exited
  local buffer = ""
  local proc = vim.system(command, {
    cwd = cwd,
    env = { VSTEST_HOST_DEBUG = "1" },
    stdout = function(_, data)
      if not data or pid then
        return
      end
      buffer = buffer .. data
      pid = tonumber(buffer:match("Process Id:%s*(%d+)"))
    end,
  }, function()
    exited = true
  end)
  vim.wait(120000, function()
    return pid ~= nil or exited
  end, 50)
  if not pid then
    pcall(function()
      proc:kill(9)
    end)
    error("testhost did not start (dotnet test exited or timed out)", 0)
  end
  return pid
end

local function parse_trx(text)
  local out = {}
  local parts = vim.split(text, "<UnitTestResult ", { plain = true })
  for i = 2, #parts do
    local part = parts[i]
    local attrs = {}
    for k, v in part:match("^([^>]*)"):gmatch('(%w+)="([^"]*)"') do
      attrs[k] = xml_unescape(v)
    end
    local message = part:match("<Message>(.-)</Message>")
    out[#out + 1] = {
      name = attrs.testName,
      outcome = attrs.outcome,
      message = message and xml_unescape(vim.trim(message)) or nil,
    }
  end
  return out
end

local function find_position_id(spec, name)
  local ctx = spec.context
  local base = name:gsub("%b()", "")
  if ctx.by_fqn[base] then
    return ctx.by_fqn[base]
  end
  local short = base:match("([^%.]+)$")
  local candidates = ctx.by_name[short] or {}
  if #candidates == 1 then
    return candidates[1]
  end
end

function adapter.results(spec, result, tree)
  local out = {}
  local trx_files = vim.fs.find(function(n)
    return n:match("%.trx$") ~= nil
  end, { path = spec.context.results_dir, type = "file", limit = math.huge })

  local any = false
  for _, file in ipairs(trx_files) do
    for _, r in ipairs(parse_trx(read_file(file) or "")) do
      any = true
      local id = r.name and find_position_id(spec, r.name)
      if id then
        local status = "failed"
        if r.outcome == "Passed" then
          status = "passed"
        elseif r.outcome == "NotExecuted" or r.outcome == "Inconclusive" then
          status = "skipped"
        end
        local entry = { status = status, short = r.name .. ": " .. (r.outcome or "?"), output = result.output }
        if status == "failed" then
          local line
          for _, p in ipairs(spec.context.tests) do
            if p.id == id then
              line = p.range[1]
              break
            end
          end
          entry.errors = { { message = r.message or r.outcome, line = line } }
        end
        out[id] = entry
      end
    end
  end

  if not any then
    local failed = result.code ~= 0
    for _, p in ipairs(spec.context.tests) do
      out[p.id] = {
        status = failed and "failed" or "skipped",
        short = failed and tail(read_file(result.output) or "", 20) or "no matching test executed",
        output = result.output,
      }
    end
  end
  return out
end

-- Lazy specs ----------------------------------------------------------------

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        roslyn_ls = {
          settings = {
            ["csharp|inlay_hints"] = {
              csharp_enable_inlay_hints_for_implicit_object_creation = true,
              csharp_enable_inlay_hints_for_types = true,
            },
            ["csharp|code_lens"] = {
              dotnet_enable_references_code_lens = true,
            },
          },
        },
      },
    },
  },

  {
    "mfussenegger/nvim-dap",
    ft = { "cs" },
    opts = function(_, opts)
      local dap = require("dap")
      dap.adapters.dncdbg = dap_adapter()
      dap.configurations.cs = dap_configurations()
      return opts
    end,
  },

  {
    "nvim-neotest/neotest",
    optional = true,
    opts = function(_, opts)
      vim.treesitter.language.register("c_sharp", "cs")
      if vim.fn.has("win32") == 1 then
        require("neotest.lib").files.sep = "/"
      end
      opts.adapters = opts.adapters or {}
      table.insert(opts.adapters, adapter)
      return opts
    end,
  },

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
      opts.ensure_installed = vim.list_extend(opts.ensure_installed or {}, {
        "roslyn-language-server",
        "csharpier",
      })
    end,
  },
}
