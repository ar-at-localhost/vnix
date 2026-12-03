---@alias VnixPicker snacks.picker.Config
---@alias VnixPickers table<VnixPickerSources, VnixPicker>
---@alias VnixPickerSources VnixPickerSearchSources
---@alias VnixPickerSearchSources 'pane' | 'tab' | 'workspace'

---@alias VnixActivePicker VnixActivePickerBase

---@class VnixActivePickerBase
---@field source VnixPickerSearchSources
---@field state unknown?

---@class VnixActivePickers
---@field switch? VnixActivePicker
---@field orgtasks? VnixActivePickers
---@field orgfiles? VnixActivePickers
