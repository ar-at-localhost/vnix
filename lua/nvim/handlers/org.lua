local org = require("nvim.org")
local resp = require("nvim.resp")
local helpers = require("orgnomics.helpers")
local dashboard = require("nvim.dashboard")
local pickers = require("nvim.pickers.helpers")
local M = {}

---@param arg UIMessageOrgReq
---@diagnostic disable-next-line: unused-local
function M.handle(arg)
	if arg.jail then
		arg.jail:acquire_lock()
	end

	---@param item OrgHeadlinesPickerItem
	---@param picker snacks.Picker
	---@param action OrgHeadlinesPickerAction
	local function hook(item, picker, action)
		if action == "toggle_clock" then
			pcall(function()
				picker:close()
			end)

			org.sync_clock()
			---@type UIMessageOrgRespData
			local resp_data = {
				sync_clock = true,
			}
			resp.write(resp_data)

			if item.node then
				helpers.clock_out_all(item.node):next(dashboard):catch(function() end)
			else
				dashboard()
			end
		end
	end

	---@type OrgHeadlinesPickerConfig
	---@diagnostic disable-next-line: missing-fields
	local opts = {
		node = nil,
		level = 1,
		hooks = {
			after = {
				["toggle_clock"] = function(i, p)
					hook(i, p, "toggle_clock")
				end,
			},
		},
	}

	local picker
	if not arg or not arg.data or arg.data.kind == "tasks" then
		---@type snacks.Picker
		picker = Snacks.picker.orgheadlines(opts)
	elseif arg.data.kind == "edit-checked-in-task" then
		require("nvim.handlers.org.edit-checked-in-task").handle(arg)
	elseif arg.data.kind == "files" then
		---@type snacks.Picker
		picker = Snacks.picker.orgfiles(opts)
	elseif arg.data.kind == "capture" then
		require("nvim.handlers.org.capture").handle(arg)
	elseif arg.data.kind == "summary" then
		require("nvim.handlers.org.summary").handle(arg)
	elseif arg.data.kind == "clock" then
		require("nvim.handlers.org.clock").handle(arg)
	elseif arg.data.kind == "cancel-autocheck" then
		require("nvim.handlers.org.autocheck").handle(arg)
	end

	if arg.jail and picker then
		pickers.release_jail_lock(arg, picker)
	end
end

return M
