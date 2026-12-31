---@class VNixCommon
---@field app_id table<'vnix' | 'dnix', string>
---@field attempt_create_file function(path: string) Attempts to create a new file at the given path.
---@field write_json fun(path: string, tbl: table): string Write Lua table as JSON to file.
---@field read_json fun(path: string): unknown Read Lua table from JSON file.
---@field safe_read_json fun(path: string, fallback: table): table Safely read table, write fallback if don't exists
---@field obj_to_tbl fun(obj: unknown) Convert an object to a table, useful when reading Array data from JSON files

---@alias SpecType 'pane' | 'layout'

---@class PaneSize: PaneSizeBase
---@field percent? PaneSizeBase
---@field relative? number

---@class LayoutSpec Workspace Specification Object
---@field layout string The name of the layout to apply
---@field spec_type? 'layout'
---@field opts? table Options and override (based on particular layout)

---@class VNixNvimOpts
---@field vnix_dir string

---@class VNixNvimState
---@field watchers table<'vnix' | 'dev', uv.uv_fs_event_t?>
---@field timers table<'status', (uv.uv_fs_poll_t | uv.uv_timer_t)?>
---@field locks table<'status', boolean>
---@field vnix_dir string vnix directory path
---@field src_dir? string vnix directory path
---@field _ns integer unknown
---@field panes VnixPanesFlat Vnix panes state
---@field active_pane VnixPaneRuntime?
---@field domains VnixDomain[] Vnix panes state
---@field dashboard snacks.dashboard.Class?
---@field pickers VnixActivePickers
---@field pad_half string
---@field pad string
---@field rpc RPCDebug[]
---@field rpc_active UIMessageReqBase?
---@field dev boolean?
---@field debug VnixVNimDebug
---@field highlights table<string, string>
---@field org VnixOrg
---@field status VnixStatus
---@field recency VnixPaneRecency
---@field __setup fun(opts: VNixNvimOpts)
---@alias RPCDebug { req: UIMessageReqBase, resp: UIMessageRespBase }

---@class PanesWithInfo
---@field index number
---@field is_active boolean
---@field is_zoomed boolean
---@field pane Pane

---@class GLOBAL: userdata
---@field vnix VnixGlobal

---@class Wezterm
---@diagnostic disable-next-line: duplicate-doc-field
---@field GLOBAL GLOBAL
