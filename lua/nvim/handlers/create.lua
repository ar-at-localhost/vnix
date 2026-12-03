local resp = require("nvim.resp")

local M = {}

---@param req UIMessageCreateReq
function M.handle(req)
	vim.notify("Create not supported yet!", vim.log.levels.INFO)
	resp.write(nil, { switch = true })
end

return M
