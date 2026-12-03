local wezterm = require("wezterm")
local state = require("vnix.state")
local mux = require("vnix.mux")
local config = require("vnix.config")
local vnix = wezterm.GLOBAL.vnix

---@class VnixSpecAdditionsMod
local M = {}

---Handle reload by reusing existing config parsing and applying additive changes
function M.handle_reload()
	-- Store old specs for comparison
	local old_specs = vnix.specs

	-- Reload config using existing model - this parses and normalizes specs
	config.load()

	local new_specs = vnix.specs
	if not new_specs then
		wezterm.log_warn("vnix: failed to reload specs")
		return
	end

	-- Apply additive changes using the existing parsing model
	M.apply_additive_changes(old_specs, new_specs)
end

---Apply additive changes using existing spec parsing model
---@param old_specs VnixSpecs Previous specs
---@param new_specs VnixSpecs Current specs
function M.apply_additive_changes(old_specs, new_specs)
	for domain_name, new_domain in pairs(new_specs.domains or {}) do
		-- Use the actual domain name from the spec, not the key
		-- (The key might be "default" but the actual domain name is "local")
		local actual_domain_name = new_domain.name or domain_name

		-- Check if domain exists in runtime state using the actual domain name
		local runtime_domain = state:find_domain_by_name(actual_domain_name)
		local old_domain = old_specs.domains and old_specs.domains[domain_name]

		if not runtime_domain then
			-- New domain - create it entirely using existing patterns
			M.create_new_domain(new_domain)
		else
			-- Existing domain - add new workspaces using existing patterns
			M.add_new_workspaces_to_domain(actual_domain_name, old_domain, new_domain)
		end
	end
end

---Create a completely new domain using existing patterns
---@param domain_spec VnixDomain Domain specification (already normalized by config.load)
function M.create_new_domain(domain_spec)
	local ok, err = pcall(function()
		local domain = {
			name = domain_spec.name,
			workspaces = {},
			lazy = domain_spec.lazy,
		}

		-- Create workspaces using existing mux.create_workspace pattern
		for wi, w in ipairs(domain_spec.workspaces) do
			-- Specs are already normalized by config.load
			local workspace = mux.create_workspace(w, false, wi)
			table.insert(domain.workspaces, workspace)
		end

		-- Use state:set_domains to properly handle mutations and Nvim updates
		local domains = vnix.runtime.domains or {}
		domains[domain_spec.name] = domain
		state:set_domains(domains)

		wezterm.log_info(
			"vnix: created new domain '" .. domain_spec.name .. "' with " .. #domain_spec.workspaces .. " workspaces"
		)
	end)

	if not ok then
		wezterm.log_error("vnix: failed to create new domain '" .. domain_spec.name .. "': " .. tostring(err))
	end
end

---Add new workspaces to existing domain using existing patterns
---@param domain_name string Domain name
---@param old_domain VnixDomain Previous domain spec
---@param new_domain VnixDomain New domain spec
function M.add_new_workspaces_to_domain(domain_name, old_domain, new_domain)
	local domain = state:find_domain_by_name(domain_name)
	if not domain then
		wezterm.log_error("vnix: domain '" .. domain_name .. "' not found for additions")
		return
	end

	local ok, err = pcall(function()
		-- Build set of existing workspace names
		local existing_workspace_names = {}
		for _, old_w in ipairs(old_domain.workspaces or {}) do
			existing_workspace_names[old_w.name] = true
		end

		-- Collect new workspaces to add
		local workspaces_to_add = {}
		for _, new_w in ipairs(new_domain.workspaces or {}) do
			if not existing_workspace_names[new_w.name] then
				table.insert(workspaces_to_add, new_w)
			end
		end

		-- Use state mutation to properly handle updates
		state:_make_mutation(function()
			-- Rebuild workspaces array as dense to avoid sparse array issues
			local dense_workspaces = {}
			for _, existing_w in ipairs(domain.workspaces or {}) do
				table.insert(dense_workspaces, existing_w)
			end

			-- Add new workspaces using existing mux.create_workspace pattern
			for _, new_w in ipairs(workspaces_to_add) do
				-- Specs are already normalized by config.load
				local workspace = mux.create_workspace(new_w, false, #dense_workspaces + 1)
				table.insert(dense_workspaces, workspace)

				wezterm.log_info("vnix: added new workspace '" .. new_w.name .. "' to domain '" .. domain_name .. "'")
			end

			-- Replace the sparse array with dense array
			domain.workspaces = dense_workspaces
		end, { reset_domain = domain })
	end)

	if not ok then
		wezterm.log_error("vnix: failed to add to domain '" .. domain_name .. "': " .. tostring(err))
	end
end

return M
