local resp = require("nvim.resp")
local M = {}

function M.handle(req)
	local Promise = require("orgmode.utils.promise")
	local clock = require("orgnomics").get_clock()
	local data = req.data
	---@cast data UIMessageOrgSummaryReq

	if req.jail then
		req.jail:acquire_lock()
	end

	Promise.resolve()
		:next(function()
			return clock:summarize(data.time_scope)
		end)
		:next(function()
			resp.write(nil, { switch = true })
		end)
		:catch(function(err)
			local msg = type(err) == "string" and err:gsub("^[^:]+:%d+: ", "") or tostring(err)
			vim.notify(msg, vim.log.levels.INFO)
		end)
end

return M
