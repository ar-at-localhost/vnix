local M = {}

---@param opts VNixNvimOpts
function M.setup(opts)
	local o = require("nvim.config")
	if (o and o.vnix_dir and o.vnix_dir ~= "") and not o.dev then
		return
	end

	if opts and opts.vnix_dir then
		o.__setup(opts)

		o._ns = vim.api.nvim_create_namespace("vnix")
		require("nvim.pickers")()
		require("nvim.chan").setup()
		require("nvim.org").setup()
		require("nvim.spec_watcher").start_watching()

		if not o.dev then
			require("nvim.dashboard")()
		end
	end
end

function M.teardown() end

return M
