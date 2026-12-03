local chan = require("nvim.chan")

---@class VnixSpecWatcherMod
---@field _is_watching boolean Whether watcher is active
---@field _watch_handle uv_fs_event_t File system watch handle
---@field _specs_file string The specs file path
---@field _debounce_timer uv_timer_t Debounce timer
local M = {
	_is_watching = false,
	_watch_handle = nil,
	_specs_file = nil,
	_debounce_timer = nil,
}

---Get the specs file path
---@return string|nil specs_file
local function get_specs_file()
	local vnix_dir = vim.env.VNIX_DIR
	if not vnix_dir or vnix_dir == "" then
		return nil
	end

	-- Default to vnix.json in vnix directory
	return vnix_dir .. "/vnix.json"
end

---Handle spec file changes
local function handle_spec_change()
	if not M._is_watching then
		return
	end

	-- Send reload event to wezterm - let it handle the additive logic
	chan.send({
		type = "reload",
	})
end

---Start watching the specs file for changes
function M.start_watching()
	if M._is_watching then
		return
	end

	local specs_file = get_specs_file()
	if not specs_file then
		return
	end

	-- Resolve symlinks to get the real path
	local resolved_file = vim.fn.resolve(specs_file)
	M._specs_file = resolved_file

	-- Use vim.loop.fs_event directly for file watching (handles symlinks better)
	local handle = vim.loop.new_fs_event()
	if not handle then
		return
	end

	handle:start(resolved_file, {}, function(err, filename, events)
		if err then
			return
		end
		-- Add simple debounce to avoid rapid successive events
		if M._debounce_timer then
			vim.loop.timer_stop(M._debounce_timer)
			M._debounce_timer:close()
		end
		M._debounce_timer = vim.loop.new_timer()
		M._debounce_timer:start(500, 0, function()
			M._debounce_timer:close()
			M._debounce_timer = nil
			vim.schedule(handle_spec_change)
		end)
	end)

	M._watch_handle = handle
	M._is_watching = true
end

---Stop watching the specs file
function M.stop_watching()
	if not M._is_watching then
		return
	end

	if M._debounce_timer then
		vim.loop.timer_stop(M._debounce_timer)
		M._debounce_timer:close()
		M._debounce_timer = nil
	end

	if M._watch_handle then
		vim.loop.fs_event_stop(M._watch_handle)
		M._watch_handle = nil
	end

	M._is_watching = false
end

return M
