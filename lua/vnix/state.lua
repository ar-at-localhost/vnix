local wezterm = require("wezterm")
local vnix_mux = require("vnix.mux")
local env = require("common.env")
local vnix = wezterm.GLOBAL.vnix

---@class VnixStateMod
---@field _write? table<number, 1>
local M = {
	_write = {},
} ---@type VnixStateMod
M.__index = M

function M:new()
	local o = setmetatable({}, self)
	return o
end

---@param action fun()
---@param opts? { reset_workspace?: VnixWorkspaceRuntime | true, reset_domain?: VnixDomainRuntime | true}
function M:_make_mutation(action, opts)
	table.insert(self._write, 1)
	action()

	if opts then
		if opts.reset_domain or opts.reset_workspace then
			local domains = vnix.runtime.domains

			if type(opts.reset_domain) == "table" then
				local d = opts.reset_domain
				---@cast d VnixDomainsRuntime
				domains = { d }
			end

			for _, _ in pairs(domains) do
				-- Reindex pane/tab indices from live WezTerm state
				local state_actions = require("vnix.actions.state")
				if type(opts.reset_workspace) == "table" then
					local windows = wezterm.mux.all_windows()
					for _, mux_win in ipairs(windows) do
						if mux_win:get_workspace() == opts.reset_workspace.name then
							for _, tab in ipairs(mux_win:tabs()) do
								state_actions.reset_panes_info(opts.reset_workspace.name, tab)
							end
						end
					end
				else
					state_actions.reset_all_panes_info()
				end
			end
		end

		self:reset_flat_state()
	end

	table.remove(self._write)
	if #self._write <= 0 then
		self:_save()
	end
end

---@param _ VnixStateMod
function M._save(_)
	pcall(function()
		wezterm.message.send({ kind = "runtime", data = vnix.runtime })
	end)
end

---@param domain VnixDomainRuntime
function M:load_domain(domain)
	local updated = domain
	updated.lazy_loaded = true
	local workspaces = {}

	for _, value in ipairs(domain.workspaces) do
		local w = vnix_mux.create_workspace(value)
		table.insert(workspaces, w)
	end

	updated.workspaces = workspaces
	M:save_domain(updated)
	return updated
end

---@param workspace VnixWorkspace
---@param index integer
function M:load_workspace(workspace, index)
	local updated = workspace

	self:_make_mutation(
		function()
			local w = vnix_mux.create_workspace(workspace, true, index)
			w.lazy_loaded = true
			M:save_workspace(w)
			updated = w
		end,
		---@cast updated VnixWorkspaceRuntime
		{ reset_workspace = updated }
	)

	---@cast updated VnixWorkspaceRuntime
	return updated
end

---@param _ VnixStateMod
---@param workspace_name string
---@param tab VnixTab
---@param idx integer index (1-based)
function M.load_tab(_, workspace_name, tab, idx)
	local workspace = M:find_workspace_by_name(workspace_name)
	if not workspace then
		error("Failed to acquire workspace!")
	end

	tab.env = env.merge_env(workspace.env or {}, tab.env or {})
	tab = vnix_mux.create_tab(tab, workspace, nil, idx - 1)
	tab.lazy_loaded = true
	M:save_tab(tab, idx)

	---@cast tab VnixTabRuntime
	return tab
end

---Set domains state
---@param domains VnixDomainsRuntime
function M:set_domains(domains)
	self:_make_mutation(function()
		vnix.runtime.domains = domains
	end, { reset_domain = true })
end

---Set workspace's state
---@param workspaces VnixWorkspaceRuntime[]
function M:set_workspaces(workspaces)
	self:_make_mutation(function()
		-- Legacy fallback: find 'default' domain and set its workspaces
		local default_domain = M:find_domain_by_name("default")
		if default_domain then
			default_domain.workspaces = workspaces
		end
	end, { reset_workspace = true })
end

---Save a domain
---@param domain VnixDomainRuntime Stateful workspace
function M:save_domain(domain)
	self:_make_mutation(function()
		vnix.runtime.domains[domain.name] = domain
	end, {
		reset_domain = domain,
	})
end

---Save a workspace
---@param workspace VnixWorkspaceRuntime Stateful workspace
---@param at? integer
function M:save_workspace(workspace, at)
	self:_make_mutation(function()
		local domain = M:find_domain_by_name(workspace.domain or "local")
		if not domain then
			error("No such domain: " .. tostring(workspace.domain))
		end

		local found_index = nil
		for i, existing_workspace in ipairs(domain.workspaces) do
			if existing_workspace.name == workspace.name then
				found_index = i
				break
			end
		end

		if found_index then
			domain.workspaces[found_index] = workspace
		else
			-- If 'at' is provided, insert at that position, otherwise append
			table.insert(domain.workspaces, at or (#domain.workspaces + 1), workspace)
		end

		vnix.runtime.domains[workspace.domain] = domain
	end, {
		reset_workspace = workspace,
	})
end

---Get all domains
---@param _ VnixStateMod
---@return VnixDomainsRuntime
function M.get_domains(_)
	return vnix.runtime.domains or {}
end

---Get all workspaces across all domains
---@param domain? string
---@return VnixWorkspaceRuntime[]
function M:get_workspaces(domain)
	local all = {}
	for _, d in pairs(self:get_domains()) do
		if (not domain) or (domain ~= d.name) then
			for _, w in ipairs(d.workspaces) do
				table.insert(all, w)
			end
		end
	end
	return all
end

---Remove a workspace
---@param domain_name? string
function M:remove_workspace(workspace_name, domain_name)
	self:_make_mutation(function()
		local domain = M:find_domain_by_name(domain_name or "default")
		if not domain then
			error("No such domain: " .. (domain_name or "default"))
		end

		local new_workspaces = {}
		local removed = false
		for _, w in ipairs(domain.workspaces) do
			if w.name ~= workspace_name then
				table.insert(new_workspaces, w)
			else
				removed = true
			end
		end
		if not removed then
			error(string.format("Workspace %s not found in domain %s", workspace_name, domain_name))
		end
		domain.workspaces = new_workspaces
	end, {
		reset_domain = true,
	})
end

---Find workspace
---@param name string
---@param domain? string
---@return VnixWorkspaceRuntime? workspace
---@return integer? index
function M:find_workspace_by_name(name, domain)
	for _, d in pairs(self:get_domains()) do
		for idx, workspace in ipairs(d.workspaces) do
			if workspace.name == name and (not domain or domain == workspace.domain) then
				return workspace, idx
			end
		end
	end
end

---Save a new tab to the state
---@param tab VnixTabRuntime Target tab
---@param at? integer position of insertion
---@return VnixWorkspaceRuntime workspace workspace of insertion
---@return VnixTabRuntime tab inserted tab
---@return number idx index of inserted tab
function M:save_tab(tab, at)
	local idx
	local workspace, workspace_index = M:find_workspace_by_name(tab.workspace)

	self:_make_mutation(function()
		if not workspace then
			error("No such workspace:" .. tostring(tab.workspace))
		end

		idx = at or (#workspace.tabs + 1)
		local tabs = {}

		for i, v in ipairs(workspace.tabs) do
			if i ~= at then
				table.insert(tabs, v)
			end
		end

		table.insert(tabs, idx, tab)
		workspace.tabs = tabs
		self:save_workspace(workspace, workspace_index)
	end)

	---@cast workspace VnixWorkspaceRuntime
	return workspace, tab, idx
end

---Remove a tab
---@param workspace VnixWorkspaceRuntime target workspace
---@param idx integer index of tab to be remove (1-based)
---@return integer count the new length of tabs in workspace
---@return integer idx removed tab's index
function M:remove_tab(workspace, idx)
	self:_make_mutation(function()
		local tabs = {}

		for i, v in ipairs(workspace.tabs) do
			if i ~= idx then
				table.insert(tabs, v)
			end
		end

		workspace.tabs = tabs
	end)

	return #workspace.tabs, idx
end

---Update pane
---@param pane Pane
function M:update_pane(pane)
	local id = pane:pane_id()

	self:_make_mutation(function()
		local pane_state, _, _, w, wi = M:find_pane_by_id(id)

		if not pane_state or not w or not wi then
			error(string.format("No such pane: %d", id))
		end

		local d = pane:get_dimensions()
		pane_state.size = {
			width = d.cols,
			height = d.viewport_rows,
		}

		self:save_workspace(w, wi)
	end)

	return id
end

function M:remove_pane(pane)
	self:_make_mutation(function()
		local workspaces = M:get_workspaces()

		for _, w in ipairs(workspaces) do
			if w.name == pane.workspace then
				for i, tab in ipairs(w.tabs) do
					if tab.name == pane.tab then
						local found = M:_find_pane(tab.pane, pane)

						if found and found.right and found.right.id == pane.id then
							found.right = pane.right or pane.bottom
						elseif found and found.bottom and found.bottom.id == pane.id then
							found.bottom = pane.right or pane.bottom
						elseif tab.pane.id == pane.id then
							table.remove(w.tabs, i)
						end

						return
					end
				end
			end
		end
	end)
end

---@param _ VnixStateMod
function M.find_pane(_, workspace_name, tab_id, pane_id)
	local workspaces = M:get_workspaces()
	for _, w in ipairs(workspaces) do
		if w.name == workspace_name then
			for _, tab in ipairs(w.tabs) do
				if tab.id == tab_id and tab.pane then
					return M:_dfs_find(tab.pane, pane_id)
				end
			end
			return nil
		end
	end

	return nil
end

---@param _ VnixStateMod
---@param workspace_name string
---@param tab_name string
---@param pane_name string
---@return VnixPaneRuntime? pane
---@return VnixPaneRuntime? parent_pane
---@return VnixTabRuntime? tab
---@return integer? tab_index
---@return VnixWorkspaceRuntime? workspace
---@return integer? workspace_index
---@return VnixDomainRuntime? domain
function M.find_pane_by_names(_, workspace_name, tab_name, pane_name)
	local domains = M:get_domains()
	for _, domain in pairs(domains) do
		for wi, workspace in ipairs(domain.workspaces) do
			if workspace.name == workspace_name then
				for ti, tab in ipairs(workspace.tabs) do
					if tab.name == tab_name and tab.pane then
						local found, parent = M:_dfs_find(tab.pane, pane_name)
						if found then
							return found, parent, tab, ti, workspace, wi, domain
						end
					end
				end

				return
			end
		end
	end
end

---@param _ VnixStateMod
function M._find_pane(_, source, target)
	if (not source or not target) or (source and target and source.id == target.id) then
		return nil
	end

	if (source.right and source.right.id == target.id) or (source.bottom and source.bottom.id == target.id) then
		return source
	end

	if source.right then
		local found = M:_find_pane(source.right, target)

		if found then
			return found
		end
	end

	if source.bottom then
		local found = M:_find_pane(source.bottom, target)

		if found then
			return found
		end
	end

	return nil
end

---Depth first search for pane by id, name or check
---@param _ VnixStateMod
---@param node VnixPaneRuntime
---@param pane_id_or_name? string|number name or id of the pane
---@param check? fun(node: VnixPaneRuntime): boolean
---@return VnixPaneRuntime? found  The found pane
---@return VnixPaneRuntime? parent The parent pane
function M._dfs_find(_, node, pane_id_or_name, check)
	if node then
		if
			(type(pane_id_or_name) == "string" and node.name == pane_id_or_name)
			or ((type(pane_id_or_name) == "number") and node.id == pane_id_or_name)
			or check and check(node)
		then
			return node, nil
		end

		-- search right
		local found, parent = M:_dfs_find(node.right, pane_id_or_name, check)
		if found then
			return found, parent or node
		end

		-- search bottom
		found, parent = M:_dfs_find(node.bottom, pane_id_or_name, check)
		if found then
			return found, parent or node
		end
	end

	return nil, nil
end

---Traverse a pane node
---@generic T
---@param _ VnixStateMod
---@param node T
---@param cb fun(node: T)
---@return nil
function M.traverse_pane(_, node, cb)
	---@cast node VnixPane
	if not node then
		return nil
	end

	M:traverse_pane(node.right, cb)
	M:traverse_pane(node.bottom, cb)
	cb(node)
end

---Traverse all panes in state
---@param _ VnixStateMod
---@param cb fun(p: VnixPaneRuntime, t: VnixTabRuntime, w: VnixWorkspaceRuntime,  wi: integer, ti: integer, d: VnixDomainRuntime)
---@return nil
function M.traverse_all_panes(_, cb)
	local domains = M:get_domains()
	for _, domain in pairs(domains) do
		for wi, w in ipairs(domain.workspaces) do
			for ti, tab in ipairs(w.tabs) do
				M:traverse_pane(tab.pane, function(p)
					cb(p, tab, w, wi, ti, domain)
				end)
			end
		end
	end
end

---Find a tab by Wezterm ID
---@param _ VnixStateMod
---@param workspace VnixWorkspaceRuntime
---@return VnixTabRuntime?
---@return integer?
function M.find_tab_by_id(_, workspace, id)
	for i, tab in ipairs(workspace.tabs) do
		if tab.id == id then
			return tab, i
		end
	end
end

---@param _ VnixStateMod
function M.find_domain_by_name(_, name)
	return vnix.runtime.domains[name]
end

---Find pane by id or return first maching the check
---@param _ VnixStateMod
---@param id? integer
---@param check? fun(p:VnixPaneRuntime, t: VnixTabRuntime, w: VnixWorkspaceRuntime): boolean
---@return VnixPaneRuntime? pane Pane
---@return VnixTabRuntime? tab Tab
---@return integer? tab_index Tab index (1-based)
---@return VnixWorkspaceRuntime? workspace workspace
---@return integer? workspace_index Index of the workspace (1-based)
---@return VnixPaneRuntime? parent_node Parent of the pane
---@return VnixDomainRuntime? domain Domain
function M.find_pane_by_id(_, id, check)
	local domains = M:get_domains()
	for _, d in pairs(domains) do
		for wi, w in ipairs(d.workspaces) do
			for ti, tab in ipairs(w.tabs) do
				if not id and tab.pane then
					return tab.pane, tab, ti, w, wi, nil, d
				end

				local pane, parent_pane = M:_dfs_find(tab.pane, id, check)

				if pane then
					return pane, tab, ti, w, wi, parent_pane, d
				end
			end
		end
	end
end

---@param _ VnixStateMod
function M.reset_flat_state(_)
	local out = {} ---@type VnixPanesFlat
	local counter = 10000

	M:traverse_all_panes(function(pane, tab, workspace, _, _, domain)
		counter = counter + 1
		-- FIXME: Domain lazy
		-- (domain.lazy and not domain.lazy_loaded) or
		local id = ((workspace.lazy and not workspace.lazy_loaded) or (tab.lazy and not tab.lazy_loaded)) and counter
			or pane.id

		---@type VnixPaneFlat
		local entry = {
			pane_id = id,
			recency = vnix.runtime.recency[tostring(id)] or vnix.runtime.recency_counter or 0,
			pane_idx = pane.idx,
			pane_name = pane.name,
			tab_id = tab.id,
			tab_idx = tab.idx,
			tab_name = tab.name,
			domain = workspace.domain,
			workspace = workspace.name,
			cwd = pane.cwd or tab.cwd or workspace.cwd,
			meta = pane.meta,
			lazy_status = (
				(domain.lazy and not domain.lazy_loaded and "domain")
				or (workspace.lazy and not workspace.lazy_loaded and "workspace")
				or (tab.lazy and not tab.lazy_loaded and "tab")
				or (domain.lazy or workspace.lazy or tab.lazy and "loaded")
				or ""
			) --[[@as VnixLazyStatus]],
		}

		table.insert(out, entry)
	end)

	vnix.runtime.panes = out
end

M.instance = M.instance or M:new()
return M.instance
