---@class VnixJail
---@field tab number Tabpage ID
---@field trusted_wins table<number, boolean> Set of trusted window IDs
---@field focus_stack number[] Stack of window IDs for focus restoration
---@field req UIMessageReqBase Attached request object
---@field locked boolean Lock prevents killing until released
local Jail = {} ---@type VnixJail
Jail.__index = Jail

---Create new jail attached to request
---@param req UIMessageReqBase
---@return VnixJail
function Jail:new(req)
	local o = setmetatable({}, Jail)

	vim.cmd("tabnew")
	o.tab = vim.api.nvim_get_current_tabpage()
	o.trusted_wins = {}
	o.focus_stack = {}
	o.req = req
	o.locked = true

	local wins = vim.api.nvim_tabpage_list_wins(o.tab)
	for _, w in ipairs(wins) do
		o.trusted_wins[w] = true
	end

	return o
end

---Acquire lock to prevent window killing
function Jail:acquire_lock()
	self.locked = true
end

---Release lock and add windows as trusted
---@param ... integer Window ID(s)
function Jail:release_lock(...)
	local wins = { ... }
	for _, w in ipairs(wins) do
		self.trusted_wins[w] = true
	end
	self.locked = false
	self:enforce()
end

---Push window to focus stack
---@param win integer Window ID or window object
function Jail:push_focus(win)
	table.insert(self.focus_stack, win)
end

---Pop window from focus stack and focus it
---@return boolean True if focus was restored
function Jail:pop_focus()
	local id = table.remove(self.focus_stack)
	if id and vim.api.nvim_win_is_valid(id) then
		vim.api.nvim_set_current_win(id)
		return true
	end
	return false
end

---Kill jail: close tab (dashboard handles cleanup)
function Jail:kill()
	if not self.tab or not vim.api.nvim_tabpage_is_valid(self.tab) then
		return
	end

	local tab_num = vim.api.nvim_tabpage_get_number(self.tab)
	vim.cmd(tab_num .. "tabclose")

	self.tab = nil
	self.trusted_wins = {}
	self.focus_stack = {}
	self.locked = false
end

---Enforce: close unrecognized windows
function Jail:enforce()
	if not self.tab or self.locked then
		return
	end
	local wins = vim.api.nvim_tabpage_list_wins(self.tab)
	for _, w in ipairs(wins) do
		if not self.trusted_wins[w] then
			pcall(vim.api.nvim_win_close, w, true)
		end
	end
end

vim.api.nvim_create_augroup("vnix_jail", { clear = true })
vim.api.nvim_create_autocmd("WinNew", {
	group = "vnix_jail",
	callback = function()
		local config = require("nvim.config")
		local req = config.rpc_active
		if req and req.jail and vim.api.nvim_get_current_tabpage() == req.jail.tab then
			-- TODO: req.jail:enforce()
			return
		end
	end,
})

vim.api.nvim_create_autocmd("VimLeavePre", {
	group = "vnix_jail",
	callback = function()
		local config = require("nvim.config")
		local req = config.rpc_active
		if req and not req.background then
			local resp = require("nvim.resp")
			resp.write(nil, { switch = true })
		end
	end,
})

return Jail
