local org = require("nvim.org")
local orgmode = require("orgmode")
local orgmode_config = require("orgmode.config")
local Capture = require("orgmode.capture")
local Template = require("orgmode.capture.template")
local helpers = require("orgnomics.helpers")
local config = require("nvim.config")
local resp = require("nvim.resp")
local M = {}

---@param req UIMessageOrgReq
function M.handle(req)
	local Promise = require("orgmode.utils.promise")
	local data = req.data

	---@cast data UIMessageOrgCatpureReq
	local is_interactive = data.template == "pick"

	if req.jail then
		req.jail:acquire_lock()
	end

	Promise.resolve()
		:next(function()
			local file = org.get_org_file()
			return orgmode.files:reload(file):next(function()
				local api = helpers.resolve_file_api(file)

				if not api then
					error("Failed to load capture file: " .. file)
				end

				return api
			end)
		end)
		:next(function(api)
			if is_interactive then
				local templates = {}
				for key, tmpl in pairs(orgmode_config.org_capture_templates) do
					table.insert(templates, {
						key = key,
						description = tmpl.description,
					})
				end
				table.sort(templates, function(a, b)
					return a.key < b.key
				end)
				return Promise.new(function(resolve)
					vim.ui.select(templates, {
						prompt = "Select template:",
						format_item = function(item)
							return (item.description or "No description") .. " (" .. item.key .. ")"
						end,
					}, function(item)
						if item then
							resolve({ api = api, template = item.key })
						else
							resolve({ api = api, template = "t" })
						end
					end)
				end)
			end
			return { api = api, template = "t" }
		end)
		:next(
			---@param ctx { api: OrgApiFile, template: string }
			function(ctx)
				local tmpl = orgmode_config.org_capture_templates[ctx.template]
				if not tmpl then
					error("Template not found: " .. ctx.template)
				end

				tmpl.target = ctx.api.filename
				local headlines = ctx.api.headlines

				return Promise.new(function(resolve, rej)
					local capture = Capture:new({
						files = orgmode.files,
						templates = orgmode_config.org_capture_templates,
					})

					capture
						:open_template(Template:new(tmpl))
						:next(
							---@param win OrgCaptureWindow
							function(win)
								ctx.api = ctx.api:reload()
								local new_headlines = ctx.api.headlines

								if #new_headlines <= #headlines then
									error("No headline captured!")
								end

								local new_headline = new_headlines[#new_headlines]
								config.org.last_known_capture = new_headline

								if req.jail and win then
									req.jail:release_lock(win.id)
									req.jail:push_focus(win.id)
								end

								---@type UIMessageOrgRespData
								local resp_data = {
									action = "capture_complete",
								}
								resp.write(resp_data)

								resolve()
							end
						)
						:catch(function(err)
							rej(err)
						end)
				end)
			end
		)
		:next(function()
			---@type UIMessageOrgRespData
			local resp_data = {
				action = "capture_complete",
			}
			resp.write(resp_data)
		end)
		:catch(function(err)
			local msg = type(err) == "string" and err:gsub("^[^:]+:%d+: ", "") or tostring(err)
			vim.notify(msg, vim.log.levels.INFO)
			---@type UIMessageOrgRespData
			local resp_data = {
				action = "switch",
			}
			resp.write(resp_data, { switch = true })
		end)
end

return M
