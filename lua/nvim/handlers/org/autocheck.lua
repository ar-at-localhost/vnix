local M = {}

---@param req UIMessageOrgReq
function M.handle(req)
	local config = require("nvim.config")
	local data = req.data

	---@cast data UIMessageOrgAutocheckReq
	local subject = data.subject
	config.org.cancel_autocheck = config.org.cancel_autocheck or {}
	config.org.cancel_autocheck[subject] = true
end

return M
