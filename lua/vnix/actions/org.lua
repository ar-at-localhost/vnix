local rpc = require("vnix.rpc")
local events = require("vnix.events")

---@param data UIMessageOrgReqData
---@param background? boolean
local function dispatch(win, pane, data, background)
	rpc.dispatch(win, pane, "org", data, { background = background })
end

events.make_event("vnix:org-edit", function(win, pane)
	dispatch(win, pane, {
		kind = "edit-checked-in-task",
	})
end)

events.make_event(
	"vnix:org-tasks",
	---cb
	---@param win Window
	---@param pane Pane
	---@param opts? { scope?: '' | 'workspace' | 'global' }
	function(win, pane, opts)
		dispatch(win, pane, {
			kind = "tasks",
		})
	end
)

events.make_event(
	"vnix:org-files",
	---cb
	---@param win Window
	---@param pane Pane
	---@param opts? { scope?: '' | 'workspace' | 'global' }
	function(win, pane, opts)
		dispatch(win, pane, {
			kind = "files",
		})
	end
)

events.make_event(
	"vnix:org-clock",
	---cb
	---@param win Window
	---@param pane Pane
	---@param opts { clock_in?: boolean, clock_out?: boolean, target?: '' | 'pick' | 'memo', scope?: 'workspace' | 'global' }
	function(win, pane, opts)
		dispatch(win, pane, {
			kind = "clock",
			clock_in = opts and opts.clock_in,
			clock_out = opts and opts.clock_out,
			target = opts and opts.target,
		}, not opts or not opts.target or opts.target == "")
	end
)

events.make_event(
	"vnix:org-summary",
	---cb
	---@param win Window
	---@param pane Pane
	---@param time_scope 'd' | 'w' | 'm'
	function(win, pane, time_scope)
		dispatch(win, pane, {
			kind = "summary",
			time_scope = time_scope,
		})
	end
)

events.make_event(
	"vnix:org-capture",
	---cb
	---@param win Window
	---@param pane Pane
	---@param data UIMessageOrgCatpureReq
	function(win, pane, data)
		dispatch(win, pane, data)
	end
)

events.make_event(
	"vnix:cancel-auto-check",
	---cb
	---@param win Window
	---@param pane Pane
	---@param data "in" | "out"
	function(win, pane, data)
		dispatch(win, pane, {
			kind = "cancel-autocheck",
			subject = data,
		}, true)
	end
)
