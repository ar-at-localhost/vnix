local wezterm = require("wezterm")
local time = require("yalms.time")
local act = wezterm.action
local vnix = wezterm.GLOBAL.vnix

local M = {}

---UI Dispatch remote cmd
---@param cmd string
function M.dispatch_cmd(cmd)
	local full_cmd = string.format('%s-nvim --server %s --remote-send "<cmd>Vnix %s<cr>"', vnix.id, vnix.sock_path, cmd)
	local args = wezterm.shell_split(full_cmd)
	wezterm.background_child_process(args)
end

---UI Dispatch action
---@param win Window
---@param pane Pane
---@param type UIMessageType
---@param data? unknown
---@param opts? { background?: boolean, replay?: integer }
---@param cb? fun(req: UIMessageReqBase)
function M.dispatch(win, pane, type, data, opts, cb)
	local active_pane = vnix.runtime.active_pane

	---@type UIMessageReqBase
	local action_data = {
		kind = "req",
		type = type,
		data = data,
		workspace = active_pane and active_pane.workspace or "",
		id = vnix.ui_next_req,
		timestamp = time.iso_timestamp(),
		background = opts and opts.background,
		replay = opts and opts.replay,
	}

	vnix.ui_next_req = vnix.ui_next_req + 1
	vnix.ui_req = action_data

	wezterm.emit("vnix:ui-req", action_data, function()
		if cb then
			cb(vnix.ui_req)
		end
	end)

	if not action_data.background then
		win:perform_action(
			act.SwitchToWorkspace({
				name = vnix.workspace,
			}),
			pane
		)

		win:perform_action(act.ActivateTab(0), pane)
	end

	return action_data
end

---Reply RPC Action
---@param args UIMessageReqBase
function M.replay(args)
	wezterm.emit("vnix:ui-req", args)
end

--- Parse the incoming message from Nvim RPC
---@param win Window
---@param pane Pane
---@param payload? table Decoded message payload
function M.parse(win, pane, payload)
	if not payload or type(payload) ~= "table" then
		error("Invalid payload received.")
	end

	---@type UIMessageRespBase
	local parsed = payload

	-- Validate required fields
	if not parsed.type then
		error("Invalid type of RPC message recieved.")
	end

	-- nvim is now connected; refresh it with the current runtime state
	if parsed.type == "hello" then
		wezterm.message.send({ kind = "runtime", data = vnix.runtime })
		return
	end

	-- nvim finished booting; (re)build the vnix layout
	if parsed.type == "bootstrap" then
		require("vnix.startup").restore(win)
		return
	end

	if parsed.status then
		vnix.status = parsed.status
		wezterm.emit("vnix:update-status", win, pane)

		if parsed.type == "status" then
			return
		end
	end

	-- Priority: switch flag takes precedence over type handling
	if parsed.switch then
		return wezterm.emit("vnix:switch-to-last-active-pane", win)
	end

	if parsed.type == "create" then
		---@cast parsed UIMessageCreateResp
		if parsed.data and parsed.data.type == "workspace" then
			wezterm.emit("vnix:create-workspace", win, pane, parsed.data.spec)
		elseif parsed.data and parsed.data.type == "tab" then
			wezterm.emit("vnix:create-tab", win, pane, parsed.data.spec)
		end
	end

	if parsed.type == "debug" then
		---@cast parsed UIMessageDebugResp
		return wezterm.emit("vnix:debug-run-lua", win, pane, parsed)
	end

	--- Ready Message Type
	if parsed.type == "launch" then
		---@cast parsed UIMessageSwitchResp
		return wezterm.emit("vnix:ui-setup")
	end

	--- Switch Message Type
	if parsed.type == "switch" then
		---@cast parsed UIMessageSwitchResp

		if parsed.data then
			return wezterm.emit(
				"vnix:switch-by-names",
				win,
				parsed.data.workspace,
				parsed.data.tab,
				parsed.data.pane,
				parsed.data.ctx
			)
		end
	end

	--- Org messages
	if parsed.type == "org" then
		wezterm.emit("vnix:switch-to-last-active-pane", win)
		win:perform_action(act.ClearKeyTableStack({}), pane)
	end

	--- Reload messages
	if parsed.type == "reload" then
		require("vnix.specs").handle_reload()
	end
end

return M
