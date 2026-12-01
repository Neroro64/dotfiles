local wezterm = require("wezterm")

local M = {}

function M.apply(config)
	config.font = wezterm.font_with_fallback({
		-- { family = "MonoLisa" },
		{ family = "JetBrains Mono", weight = "Medium" },
		{ family = "Cascadia Code" },
		{ family = "Symbols Nerd Font Mono" },
	})

	config.font_size = 11.5
	config.line_height = 1.1
	config.cell_width = 1.0

	config.harfbuzz_features = { "calt=1", "clig=1", "liga=1" }
	config.warn_about_missing_glyphs = false

	config.window_frame = {
		font = wezterm.font_with_fallback({
			-- { family = "MonoLisa", weight = "Bold" },
			{ family = "JetBrains Mono", weight = "Bold" },
			{ family = "Symbols Nerd Font Mono" },
		}),
		font_size = 10.5,
		active_titlebar_bg = "#1e1e20",
		inactive_titlebar_bg = "#1e1e20",
	}
end

return M
