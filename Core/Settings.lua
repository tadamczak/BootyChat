local Chat=BootyChat
local Settings={}
Chat.Core.Settings=Settings
local Assert=assert
local function error(message) Assert(false,message) end
local Configuration,Runtime=Chat.Services.Configuration,Chat.Core.Runtime
local fields,count,presentation
function Settings.Configure(screen) presentation=screen end
local function Required(ok, failure) if not ok then error(failure) end end
local function Field(definition)
    -- Choices are immutable metadata shared by all windows; don't duplicate
    -- those arrays for every lazy Settings row.
    local field = {}
    for key, value in pairs(definition) do if key ~= "group" then field[key] = value end end
    return field
end
local function NumberValue(definition, value)
    if definition.type == "number" and type(value) == "string" then
        local number = tonumber(value)
        if not number then error("Enter a numeric value for " .. definition.label .. ".") end
        return number
    end
    return value
end
local function AddAppearance(id, definition)
    local key = definition.key
    local field = Field(definition)
    field.key = id and "window" .. id .. "_" .. key or "default_" .. key
    field.durableKey = id and "windows" or "defaults"
    field.default = Configuration.GetDefault(key)
    if key=="backgroundPaddingX" or key=="tabBorderMode" then field.profileOnly=true end
    field.path = id and {"Chat", "Windows", Configuration.WindowLabel(id), definition.group} or {"Chat", "Global", definition.group}
    field.windowId = id
    field.get = function(store)
        if id then return Configuration.Resolve(store, id)[key] end
        if key == "tabBorderStyle" then return Configuration.Resolve(store)[key] end
        if string.find(key,"^backgroundMargin") then return Configuration.Resolve(store,id)[key] end
        return store.defaults[key]
    end
    field.set = function(value)
        Required(Runtime.SetOption(id, key, NumberValue(definition, value)))
    end
    field.profile = not id
    if id then
        field.tooltip = (field.tooltip and field.tooltip .. "\n\n" or "") .. "This setting overrides Global for native chat window " .. id .. ". Settings source > Use global settings removes all of this window's overrides. Copy global settings creates an independent copy."
    end
    if key == "width" or key == "height" then
        field.tooltip = (field.tooltip or "") .. " Docked windows share the main window size. An individual size takes effect for a detached window on the next setting change or chat-window update; zero keeps the native size."
    end
    table.insert(fields, field)
end
local function AddWindowSource(id)
    local field=Field(presentation.source)
    field.key="window"..id.."_settingsSource";field.default="global"
    field.profile=false;field.durableKey="windows";field.windowId=id
    field.path={"Chat","Windows",Configuration.WindowLabel(id)}
    field.get=function(store) return Configuration.UsesGlobal(store,id) and "global" or "individual" end
    field.set=function(value)
        if value=="copy" then Required(Runtime.CopyGlobalSettings(id))
        elseif value=="global" or value=="individual" then Required(Runtime.SetUseGlobalSettings(id,value=="global"))
        else error("Choose global or individual settings.") end
    end
    table.insert(fields,field)
end
-- Factory parameters have their own lifetime. Lua 5.0 generic-for variables
-- are reused and become nil when a lazy Settings callback runs after Build.
local function AddEditbox(definition)
    local key, field = definition.key, Field(definition)
    field.key, field.durableKey = "input_" .. key, "editbox"
    if key=="goldBorder" then field.profileOnly=true end
    field.default, field.path = Configuration.GetDefault(key, true), {"Chat", "Input", definition.group}
    field.get = function(store)
        if key == "borderStyle" then return Configuration.ResolveEditbox(store)[key] end
        return store.editbox[key]
    end
    field.set = function(value) Required(Runtime.SetEditboxOption(key, NumberValue(definition, value))) end
    table.insert(fields, field)
end
local function AddHistory(definition)
    local key, field = definition.key, Field(definition)
    field.key, field.durableKey, field.profile = "history_" .. key, "history", false
    field.default, field.path = Configuration.GetHistoryDefault(key), {"Chat", "History"}
    field.get = function(store) return store.history[key] end
    field.set = function(value) Required(Runtime.SetHistoryOption(key, value)) end
    table.insert(fields, field)
end
local function AddModeration(definition)
    local key, field = definition.key, Field(definition)
    field.key, field.durableKey, field.profile = "moderation_" .. key, "moderation", false
    field.default, field.path = Configuration.GetModerationDefault(key), {"Chat", definition.group}
    field.get = function(store) return store.moderation[key] end
    field.set = function(value) Required(Runtime.SetModerationOption(key, value)) end
    table.insert(fields, field)
end
local function Build()
    fields={}
    local enabled=Field(presentation.general[1]);enabled.default=true;enabled.profile=false
    enabled.set=function(value) Required(Runtime.SetEnabled(value)) end;table.insert(fields,enabled)
    local minimap=Field(presentation.general[2]);minimap.default=false
    minimap.set=function(value) Required(Runtime.SetMinimapHidden(value)) end;table.insert(fields,minimap)
    for _,definition in ipairs(presentation.appearance) do AddAppearance(nil,definition) end
    count=Configuration.WindowCount()
    for id=1,count do
        AddWindowSource(id)
        for _,definition in ipairs(presentation.appearance) do AddAppearance(id,definition) end
    end
    table.insert(fields,{key="windowOverrides",type="text",profileOnly=true,durableKey="windows",default={},get=function(store) return store.windows end,set=function(value) Required(Runtime.SetWindowOverrides(value)) end})
    for _,definition in ipairs(presentation.input) do AddEditbox(definition) end
    local unlock=Field(presentation.unlock);unlock.default=false;unlock.profile=false;unlock.persist=false
    unlock.get=function() return Runtime.IsInputEditing() end
    unlock.set=function(value) Required(Runtime.SetInputEditing(value)) end;table.insert(fields,unlock)
    for _,definition in ipairs(presentation.history) do AddHistory(definition) end
    for _,definition in ipairs(presentation.moderation) do AddModeration(definition) end
end
function Chat.GetSettings()
    local store = Chat.Database.Ensure()
    if not store then return nil end
    if not fields or count ~= Configuration.WindowCount() then Build() end
    local labels = {}
    for id = 1, count do labels[id] = Configuration.WindowLabel(id) end
    for _, field in ipairs(fields) do
        if field.windowId then field.path[3] = labels[field.windowId] end
    end
    return {db = store, fields = fields}
end
