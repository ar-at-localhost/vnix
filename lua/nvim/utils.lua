---@class VnixNvimUtils
local M = {} ---@type VnixNvimUtils

function M.close_all_wins()
	local wins = vim.api.nvim_list_wins()
	for _, w in ipairs(wins) do
		local buf = vim.api.nvim_win_get_buf(w)
		pcall(vim.api.nvim_win_close, w, true)
		if buf and vim.api.nvim_buf_is_valid(buf) then
			pcall(vim.api.nvim_buf_delete, buf, { force = true })
		end
	end
end

return M
