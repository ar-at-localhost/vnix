---@class VNixConfig
---@field keys? unknown # TODO: add key's type
---@field vnix_dir? string Where to look for and store Vnix files? Default: ~/.vnix
---@field specs_file? string Path to readonly workspaces defination file. Default: nil
---@field status_update_interval? number
---@field debug? boolean Enable debug mode
---@field dev? boolean Enable dev mode-
---@field org? VnixOrgModeConfig

---@class VnixOrgModeConfig
---@field breaks_types? string[]
---@field checkin_task? string
---@field exports_dir? string
---@field exports? OrgSummaryExport[]

---@class OrgSummaryExport
---@field key string
---@field desc string
---@field exec fun(data: OrgSummaryExportData, path: string, breaks_path?: string): OrgPromise
---@field notify? boolean

---@class OrgSummaryExportEntry
---@field title string
---@field minutes integer
---@field ts_start string
---@field ts_end string
---@field is_break boolean

---@class OrgSummaryExportData
---@field period string
---@field period_label string
---@field entries OrgSummaryExportEntry[]
---@field work_entries OrgSummaryExportEntry[]
---@field break_entries OrgSummaryExportEntry[]
---@field work_total integer
---@field break_total integer
---@field grand_total integer

--------------------------------------------------------------------------------
---@class VnixGlobal
---@field id? 'dnix' | 'vnix'
---@field workspace string
---@field vnix_dir? string
---@field is_ready? boolean
---@field user_id number Home directory of the user
---@field user_home string Home directory of the user
---@field home string Directory of the VNix
---@field shell string
---@field specs_file string
---@field current_pane_index? number
---@field runtime VnixRuntime
---@field ui_next_req number
---@field ui_req UIMessageReqBase?
---@field debug? boolean
---@field _window_id? integer Temp save of GUI Window ID (Do not trust)
---@field palette? Palette
---@field status? VnixStatusRT
---@field specs VnixSpecs
---@field ssh_domains SshDomain[]
---@field unix_domains UnixDomain[]
---@field message_addr_file? string Address file where the GUI publishes the channel address
--------------------------------------------------------------------------------
---@class VnixRuntime
---@field keybindings? VNixKeybindingInfo[]
---@field active_pane? VnixPaneRuntime
---@field focus VnixFocus
---@field domains VnixDomainsRuntime
---@field recency_counter integer
---@field recency VnixPaneRecency
---@field sock_path string
---@field panes VnixPaneFlat[]
---@field org? VnixOrgModeConfig

---@alias VnixPaneRecency table<integer, integer>

--------------------------------------------------------------------------------
---@class VnixStatus
---@field task? OrgActiveClockData
---@field notif? VnixNotification

---@class VnixNotification
---@field message string
---@field expiry? number Number of seconds for display - default: 5 for 'notification', 0 (Infinity) for prompt
---@field actions? VnixStatusActions[]

---@class VnixStatusActions
---@field label string
---@field key string
---@field mods? string
---@field event? string
---@field payload? any

---@class VnixStatusRT :VnixStatus
---@field expiry? number Expiry time of current notif
---@field activation? number Activation time of current notif (essential to determine expiry)

---@class OrgActiveClockData
---@field title string
---@field since number
---@field formatted string
