local wezterm = require("wezterm")
local rpc = require("vnix.rpc")

wezterm.on("vnix:inspect", function(win, pane)
	rpc.dispatch(win, pane, "inspect")
end)
