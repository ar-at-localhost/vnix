local config = require("nvim.config")

local M = {}

local buffer = ""
local sock = nil
local connecting = false
local stopped = false
local retry_ms = 100
local pending = {}

---Read the address published by the running vnix GUI from its address file
---(written at gui-startup). Returns nil when not available yet.
---@return string|nil host:port
local function read_address_file()
	local dir = vim.env.VNIX_DIR
	if not dir or dir == "" then
		return nil
	end

	local f = io.open(dir .. "/message.addr", "r")
	if not f then
		return nil
	end

	local line = f:read("*l")
	f:close()

	if not line or line == "" then
		return nil
	end

	return line
end

---The channel address. WezTerm serves the channel from the GUI process on an
---auto-selected free port (7001-7999) and publishes it to the address file.
---The file is cleared at every launch and rewritten at each gui-startup, so
---the value read here is either the current one or nil (retried until the
---GUI writes it).
---@return string|nil host:port
local function channel_addr()
	return read_address_file()
end

local function enqueue(line)
	table.insert(pending, line)
end

local function flush()
	for _, line in ipairs(pending) do
		if sock then
			local ok, err = pcall(sock.write, sock, line)
			if not ok then
				M.disconnect("flush failed: " .. tostring(err))
				return
			end
		end
	end

	pending = {}
end

local function handle_runtime(data)
	if not data or type(data) ~= "table" then
		return
	end

	config.domains = data.domains
	config.active_pane = data.active_pane
	config.panes = data.panes
	config.recency = data.recency

	if data.org then
		config.org.checkin_task = data.org.checkin_task
	end
end

local function handle(payload)
	if payload.kind == "req" then
		pcall(require("nvim.req").handle_request, payload)
	elseif payload.kind == "runtime" then
		handle_runtime(payload.data)
	end
end

local function on_data(err, chunk)
	if err then
		M.disconnect("read error: " .. tostring(err))
		return
	end

	if not chunk then
		M.disconnect("eof")
		return
	end

	buffer = buffer .. chunk
	local i = buffer:find("\n", 1, true)
	while i do
		local line = buffer:sub(1, i - 1)
		buffer = buffer:sub(i + 1)

		local ok, payload = pcall(vim.json.decode, line)
		if ok and type(payload) == "table" and payload.kind then
			vim.schedule(function()
				handle(payload)
			end)
		end

		i = buffer:find("\n", 1, true)
	end
end

function M.retry()
	if stopped or connecting or (sock and sock:is_active()) then
		return
	end

	local timer = vim.uv.new_timer()
	timer:start(retry_ms, 0, function()
		timer:close()
		retry_ms = math.min(retry_ms * 2, 5000)
		M.connect()
	end)
end

function M.disconnect(reason)
	if not sock then
		return
	end

	local s = sock
	sock = nil
	pcall(s.close, s)

	if not stopped and not connecting then
		M.retry()
	end
end

function M.connect()
	if stopped or connecting or (sock and sock:is_active()) then
		return
	end

	local addr = channel_addr()
	if not addr then
		M.retry()
		return
	end

	if addr ~= M._addr then
		M._addr = addr
		retry_ms = 100
	end

	local host, port = addr:match("^(.*):(%d+)$")
	if not host or not port then
		M.retry()
		return
	end

	connecting = true
	local tcp = vim.uv.new_tcp()
	if not tcp then
		connecting = false
		return
	end

	tcp:connect(host, tonumber(port), function(err)
		connecting = false

		if err or stopped then
			pcall(tcp.close, tcp)
			if not stopped then
				M.retry()
			end
			return
		end

		sock = tcp
		buffer = ""
		retry_ms = 100

		flush()
		tcp:read_start(on_data)
		M.send({ type = "hello" })
	end)
end

---Send a payload to wezterm over the channel. Queues the message when not
---connected yet; flushed on connect.
---@param payload table
---@return boolean connected Whether the payload was sent over the wire
function M.send(payload)
	local line = vim.json.encode(payload) .. "\n"

	if sock and sock:is_active() then
		local ok, err = pcall(sock.write, sock, line)
		if not ok then
			M.disconnect("send failed: " .. tostring(err))
			enqueue(line)
		end
		return ok
	end

	enqueue(line)
	return false
end

function M.setup()
	M.connect()

	vim.api.nvim_create_autocmd("VimLeavePre", {
		callback = function()
			stopped = true
			if sock then
				pcall(sock.close, sock)
				sock = nil
			end
		end,
	})
end

return M
