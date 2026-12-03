local wezterm = require("wezterm")
local tbl = require("yalms.tbl")
local specials = require("vnix.keys.specials")
local act = wezterm.action

---@type VnixKeyGroup
local org = {
	keys = {
		reload = {
			key = "o",
			mods = "LEADER",
			action = act.ActivateKeyTable({
				name = "org",
			}),
			description = "Org",
		},
	},
	tables = {
		org = tbl.deep_merge(specials.keys, {
			break_timer = {
				key = "b",
				mods = "",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-clock", win, pane, { target = "" })
				end),
				description = "Org: Begin / Break Timer",
			},
			break_timer_with_pick = {
				key = "B",
				mods = "SHIFT",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-clock", win, pane, { target = "pick" })
				end),
				description = "Org: Break (with Pick) Timer",
			},
			break_timer_with_memo = {
				key = "B",
				mods = "CTRL|SHIFT",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-clock", win, pane, { target = "memo" })
				end),
				description = "Org: Break (with Memo) Timer",
			},
			capture = {
				key = "c",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit(
						"vnix:org-capture",
						win,
						pane,
						---@type UIMessageOrgCatpureReq
						{
							kind = "capture",
						}
					)
				end),
				description = "Org: Capture",
			},
			capture_interactive = {
				key = "C",
				mods = "SHIFT",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit(
						"vnix:org-capture",
						win,
						pane,
						---@type UIMessageOrgCatpureReq
						{
							kind = "capture",
							template = "pick",
						}
					)
				end),
				description = "Org: Capture interactive",
			},
			edit_clocked_in_task = {
				key = "e",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-edit", win, pane)
				end),
				description = "Org: Edit currently clocked item",
			},
			files = {
				key = "f",
				mods = "",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-files", win, pane)
				end),
				description = "Org: Files",
			},
			clock_in = {
				key = "i",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-clock", win, pane, { clock_in = true })
				end),
				description = "Org: Clock in to default",
			},
			clock_in_memo = {
				key = "m",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-clock", win, pane, { clock_in = true, target = "memo" })
				end),
				description = "Org: Capture task to clock in (workspace)",
			},
			clock_in_pick = {
				key = "p",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-clock", win, pane, { clock_in = true, target = "pick" })
				end),
				description = "Org: Pick task to clock in",
			},
			clock_out = {
				key = "o",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-clock", win, pane, {
						clock_out = true,
					})
				end),
				description = "Org: Clock out",
			},
			summary = {
				key = "s",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-summary", win, pane, "d")
				end),
				description = "Org: Daily Summary",
			},
			summary_weekly = {
				key = "S",
				mods = "SHIFT",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-summary", win, pane, "w")
				end),
				description = "Org: Weekly Summary",
			},
			summary_monthly = {
				key = "s",
				mods = "CTRL",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-summary", win, pane, "m")
				end),
				description = "Org: Monthly Summary",
			},
			tasks = {
				key = "t",
				mods = "",
				action = wezterm.action_callback(function(win, pane)
					wezterm.emit("vnix:org-tasks", win, pane)
				end),
				description = "Org: Tasks",
			},
		}),
	},
}

return org
