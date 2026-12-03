local config = require("nvim.config")
local resp = require("nvim.resp")
local tbl = require("yalms.tbl")
local str = require("yalms.str")

---@class snacks.picker
---@field switch snacks.Picker

---@class VnixSwitchPickerConfig :snacks.picker.Config
---@field kind 'domain' | 'workspace' | 'tab' | 'pane'
---@field recency VnixPaneRecency

---@class SearchPickerOpts :snacks.Picker
---@field opts VnixSwitchPickerConfig

---@class SearchPickerItem :VnixPaneFlat
---@field ref VnixPaneFlat
---@field text string
---@field preview { ft: string, text: string }

local lazy_statuses = {
	[""] = "🔵",
	["workspace"] = "🟥",
	["tab"] = "🔴",
	["lazy"] = "🟢",
	["loaded"] = "🟡",
}

---@type snacks.picker.Config
local switch = {
	auto_confirm = false,
	auto_close = false,
	layout = "select",

	---@param item SearchPickerItem
	---@param picker SearchPickerOpts
	format = function(item, picker)
		local fmt = {
			{ " ", "SnacksPickerIconObject" },
			{ str.pad_right(item.domain, 12), "SnacksPicker" },
			{ "󰕰 ", "SnacksPickerIconObject" },
			{ str.pad_right(item.workspace, 12), "SnacksPicker" },
		}

		if picker.opts.kind == "tab" or picker.opts.kind == "pane" then
			table.insert(fmt, { "󰓪 ", "SnacksPickerIconObject" })
			table.insert(fmt, { str.pad_right(item.tab_name, 12), "SnacksPicker" })
		end

		if picker.opts.kind == "pane" then
			table.insert(fmt, { " ", "SnacksPickerIconObject" })
			table.insert(fmt, { str.pad_right(item.pane_name, 12), "SnacksPicker" })
		end

		return fmt
	end,

	preview = function()
		return false
	end,

	---@param opts VnixSwitchPickerConfig
	finder = function(opts)
		opts.recency = opts.recency or {}
		opts.kind = opts.kind or "pane"
		local items = {}

		---@type table<string, { idx: integer, recency: integer }>
		local seen = {}

		for _, v in pairs(config.panes) do
			local p = tbl.deep_copy(v)
			---@type string?
			local key = nil

			---@cast p SearchPickerItem
			if opts.kind == "domain" then
				key = p.domain
			elseif opts.kind == "workspace" then
				key = p.domain .. "." .. p.workspace
			elseif opts.kind == "tab" then
				key = p.workspace .. "." .. p.tab_name
			elseif opts.kind == "pane" then
				table.insert(items, p)
			end

			if key then
				if seen[key] and (seen[key].recency > p.recency) then
					items[seen[key].idx] = p
					seen[key].recency = p.recency
				elseif not seen[key] then
					table.insert(items, p)
					seen[key] = { idx = #items, recency = p.recency }
				end
			end

			p.ref = p
			p.recency = config.recency[tostring(p.pane_id)] or 0

			p.text = string.format(
				"%s/%s/%s/%s/%s",
				lazy_statuses[p.lazy_status] or lazy_statuses[""],
				str.pad(p.domain or "local", 16),
				str.pad(p.workspace, 16),
				str.pad(p.tab_name, 16),
				str.pad(p.pane_name, 16)
			)
		end

		return items
	end,

	---@param self SearchPickerOpts
	---@param item SearchPickerItem
	confirm = function(self, item)
		local kind = self.opts.kind

		---@type UIMessageSWitchRespData
		local data = {
			workspace = item.ref.workspace,
			tab = item.ref.tab_name,
			pane = item.ref.pane_name,
			ctx = kind,
		}

		resp.write(data)
		self:close()
	end,

	win = {
		input = {
			keys = {
				-- selene: allow(mixed_table)
				["<M-d>"] = {
					"domains",
					mode = { "n", "v" },
				},
				-- selene: allow(mixed_table)
				["<M-w>"] = {
					"workspaces",
					mode = { "n", "v" },
				},
				-- selene: allow(mixed_table)
				["<M-t>"] = {
					"tabs",
					mode = { "n", "v" },
				},
				-- selene: allow(mixed_table)
				["<M-p>"] = {
					"panes",
					mode = { "n", "v" },
				},
			},
		},
	},

	actions = {
		---@param self SearchPickerOpts
		domains = function(self)
			if self.opts.kind == "domain" then
				return
			end

			self.opts.kind = "domain"
			self:find()
		end,

		---@param self SearchPickerOpts
		workspaces = function(self)
			if self.opts.kind == "workspaces" then
				return
			end

			self.opts.kind = "workspace"
			self:find()
		end,

		---@param self SearchPickerOpts
		tabs = function(self)
			if self.opts.kind == "tab" then
				return
			end

			self.opts.kind = "tab"
			self:find()
		end,
		---@param self SearchPickerOpts
		panes = function(self)
			if self.opts.kind == "pane" then
				return
			end

			self.opts.kind = "pane"
			self:find()
		end,
	},

	matcher = {
		sort_empty = true,
	},

	sort = {
		fields = { "recency:desc", "score:desc", "idx" },
	},
}

return switch
