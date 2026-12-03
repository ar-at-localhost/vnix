local resp = require("nvim.resp")
local M = {}

function M.handle(req)
	local Promise = require("orgmode.utils.promise")
	local clock = require("orgnomics").get_clock()

	if req.jail then
		req.jail:acquire_lock()
	end

	Promise.resolve()
		:next(function()
			return clock:edit_checked_in_task()
		end)
		:next(function()
			resp.write(nil, { switch = true })
		end)
		:catch(function(err)
			local msg = type(err) == "string" and err:gsub("^[^:]+:%d+: ", "") or tostring(err)
			vim.notify(msg, vim.log.levels.INFO)
			---@type UIMessageOrgRespData
			local resp_data = {
				action = "switch",
			}
			resp.write(resp_data, { switch = true })
		end)
end

return M
