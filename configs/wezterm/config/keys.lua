local wezterm = require("wezterm")
local act = wezterm.action

local M = {}

function M.apply(config)
	config.leader = { key = "w", mods = "ALT", timeout_milliseconds = 1500 }

	config.keys = {
		-- Config & launcher
		{ key = "r", mods = "CTRL|SHIFT", action = act.ReloadConfiguration },
		{
			key = "p",
			mods = "LEADER",
			action = act.ShowLauncherArgs({
				flags = "FUZZY|LAUNCH_MENU_ITEMS|DOMAINS|WORKSPACES",
			}),
		},
		{ key = "P", mods = "CTRL|SHIFT", action = act.ActivateCommandPalette },

		-- Splits (tmux-style + leader)
		{ key = "v", mods = "LEADER", action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }) },
		{ key = "s", mods = "LEADER", action = act.SplitVertical({ domain = "CurrentPaneDomain" }) },
		{ key = "q", mods = "LEADER", action = act.CloseCurrentPane({ confirm = true }) },
		{ key = "z", mods = "LEADER", action = act.TogglePaneZoomState },

		-- Pane navigation (Leader + vim motions, avoids Neovim Ctrl+hjkl conflicts)
		{ key = "h", mods = "LEADER", action = act.ActivatePaneDirection("Left") },
		{ key = "j", mods = "LEADER", action = act.ActivatePaneDirection("Down") },
		{ key = "k", mods = "LEADER", action = act.ActivatePaneDirection("Up") },
		{ key = "l", mods = "LEADER", action = act.ActivatePaneDirection("Right") },

		-- Pane resize mode
		{
			key = "r",
			mods = "LEADER",
			action = act.ActivateKeyTable({ name = "resize_pane", one_shot = false }),
		},

		-- Tabs
		{ key = "c", mods = "LEADER", action = act.SpawnTab("CurrentPaneDomain") },
		{ key = "n", mods = "LEADER", action = act.ActivateTabRelative(1) },
		{ key = "b", mods = "LEADER", action = act.ActivateTabRelative(-1) },
		{ key = "1", mods = "LEADER", action = act.ActivateTab(0) },
		{ key = "2", mods = "LEADER", action = act.ActivateTab(1) },
		{ key = "3", mods = "LEADER", action = act.ActivateTab(2) },
		{ key = "4", mods = "LEADER", action = act.ActivateTab(3) },
		{ key = "5", mods = "LEADER", action = act.ActivateTab(4) },
		{ key = "6", mods = "LEADER", action = act.ActivateTab(5) },
		{ key = "7", mods = "LEADER", action = act.ActivateTab(6) },
		{ key = "8", mods = "LEADER", action = act.ActivateTab(7) },
		{ key = "9", mods = "LEADER", action = act.ActivateTab(8) },

		-- Copy / QuickSelect / Search
		{ key = "[", mods = "LEADER", action = act.ActivateCopyMode },
		{ key = "Space", mods = "LEADER", action = act.QuickSelect },
		{ key = "f", mods = "CTRL|SHIFT", action = act.Search("CurrentSelectionOrEmptyString") },

		-- Clipboard
		{ key = "c", mods = "CTRL|SHIFT", action = act.CopyTo("Clipboard") },
		{ key = "v", mods = "CTRL|SHIFT", action = act.PasteFrom("Clipboard") },

		-- Font size
		{ key = "=", mods = "CTRL", action = act.IncreaseFontSize },
		{ key = "-", mods = "CTRL", action = act.DecreaseFontSize },
		{ key = "0", mods = "CTRL", action = act.ResetFontSize },

		-- Workspaces
		{
			key = "w",
			mods = "LEADER",
			action = act.ShowLauncherArgs({ flags = "FUZZY|WORKSPACES" }),
		},
	}

	config.key_tables = {
		resize_pane = {
			{ key = "h", action = act.AdjustPaneSize({ "Left", 3 }) },
			{ key = "j", action = act.AdjustPaneSize({ "Down", 3 }) },
			{ key = "k", action = act.AdjustPaneSize({ "Up", 3 }) },
			{ key = "l", action = act.AdjustPaneSize({ "Right", 3 }) },
			{ key = "LeftArrow", action = act.AdjustPaneSize({ "Left", 3 }) },
			{ key = "DownArrow", action = act.AdjustPaneSize({ "Down", 3 }) },
			{ key = "UpArrow", action = act.AdjustPaneSize({ "Up", 3 }) },
			{ key = "RightArrow", action = act.AdjustPaneSize({ "Right", 3 }) },
			{ key = "Escape", action = "PopKeyTable" },
			{ key = "Enter", action = "PopKeyTable" },
			{ key = "q", action = "PopKeyTable" },
		},
	}

	config.mouse_bindings = {
		-- Ctrl-click opens hyperlinks
		{
			event = { Up = { streak = 1, button = "Left" } },
			mods = "CTRL",
			action = act.OpenLinkAtMouseCursor,
		},
		-- Right-click pastes from clipboard
		{
			event = { Down = { streak = 1, button = "Right" } },
			mods = "NONE",
			action = act.PasteFrom("Clipboard"),
		},
	}
end

return M
