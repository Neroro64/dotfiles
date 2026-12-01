local wezterm = require("wezterm")

local config = wezterm.config_builder()

-- Default shell: FrostShell-Preview
config.default_prog = { "C:/Program Files/FrostShell-Preview/pwsh.exe", "-NoLogo" }

-- Launch menu for quick shell switching (Leader + p)
config.launch_menu = {
	{
		label = "FrostShell Preview",
		args = { "C:/Program Files/FrostShell-Preview/pwsh.exe", "-NoLogo" },
	},
	{
		label = "PowerShell 7",
		args = { "pwsh.exe", "-NoLogo" },
	},
	{
		label = "Windows PowerShell",
		args = { "powershell.exe", "-NoLogo" },
	},
	{
		label = "Command Prompt",
		args = { "cmd.exe" },
	},
}

-- General behavior
config.automatically_reload_config = true
config.check_for_updates = false
config.allow_win32_input_mode = true
config.window_close_confirmation = "AlwaysPrompt"
config.skip_close_confirmation_for_processes_named = {
	"bash",
	"sh",
	"zsh",
	"fish",
	"tmux",
	"nu",
	"cmd.exe",
	"pwsh.exe",
	"powershell.exe",
}

-- Apply modular configuration
require("config.appearance").apply(config)
require("config.fonts").apply(config)
require("config.keys").apply(config)
require("config.quickselect").apply(config)
require("config.events").setup()

return config
