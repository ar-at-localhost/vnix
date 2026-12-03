local wezterm = require("wezterm")
local mux = wezterm.mux ---@type Wezterm.Mux
local tbl = require("yalms.tbl")
local env = require("common.env")

---@class VnixMuxMod
---@field _split_pane fun(arg: VnixPaneRuntime, pane: Pane): VnixPaneRuntime Split an exisitng pane (recursive)
---@field split_pane fun(arg: VnixPaneRuntime, dir: 'Right' | 'Bottom', pane: Pane): VnixPaneRuntime, Pane Split a pane
---@field parse_cmd fun(cmd: string): { paste?: string, args: string[] | nil}
local M = {} ---@type VnixMuxMod

---@param pane VnixPane
---@param tab? VnixTabRuntime
---@return VnixPaneRuntime
function M.pane_runtime(pane, tab)
	local copy = tbl.deep_copy(pane) ---@type VnixPaneRuntime
	copy.cwd = ((copy.cwd and (copy.cwd ~= "")) and copy.cwd) or (copy.cwd ~= false and tab and tab.cwd) or nil
	copy.args, copy.paste = nil, nil
	copy.right = copy.right and M.pane_runtime(copy.right, tab)
	copy.bottom = copy.bottom and M.pane_runtime(copy.bottom, tab)
	copy.env = env.merge_env(tab and tab.env or {}, copy.env)

	if copy.cmd and copy.cmd ~= "" then
		local res = M.parse_cmd(copy.cmd)
		copy.args = res.args
		copy.paste = res.paste
	end

	return copy
end

---@param tab VnixTab
---@param ws? VnixWorkspaceRuntime
---@return VnixTabRuntime
function M.tab_runtime(tab, ws)
	local copy = tbl.deep_copy(tab) ---@type VnixTabRuntime
	copy.env = env.merge_env(ws and ws.env or {}, tab.env)
	copy.cwd = ((copy.cwd and (copy.cwd ~= "")) and copy.cwd) or (copy.cwd ~= false and ws and ws.cwd) or nil
	copy.pane = M.pane_runtime(copy.pane, copy)
	return copy
end

---@param workspace VnixWorkspace
---@return VnixWorkspaceRuntime
function M.workspace_runtime(workspace)
	local copy = tbl.deep_copy(workspace) ---@type VnixWorkspaceRuntime
	copy.id = workspace.name
	copy.domain = workspace.domain or "local"
	copy.cwd = ((copy.cwd and (copy.cwd ~= "") and (copy.cwd ~= false)) and copy.cwd) or os.getenv("HOME")
	local tabs = {}

	for _, value in ipairs(copy.tabs) do
		table.insert(tabs, M.tab_runtime(value, copy))
	end

	copy.tabs = tabs
	return copy
end

---@param arg VnixDomain
---@return VnixDomainRuntime
function M.create_domain(arg)
	---@type VnixDomainRuntime
	local copy = tbl.deep_copy(arg)
	copy.lazy = copy.lazy or false
	copy.lazy_loaded = false
	---@type VnixWorkspaceRuntime[]
	local workspaces = {}

	for _, w in ipairs(arg.workspaces) do
		w.domain = arg.name
		w.lazy = copy.lazy or w.lazy or false
		local ws = M.create_workspace(w)
		ws.lazy = w.lazy or false
		table.insert(workspaces, ws)
	end

	copy.workspaces = workspaces
	return copy
end

---@param arg VnixWorkspace
---@param force? boolean forcefully create workspace (ignoring lazy)
---@param lazy_index integer? A number to generate tab ID's when they're lazy
---@param position? SpawnPosition
---@return VnixWorkspaceRuntime
---@return MuxWindow?
function M.create_workspace(arg, force, lazy_index, position)
	local copy = M.workspace_runtime(arg)
	if arg.lazy and not force then
		return copy, nil
	end

	local first_tab = copy.tabs[1]
	local first_pane = first_tab.pane

	if not first_tab then
		wezterm.log_warn(string.format("No tab defined in workspace %s!", arg.name))
		return copy, M.find_win(copy.name)
	end

	local tab, pane, win ---@type MuxTab, Pane, MuxWindow

	tab, pane, win = mux.spawn_window({
		workspace = arg.name,
		args = first_pane.args,
		cwd = first_pane.cwd,
		set_environment_variables = first_pane.env,
		position = position,
	})

	if not tab or not pane or not win then
		wezterm.log_error("Error creating workspace:", pane, tab, win)
		error("Unable to create workspace!")
	end

	tab:set_title(first_tab.name)
	if first_pane.paste then
		pane:send_paste(first_pane.paste)
	end

	copy.tabs[1].idx = 0
	copy.tabs[1].pane.id = pane:pane_id()
	copy.tabs[1].pane.idx = 0
	copy.tabs[1].pane.tab = first_tab.name
	copy.tabs[1].pane.workspace = arg.name
	copy.tabs[1].pane.domain = copy.domain
	copy.tabs[1].pane.tab_id = tab:tab_id()
	copy.tabs[1].pane.tab_idx = copy.tabs[1].idx
	copy.tabs[1].id = copy.tabs[1].pane.tab_id
	copy.tabs[1].domain = copy.domain
	copy.tabs[1].workspace = arg.name
	copy.tabs[1].pane = M._split_pane(copy.tabs[1].pane, pane)

	for i = 2, #arg.tabs do
		copy.tabs[i].cwd = copy.tabs[i].cwd or arg.cwd or first_tab.cwd
		copy.tabs[i] = M.create_tab(copy.tabs[i], copy, win, i - 1, lazy_index or 1)
		copy.tabs[i].idx = i
	end

	return copy, win
end

---VnixTabState Create a new tab
---@param arg VnixTab
---@param workspace VnixWorkspaceRuntime
---@param win? MuxWindow
---@param idx integer index (0-based) --- ONLY USED FOR LAZY
---@param lazy_index? integer If specified, and tab's is lazy; then it is used to calculate fallback id. If omitted, will forcefully attempt to create tab (regardless of lazy)
---@return VnixTabRuntime state
---@return MuxTab? mux_tab
---@return MuxWindow? mux_win
function M.create_tab(arg, workspace, win, idx, lazy_index)
	local copy = M.tab_runtime(arg, workspace)

	if arg.lazy and lazy_index then
		copy.id = (lazy_index * 1000) + idx
		return copy
	end

	idx = idx or 0
	local first_pane = copy.pane

	if not first_pane then
		error(string.format("No pane defined in tab %s!", arg.name))
	end

	local windows = mux.all_windows()
	local window ---@type MuxWindow

	if win then
		window = win
	else
		for _, v in ipairs(windows) do
			if v:get_workspace() == workspace.id then
				window = v
			end
		end
	end

	if not window then
		if type(win) == "string" then
			error(string.format("No window found for workspace %s!", win))
		else
			error("Invalid window provided!")
		end
	end

	local env_vars = env.merge_env(arg.env or {}, first_pane.env or {})
	local cwd = (((arg.pane and arg.pane.cwd) and (arg.pane.cwd ~= "") and (arg.pane.cwd ~= false)) and arg.pane.cwd)
		or ((arg.cwd and (arg.cwd ~= "") and (arg.cwd ~= false)) and arg.cwd)
		or nil

	local tab_args = {
		cwd = cwd --[[@as string]],
		args = first_pane.args,
		set_environment_variables = env_vars,
	}

	local tab, pane, mux_win = window:spawn_tab(tab_args)

	for _, v in ipairs(mux_win:tabs_with_info()) do
		if v.tab:tab_id() == tab:tab_id() then
			idx = v.index
		end
	end

	tab:set_title(arg.name)
	if first_pane.paste then
		pane:send_paste(first_pane.paste)
	end

	copy.idx = idx
	copy.id = tab:tab_id()
	copy.pane.name = arg.pane.name
	copy.pane.id = pane:pane_id()
	copy.pane.tab = copy.name
	copy.pane.tab_id = copy.id
	copy.pane.tab_idx = idx
	copy.pane.workspace = window:get_workspace() or ""
	copy.pane.domain = window:active_pane():get_domain_name()
	copy.pane.cwd = copy.pane.cwd or copy.cwd
	copy.workspace = copy.pane.workspace
	copy.domain = copy.pane.domain
	copy.pane = M._split_pane(copy.pane, pane)
	return copy, tab, window
end

function M.split_pane(arg, dir, pane)
	local new_pane = pane:split({
		direction = dir,
		workspace = arg.workspace,
		args = arg.args or nil,
		set_environment_variables = arg.env,
		cwd = arg.cwd,
	})

	local copy = tbl.deep_copy(arg) ---@type VnixPaneRuntime
	copy.id = new_pane:pane_id()
	return copy, new_pane
end

function M._split_pane(arg, pane)
	local first = (arg.first_split and type(arg.first_split) == "string" and string.lower(arg.first_split))
		or (arg.right and "right")
		or (arg.bottom and "bottom")

	if first and first ~= "right" and first ~= "bottom" then
		first = "right"
	end

	local second = first == "right" and "bottom" or "right"

	if first and arg[first] then
		local split
		local child = arg[first] ---@type VnixPaneRuntime
		child.workspace = arg.workspace
		child.tab = arg.tab
		child.tab_id = arg.tab_id
		child.tab_idx = arg.tab_idx
		child.cwd = child.cwd or arg.cwd
		child, split = M.split_pane(child, first:gsub("^%l", string.upper), pane)
		arg[first] = M._split_pane(child, split)
	end

	if second and arg[second] then
		local split
		local child = arg[second] ---@type VnixPaneRuntime
		child.workspace = arg.workspace
		child.tab = arg.tab
		child.tab_id = arg.tab_id
		child.tab_idx = arg.tab_idx
		child.cwd = child.cwd or arg.cwd
		child, split = M.split_pane(child, second:gsub("^%l", string.upper), pane)
		arg[second] = M._split_pane(child, split)
	end

	return arg
end

---Wait for gui window to be attached
---@param func fun(win: Window)
---@param _attempts? integer
function M.await_gui_window(func, _attempts)
	_attempts = _attempts or 0
	if _attempts > 60 then
		wezterm.log_error("vnix: gave up waiting for gui_window")
		return
	end

	local gui_window = wezterm.gui.gui_windows()[1]

	if gui_window then
		return func(gui_window)
	end

	wezterm.time.call_after(1, function()
		M.await_gui_window(func, _attempts + 1)
	end)
end

function M.parse_cmd(args)
	local normargs = { args = nil, paste = nil }
	local lazy = false
	if args and (type(args) == "string" or (type(args) == "table" and type(args[1]) == "string")) then
		if type(args) == "string" then
			lazy = args:sub(1, 1) == ":"
			if lazy then
				args = args:gsub("^:", "")
			end
			normargs.args = wezterm.shell_split(args)
		elseif type(args) == "table" then
			lazy = args[1] == ":"
			if lazy then
				table.remove(args, 1)
			end
			normargs.args = args
		end
	end

	if lazy then
		normargs.paste = wezterm.shell_join_args(normargs.args)
		normargs.args = nil
	end

	return normargs
end

---resolve_gui_window fun(): Window | nil Attempt to find GUI Window
---@param arg? string | integer Either workspace name or GUI Window ID (Optional, omit to resolve any)
---@return Window|nil
function M.resolve_gui_window(arg)
	local mux_windows = mux.all_windows()

	for _, w in ipairs(mux_windows) do
		local active_workspace = w:get_workspace()

		local ok, win = pcall(function()
			return w:gui_window()
		end)

		local matches = not arg
			or (type(arg) == "string" and active_workspace == arg)
			or (type(arg) == "number" and win and win:window_id() == arg)

		if ok and win and matches then
			return win
		end
	end
end

---Resolve pane by id or return the first if ID not specified
---@param id number?
---@param check? fun(pane: Pane, tab: MuxTab, win: MuxWindow): boolean
---@return Pane?, MuxTab?, MuxWindow?
function M.find_pane(id, check)
	for _, w in ipairs(mux.all_windows()) do
		for _, t in ipairs(w:tabs()) do
			for _, p in ipairs(t:panes_with_info()) do
				if (not id or p.pane:pane_id() == id) and (not check or check(p.pane, t, w)) then
					return p.pane, t, w
				end
			end
		end
	end

	return nil, nil, nil
end

---Get active mux window
---@param workspace string?
---@return MuxWindow?
function M.find_win(workspace)
	local name = workspace or mux:get_active_workspace()
	local all_windows = mux.all_windows()

	for _, v in ipairs(all_windows) do
		if v:get_workspace() == name then
			return v
		end
	end
end

---Find Mux tab
---@param id number Wezterm Tab ID
---@return MuxTab? tab Mux Tab
---@return integer? idx Tab index (0-based)
---@return MuxWindow? win Mux Window
function M.find_tab(id)
	local all_windows = mux.all_windows()

	for _, w in ipairs(all_windows) do
		for i, t in ipairs(w:tabs()) do
			if t:tab_id() == id then
				return t, i - 1, w
			end
		end
	end
end

---@param name string Domain name
---@return MuxDomain? Domain found
---@return integer? index of the domain
function M.find_domain(name)
	local domains = mux.all_domains()

	for k, v in ipairs(domains) do
		---@cast v MuxDomain
		if v:name() == name then
			return v, k
		end
	end
end

---@param name string Domain name
function M.attach_domain(name)
	local domain = M.find_domain(name)

	if domain then
		domain:attach()
		return domain
	end
end

return M
