local wezterm = require("wezterm")
local fs = require("yalms.fs")
local vnix = wezterm.GLOBAL.vnix

---@class VnixActivityMod
---@field load_from_file fun(path: string): VnixRuntime Load activity from file
---@field lookup_focused_pane fun(workspace: string, tab_name?: string): VnixPaneRuntime? Lookup pane from activity
---@field set_focused_pane fun(pane: VnixPaneRuntime) Save pane to activity
local M = {}

---Loads activity file from given path
---@param path string
---@return VnixRuntime
function M.load_from_file(path)
	---@type VnixRuntime
	local res = fs.safe_read_json(path, {})
	res.active_pane = res.active_pane or nil
	res.recency_counter = 0
	res.recency = res.recency or {}

	res.focus = res.focus or {}

	return res
end

function M.lookup_focused_pane(workspace, tab_name)
	local path = workspace
	if tab_name then
		path = path .. "." .. tab_name
	end

	return vnix.runtime.focus[path]
end

function M.set_focused_pane(pane)
	local activity = vnix.runtime
	activity.focus[pane.workspace] = pane
	activity.focus[pane.workspace .. "." .. pane.tab] = pane
end

return M
