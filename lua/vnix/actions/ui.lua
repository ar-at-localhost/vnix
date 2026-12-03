local wezterm = require("wezterm")
local rpc = require("vnix.rpc")

---Resolve the vnix GUI window (and its active pane) for message handling.
---Prefers the window recorded at restore time via vnix._window_id; falls back
---to the first GUI window.
---@return Window? win
---@return Pane? pane
local function resolve_window()
	local vnix = wezterm.GLOBAL.vnix
	local gui_windows = (wezterm.gui and wezterm.gui.gui_windows and wezterm.gui.gui_windows()) or {}

	for _, win in ipairs(gui_windows) do
		if vnix._window_id and win:window_id() == vnix._window_id then
			return win, win:active_pane()
		end
	end

	local win = gui_windows[1]
	if win then
		return win, win:active_pane()
	end

	return nil, nil
end

---Event: Message channel inbound payload (from nvim via vnix:message)
---@param payload unknown
wezterm.on("vnix:message", function(payload)
	if not payload or type(payload) ~= "table" then
		return
	end

	wezterm.log_info(string.format("vnix: received %s from nvim", payload.type or "?"))

	local win, pane = resolve_window()
	pcall(function()
		rpc.parse(win, pane, payload)
	end)
end)

---Event: UI Request
---@param args UIMessageReqBase
---@param cb fun()?
wezterm.on("vnix:ui-req", function(args, cb)
	wezterm.log_info(string.format("vnix: ui request %s -> nvim", args.type))

	local ok, err = pcall(wezterm.message.send, args)
	if not ok then
		wezterm.log_error(string.format("vnix:ui-req failed to send: %s", tostring(err)))
	end

	if cb then
		cb()
	end
end)
