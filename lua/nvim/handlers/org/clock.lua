local org = require("nvim.org")
local resp = require("nvim.resp")
local M = {}

---@param req UIMessageOrgReq
function M.handle(req)
	local orgmode = require("orgmode")
	local config = require("nvim.config")
	local data = req.data
	local clock = require("orgnomics").get_clock()

	---@cast data UIMessageOrgClockReq
	local is_break = not data.clock_in

	---@type string?
	local file = nil

	if is_break then
		file = string.format("%s/clocks.org", config.org.orgfiles)
	else
		file = org.get_org_file()
	end

	if req.jail then
		req.jail:acquire_lock()
	end

	local args = {
		is_break = is_break,
		memo = data.target == "memo",
		pick = data.target == "pick",
		file = file,
	}

	orgmode
		:reload()
		:next(function()
			config.locks.status = true

			if data.clock_out then
				return clock:clock_out()
			end

			return clock:clock_in(args)
		end)
		:catch(function(err)
			local msg = type(err) == "string" and err:gsub("^[^:]+:%d+: ", "") or tostring(err)
			vim.notify(msg, vim.log.levels.INFO)
		end)
		:finally(function()
			vim.schedule(function()
				org.get_status()
					:next(function()
						resp.write(nil, { switch = true })
						return nil
					end)
					:wait()
			end)
		end)
end

return M
