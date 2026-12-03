local pad_half = "    "

local function init()
	---@type VNixNvimState
	local vnix = {
		vnix_dir = "",
		src_dir = "",
		panes = {},
		active_pane = nil,
		domains = {},
		last_known_req = 0,
		_ns = 0,
		pad_half = pad_half,
		pad = pad_half .. pad_half,
		--- FIXME: Make optional
		rpc = {},
		rpc_active = nil,
		pickers = {},
		debug = {
			handles = {},
		},
		highlights = {},
		org = {
			keywords = { "TODO", "PROG", "|", "DONE", "CLOSED" },
			sorts = { "deadline", "priority" },
			orgfiles = "",
			breaks_file = "",
			notes_file_name = "notes.org",
			break_types = {},
			checkin_task = "No active task",
			last_known_clock = nil,
			exports_dir = "",
			exports = {},
			cancel_autocheck = {},
		},
		status = {},
		watchers = {},
		timers = {},
		locks = {},
		recency = {},
		__setup = function() end,
	}

	---@param opts VNixNvimOpts
	vnix.__setup = function(opts)
		local fs = require("yalms.fs")
		vnix.vnix_dir = opts.vnix_dir
		vnix.org.orgfiles = string.format("%s/orgfiles", vnix.vnix_dir)
		vnix.org.breaks_file = string.format("%s/%s", vnix.org.orgfiles, "breaks.org")
		vnix.org.notes_file_name = "notes.org"
		vnix.org.exports_dir = string.format("%s/exports", vnix.vnix_dir)
		fs.ensure_dir(vnix.org.exports_dir)
	end

	return vnix
end

local src = os.getenv("VNIX_PLUGIN_DIR")
if src and src ~= "" then
	_G.__vnix = _G.__vnix or init()
	_G.__vnix.dev = true
	return _G.__vnix
end

return init()
