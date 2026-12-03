---@class VnixVNimDashboardMod
local M = {} ---@type VnixVNimDashboardMod

function M.handle()
	require("nvim.dashboard")()
end

return M
