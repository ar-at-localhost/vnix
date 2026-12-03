local tbl = require("yalms.tbl")
local config = require("nvim.config")

local M = {}

---Write response to active request
---@param data unknown Response data
---@param opts? { switch?: boolean, close_ui?: boolean, status?: VnixStatus }
function M.write(data, opts)
	opts = opts or {}

	local req = config.rpc_active or {
		type = "switch",
		id = 0,
		timestamp = "",
	}

	local response = {
		type = req.type,
		id = req.id,
		timestamp = req.timestamp,
		data = data,
		status = opts.status or config.status,
	}

	if opts.switch then
		response.switch = true
	end

	do
		local rpc = tbl.find_one(config.rpc, function(item)
			if item and item.req and item.req.id == response.id then
				return true
			end

			return false
		end)

		if rpc then
			rpc.resp = response
		end
	end

	require("nvim.chan").send(response)

	local should_close = not (opts and opts.close_ui == false)
	if should_close and config.rpc_active and config.rpc_active.jail then
		config.rpc_active.jail:kill()
		require("nvim.dashboard")()
	end
end

---Close and return to last active pane
function M.switch()
	M.write(nil, { switch = true })
end

return M
