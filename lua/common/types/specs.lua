---@class VnixSpecs Vnix Specifications
---@field domains table<string, VnixDomain> Domains definitions

---@class VnixWorkspace
---@field name string Name
---@field domain string
---@field tabs VnixTab[] Tab definations
---@field cwd? string Current working directory
---@field env? VnixEnv Environment variables
---@field lazy? boolean Lazy loading
---@field layout? { name: string, opts: unknown }
---@field meta? table<string, unknown>

---@class VnixTab
---@field name string Name
---@field pane VnixPane
---@field cwd? string | boolean Current working directory
---@field env? VnixEnv Environment variables
---@field lazy? boolean Lazy loading
---@field meta? table<string, unknown>

---@class VnixPane
---@field name string Name
---@field cwd? string | boolean Current working directory
---@field env? VnixEnv Environment variables
---@field cmd? string
---@field paste? string Pasted text, populated when cmd starts with `:`
---@field size? PaneSizeBase
---@field right? VnixPane
---@field bottom? VnixPane
---@field first_split? 'Right' | 'Bottom'
---@field meta? table<string, unknown>

---@class PaneSizeBase
---@field width? number
---@field height? number

---@alias VnixEnv table<string, string>
