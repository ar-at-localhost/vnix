local switch = require("nvim.pickers.switch")

---@type VnixPickers
local M = {
	switch = switch,
}

local function setup()
	for k, v in pairs(M) do
		if not Snacks.picker.sources[k] then
			Snacks.picker.sources[k] = v
		end
	end
end

return setup
