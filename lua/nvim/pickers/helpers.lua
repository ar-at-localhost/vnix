---@class PickersHelpers
local M = {}

---Get all window IDs from a picker or layout
---@param ui snacks.Picker | snacks.layout
---@return number[]
function M.get_wins_list(ui)
	local wins = {}

	---@type snacks.layout
	local layout = ui.box_wins
			---@cast ui snacks.layout
			and ui
		---@cast ui snacks.Picker
		or ui.layout

	-- box_wins is a snacks.win[] array (border/decoration windows)
	for _, w in ipairs(layout.box_wins) do
		if w and w.win and w.win > 0 then
			table.insert(wins, w.win)
		end
	end

	-- layout.wins is a dict: table<string, snacks.win>
	-- use pairs(), not ipairs()
	for _, w in pairs(layout.wins) do
		pcall(function()
			---@cast w snacks.win
			if w and w.win and w.win > 0 then
				table.insert(wins, w.win)
			end
		end)
	end

	-- Prepend the currently focused picker window
	pcall(function()
		---@cast ui snacks.Picker
		local _, win = ui:current_win()
		if win and win.win and win.win > 0 then
			table.insert(wins, 1, win.win)
		end
	end)

	return wins
end

---Release lock for picker/layout and push focus
---@param req UIMessageReqBase
---@param ui snacks.Picker | snacks.layout
---@param do_not_focus? boolean
function M.release_jail_lock(req, ui, do_not_focus)
	if not req.jail then
		return
	end

	local wins = M.get_wins_list(ui)
	if #wins > 0 then
		req.jail:release_lock((table.unpack or unpack)(wins))
		if not do_not_focus then
			req.jail:push_focus(wins[1])
		end
	end
end

return M
