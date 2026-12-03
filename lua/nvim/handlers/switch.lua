local resp = require("nvim.resp")
local pickers = require("nvim.pickers.helpers")

local M = {}

---@param req? UIMessageSwitchReq | true
function M.handle(req)
	local quick_return = req == true

	if not req or quick_return then
		req = {
			type = "switch",
			id = 0,
			timestamp = "",
			workspace = "",
			data = {},
		}

		if quick_return then
			resp.write(nil, { switch = true })
			return
		end
	end

	if req.jail then
		req.jail:acquire_lock()
	end

	---@type snacks.Picker
	local picker = Snacks.picker.switch({
		kind = "workspace",
	})

	if req.jail then
		---@diagnostic disable-next-line: param-type-mismatch
		pickers.release_jail_lock(req, picker)
	end
end

return M
