local Controller={}
BootyChat.Controllers.History=Controller
local PAGE_SIZE,COPY_LIMIT=12,65535
function Controller.New()
    return {records={},offset=0,total=0,query="",dirty=false,live=true}
end
local function OnHistoryChanged(view)
    if not view.historySurface.visible() then return end
    local wasDirty = view.dirty
    view.dirty = true
    if view.refreshing then view.changedDuringRefresh = true; return end
    if view.queryFailed then return end
    if not view:QueueRefresh() and not wasDirty then view:Message("New messages.") end
end

-- The returned view is the existing host facade. Only injected presentation
-- ports touch controls; this controller owns its query and subscription state.
function Controller.Attach(view,options)
    local surface=view.historySurface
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
        local page,failure=service:Query(self.windowId,self.query,offset or self.offset,PAGE_SIZE)
        if not page then return false,failure end
        local previousId=self.selectedRecord and self.selectedRecord.id
        self.records,self.offset,self.total,self.dirty=page.records,page.offset,page.total,false
        if self.offset>0 then self.live=false end
        local selected
        for index=1,PAGE_SIZE do
            local record=self.records[index]
            if record and record.id==previousId then selected=record end
        end
        surface.page()
        local enabled,status=options.getStatus()
        surface.enabled(enabled)
        self:Message(status)
        self:SelectRecord(selected or preserveSelection and self.selectedRecord or self.records[1]);surface.resize()
        return true
    end
    function view:RunQuery(offset, preserveSelection)
        if not surface.visible() then return false, "History view is hidden." end
        if self.refreshing then return false, "History refresh is already running." end
        surface.cancel(); self.pendingRefresh = nil
        self.refreshing = true; self.changedDuringRefresh = nil; self.queryFailed = nil
        local called, result, failure = pcall(QueryPage, self, offset, preserveSelection)
        self.refreshing = nil
        if not called then failure, result = tostring(result), false end
        if result ~= true then
            surface.resetRendering()
            self:Message(failure or "History refresh failed.", true); return false, failure
        end
        if self.changedDuringRefresh then self.dirty = true; self:QueueRefresh() end
        return true
    end
    function view:Refresh()
        if not surface.visible() then return true end
        return self:RunQuery(self.offset)
    end
    function view:Search()
        self.query = surface.readSearch()
        self.live = true
        return self:RunQuery(0)
    end
    function view:ClearSearch()
        surface.clearSearch(); self.query = ""
        self.live = true
        return self:RunQuery(0)
    end

    function view:FlushPending()
        self.pendingRefresh=nil
        if surface.visible() and self.live and self.offset==0 and not self.queryFailed and not surface.copyVisible() then self:RunQuery(0,true) end
    end
    function view:FailQuery()
        self.queryFailed=true;self.dirty=true;self.pendingRefresh=nil;surface.cancel()
    end
    function view:CopyClosed() if self.dirty then self:QueueRefresh() end end
    function view:QueueRefresh()
        if not surface.visible() or not self.live or self.offset~=0 or self.queryFailed or self.refreshing or surface.copyVisible() then return false end
        if not self.pendingRefresh then self.pendingRefresh=true;surface.schedule() end
        return true
    end
    function view:SetLive(active)
        self.live=active
        if active then return self:RunQuery(0) end
        surface.cancel();self.pendingRefresh=nil;surface.live(false);return true
    end
    function view:SetWindow(id) self.windowId=id~=0 and id or nil;self.live=true;return self:RunQuery(0) end
    function view:Previous() self.live=math.max(0,self.offset-PAGE_SIZE)==0;return self:RunQuery(math.max(0,self.offset-PAGE_SIZE)) end
    function view:Next() self.live=false;return self:RunQuery(self.offset+PAGE_SIZE) end
    function view:SelectRecord(record) self.selectedRecord=record;return surface.selection(record) end
    function view:ToggleEnabled()
        local store,failure=options.getStore()
        if not store then self:Message(failure,true);return end
        local ok,reason=options.setEnabled(not store.enabled)
        if not ok then self:Message(reason,true) else self:Refresh() end
    end
    function view:ResetWindow(id)
        local ok,failure=options.resetWindow(id)
        if not ok then self:Message(failure,true) else self:Refresh() end
    end
    function view:OpenCopy(records)
        local text,failure=options.buildCopy(records)
        if not text then self:Message(failure,true);return false,failure end
        if string.len(text)>COPY_LIMIT then failure="Copy text exceeds the native field limit.";self:Message(failure,true);return false,failure end
        return surface.copy(text)
    end
    function view:CopySelected()
        if not self.selectedRecord then return false, "Select a message first." end
        return self:OpenCopy({self.selectedRecord})
    end
    function view:CopyPage()
        if table.getn(self.records) == 0 then return false, "No messages on this page." end
        return self:OpenCopy(self.records)
    end

    function view:ConfirmClear()
        local windowId=self.windowId
        local target=windowId and options.windowLabel(windowId) or "all windows"
        return surface.confirm(target,function()
            local ok,failure=options.clearHistory(windowId)
            if not ok then view:Message(failure,true) else view:RunQuery(0) end
        end)
    end
    function view:Cleanup()
        surface.cancel();self.pendingRefresh=nil
        if self.subscribed then self.subscribed:Unsubscribe(self);self.subscribed=nil end
        return surface.cleanup()
    end
    return view
end
