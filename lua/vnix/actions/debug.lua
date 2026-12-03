local wezterm = require("wezterm")
local rpc = require("vnix.rpc")

wezterm.on(
	"window-config-reloaded",
	---@param win Window
	---@param pane Pane
	function(win, pane)
		local debug = require("vnix.debug")
		debug.handle_reload()
	end
)

wezterm.on(
	"vnix:debug",
	---cb
	---@param win Window
	---@param pane Pane
	function(win, pane)
		rpc.dispatch(win, pane, "debug")
	end
)

wezterm.on(
	"vnix:debug-run-lua",
	---cb
	---@param win Window
	---@param pane Pane
	---@param data UIMessageDebugResp
	function(win, pane, data)
		local ok = false
		local result = ""

		if not data or not data.data or data.data.type ~= "run" then
			return
		end

		local src = data.data.lua
		local chunk, err = load(src)

		if not chunk then
			ok = false
			result = "Syntax error: " .. tostring(err)
		else
			ok, result = pcall(chunk)
		end

		---@type UIMessageDebugRespData
		local reply_data = {
			id = data.id,
			ok = ok,
			result = result,
			type = "run",
			lua = "",
		}

		rpc.dispatch(win, pane, "debug", reply_data)
	end
)
