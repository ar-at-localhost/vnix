local wezterm = require("wezterm")
local act = wezterm.action

---@type VnixKeyGroup
local common = {
	keys = {
		dashboard = {
			key = "d",
			mods = "LEADER",
			action = act.EmitEvent("vnix:dashboard"),
			description = "Dashboard",
		},
		create = {
			key = "+",
			mods = "LEADER|SHIFT",
			action = act.EmitEvent("vnix:create"),
			description = "Create new",
		},
		kill = { key = ";", mods = "LEADER", action = act.EmitEvent("vnix:kill"), description = "Kill" },
		persist = {
			key = "P",
			mods = "LEADER|SHIFT",
			action = wezterm.action_callback(function(win, pane)
				wezterm.emit("vnix:persist", win, pane, "secondary")
			end),
			description = "Persist",
		},
		persist_primary = {
			key = "P",
			mods = "LEADER|CTRL",
			action = wezterm.action_callback(function(win, pane)
				wezterm.emit("vnix:persist", win, pane, "primary")
			end),
			description = "Persist (Primary)",
		},
		quit = {
			key = "Q",
			mods = "LEADER|SHIFT",
			action = act.EmitEvent("vnix:quit"),
			description = "Quit Vnix",
		},
	},
	tables = {},
}

return common
