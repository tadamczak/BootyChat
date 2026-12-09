local Factory={}
BootyChat.Adapters.NativeChatInput=Factory
local Assert=assert
local function error(message) Assert(false,message) end
function Factory.New(lease,ports)
local UI=(BootyChat.UI or BootyLib.UI).ComponentsAPI
local ReportFailure=ports.ReportFailure
local Global=lease.Global
local Enabled=lease.Enabled
local Call=lease.Call
local Equal=lease.Equal
local PropertyEqual=lease.PropertyEqual
local ReadFont=lease.ReadFont
local SetFont=lease.SetFont
local ReadWidth=lease.ReadWidth
local SetWidth=lease.SetWidth
local ReadHeight=lease.ReadHeight
local SetHeight=lease.SetHeight
local ReadArrows=lease.ReadArrows
local SetArrows=lease.SetArrows
local ReadPoints=lease.ReadPoints
local SetPoints=lease.SetPoints
local CopyPoints=lease.CopyPoints
local Require=lease.Require
local Must=lease.Must
local Property=lease.Property
local Shadow=lease.Shadow
local ReleaseSlot=lease.ReleaseSlot
local Texture=lease.Texture
local ReleaseTexture=lease.ReleaseTexture
local NewRecord=lease.NewRecord
local Attempt=lease.Attempt
local HideSurface=lease.HideSurface
local Disable=lease.Disable
local Release=lease.Release
local editRecord,inputEditing
local fonts=BootyChat.Adapters.NativeChatConstants.fonts
local standardBorders=BootyChat.Adapters.NativeChatConstants.standardBorders
local function InputAppearance(options)
    local record, frame = editRecord, editRecord.frame
    local style = options.borderStyle or (options.goldBorder and "project" or "native")
    local custom = style ~= "native" or options.backgroundAlpha >= 0
    if custom then
        if not record.inputRegions then
            Require(frame, {"GetRegions"}, "ChatFrameEditBox")
            local matched = {}
            -- The 1.12 template has Left/Right plus an unnamed middle texture.
            -- Match only its exact background artwork; the header stays native.
            local regions = {frame:GetRegions()}
            for _, region in ipairs(regions) do
                if type(region.GetObjectType) == "function" and region:GetObjectType() == "Texture" and
                    type(region.GetDrawLayer) == "function" and region:GetDrawLayer() == "BACKGROUND" and
                    type(region.GetTexture) == "function" then
                    local texture = region:GetTexture()
                    local name = region:GetName()
                    if name == "ChatFrameEditBoxLeft" and texture == "Interface\\ChatFrame\\UI-ChatInputBorder-Left" or
                        (name == "ChatFrameEditBoxRight" or name == nil) and texture == "Interface\\ChatFrame\\UI-ChatInputBorder-Right" then
                        table.insert(matched, region)
                    end
                end
            end
            if table.getn(matched) ~= 3 then
                error("Native chat input background artwork is unavailable or ambiguous.")
            end
            record.inputRegions = matched
        end
        if not record.surface then
            if type(UI.CreateContainer) ~= "function" or type(UI.SetProjectButtonOutline) ~= "function" then
                error("BootyLib project input surface is unavailable.")
            end
            record.surface = UI.CreateContainer(nil, frame)
        end
        if not record.surfaceReady then
            Require(record.surface, {"EnableMouse", "SetFrameStrata", "SetFrameLevel", "SetAllPoints"}, "Project input surface")
            Must(record.surface.EnableMouse, record.surface, false)
            Must(record.surface.SetFrameStrata, record.surface, frame:GetFrameStrata())
            Must(record.surface.SetFrameLevel, record.surface, math.max(0, frame:GetFrameLevel() - 1))
            Must(record.surface.SetAllPoints, record.surface, frame)
            record.surfaceReady = true
        end
        local color = options.backgroundColor
        -- A plain pooled backdrop avoids a second skinned EditBox whose
        -- nine-slice can cover the independently chosen input outline.
        Must(record.surface.SetBackdrop, record.surface, standardBorders[style] or standardBorders.none)
        Must(record.surface.SetBackdropColor, record.surface, color[1], color[2], color[3], math.max(0, options.backgroundAlpha))
        local borderColor = options.borderColor or {1, 0.78, 0.2}
        Must(record.surface.SetBackdropBorderColor, record.surface, borderColor[1], borderColor[2], borderColor[3],
            (style == "dialog" or style == "tooltip") and (options.borderAlpha or 1) or 0)
        if style == "project" then
            if frame.bootyProjectOutline and frame.bootyProjectOutline ~= record.inputOutline then error("Native chat input border has another owner.") end
            if record.inputOutline and not frame.bootyProjectOutline then frame.bootyProjectOutline = record.inputOutline end
            local applied, reason = Call(UI.SetProjectButtonOutline, frame, true, nil, borderColor)
            record.inputOutline = frame.bootyProjectOutline
            if not applied then error(tostring(reason)) end
            if reason == false or not record.inputOutline then error("Project chat input border was declined.") end
            Must(record.inputOutline.SetBackdropBorderColor, record.inputOutline, borderColor[1], borderColor[2], borderColor[3], options.borderAlpha or 1)
            if not Enabled(record.inputOutline:IsShown()) then error("Project chat input border visibility was declined.") end
        elseif record.inputOutline then Must(record.inputOutline.Hide, record.inputOutline) end
        Must(record.surface.Show, record.surface)
        for index, region in ipairs(record.inputRegions) do
            local name = "InputBackground" .. index
            if style ~= "native" or options.backgroundAlpha >= 0 then Texture(record, name, true, region)
            else local restored, reason = ReleaseTexture(record, name); if not restored then error(reason) end end
        end
    else
        if record.surface then Must(record.surface.Hide, record.surface) end
        if record.inputOutline then Must(record.inputOutline.Hide, record.inputOutline) end
        for name in pairs(record.textures) do
            local restored, reason = ReleaseTexture(record, name)
            if not restored then error(reason) end
        end
    end
end
local function ApplyEditbox(options)
    local frame = Global("ChatFrameEditBox")
    if not frame then error("Native ChatFrameEditBox is unavailable.") end
    if editRecord and editRecord.frame ~= frame then error("Native ChatFrameEditBox was replaced.") end
    if not editRecord then editRecord = NewRecord(frame, "ChatFrameEditBox") end
    local customFont = options.font ~= "native" or options.fontSize > 0 or options.fontOutline ~= "native"
    if customFont then
        local original = editRecord.leases.font and editRecord.leases.font.original or ReadFont(frame)
        Property(editRecord, "font", ReadFont, SetFont, {options.font == "native" and original[1] or fonts[options.font],
            options.fontSize == 0 and original[2] or options.fontSize,
            options.fontOutline == "native" and original[3] or options.fontOutline == "none" and "" or options.fontOutline})
    else Property(editRecord, "font", ReadFont, SetFont, nil) end
    Shadow(editRecord, options.shadowMode, options.shadowColor, options.shadowAlpha, options.shadowX, options.shadowY)
    if options.height > 0 or options.marginTop+options.marginBottom>0 then
        Require(frame, {"GetHeight", "SetHeight"}, "ChatFrameEditBox")
        local _, size = frame:GetFont()
        local nativeHeight=editRecord.leases.height and editRecord.leases.height.original or frame:GetHeight()
        Property(editRecord, "height", ReadHeight, SetHeight, math.max(options.height>0 and options.height or nativeHeight, size + 8+options.marginTop+options.marginBottom))
    else Property(editRecord, "height", ReadHeight, SetHeight, nil) end
    Require(frame, {"GetAltArrowKeyMode", "SetAltArrowKeyMode"}, "ChatFrameEditBox")
    Property(editRecord, "arrows", ReadArrows, SetArrows, not options.arrowKeys)
    local width = options.width or 0
    local freeWidth=options.position=="free" and (editRecord.leases.width and editRecord.leases.width.original or frame:GetWidth()) or nil
    if options.position ~= "native" or width > 0 then
        Require(frame, {"GetNumPoints", "GetPoint", "ClearAllPoints", "SetPoint"}, "ChatFrameEditBox")
        -- Blizzard 1.12 has one shared editbox statically attached to frame 1.
        -- Its input/header/send scripts and chatFrame reference stay intact.
        local owner = Global("ChatFrame1")
        local top = options.position == "top"
        local points
        if options.position == "free" then
            points={{"CENTER",UIParent,"CENTER",options.offsetX,options.offsetY}}
        elseif options.position == "native" then
            local native = editRecord.leases.points and editRecord.leases.points.original or ReadPoints(frame)
            if not native[1] then error("Native chat input anchor is unavailable.") end
            points = CopyPoints({native[1]})
        elseif top then
            points = {{"BOTTOMLEFT", owner, "TOPLEFT", -5, options.gap}}
            if width == 0 then points[2] = {"BOTTOMRIGHT", owner, "TOPRIGHT", 5, options.gap} end
        else
            points = {{"TOPLEFT", owner, "BOTTOMLEFT", -5, -options.gap}}
            if width == 0 then points[2] = {"TOPRIGHT", owner, "BOTTOMRIGHT", 5, -options.gap} end
        end
        Property(editRecord, "points", ReadPoints, SetPoints, points)
    else Property(editRecord, "points", ReadPoints, SetPoints, nil) end
    if width > 0 then Require(frame, {"GetWidth", "SetWidth"}, "ChatFrameEditBox") end
    Property(editRecord, "width", ReadWidth, SetWidth, width > 0 and width or freeWidth)
    local header = Global("ChatFrameEditBoxHeader")
    if header then
        if not editRecord.header then editRecord.header = NewRecord(header, "ChatFrameEditBoxHeader", true) end
        if editRecord.header.frame ~= header then error("Native chat input header was replaced.") end
        local headerChanged
        if customFont then
            local original = editRecord.header.leases.font and editRecord.header.leases.font.original or ReadFont(header)
            local desired = {options.font == "native" and original[1] or fonts[options.font],
                options.fontSize == 0 and original[2] or options.fontSize,
                options.fontOutline == "native" and original[3] or options.fontOutline == "none" and "" or options.fontOutline}
            if not PropertyEqual("font", ReadFont(header), desired) then editRecord.headerDirty = true end
            headerChanged = Property(editRecord.header, "font", ReadFont, SetFont, desired)
        else
            if editRecord.header.leases.font then editRecord.headerDirty = true end
            headerChanged = Property(editRecord.header, "font", ReadFont, SetFont, nil)
        end
        Shadow(editRecord.header, options.shadowMode, options.shadowColor, options.shadowAlpha, options.shadowX, options.shadowY)
        if headerChanged then
            editRecord.headerDirty = true
            if type(ChatEdit_UpdateHeader) ~= "function" then error("Native chat input header layout is unavailable.") end
            -- The existing helper measures the current destination caption;
            -- input text, caret, channel and all input scripts remain native.
            Must(ChatEdit_UpdateHeader, frame)
        end
    end
    InputAppearance(options)
    if editRecord.header then
        local desired
        if options.marginLeft~=0 or options.marginTop~=options.marginBottom then
            local native=editRecord.header.leases.points and editRecord.header.leases.points.original or ReadPoints(editRecord.header.frame)
            desired=CopyPoints(native)
            for _,point in ipairs(desired) do point[4]=point[4]+options.marginLeft;point[5]=point[5]+(options.marginBottom-options.marginTop)/2 end
        end
        Property(editRecord.header,"points",ReadPoints,SetPoints,desired)
    end
end
local function ReleaseInputInsets()
    local lease=editRecord and editRecord.inputInsets
    if not lease then return true end
    lease.enabled=false
    if lease.frame.SetTextInsets==lease.guard then Must(lease.setter,lease.frame,unpack(lease.native)) end
    local ok,reason=ReleaseSlot(lease.frame,"SetTextInsets",lease.setter,lease.guard)
    if ok then editRecord.inputInsets=nil end
    return ok,reason
end
local function InputInsets(options)
    local frame=editRecord.frame
    local values={options.marginLeft,options.marginRight,options.marginTop,options.marginBottom}
    if values[1]+values[2]+values[3]+values[4]==0 then
        local ok,reason=ReleaseInputInsets();if not ok then error(reason) end;return
    end
    Require(frame,{"GetTextInsets","SetTextInsets"},"Chat input padding")
    local lease=editRecord.inputInsets
    if not lease then
        lease={frame=frame,setter=frame.SetTextInsets,native={frame:GetTextInsets()},enabled=true}
        editRecord.inputInsets=lease
        lease.guard=function(owner,l,r,t,b)
            if not lease.enabled or owner~=frame then return lease.setter(owner,l,r,t,b) end
            lease.native[1],lease.native[2],lease.native[3],lease.native[4]=l,r,t,b
            local margins=lease.margins
            local ok,reason=Call(lease.setter,owner,l+margins[1],r+margins[2],t+margins[3],b+margins[4])
            if not ok or reason==false then ReportFailure(ok and "Chat input margins were declined." or reason) end
            local al,ar,at,ab=owner:GetTextInsets()
            if not Equal(al,l+margins[1],0.001) or not Equal(ar,r+margins[2],0.001) or
                not Equal(at,t+margins[3],0.001) or not Equal(ab,b+margins[4],0.001) then ReportFailure("Chat input margins write was declined.") end
        end
        frame.SetTextInsets=lease.guard
    elseif frame.SetTextInsets~=lease.guard then error("Chat input margins have another owner.") end
    lease.margins=values
    local original=lease.native
    Must(lease.setter,frame,original[1]+values[1],original[2]+values[2],original[3]+values[3],original[4]+values[4])
    if not Equal({frame:GetTextInsets()},{original[1]+values[1],original[2]+values[2],original[3]+values[3],original[4]+values[4]},0.001) then error("Chat input margins write was declined.") end
end
local function CancelInputDrag()
    if not editRecord or not editRecord.inputDragging then return end
    Must(editRecord.frame.StopMovingOrSizing,editRecord.frame);editRecord.inputDragging=nil
end
local function ReadMovable(frame) return Enabled(frame:IsMovable()) end
local function SetMovable(frame,value) return frame:SetMovable(value and 1 or nil) end
local function SetInputEditing(value,save)
    local ok,reason=Call(function()
        CancelInputDrag()
        if not value then
            inputEditing=false
            if editRecord.inputHandle then Must(editRecord.inputHandle.Hide,editRecord.inputHandle) end
            if editRecord.inputEditingShown==false then Must(editRecord.frame.Hide,editRecord.frame) end
            editRecord.inputEditingShown=nil
            Property(editRecord,"movable",ReadMovable,SetMovable,nil);return
        end
        Require(editRecord.frame,{"IsMovable","SetMovable","StartMoving","StopMovingOrSizing","GetCenter","GetEffectiveScale"},"Chat input movement")
        if not inputEditing then editRecord.inputEditingShown=Enabled(editRecord.frame:IsShown()) end
        Property(editRecord,"movable",ReadMovable,SetMovable,true)
        if not editRecord.inputHandle then
            local handle=UI.CreateControl(nil,editRecord.frame);editRecord.inputHandle=handle
            Must(handle.EnableMouse,handle,true);Must(handle.SetAllPoints,handle,editRecord.frame)
            Must(handle.SetFrameLevel,handle,editRecord.frame:GetFrameLevel()+5)
            Must(UI.SetProjectButtonOutline,handle,true)
            handle:RegisterForDrag("LeftButton")
            handle:SetScript("OnDragStart",function()
                if not inputEditing then return end
                local started,failure=Call(editRecord.frame.StartMoving,editRecord.frame)
                if not started then ReportFailure(failure) end
                editRecord.inputDragging=true
            end)
            local function Finish()
                if not editRecord.inputDragging then return end
                local finished,failure=Call(function()
                    CancelInputDrag()
                    local x,y=editRecord.frame:GetCenter();local px,py=UIParent:GetCenter()
                    assert(x and y and px and py,"Chat input position is unavailable.")
                    local scale=editRecord.frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
                    local saved,error=editRecord.inputSave(math.floor(x*scale-px+0.5),math.floor(y*scale-py+0.5))
                    assert(saved,error)
                end)
                if not finished then ReportFailure(failure) end
            end
            handle:SetScript("OnDragStop",Finish);handle:SetScript("OnMouseUp",Finish)
            handle:SetScript("OnHide",function() local stopped,failure=Call(CancelInputDrag);if not stopped then ReportFailure(failure) end end)
        end
        editRecord.inputSave=assert(save,"Input position callback is required.")
        inputEditing=true;Must(editRecord.frame.Show,editRecord.frame);Must(editRecord.inputHandle.Show,editRecord.inputHandle)
    end)
    if not ok then
        local _,failure=Call(ReportFailure,reason)
        return false,tostring(failure)
    end
    return true
end

local Adapter={}
function Adapter.Apply(options) ApplyEditbox(options);InputInsets(options) end
Adapter.CancelDrag=CancelInputDrag
Adapter.SetEditing=SetInputEditing
function Adapter.IsEditing() return inputEditing end
function Adapter.Disable() if editRecord then Disable(editRecord) end;inputEditing=false end
function Adapter.ReleaseInteraction()
    local failure
    local inputOK,inputReason=Call(CancelInputDrag);if not inputOK then failure=inputReason end
    local insetsOK,insetsReason=Attempt(ReleaseInputInsets);if not insetsOK then failure=failure or insetsReason end
    if editRecord and editRecord.inputHandle then local ok,reason=HideSurface(editRecord.inputHandle);if not ok then failure=failure or reason end end
    if editRecord and editRecord.inputEditingShown==false then local ok,reason=Call(editRecord.frame.Hide,editRecord.frame);if not ok then failure=failure or reason end end
    if editRecord then editRecord.inputEditingShown=nil end
    return failure==nil,failure
end
function Adapter.Release()
    if not editRecord then return true end
    local ok,failure=Release(editRecord)
    if editRecord.surface then
        local hidden,reason=HideSurface(editRecord.surface)
        if not hidden then failure=failure or reason end
    end
    if editRecord.inputOutline then
        local hidden,reason=HideSurface(editRecord.inputOutline)
        if not hidden then failure=failure or reason
        elseif editRecord.frame.bootyProjectOutline==editRecord.inputOutline then editRecord.frame.bootyProjectOutline=nil end
    end
    if editRecord.header then local released,reason=Attempt(Release,editRecord.header);if not released then failure=failure or reason end end
    if editRecord.headerDirty then
        local ran,result=Call(ChatEdit_UpdateHeader,editRecord.frame)
        if not ran or result==false then failure=failure or tostring(ran and "Native chat input header restoration was declined." or result)
        else editRecord.headerDirty=nil end
    end
    return failure==nil,failure
end
return Adapter
end
