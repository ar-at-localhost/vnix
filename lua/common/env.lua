local PATH_LIKE_VARS = {
	PATH = true,
	LD_LIBRARY_PATH = true,
	DYLD_LIBRARY_PATH = true,
	MANPATH = true,
	INFOPATH = true,
	PKG_CONFIG_PATH = true,
	PYTHONPATH = true,
	PERL5LIB = true,
	RUBYLIB = true,
	GEM_PATH = true,
	CLASSPATH = true,
	NIX_PATH = true,
	NIX_PROFILES = true,
	XDG_DATA_DIRS = true,
}

local M = {}

---@param v any
---@return string?
local function safe_string(v)
	if v == nil or type(v) == "string" then
		return v
	end

	return nil
end

---@param lhs string?
---@param rhs string?
---@return string
local function join_path(lhs, rhs)
	if lhs and lhs ~= "" then
		if rhs and rhs ~= "" then
			return lhs .. ":" .. rhs
		end
		return lhs
	end

	return rhs or ""
end

---Merge multiple env tables.
---
---For PATH-like variables:
---  - later values are more specific and appear on the left
---  - values beginning with '&' are treated identically, except that
---    if no accumulated value exists yet, os.getenv() is used as the base
---
---Examples:
--- merge_env(
---     { PATH = "&/usr/bin" },
---     { PATH = "/a" },
---     { PATH = "/b" },
---     { PATH = "&/usr/local/bin" }
--- )
---
--- => /usr/local/bin:/b:/a:/usr/bin
---
---@param ... table<string, any>
---@return table<string, any>
function M.merge_env(...)
	local result = {}
	local inputs = { ... }

	for i = #inputs, 1, -1 do
		local tbl = inputs[i]

		if type(tbl) == "table" or type(tbl) == "userdata" then
			---@cast tbl table

			for k, v in pairs(tbl) do
				if PATH_LIKE_VARS[k] then
					local sv = safe_string(v)

					if sv then
						if sv:sub(1, 1) == "&" then
							sv = sv:sub(2)

							local existing = safe_string(result[k])

							if existing == nil then
								existing = os.getenv(k)
							end

							result[k] = join_path(sv, existing)
						else
							result[k] = join_path(sv, safe_string(result[k]))
						end
					end
				else
					result[k] = v
				end
			end
		end
	end

	return result
end

return M
