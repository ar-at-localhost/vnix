local config = require("nvim.config")
local orgmode_config = require("orgmode.config")
local time = require("yalms.time")
local fs = require("yalms.fs")
local tbl = require("yalms.tbl")
local helpers = require("orgnomics.helpers")
local rpc = require("nvim.resp")

---@class VnixOrgMode
local M = {} ---@type VnixOrgMode

function M.setup()
	local org_paths = { string.format("%s/orgfiles/**/*.org", config.vnix_dir) }
	local orgfile = string.format("%s/notes.org", config.org.orgfiles)
	fs.touch(orgfile)

	local function insert(paths)
		---@cast paths string
		if paths and type(paths) == "string" and paths:sub(1, 1) == "/" and not tbl.arr_has(org_paths, paths) then
			table.insert(org_paths, paths)
		end
	end

	local existing = orgmode_config.org_agenda_files or {}
	if type(existing) == "string" and existing ~= "" then
		table.insert(org_paths, existing)
	elseif type(existing) == "table" then
		-- FIXME: What the hack is this?
		for _, _ in ipairs(existing) do
			insert(existing)
		end
	end

	local orgmode = require("orgmode")
	orgmode.setup({ org_agenda_files = org_paths })
	orgmode:init()
	orgmode.files:load_sync()

	config.timers = config.timers or {}
	if not config.timers.status then
		local timer = vim.uv.new_timer()
		if timer then
			config.timers.status = timer
			timer:start(0, 50 * 1000, function()
				vim.schedule(function()
					if config.locks.status then
						config.locks.status = false
						return
					end

					M.sync_clock()
				end)
			end)
		end
	end

	-- FIXME: Use orgnomics opts
	if
		_G.__orgnomics_clock
		and _G.__orgnomics_clock._opts.autocheck
		and _G.__orgnomics_clock._opts.autocheck.enabled
	then
		---@type OrgnomicsOpts
		local opts = _G.__orgnomics_opts --[[@as OrgnomicsOpts]]
		opts.clock.autocheck.remind_before = opts.clock.autocheck.remind_before or 10

		opts.clock.autocheck.confirm = function(kind)
			return not config.org.cancel_autocheck[kind]
		end

		opts.clock.autocheck.on_late_checkin = function()
			local data = {
				type = "status",
			} ---@type UIMessageOrgResp

			rpc.write(data, {
				status = {
					notif = {
						expiry = 10,
						message = string.format("You are autochecked in now."),
					},
				},
			})
		end

		opts.clock.autocheck.on_remind = function(kind)
			config.org.cancel_autocheck = {}

			local data = {
				type = "status",
			} ---@type UIMessageOrgResp

			rpc.write(data, {
				status = {
					notif = {
						expiry = 60,
						message = string.format(
							"You'll be autochecked %s in %d minutes.",
							kind,
							opts.clock.autocheck.remind_before
						),

						actions = {
							{
								label = "Cancel",
								key = "c",
								mods = "LEADER",
								event = "vnix:cancel-auto-check",
								payload = kind,
							},
						},
					},
				},
			})
		end

		pcall(function()
			require("orgnomics").teardown()
		end)

		pcall(function()
			require("orgnomics").setup(opts)
			vim.print("Setup orgnomics with:", opts)
		end)
	end
end

local function sync_status()
	config.status = config.status or { task = nil }
	config.status.task = nil

	return helpers.get_active_clock():next(function(res)
		if not (res and res.clock_info and res.headline) then
			return nil
		end

		config.status.task = {
			title = res.headline:get_title(),
			since = res.clock_info.start_time.timestamp,
			formatted = time.format_hhmm(time.now_unix() - (res.clock_info.start_time.timestamp or 0)),
		}

		return nil
	end)
end

function M.sync_clock()
	pcall(function()
		sync_status():next(function()
			require("nvim.chan").send({ type = "status", status = config.status })
			return nil
		end)
	end)
end

function M.get_status()
	return sync_status()
		:next(function()
			return config.status.task
		end)
		:catch(function()
			return nil
		end)
end

---@return string
function M.get_org_dir()
	return config.org.orgfiles
end

function M.get_org_file()
	return string.format("%s/notes.org", config.org.orgfiles)
end

return M
