-- Windows fix for flash.nvim's ffi-based internals (lua/flash/hacks.lua).
--
-- flash.nvim reads Neovim's internal C globals (search_match_lines,
-- search_match_endcol, no_mapping) via LuaJIT ffi.C to compute multi-line
-- match end positions and to detect pending getchar() input. Those globals
-- are never exported from nvim.exe on Windows (PE builds need explicit
-- dllexport; the upstream Linux/macOS builds happen to expose them), so
-- every ffi.C.<symbol> access throws:
--   "cannot resolve symbol 'search_match_lines': The specified procedure
--   could not be found."
-- This is a structural Windows incompatibility, not a version regression:
-- confirmed against flash.nvim's current upstream main (commit b634694),
-- which still has no Windows guard around these ffi calls.
--
-- Fix:
-- 1. Replace Search:_next (the sole caller of Hacks.get_end_pos) with a
--    pure-Lua equivalent that recomputes the match end via a second
--    vim.fn.searchpos(..., "ce") call instead of reading ffi globals.
-- 2. Wrap the remaining ffi-backed Hacks functions (mappings_enabled,
--    save_incsearch_state, restore_incsearch_state) in pcall so a failed
--    symbol resolution degrades gracefully instead of erroring. (setcursor
--    already prefers vim.api.nvim__redraw over ffi on this nvim build, so
--    it needs no patch.)
return {
  {
    "folke/flash.nvim",
    opts = function()
      if vim.fn.has("win32") == 0 then
        return
      end
      local ok_search, Search = pcall(require, "flash.search")
      local ok_pos, Pos = pcall(require, "flash.search.pos")
      if ok_search and ok_pos then
        function Search:_next(flags)
          flags = flags or ""
          local ok, pos = pcall(vim.fn.searchpos, self.state.pattern.search, flags)
          if not ok or pos[1] == 0 then
            return
          end
          pos = Pos({ pos[1], pos[2] - 1 })

          local view = vim.fn.winsaveview()
          vim.fn.cursor(pos[1], pos[2] + 1)
          local ok2, epos = pcall(vim.fn.searchpos, self.state.pattern.search, "ce")
          vim.fn.winrestview(view)

          local end_pos = pos
          if ok2 and epos[1] ~= 0 then
            end_pos = Pos({ epos[1], math.max(0, epos[2] - 1) })
          end

          return { win = self.win, pos = pos, end_pos = end_pos }
        end
      end

      local ok_hacks, Hacks = pcall(require, "flash.hacks")
      if ok_hacks then
        local orig_mappings_enabled = Hacks.mappings_enabled
        Hacks.mappings_enabled = function()
          local ok, ret = pcall(orig_mappings_enabled)
          return (not ok) or ret
        end

        local orig_save = Hacks.save_incsearch_state
        Hacks.save_incsearch_state = function()
          pcall(orig_save)
        end

        local orig_restore = Hacks.restore_incsearch_state
        Hacks.restore_incsearch_state = function()
          pcall(orig_restore)
        end
      end
    end,
  },
}
