local wezterm = require("wezterm")
local fs = require("yalms.fs")
local bootstrap_module = require("vnix.bootstrap")
require("vnix.actions.dashboard")
require("vnix.actions.debug")
require("vnix.actions.inspect")
require("vnix.actions.kill")
require("vnix.actions.nav")
require("vnix.actions.org")
require("vnix.actions.pane")
require("vnix.actions.state")
require("vnix.actions.status-bar")
require("vnix.actions.switch")
require("vnix.actions.tab")
require("vnix.actions.ui")

local M = {}

-- This is the main entry point for the user to configure the plugin.
---
---@param config Config
---@param opts VNixConfig
function M.apply_to_config(config, opts)
	local config_module = require("vnix.config")
	local final_opts = config_module.new(opts)
	bootstrap_module.setup(final_opts, config)
	require("vnix.keys").setup(config, opts.keys)

	-- The runtime message channel is served by the process that owns the
	-- vnix windows and handlers, i.e. the GUI (wezterm-gui), not the
	-- mux-server. `apply_to_config` runs in both processes, and the terminal
	-- spawn env seen by the vnix UI nvim is authored by the mux-server, so
	-- neither a `set_environment_variables` value it computed nor per-process
	-- discovery can speak for the GUI. The channel binds an auto-selected
	-- free port (see the wezterm message module), and the GUI publishes the
	-- actual address here via `gui-startup` (a GUI-only event) to the address
	-- file, so the nvim client can dial in on it.
	wezterm.on("gui-startup", function()
		local addr = wezterm.message.address()

		if addr and addr ~= "" then
			wezterm.log_info(string.format("vnix: message channel bound at %s", addr))

			local vnix = wezterm.GLOBAL.vnix
			if vnix and vnix.message_addr_file then
				fs.write_file(vnix.message_addr_file, addr)
			end
		else
			wezterm.log_error("vnix: message channel failed to start")
		end
	end)

	config.status_update_interval = final_opts.status_update_interval or config.status_update_interval or nil
	return config
end

return M
