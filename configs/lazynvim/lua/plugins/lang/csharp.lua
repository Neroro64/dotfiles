-- C# / .NET: Roslyn LSP (roslyn-language-server via Mason), dncdbg DAP
-- (manual install, see dncdbg_bin), csharpier formatter, and a neotest adapter
-- (xUnit/NUnit/MSTest discovery across the solution, runs via `dotnet test`,
-- TRX results, debugging through the VSTest testhost).

local TEST_ATTRS = { "Fact", "Theory", "Test", "TestMethod", "TestCase" }
local SKIP_DIRS = {
  bin = true, obj = true, [".git"] = true, [".vs"] = true, [".idea"] = true,
  [".vscode"] = true, packages = true, TestResults = true, node_modules = true,
  artifacts = true, ["BenchmarkDotNet.Artifacts"] = true,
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

-- Waits for `start(done)` to call `done(...)` and returns those values. Inside a
-- nio task (neotest) it suspends via nio's future; otherwise it blocks with vim.wait.
-- Never use a raw coroutine.yield here: nio requires a function as the yielded value.
local function wait_for(start, timeout)
  timeout = timeout or 120000
  local nio = require("nio")
  if nio.current_task() then
    local fut = nio.control.future()
    start(function(...)
      local args = { n = select("#", ...), ... }
      vim.schedule(function()
        if not fut.is_set() then
          fut.set(args)
        end
      end)
    end)
    local args = nio.first({
      fut.wait,
      function()
        nio.sleep(timeout)
        return nil
      end,
    })
    if args then
      return unpack(args, 1, args.n)
    end
    return nil
  end
  local res
  start(function(...)
    res = { n = select("#", ...), ... }
  end)
  vim.wait(timeout, function()
    return res ~= nil
  end, 20)
  if res then
    return unpack(res, 1, res.n)
  end
end

local function system_async(cmd, opts)
  return wait_for(function(done)
    vim.system(cmd, opts, done)
  end)
end

local function repl_log(text)
  vim.schedule(function()
    local ok, repl = pcall(require, "dap.repl")
    if not ok then
      return
    end
    for _, line in ipairs(vim.split(text, "\n", { plain = true, trimempty = true })) do
      repl.append((line:gsub("\r", "")))
    end
  end)
end

-- Builds the nearest project in Debug and returns the absolute path of its DLL.
local function build_target()
  local csproj = current_project_file()
  local build = system_async({ "dotnet", "build", csproj, "-c", "Debug", "--nologo", "-v", "q" }, { text = true })
  if build.code ~= 0 then
    error("dotnet build failed:\n" .. tail((build.stdout or "") .. (build.stderr or ""), 30), 0)
  end
  local msbuild = system_async({
    "dotnet", "msbuild", csproj, "-nologo", "-getProperty:TargetPath", "-p:Configuration=Debug",
  }, { text = true })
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
  local text
  local co, is_main = coroutine.running()
  if co and not is_main then
    local ok, content = pcall(require("neotest.lib").files.read, path)
    if ok then
      text = content
    end
  end
  if text == nil then
    text = read_file(path)
  end
  if not text then
    return false
  end
  for _, attr in ipairs(TEST_ATTRS) do
    if text:find(attr, 1, true) and text:find("%[%s*[%w_%.]*" .. attr .. "%f[^%w_]") then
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

-- Non-PTY neotest strategy for Windows: avoids ConPTY overhead and hangs from
-- MSBuild/VBCSCompiler background servers inheriting pseudoconsole handles.
local function win32_pipe_strategy(spec)
  local nio = require("nio")
  local lib = require("neotest.lib")
  local FanoutAccum = require("neotest.types").FanoutAccum

  local finish_future = nio.control.future()
  local output_finish_future = nio.control.future()
  local result_code = nil
  local output_accum = FanoutAccum(function(prev, new)
    return prev and (prev .. new) or new
  end, nil)

  local attach_win, attach_buf, attach_chan, attach_unsubscribe
  local output_path = nio.fn.tempname()
  local open_err, output_fd = nio.uv.fs_open(output_path, "w", 438)
  assert(not open_err, open_err)

  output_accum:subscribe(function(data)
    if output_fd then
      pcall(nio.uv.fs_write, output_fd, data, nil)
    end
  end)

  local pending_output_tasks = 0
  local open_streams = 2
  local function maybe_finish_output()
    if open_streams == 0 and pending_output_tasks == 0 and not output_finish_future.is_set() then
      output_finish_future.set()
    end
  end

  local function on_data(_, data)
    if #data == 1 and data[1] == "" then
      open_streams = open_streams - 1
      maybe_finish_output()
      return
    end
    pending_output_tasks = pending_output_tasks + 1
    nio.run(function()
      output_accum:push(table.concat(data, "\n") .. "\n")
      pending_output_tasks = pending_output_tasks - 1
      maybe_finish_output()
    end)
  end

  local success, job = pcall(nio.fn.jobstart, spec.command, {
    cwd = spec.cwd,
    env = spec.env,
    pty = false,
    on_stdout = on_data,
    on_stderr = on_data,
    on_exit = function(_, code)
      result_code = code
      finish_future.set()
    end,
  })
  if not success then
    if output_fd then
      pcall(nio.uv.fs_write, output_fd, tostring(job), nil)
    end
    result_code = 1
    if not output_finish_future.is_set() then
      output_finish_future.set()
    end
    finish_future.set()
  end

  return {
    is_complete = function()
      return result_code ~= nil
    end,
    output = function()
      return output_path
    end,
    stop = function()
      if success then
        pcall(nio.fn.jobstop, job)
      end
    end,
    output_stream = function()
      local queue = nio.control.queue()
      output_accum:subscribe(function(d)
        queue.put_nowait(d)
      end)
      return function()
        local data = nio.first({ queue.get, output_finish_future.wait })
        if data then
          return data
        end
        while queue.size() ~= 0 do
          return queue.get()
        end
      end
    end,
    attach = function()
      if attach_buf == 0 then
        attach_buf = nil
      end
      if nio.fn.bufexists(attach_buf) == 0 then
        if attach_chan then
          pcall(nio.fn.chanclose, attach_chan)
        end
        if attach_unsubscribe then
          attach_unsubscribe()
        end
        attach_buf = nio.api.nvim_create_buf(false, true)
        attach_chan = lib.ui.open_term(attach_buf, {
          on_input = function(_, _, _, data)
            pcall(nio.api.nvim_chan_send, job, data)
          end,
        })
        attach_unsubscribe = output_accum:subscribe(function(data)
          pcall(nio.api.nvim_chan_send, attach_chan, data:gsub("\n", "\r\n"))
        end)
      end
      attach_win = lib.ui.float.open({
        height = spec.strategy.height,
        width = spec.strategy.width,
        buffer = attach_buf,
      })
      nio.api.nvim_buf_set_option(attach_buf, "filetype", "neotest-attach")
      nio.api.nvim_buf_set_option(attach_buf, "bufhidden", "wipe")
      attach_win:jump_to()
    end,
    result = function()
      if result_code == nil then
        finish_future.wait()
        if not output_finish_future.is_set() then
          nio.first({
            output_finish_future.wait,
            function()
              nio.sleep(100)
            end,
          })
        end
      end
      if output_fd then
        local fd = output_fd
        output_fd = nil
        pcall(nio.uv.fs_close, fd)
      end
      if success then
        pcall(nio.fn.chanclose, job)
      end
      if attach_win then
        attach_win:listen("close", function()
          pcall(vim.api.nvim_buf_delete, attach_buf, { force = true })
          pcall(vim.fn.chanclose, attach_chan)
        end)
      end
      return result_code
    end,
  }
end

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
    env = { MSBUILDTERMINALLOGGER = "off" },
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
  elseif vim.fn.has("win32") == 1 then
    spec.strategy = win32_pipe_strategy
  end
  return spec
end

-- Starts `dotnet test` with VSTEST_HOST_DEBUG=1 and returns the PID of the
-- testhost it prints. Output is streamed to the DAP REPL so progress is visible.
function start_testhost(command, cwd)
  local pid, err = wait_for(function(done)
    local finished = false
    local output = ""
    local timer, proc

    local function finish(found_pid, err_msg)
      if finished then
        return
      end
      finished = true
      if timer then
        timer:stop()
        timer:close()
      end
      done(found_pid, err_msg)
    end

    local function on_data(_, data)
      if not data then
        return
      end
      repl_log(data)
      output = output .. data
      if finished then
        return
      end
      local found = tonumber(output:match("Process Id:%s*(%d+)"))
      if found then
        finish(found)
      end
    end

    proc = vim.system(command, {
      cwd = cwd,
      env = { VSTEST_HOST_DEBUG = "1", MSBUILDTERMINALLOGGER = "off" },
      stdout = on_data,
      stderr = on_data,
    }, function(res)
      local tail = vim.split(output, "\n", { plain = true, trimempty = true })
      local last = table.concat({ unpack(tail, math.max(1, #tail - 15)) }, "\n")
      finish(nil, ("testhost did not start (dotnet test exited with code %s)\n%s"):format(res.code, last))
    end)

    timer = vim.uv.new_timer()
    timer:start(120000, 0, function()
      pcall(function()
        proc:kill(9)
      end)
      finish(nil, "testhost did not start (timed out)")
    end)
  end, 130000)

  if not pid then
    error(err or "testhost did not start", 0)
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
