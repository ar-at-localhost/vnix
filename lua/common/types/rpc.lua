---@generic UIMessageData

---@alias UIMessageType 'create' | 'dashboard' | 'debug' | 'inspect' | 'launch' | 'persist' | 'switch' | 'status' | 'org' | 'reload'

---@class UIMessageReqBase<UIMessageData>
---@field id number
---@field workspace string
---@field timestamp? string
---@field type UIMessageType
---@field data `UIMessageData`
---@field background? boolean True = no UI (background), false/nil = foreground
---@field jail? VnixJail Jail instance for foreground requests
---@field replay? integer Original request ID being replayed - no jail created

---@class UIMessageRespBase<T>: UIMessageReqBase
---@field data `T`
---@field status? VnixStatus
---@field switch? boolean True = close UI and return to last active pane

--------------------------------------------------------------------------------
---@class UIMessageDashboardReq :UIMessageReqBase
---@field type 'dashboard'
---@field data? nil

--------------------------------------------------------------------------------
---@class UIMessageCreateReq :UIMessageReqBase
---@field type 'create'
---@field data? UIMessageCreateReqData

---@alias UIMessageCreateReqData 'workspace' | 'tab'

---@class UIMessageCreateResp :UIMessageRespBase
---@field type 'create'
---@field data UIMessageCreateRespData

---@alias UIMessageCreateRespData UIMessageCreateWorkspaceRespData | UIMessageCreateTabRespData

---@class UIMessageCreateWorkspaceRespData
---@field type 'workspace'
---@field spec VnixWorkspace

---@class UIMessageCreateTabRespData
---@field type 'tab'
---@field spec VnixTab

--------------------------------------------------------------------------------
---@class UIMessageDebugReq :UIMessageReqBase
---@field type 'debug'
---@field pid number

---@class UIMessageDebugReplyReq :UIMessageReqBase
---@field type 'debug'
---@field data UIMessageDebugReplyReqData

---@class UIMessageDebugReplyReqData
---@field id number
---@field ok boolean
---@field result string

---@class UIMessageDebugResp :UIMessageRespBase
---@field type 'debug'
---@field data UIMessageDebugRespData

---@alias UIMessageDebugRespData UIMessageDebugRunRespData

---@class UIMessageDebugRunRespData
---@field type 'run'
---@field lua string

-------------------------------------------------------------------------------k
---@class UIMessageLaunchMessageReq :UIMessageReqBase
---@field type 'launch'
---@field keys VNixKeybindings

---@class UIMessageLaunchMessageResp :UIMessageRespBase
---@field type 'launch'
---@field ok? boolean If launch is success or any error?
---@field err? string Error if any

--------------------------------------------------------------------------------
---@class UIMessageSwitchReq :UIMessageReqBase
---@field type 'switch'
---@field data UIMessageSwitchReqData

---@class UIMessageSwitchReqData
---@field recency? VnixPaneRecency

---@class UIMessageSwitchResp :UIMessageRespBase
---@field type 'switch'
---@field data? UIMessageSWitchRespData

---@class UIMessageSWitchRespData
---@field workspace string
---@field tab string
---@field pane string
---@field ctx? 'domain' | 'pane' | 'tab' | 'workspace'

---@class UIMessagePersistReq :UIMessageReqBase
---@field type 'persist'
---@field data? UIMessagePersistReqData

---@class UIMessagePersistReqData
---@field path string

---@class UIMessageSaveResp :UIMessageRespBase
---@field type 'switch'
---@field data? boolean

---@class UIMessageLaunchReq :UIMessageReqBase
---@field type 'launch'

---@class UIMessageInspectReq :UIMessageReqBase
---@field type 'inspect'

--------------------------------------------------------------------------------
---@class UIMessageOrgReq :UIMessageReqBase
---@field type 'org'
---@field data UIMessageOrgReqData

---@class UIMessageOrgReqData
---@field kind 'files' | 'tasks' | 'capture' | 'edit-checked-in-task' | 'break' | 'summary' | 'clock' | 'cancel-autocheck'

---@class UIMessageOrgFilesReq :UIMessageOrgReqData
---@field kind 'files'

---@class UIMessageOrgTasksReq :UIMessageOrgReqData
---@field kind 'tasks'

---@class UIMessageOrgCatpureReq :UIMessageOrgReqData
---@field kind 'capture'
---@field template? string
---@field location 'default' | 'pick'
---@field memo? boolean

---@class UIMessageOrgClockReq :UIMessageOrgReqData
---@field kind 'clock'
---@field clock_in? boolean
---@field clock_out? boolean
---@field target? '' | 'pick' | 'memo'

---@class UIMessageOrgEditReq :UIMessageOrgReqData
---@field kind 'edit-checked-in-task'

---@class UIMessageOrgSummaryReq :UIMessageOrgReqData
---@field kind 'summary'
---@field time_scope 'd' | 'w'| 'm'

---@class UIMessageOrgResp :UIMessageRespBase
---@field data UIMessageOrgRespData

---@class UIMessageOrgRespData
---@field action? 'switch' | 'capture_complete'
---@field headline? { file: string, line: number, title: string }
---@field sync_clock? boolean

---@class UIMessageOrgAutocheckReq :UIMessageOrgReqData
---@field kind 'cancel-autocheck'
---@field subject 'in' | 'out'
