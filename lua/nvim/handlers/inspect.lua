local resp = require("nvim.resp")
local pickers = require("nvim.pickers.helpers")
local M = {}

---@param req UIMessageReqBase
function M.handle(req)
	local vnix = require("nvim.config")
	local SnacksPicker = require("snacks.picker")

	if req.jail then
		req.jail:acquire_lock()
	end

	---@type snacks.Picker | nil
	local picker = SnacksPicker.pick("files", {
		cwd = vnix.vnix_dir,
		auto_confirm = false,
		ft = "json",

		confirm = function(self)
			resp.write(nil, { switch = true })
			if self then
				self:close()
			end
		end,
	})

	if picker then
		picker:show()

		if req.jail then
			pickers.release_jail_lock(req, picker)
		end
	end
end

return M
