local Chat = BootyChat
local Overview = {}
Chat.Modules.Overview = Overview

function Overview.Create(parent, host, options)
    local model=Chat.Controllers.History.NewModel()
    local view = Chat.Modules.HistoryView.Create(parent, host, nil, parent, options, model)
    local controller=Chat.Controllers.History.New(model,view.historySurface,options)
    view.controller=controller
    -- Preserve the host action facade without attaching controls to the model.
    local function Bind0(name) view[name]=function() return controller[name](controller) end end
    local function Bind1(name) view[name]=function(self,value) return controller[name](controller,value) end end
    for _,name in ipairs({"Refresh","Search","ClearSearch","FlushPending","FailQuery","CopyClosed","QueueRefresh",
        "Previous","Next","ToggleEnabled","CopySelected","CopyPage","ConfirmClear","Cleanup"}) do Bind0(name) end
    for _,name in ipairs({"SetLive","SetWindow","SelectRecord","ResetWindow","OpenCopy"}) do Bind1(name) end
    function view:RunQuery(offset,preserveSelection) return controller:RunQuery(offset,preserveSelection) end
    view.history, view.mode = view, "history"
    -- Keep the existing host/slash entry points on the same pooled page.
    function view:ShowHistory() return self:Show() end
    function view:ShowOverview() return self:Show() end
    return view
end
