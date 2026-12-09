local Chat=BootyChat
local Native={}
Chat.Adapters.NativeChat=Native
local Assert=assert
local function error(message) Assert(false,message) end
local state={active=false,restorationBlocked=false,windows=0,foreignChanges=0,deferredWheels=0}
local windowIds={}
local failureObserver
local lease
local function ReportFailure(reason)
    local original=tostring(reason)
    local restored,restoreReason=Native.Stop()
    state.failure=original..(restored and "" or " Restoration: "..tostring(restoreReason))
    if failureObserver then
        local notified,notifyReason=lease.Call(failureObserver,state.failure)
        if not notified then state.failure=state.failure.." Notification: "..tostring(notifyReason) end
    end
    error(state.failure)
end
-- Components receive operations, never the mutable diagnostic/status table.
local ports={ReportFailure=ReportFailure,
    IsActive=function() return state.active end,
    ForeignChange=function() state.foreignChanges=state.foreignChanges+1 end,
    DeferWheel=function() state.deferredWheels=state.deferredWheels+1 end,
    DockChanged=function() state.dockChanged=true end}
lease=Chat.Adapters.NativeChatLease.New(ports)
local windows=Chat.Adapters.NativeChatWindow.New(lease,ports)
local tabs=Chat.Adapters.NativeChatTab.New(lease,ports)
local input=Chat.Adapters.NativeChatInput.New(lease,ports)
local Global,Enabled,Call,Must=lease.Global,lease.Enabled,lease.Call,lease.Must
local competingOwners={"pfUI","Prat","Chatter"}
local function CompetingOwner()
    for _, name in ipairs(competingOwners) do
        local owner=Global(name)
        -- pfQuest exposes a compatibility API in non-pfUI environments. It
        -- does not own chat; a genuinely loaded pfUI still takes precedence.
        local emulated=name=="pfUI" and type(owner)=="table" and type(owner.api)=="table" and owner.api.emulated==true
        if (not emulated and Enabled(owner)) or type(IsAddOnLoaded) == "function" and Enabled(IsAddOnLoaded(name)) then
            return "Disable " .. name .. " chat ownership before enabling BootyChat."
        end
    end
end

function Native.FindWindow(id) return windows.Find(id) end
function Native.ApplyWindow(id,options,frame)
    windowIds[id]=true
    windows.ApplyText(id,frame,options)
    tabs.Apply(id,frame,options)
    windows.Apply(id,options)
    state.windows=state.windows+1
end
Native.ApplyInput=input.Apply
Native.CancelInputDrag=input.CancelDrag
Native.SetInputEditing=input.SetEditing
function Native.FinishApply()
    if state.dockChanged then
        if type(FCF_DockUpdate)~="function" then error("Native chat docking layout is unavailable.") end
        state.dockDirty=true;Must(FCF_DockUpdate);state.dockChanged=nil
    end
end
function Native.Stop()
    state.active=false;state.dockChanged=nil;state.deferredWheels=0
    windows.Disable();tabs.Disable();input.Disable()
    local failure
    local function Release(callback,id)
        local ran,ok,reason=Call(callback,id)
        if not ran or not ok then failure=failure or tostring(ran and reason or ok) end
    end
    Release(input.ReleaseInteraction)
    Release(tabs.ReleaseGlobals)
    for id in pairs(windowIds) do
        Release(windows.ReleaseWheel,id)
        Release(tabs.ReleaseBindings,id)
        Release(windows.Release,id)
        Release(tabs.ReleaseResources,id)
    end
    Release(input.Release)
    if state.dockDirty then
        local ran,result=Call(FCF_DockUpdate)
        if not ran or result==false then failure=failure or tostring(ran and "Native chat docking restoration was declined." or result)
        else state.dockDirty=nil end
    end
    state.restorationBlocked=failure~=nil;state.failure=failure
    if failure then return false,failure end
    return true
end
function Native.BeginApply(refresh)
    local owner=CompetingOwner();if owner then error(owner) end
    tabs.Install()
    if refresh then windows.Refresh() end
    state.windows=0
end
function Native.Activate() state.active=true end
function Native.IsActive() return state.active end
function Native.IsRestorationBlocked() return state.restorationBlocked end
function Native.SetFailure(reason) state.failure=reason end
Native.Invoke=Call
function Native.GetState()
    local snapshot={}
    for key,value in pairs(state) do snapshot[key]=value end
    snapshot.inputEditing=input.IsEditing()
    return snapshot
end
function Native.SetFailureObserver(observer) failureObserver=type(observer)=="function" and observer or nil end
