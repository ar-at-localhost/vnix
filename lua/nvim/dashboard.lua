local utils = require("nvim.utils")

local function run()
	utils.close_all_wins()
	local dashboard = require("snacks.dashboard")

	dashboard.open({
		sections = {
			section = "header",
		},
		formats = {},
		preset = {
			header = [[
    ██╗   ██╗███╗   ██╗██╗██╗  ██╗
    ██║   ██║████╗  ██║██║╚██╗██╔╝
    ██║   ██║██╔██╗ ██║██║ ╚███╔╝ 
    ╚██╗ ██╔╝██║╚██╗██║██║ ██╔██╗ 
     ╚████╔╝ ██║ ╚████║██║██╔╝ ██╗
      ╚═══╝  ╚═╝  ╚═══╝╚═╝╚═╝  ╚═╝]],
		},
	})
end

return run
