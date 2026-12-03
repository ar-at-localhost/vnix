local wezterm = require("wezterm") ---@type Wezterm
local common = require("common")
local state = require("vnix.state")
local events = require("vnix.events")
local vnix = wezterm.GLOBAL.vnix ---@type VnixGlobal

local act = wezterm.action

---@class Config
---@field resolved_palette Palette

--------------------------------------------------------------------------------
-- Colors

local function load_colors()
	return vnix and vnix.palette
		or {
			background = "#eff1f5",
			foreground = "#4c4f69",
			tab_bar = {
				background = "dce0e8",
			},
			brights = {
				"#acb0be",
				"#d20f39",
				"#40a02b",
				"#df8e1d",
				"#1e66f5",
				"#ea76cb",
				"#179299",
				"#6c6f85",
			},
		}
end

--------------------------------------------------------------------------------
-- Notifications

local NOTIF_TABLE = "vnix_notif"
local DEFAULT_EXPIRY = 10 -- seconds, when notif.expiry is nil
local GLYPH_LEFT_HARD = ""
local GLYPH_RIGHT_HARD = " "

---Returns the live notif's rendered status (dropping it once expired) and keeps
---the `vnix_notif` key table in line with it: activated once when the notif
---appears, popped once it is gone. Action keys dismiss the notif and emit
---the action's own event/payload.
---Returns nil when there is no live notif, otherwise the strings to pass
---to `set_left_status` / `set_right_status`.
---@param win Window
---@param pane Pane
---@param colors table
---@return { left: string, right: string }?
local function handle_notif(win, pane, colors)
	local status = vnix and vnix.status
	local notif = status and status.notif
	local active = win:active_key_table() == NOTIF_TABLE
	local expiry ---@type number?

	if status and notif then
		local now = os.time()

		-- Fallback: nobody stamped the activation time yet.
		if not status.activation then
			status.activation = now
			vnix.status = status
		end

		expiry = status.expiry
		if expiry == nil then
			local ttl = notif.expiry

			if ttl == nil then
				ttl = DEFAULT_EXPIRY
			end

			expiry = ttl > 0 and (status.activation + ttl) or nil -- 0 => infinite
		end

		if expiry and now >= expiry then
			status.notif, status.activation, status.expiry = nil, nil, nil
			vnix.status = status
			notif = nil
		end
	end

	if not notif then
		if active then
			win:perform_action(act.PopKeyTable, pane)
		end

		return nil
	end

	if not active then
		local function dismiss(w, p)
			vnix.status.notif, vnix.status.activation, vnix.status.expiry = nil, nil, nil
			wezterm.GLOBAL.vnix = vnix
			wezterm.emit("vnix:update-status", w, p) -- pops the key table
		end

		local keys = {
			{
				key = "Escape",
				mods = "LEADER",
				action = wezterm.action_callback(dismiss),
			},
		}

		for _, a in ipairs(notif.actions or {}) do
			table.insert(keys, {
				key = a.key,
				mods = a.mods,
				action = wezterm.action_callback(function(w, p)
					dismiss(w, p)

					if a.event then
						wezterm.emit(a.event, a.payload)
					end
				end),
			})
		end

		local overrides = win:get_config_overrides() or {}
		local tables = {}
		for name, t in pairs(win:effective_config().key_tables or {}) do
			tables[name] = t
		end

		tables[NOTIF_TABLE] = keys
		overrides.key_tables = tables
		win:set_config_overrides(overrides)

		win:perform_action(
			act.ActivateKeyTable({
				name = NOTIF_TABLE,
				one_shot = false,
				replace_current = false, -- stack on top; unmatched keys fall through
				timeout_milliseconds = expiry and math.max(1, expiry - os.time()) * 1000 or nil,
			}),
			pane
		)
	end

	-- Left: message
	local left = wezterm.format({
		{ Background = { Color = colors.brights[4] } },
		{ Foreground = { Color = colors.background } },
		{ Text = "  " .. notif.message .. " " },
		{ Background = { Color = colors.tab_bar.background } },
		{ Foreground = { Color = colors.brights[4] } },
		{ Text = GLYPH_LEFT_HARD },
	})

	-- Right: actions
	local rs = {}
	local prev = colors.tab_bar.background
	local palette = { colors.brights[5], colors.brights[7] }

	for i, a in ipairs(notif.actions or {}) do
		local c = palette[(i - 1) % #palette + 1]
		table.insert(rs, { Background = { Color = prev } })
		table.insert(rs, { Foreground = { Color = c } })
		table.insert(rs, { Text = i == 1 and GLYPH_RIGHT_HARD })
		table.insert(rs, { Background = { Color = c } })
		table.insert(rs, { Foreground = { Color = "white" } })
		table.insert(rs, { Text = " [" .. a.key .. "] " .. a.label .. " " })
		prev = c
	end

	return { left = left, right = wezterm.format(rs) }
end

--------------------------------------------------------------------------------
-- Events

wezterm.on("update-status", function(win, pane)
	wezterm.emit("vnix:update-status", win, pane)
end)

wezterm.on("window-config-reloaded", function(win, pane)
	pcall(function()
		local cfg = win:effective_config()
		if cfg then
			vnix.palette = cfg.resolved_palette
			wezterm.emit("vnix:update-status", win, pane)
		end
	end)
end)

wezterm.on(
	"vnix:update-status",
	---@param win Window
	---@diagnostic disable-next-line: unused-local
	function(win, pane)
		local colors = load_colors()

		if not vnix then
			return
		end

		local ui_mode = false

		pcall(function()
			local active_workspace = win:active_workspace()
			ui_mode = active_workspace == common.vnix_token or active_workspace == vnix.id

			-- A live notif has top priority: its message replaces the left
			-- status and its actions replace the right status.
			local notif = handle_notif(win, pane, colors)
			if notif then
				if notif.left then
					win:set_left_status(notif.left)
				end

				if notif.right then
					win:set_right_status(notif.right)
				end

				return
			end

			---The live pane wezterm focused (sync argument of `update-status`)
			---@type VnixPaneRuntime | table?
			local state_pane

			if pane then
				state_pane = state:find_pane_by_id(pane:pane_id())
				if not state_pane and not ui_mode then
					---@diagnostic disable-next-line: missing-fields
					state_pane = {
						name = "pane",
						workspace = active_workspace or "default",
						tab = "tab",
					}
				end
			end

			if not state_pane and ui_mode then
				---@diagnostic disable-next-line: cast-local-type, missing-fields
				state_pane = {
					name = "UI",
					workspace = "Vnix",
					tab = "UI",
				}
			end

			if state_pane then
				-- Right Status
				pcall(function()
					local sep = ui_mode and "" or utf8.char(0xe0b2)

					local task = vnix.status and vnix.status.task
						or {
							title = "No task!",
							formatted = "00:00",
						}

					local rs = {
						{ Background = { Color = colors.tab_bar.background } },
						{ Foreground = { Color = colors.brights[5] } },
						{ Text = sep },
						{ Background = { Color = colors.brights[5] } },
						{ Foreground = { Color = "white" } },
						{ Text = " " .. task.title .. " " },
						{ Background = { Color = colors.brights[5] } },
						{ Foreground = { Color = colors.brights[7] } },
						{ Text = "" },
						{ Background = { Color = colors.brights[7] } },
						{ Foreground = { Color = "white" } },
						{ Text = " " .. task.formatted .. " " },
					}

					win:set_right_status(wezterm.format(rs))
				end)

				-- Left Status
				pcall(function()
					local sep = ui_mode and "" or utf8.char(0xe0b0)
					local key_table = win:active_key_table()
					local mode = key_table == "vnix_navigation" and "[n]" or ""

					local domain_name = state_pane.domain or "local"
					local workspace_name = state_pane.workspace or "default"
					local tab_name = state_pane.tab or "tab" ---@type string?
					local pane_name = state_pane.name or "pane" ---@type string?

					-- Drop redundant segments: a pane sharing its tab's name,
					-- or a tab sharing its workspace's name, add no info.
					if pane_name ~= nil and pane_name == tab_name then
						pane_name = nil
					end
					if tab_name == workspace_name then
						tab_name = nil
					end

					local segments = {}

					if mode ~= "" then
						table.insert(segments, {
							text = " " .. mode .. " ",
							fg = colors.background,
							bg = colors.brights[2],
						})
					end

					table.insert(segments, {
						text = "  " .. domain_name .. " ",
						fg = colors.background,
						bg = colors.brights[3],
					})

					table.insert(segments, {
						text = " 󰕰 " .. workspace_name .. " ",
						fg = colors.background,
						bg = colors.brights[7],
					})

					if tab_name then
						table.insert(segments, {
							text = " 󰓪 " .. tab_name .. " ",
							fg = colors.background,
							bg = colors.brights[5],
						})
					end

					if pane_name then
						table.insert(segments, {
							text = "  " .. pane_name .. " ",
							fg = colors.background,
							bg = colors.brights[4],
						})
					end

					local left_status = {}

					for i, seg in ipairs(segments) do
						local next_seg = segments[i + 1]
						table.insert(left_status, { Background = { Color = seg.bg } })
						table.insert(left_status, { Foreground = { Color = seg.fg } })
						table.insert(left_status, { Text = seg.text })
						if next_seg then
							table.insert(left_status, { Background = { Color = next_seg.bg } })
							table.insert(left_status, { Foreground = { Color = seg.bg } })
							table.insert(left_status, { Text = "" })
						else
							table.insert(left_status, { Background = { Color = colors.tab_bar.background } })
							table.insert(left_status, { Foreground = { Color = seg.bg } })
							table.insert(left_status, { Text = sep })
						end
					end

					win:set_left_status(wezterm.format(left_status))
				end)
			end
		end)
	end
)

--------------------------------------------------------------------------------
-- Status sync

---@param onshot? boolean
local function sync_status(onshot)
	if vnix and vnix.is_ready then
		-- Status is pushed by nvim over the message channel; nothing to poll.
		vnix.status = vnix.status or {}

		if not onshot then
			wezterm.time.call_after(60, sync_status)
		end
	end
end

events.make_event("vnix:sync-status", function(_, _)
	sync_status(true)
end)

sync_status()
