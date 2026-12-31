local wezterm = require("wezterm")
local activity = require("vnix.activity")
local common = require("common")
local str = require("yalms.str")
local config = require("vnix.config")
local M = {}

---@param opts VNixConfig
---@param cfg Config
function M.setup(opts, cfg)
	local G = wezterm.GLOBAL
	local plugin_dir = os.getenv("VNIX_PLUGIN_DIR")
	local is_dev = opts.dev or (plugin_dir and plugin_dir ~= "")
	local id = (is_dev and "dnix") or "vnix"
	local workspace = common.app_id[id]

	if not G.vnix then
		local user_home = os.getenv("HOME") or "/"
		local vnix_home = string.format("%s/.%s", user_home, id)
		local _, user_id = wezterm.run_child_process({ "id", "-u" })

		os.execute("mkdir -p " .. vnix_home)
		local activity_file = vnix_home .. "/activity.json"

		local function get_specs_path()
			if str.is_absolute_path(opts.specs_file) then
				return opts.specs_file
			end

			local name = opts.specs_file
			if not name or name == "" then
				name = "vnix.json"
			end

			return string.format("%s/%s", vnix_home, name)
		end

		---@type VnixGlobal
		G.vnix = {
			id = id,
			workspace = workspace,
			sock_path = string.format("/run/user/%s/%s/vnix.sock", user_id, id),
			vnix_dir = vnix_home,
			shell = os.getenv("SHELL") or "/bin/bash",
			user_id = tonumber(user_id) or 0,
			user_home = user_home,
			home = vnix_home,
			specs_file = get_specs_path(),
			original_workspace = nil,
			activity_file = activity_file,
			runtime = activity.load_from_file(activity_file),
			ui_next_req = 1,
			debug = opts.debug or false,
			status = {},
			specs = { domains = {} },
			ssh_domains = {},
			unix_domains = {},
			message_addr_file = string.format("%s/message.addr", vnix_home),
		}

		config.load()
		G.vnix.runtime.org = opts.org
	end

	cfg.ssh_domains = G.vnix.ssh_domains or {}
	cfg.unix_domains = G.vnix.unix_domains or {}
end

return M
