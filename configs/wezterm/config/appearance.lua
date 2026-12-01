local wezterm = require("wezterm")

local M = {}

function M.apply(config)
	-- Rendering & performance
	config.front_end = "WebGpu"
	config.webgpu_power_preference = "HighPerformance"
	config.max_fps = 120
	config.animation_fps = 60

	-- Color scheme
	config.color_scheme = "Mona Lisa (Gogh)"

	-- Window chrome
	config.window_decorations = "INTEGRATED_BUTTONS|RESIZE"
	config.integrated_title_button_style = "Windows"
	config.integrated_title_button_alignment = "Right"
	config.window_background_opacity = 1.0
	config.adjust_window_size_when_changing_font_size = false

	config.window_padding = {
		left = 10,
		right = 10,
		top = 8,
		bottom = 8,
	}

	config.initial_cols = 130
	config.initial_rows = 34

	-- Inactive pane dimming
	config.inactive_pane_hsb = {
		saturation = 0.85,
		brightness = 0.72,
	}

	-- Tab bar
	config.use_fancy_tab_bar = false
	config.tab_bar_at_bottom = false
	config.hide_tab_bar_if_only_one_tab = false
	config.show_new_tab_button_in_tab_bar = true
	config.tab_max_width = 32

	config.colors = {
		tab_bar = {
			background = "#1e1e20",
			inactive_tab_edge = "#3b3b40",
			active_tab = {
				bg_color = "#2d2a2e",
				fg_color = "#fff1f3",
				intensity = "Bold",
			},
			inactive_tab = {
				bg_color = "#1e1e20",
				fg_color = "#8b8486",
			},
			inactive_tab_hover = {
				bg_color = "#282629",
				fg_color = "#d6c8ca",
			},
			new_tab = {
				bg_color = "#1e1e20",
				fg_color = "#8b8486",
			},
			new_tab_hover = {
				bg_color = "#282629",
				fg_color = "#fff1f3",
			},
		},
	}

	-- Cursor & bell
	config.default_cursor_style = "SteadyBlock"
	config.cursor_blink_rate = 0
	config.audible_bell = "Disabled"
	config.visual_bell = {
		fade_in_duration_ms = 60,
		fade_out_duration_ms = 120,
		target = "CursorColor",
	}

	-- Scrollback & scrollbar
	config.scrollback_lines = 10000
	config.enable_scroll_bar = false
	config.scroll_to_bottom_on_input = true
end

return M
