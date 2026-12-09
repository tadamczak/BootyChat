local Chat=BootyChat
local Controller={}
Chat.Controllers.NativeChat=Controller
Chat.Modules.NativeChat=Controller -- retained public/diagnostic identity
local Adapter=Chat.Adapters.NativeChat
local Configuration=Chat.Services.Configuration
local Assert=assert
local function Apply(store,refresh)
    local valid,reason=Configuration.Validate(store)
    if not valid then return false,reason end
    if not Adapter.IsActive() then return false,"Native chat is not active." end
    store=store or {}
    local ran,failure=Adapter.Invoke(function()
        Adapter.BeginApply(refresh)
        for id=1,Configuration.WindowCount() do
            local window=Adapter.FindWindow(id)
            if window then Adapter.ApplyWindow(id,Configuration.Resolve(store,id),window)
            elseif id==1 then Assert(false,"Native ChatFrame1 is unavailable.") end
        end
        Adapter.CancelInputDrag()
        Adapter.ApplyInput(Configuration.ResolveEditbox(store))
        Adapter.FinishApply()
    end)
    if ran then Adapter.SetFailure(nil);return true end
    local restored,restoreReason=Controller.Stop()
    local reason=tostring(failure)..(restored and "" or " Restoration: "..tostring(restoreReason))
    Adapter.SetFailure(reason)
    return false,reason
end
function Controller.Apply(store) return Apply(store,false) end
function Controller.Refresh(store) return Apply(store,true) end
function Controller.Start(store)
    local valid,reason=Configuration.Validate(store)
    if not valid then return false,reason end
    if Adapter.IsRestorationBlocked() then local ok,failure=Controller.Stop();if not ok then return false,failure end end
    Adapter.Activate()
    return Controller.Apply(store)
end
function Controller.Stop() return Adapter.Stop() end
function Controller.GetState() return Adapter.GetState() end
function Controller.SetFailureObserver(observer) return Adapter.SetFailureObserver(observer) end
function Controller.SetInputEditing(value,save)
    if type(value)~="boolean" then return false,"Choose input editing on or off." end
    if not Adapter.IsActive() then if not value then return true end;return false,"Enable BootyChat before moving its input." end
    return Adapter.SetInputEditing(value,save)
end
