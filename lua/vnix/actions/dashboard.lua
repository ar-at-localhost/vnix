local wezterm = require("wezterm")
local rpc = require("vnix.rpc")

wezterm.on("vnix:dashboard", function(win, pane)
	rpc.dispatch(win, pane, "dashboard")
end)
