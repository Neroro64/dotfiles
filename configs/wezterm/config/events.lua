local wezterm = require("wezterm")

local M = {}

local function basename(path)
	if not path then
		return ""
	end
	return path:match("([^/\\]+)[/\\]?$") or path
end

function M.setup()
	wezterm.on("format-tab-title", function(tab, tabs, panes, config, hover, max_width)
		local title = tab.tab_title
		if not title or #title == 0 then
			local pane = tab.active_pane
			local process = basename(pane.foreground_process_name)
			local cwd_uri = pane.current_working_dir
			local cwd = cwd_uri and basename(cwd_uri.file_path) or ""

			if process == "pwsh.exe" or process == "powershell.exe" or process == "cmd.exe" then
				title = (#cwd > 0) and cwd or process:gsub("%.exe$", "")
			elseif #process > 0 then
				title = process:gsub("%.exe$", "")
			else
				title = pane.title
			end
		end

		local index = tab.tab_index + 1
		local zoomed = tab.active_pane.is_zoomed and " [Z]" or ""
		local text = string.format(" %d: %s%s ", index, title, zoomed)

		if #text > max_width then
			text = wezterm.truncate_right(text, max_width - 1) .. " "
		end

		return {
			{ Text = text },
		}
	end)
end

return M
