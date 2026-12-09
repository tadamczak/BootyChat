local Controller={}
BootyChat.Controllers.History=Controller
local PAGE_SIZE,COPY_LIMIT=12,65535
function Controller.NewModel()
    return {records={},offset=0,total=0,query="",dirty=false,live=true}
end
local function OnHistoryChanged(controller)
    local model=controller.model
    if not controller.surface.visible() then return end
    local wasDirty = model.dirty
    model.dirty = true
    if model.refreshing then model.changedDuringRefresh = true; return end
    if model.queryFailed then return end
    if not controller:QueueRefresh() and not wasDirty then controller:Message("New messages.") end
end

-- Model, controller and presentation have separate storage and ownership.
function Controller.New(model,surface,options)
    local controller={model=model,surface=surface}
    function controller:Message(text,failure) return surface.message(text,failure) end
    local function QueryPage(self,offset,preserveSelection)
        if not surface.visible() then return false,"History view is hidden." end
        local service=options.getHistory()
        if self.subscribed~=service then
            if self.subscribed then self.subscribed:Unsubscribe(self);self.subscribed=nil end
            if service then
                local accepted,reason=service:Subscribe(self,OnHistoryChanged)
                if not accepted then return false,reason end
                self.subscribed=service
            end
        end
        if not service then return false,"Chat history is unavailable." end
        local page,failure=service:Query(model.windowId,model.query,offset or model.offset,PAGE_SIZE)
        if not page then return false,failure end
        local previousId=model.selectedRecord and model.selectedRecord.id
        model.records,model.offset,model.total,model.dirty=page.records,page.offset,page.total,false
        if model.offset>0 then model.live=false end
        local selected
        for index=1,PAGE_SIZE do
            local record=model.records[index]
            if record and record.id==previousId then selected=record end
        end
        surface.page()
        local enabled,status=options.getStatus()
        surface.enabled(enabled)
        self:Message(status)
        self:SelectRecord(selected or preserveSelection and model.selectedRecord or model.records[1]);surface.resize()
        return true
    end
    function controller:RunQuery(offset, preserveSelection)
        if not surface.visible() then return false, "History view is hidden." end
        if model.refreshing then return false, "History refresh is already running." end
        surface.cancel(); model.pendingRefresh = nil
        model.refreshing = true; model.changedDuringRefresh = nil; model.queryFailed = nil
        local called, result, failure = pcall(QueryPage, self, offset, preserveSelection)
        model.refreshing = nil
        if not called then failure, result = tostring(result), false end
        if result ~= true then
            surface.resetRendering()
            self:Message(failure or "History refresh failed.", true); return false, failure
        end
        if model.changedDuringRefresh then model.dirty = true; self:QueueRefresh() end
        return true
    end
    function controller:Refresh()
        if not surface.visible() then return true end
        return self:RunQuery(model.offset)
    end
    function controller:Search()
        model.query = surface.readSearch()
        model.live = true
        return self:RunQuery(0)
    end
    function controller:ClearSearch()
        surface.clearSearch(); model.query = ""
        model.live = true
        return self:RunQuery(0)
    end

    function controller:FlushPending()
        model.pendingRefresh=nil
        if surface.visible() and model.live and model.offset==0 and not model.queryFailed and not surface.copyVisible() then self:RunQuery(0,true) end
    end
    function controller:FailQuery()
        model.queryFailed=true;model.dirty=true;model.pendingRefresh=nil;surface.cancel()
    end
    function controller:CopyClosed() if model.dirty then self:QueueRefresh() end end
    function controller:QueueRefresh()
        if not surface.visible() or not model.live or model.offset~=0 or model.queryFailed or model.refreshing or surface.copyVisible() then return false end
        if not model.pendingRefresh then model.pendingRefresh=true;surface.schedule() end
        return true
    end
    function controller:SetLive(active)
        model.live=active
        if active then return self:RunQuery(0) end
        surface.cancel();model.pendingRefresh=nil;surface.live(false);return true
    end
    function controller:SetWindow(id) model.windowId=id~=0 and id or nil;model.live=true;return self:RunQuery(0) end
    function controller:Previous() model.live=math.max(0,model.offset-PAGE_SIZE)==0;return self:RunQuery(math.max(0,model.offset-PAGE_SIZE)) end
    function controller:Next() model.live=false;return self:RunQuery(model.offset+PAGE_SIZE) end
    function controller:SelectRecord(record) model.selectedRecord=record;return surface.selection(record) end
    function controller:ToggleEnabled()
        local store,failure=options.getStore()
        if not store then self:Message(failure,true);return end
        local ok,reason=options.setEnabled(not store.enabled)
        if not ok then self:Message(reason,true) else self:Refresh() end
    end
    function controller:ResetWindow(id)
        local ok,failure=options.resetWindow(id)
        if not ok then self:Message(failure,true) else self:Refresh() end
    end
    function controller:OpenCopy(records)
        local text,failure=options.buildCopy(records)
        if not text then self:Message(failure,true);return false,failure end
        if string.len(text)>COPY_LIMIT then failure="Copy text exceeds the native field limit.";self:Message(failure,true);return false,failure end
        return surface.copy(text)
    end
    function controller:CopySelected()
        if not model.selectedRecord then return false, "Select a message first." end
        return self:OpenCopy({model.selectedRecord})
    end
    function controller:CopyPage()
        if table.getn(model.records) == 0 then return false, "No messages on this page." end
        return self:OpenCopy(model.records)
    end

    function controller:ConfirmClear()
        local windowId=model.windowId
        local target=windowId and options.windowLabel(windowId) or "all windows"
        return surface.confirm(target,function()
            local ok,failure=options.clearHistory(windowId)
            if not ok then controller:Message(failure,true) else controller:RunQuery(0) end
        end)
    end
    function controller:Cleanup()
        surface.cancel();model.pendingRefresh=nil
        if self.subscribed then self.subscribed:Unsubscribe(self);self.subscribed=nil end
        return surface.cleanup()
    end
    return controller
end
