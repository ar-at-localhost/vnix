---@class VnixDomain
---@field name string
---@field host? VnixDomainHost
---@field workspaces VnixWorkspace[]
---@field lazy boolean true unless any workspace in this domain has lazy=false

---@class VnixDomainRuntime: VnixDomain
---@field VnixDomainRuntime string
---@field host? VnixDomainHost
---@field workspaces VnixWorkspaceRuntime[]
---@field lazy boolean
---@field lazy_loaded boolean?

---@class VnixDomainHost
---@field socket_path? string If present, it's a unix domain
---@field remote_address? string If present, it's an ssh domain
---@field username? string
---@field port? number

---@alias VnixDomainsRuntime table<string, VnixDomainRuntime>

---@class VnixDomainFocus
---@field domain string
---@field workspace string
---@field tab? string
