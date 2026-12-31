local wezterm = require("wezterm") ---@type Wezterm
local switch_actions = require("vnix.actions.switch")
local mux = require("vnix.mux")
local state = require("vnix.state")
---@type VnixGlobal
local vnix = wezterm.GLOBAL.vnix

---@class VnixRestoreMod
local M = {}

---@param win Window
function M.restore(win)
	local specs = vnix.specs

	if win then
		vnix._window_id = win:window_id()
		win:maximize()
	end

	local domains = {}

	for _, d in pairs(specs.domains) do
		local ok, err = pcall(function()
			local domain = mux.create_domain(d)
			domains[domain.name] = domain
		end)

		if not ok then
			print(err)
		end
	end

	state:set_domains(domains)
	M._notify()
end

function M._notify()
	vnix.is_ready = true

	if not vnix._window_id then
		wezterm.time.call_after(1, M._notify)
		return
	end

	local gui_win = mux.resolve_gui_window(vnix.workspace)
	local pane_state = nil

	--- Lookup last known pane and switch to it
	if vnix.runtime and vnix.runtime.active_pane then
		local ap = vnix.runtime.active_pane

		if ap then
			pane_state = state:find_pane_by_names(ap.workspace, ap.tab, ap.name)
		end
	end

	if gui_win then
		switch_actions.switch_to_pane_action(gui_win, pane_state)
	end
end

return M
