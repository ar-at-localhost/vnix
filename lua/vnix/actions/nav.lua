local wezterm = require("wezterm")
local state = require("vnix.state")
local switch_actions = require("vnix.actions.switch")
local vnix = wezterm.GLOBAL.vnix ---@type VnixGlobal

-- Helper to perform a WezTerm action and refresh vnix state
local function navigate(win, pane, action)
	win:perform_action(action, pane)
	switch_actions.sync_pane(win)
end

---@param win Window
---@param pane Pane
---@param offset? integer
---@diagnostic disable-next-line: unused-local
local function switch_workspace(win, pane, offset)
	local active_pane = vnix.runtime.active_pane

	if not active_pane then
		return
	end

	local current_workspace, idx = state:find_workspace_by_name(active_pane.workspace)
	if not current_workspace or not idx then
		return
	end

	local workspaces = state:get_workspaces(active_pane.domain)
	if #workspaces <= 1 then
		return
	end

	---@type VnixWorkspaceRuntime
	local target = nil
	while true do
		idx = ((idx - 1 + offset) % #workspaces) + 1
		local candidate = workspaces[idx]

		if not candidate or candidate.id == current_workspace.id then
			-- wrapped around, no valid workspace found
			break
		end

		if not candidate.lazy or candidate.lazy_loaded then
			target = candidate
			break
		end
	end

	if not target then
		return
	end

	switch_actions.switch_to_workspace(win, target, idx, { noload = true })
end

---Switch to the first / last non-lazy workspace
---@param win Window
---@param pane Pane
---@param first boolean
---@diagnostic disable-next-line: unused-local
local function switch_workspace_edge(win, pane, first)
	local active_pane = vnix.runtime.active_pane
	if not active_pane then
		return
	end

	local workspaces = state:get_workspaces()
	local target ---@type VnixWorkspaceRuntime
	local idx ---@type integer

	if first then
		for i, w in ipairs(workspaces) do
			if not w.lazy or w.lazy_loaded then
				target = w
				idx = i
				break
			end
		end
	else
		for i = #workspaces, 1, -1 do
			local w = workspaces[i]
			if not w.lazy or w.lazy_loaded then
				target = w
				idx = i
				break
			end
		end
	end

	if not target then
		return
	end

	switch_actions.switch_to_workspace(win, target, idx, { noload = true })
end

---Tab navigation (relative to current tab)
---@param win Window
---@param pane Pane
---@param offset_or_idx? integer Provide +1/-1 or exact index (except 1 - which will be taken as `offset`)
---@diagnostic disable-next-line: unused-local
local function switch_tab(win, pane, offset_or_idx)
	local active_pane = vnix.runtime.active_pane
	---@type VnixTabRuntime?, integer?
	local target, tab_idx

	if active_pane then
		local workspace = state:find_workspace_by_name(active_pane.workspace)

		if workspace then
			local active_tab, ti = state:find_tab_by_id(workspace, active_pane.tab_id)
			tab_idx = ti

			if active_tab and tab_idx then
				while true do
					tab_idx = (((tab_idx - 1) + offset_or_idx) % #workspace.tabs) + 1
					local candidate = workspace.tabs[tab_idx]

					-- wrapped around, no valid tab found
					if not candidate or candidate.id == active_tab.id then
						break
					end

					-- valid tab found
					if (not candidate.lazy) or candidate.lazy_loaded then
						target = candidate
						break
					end

					-- lazy and not loaded: skip, continue iterating
				end
			end
		end

		if workspace and target and tab_idx then
			switch_actions.switch_to_tab(win, workspace, target, tab_idx, { noload = true })
		end
	end
end

---Tab navigation
---@param win Window
---@param pane Pane
---@param nth integer | '$'
---@diagnostic disable-next-line: unused-local
local function goto_tab(win, pane, nth)
	local active_pane = vnix.runtime.active_pane

	if active_pane then
		local workspace = state:find_workspace_by_name(active_pane.workspace)

		if workspace then
			local idx = (type(nth) == "string" and #workspace.tabs) or nth --[[@as integer]]
			local target = workspace.tabs[idx]
			if target then
				switch_actions.switch_to_tab(win, workspace, target, idx)
			end
		end
	end
end

-- Pane navigation
wezterm.on("vnix:nav-pane-left", function(win, pane)
	navigate(win, pane, wezterm.action({ ActivatePaneDirection = "Left" }))
end)

wezterm.on("vnix:nav-pane-right", function(win, pane)
	navigate(win, pane, wezterm.action({ ActivatePaneDirection = "Right" }))
end)

wezterm.on("vnix:nav-pane-up", function(win, pane)
	navigate(win, pane, wezterm.action({ ActivatePaneDirection = "Up" }))
end)

wezterm.on("vnix:nav-pane-down", function(win, pane)
	navigate(win, pane, wezterm.action({ ActivatePaneDirection = "Down" }))
end)

-- Tab navigation
wezterm.on("vnix:nav-tab-next", function(win, pane)
	switch_tab(win, pane, 1)
end)

wezterm.on("vnix:nav-tab-prev", function(win, pane)
	switch_tab(win, pane, -1)
end)

wezterm.on("vnix:nav-goto-tab", function(win, pane, n)
	goto_tab(win, pane, n)
end)

-- Workspace navigation
wezterm.on("vnix:nav-workspace-next", function(win, pane)
	switch_workspace(win, pane, 1)
end)

wezterm.on("vnix:nav-workspace-prev", function(win, pane)
	switch_workspace(win, pane, -1)
end)

wezterm.on("vnix:nav-workspace-first", function(win, pane)
	switch_workspace_edge(win, pane, true)
end)

wezterm.on("vnix:nav-workspace-last", function(win, pane)
	switch_workspace_edge(win, pane, false)
end)
