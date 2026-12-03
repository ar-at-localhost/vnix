local wezterm = require("wezterm")
local rpc = require("vnix.rpc")
local events = require("vnix.events")
local state = require("vnix.state")
local activity = require("vnix.activity")
local vnix_mux = require("vnix.mux")

---@type VnixGlobal
local vnix = wezterm.GLOBAL.vnix

---@class VnixSwitchActionsMod
local M = {} ---@type VnixSwitchActionsMod

---@param domain string
function M.switch_to_domain_action(domain)
	vnix_mux.attach_domain(domain)
end

---@param win Window
---@param workspace string
---@param domain string?
function M.switch_to_workspace_action(win, workspace, domain)
	if domain then
		M.switch_to_domain_action(domain)
	end

	win:perform_action(
		wezterm.action.SwitchToWorkspace({
			name = workspace,
		}),
		win:active_pane()
	)
end

---@param win Window
---@param workspace string
---@param tab_idx number 0-based
---@param domain string?
function M.switch_to_tab_action(win, workspace, tab_idx, domain)
	if not workspace or not tab_idx then
		return
	end

	M.switch_to_workspace_action(win, workspace, domain)
	return win:perform_action(wezterm.action.ActivateTab(tab_idx), win:active_pane())
end

---@param win Window
---@param pane VnixPaneRuntime?
function M.switch_to_pane_action(win, pane)
	if not pane then
		wezterm.log_warn("Nullish pane received to switch to!")
		return
	end

	local idx = pane.idx or 0
	M.switch_to_tab_action(win, pane.workspace, pane.tab_idx, pane.domain)
	win:perform_action(wezterm.action.ActivatePaneByIndex(idx), win:active_pane())
	vnix.runtime.active_pane = pane
	activity.set_focused_pane(pane)
	M._update_recency()
	win:perform_action(wezterm.action.ClearKeyTableStack, win:active_pane())
end

---@param domain VnixDomainRuntime
---@param opts? { noload?: boolean }
function M.switch_to_domain(domain, opts)
	if domain.lazy and not domain.lazy_loaded then
		if opts and opts.noload then
			return
		end

		return state:load_domain(domain)
	end
end

---Switch to a workspace, restoring focus to the exact tab (and pane when its
---index is reliable). Falls back to the first tab's root pane when there's no
---focus history for the workspace. Lazy workspaces are loaded unless `noload`.
---@param win Window
---@param workspace VnixWorkspaceRuntime
---@param workspace_idx integer
---@param opts? { noload?: boolean, workspace_only?: boolean } When true, never lazy-load (used by direct key navigation)
function M.switch_to_workspace(win, workspace, workspace_idx, opts)
	---@type VnixDomainRuntime?
	local domain = state:find_domain_by_name(workspace.domain)

	if not domain then
		print("No such domain:", workspace.domain)
		return
	elseif domain and domain.lazy and not domain.lazy_loaded then
		domain = M.switch_to_domain(domain) --[[@as VnixDomainRuntime]]
		workspace = state:find_workspace_by_name(workspace.name) --[[@as VnixWorkspaceRuntime]]
	end

	if workspace and (workspace.lazy and not workspace.lazy_loaded) then
		if opts and opts.noload then
			return
		end

		---@diagnostic disable-next-line: cast-type-mismatch
		workspace = state:load_workspace(workspace, workspace_idx)
	end

	if opts and opts.workspace_only then
		return
	end

	local pane = activity.lookup_focused_pane(workspace.name) or workspace.tabs[1].pane
	M.switch_to_pane_action(win, pane)
	return workspace
end

---Switch to a tab, restoring the pane last focused within it (else its root
---pane). Lazy tabs are loaded unless `noload` is set.
---@param win Window
---@param workspace VnixWorkspaceRuntime
---@param tab VnixTabRuntime
---@param tab_idx integer
---@param opts? { noload?: boolean } When true, never lazy-load (used by direct key navigation)
function M.switch_to_tab(win, workspace, tab, tab_idx, opts)
	if (tab.lazy and not tab.lazy_loaded) and not (opts and opts.noload) then
		tab = state:load_tab(workspace.name, tab, tab_idx)
	end

	local pane = activity.lookup_focused_pane(workspace.name, tab.name) or tab.pane
	M.switch_to_pane_action(win, pane)
end

---@param win Window
function M.sync_pane(win)
	local pane = win:active_pane()
	local pane_state = state:find_pane_by_id(pane and pane:pane_id() or 0)
	vnix.runtime.active_pane = pane_state or vnix.runtime.active_pane
	if pane_state then
		activity.set_focused_pane(pane_state)
	end
	M._update_recency()
end

function M._update_recency()
	if vnix.runtime.active_pane then
		vnix.runtime.recency_counter = vnix.runtime.recency_counter + 1
		vnix.runtime.recency[tostring(vnix.runtime.active_pane.id)] = vnix.runtime.recency_counter
		state:_save()
	end
end

wezterm.on("vnix:switch", function(win, pane)
	-- Validate input parameters
	if not win or not pane or not vnix then
		return
	end

	---@type UIMessageSwitchReqData
	local req_data = vnix.runtime.recency or {}
	rpc.dispatch(win, pane, "switch", req_data)
end)

events.make_event(
	"vnix:switch-to-pane",
	---@param win Window
	---@param id integer
	---@param force? boolean
	function(win, id, force)
		local pane = state:find_pane_by_id(id)
		if pane or force then
			M.switch_to_pane_action(win, pane)
		end
	end
)

events.make_event(
	"vnix:switch-to-last-active-pane",
	---@param win Window
	function(win)
		M.switch_to_pane_action(win, vnix.runtime.active_pane)
	end
)

events.make_event(
	"vnix:switch-by-names",
	---@param win Window
	---@param workspace_name string
	---@param tab_name string
	---@param pane_name string
	---@param ctx 'pane' | 'tab' | 'workspace' Context of the switch picker selection
	function(win, workspace_name, tab_name, pane_name, ctx)
		local pane, _, tab, ti, workspace, wi = state:find_pane_by_names(workspace_name, tab_name, pane_name)

		if not pane or not tab or not ti or not workspace or not wi then
			error("No such pane.")
		end

		-- Route through focus-restoring actions so both direct navigation and the
		-- switch picker land on the exact tab (and pane) rather than a defaulted one.
		if ctx == "workspace" then
			M.switch_to_workspace(win, workspace, wi)
			return
		elseif ctx == "tab" then
			M.switch_to_tab(win, workspace, tab, ti)
			return
		end

		M.switch_to_pane_action(win, pane)
	end
)

return M
