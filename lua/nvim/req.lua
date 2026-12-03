local config = require("nvim.config")
local M = {}

---@param req UIMessageReqBase
function M.handle_request(req)
	if req.type ~= "launch" and req.id <= config.last_known_req then
		return
	else
		config.last_known_req = req.id
	end

	if not req.background and not req.replay then
		require("nvim.dashboard")()
		local Jail = require("nvim.jail")
		req.jail = Jail:new(req)
	end

	if req.replay then
		req.jail = config.rpc_active and config.rpc_active.jail
	end

	config.rpc_active = req

	table.insert(config.rpc, {
		req = req,
	})

	if req.type == "dashboard" then
		---@cast req UIMessageDebugReq
		require("nvim.handlers.dashboard").handle()
	elseif req.type == "debug" then
		---@cast req UIMessageDebugReq
		require("nvim.handlers.debug").handle(req)
	elseif req.type == "inspect" then
		---@cast req UIMessageLaunchReq
		require("nvim.handlers.inspect").handle(req)
	elseif req.type == "launch" then
		---@cast req UIMessageLaunchReq
		require("nvim.handlers.launch").handle()
	elseif req.type == "persist" then
		---@cast req UIMessagePersistReq
		require("nvim.handlers.persist").handle(req)
	elseif req.type == "switch" then
		---@cast req UIMessageSwitchReq
		require("nvim.handlers.switch").handle(req)
	elseif req.type == "org" then
		---@cast req UIMessageOrgReq
		require("nvim.handlers.org").handle(req)
	end
end

return M
