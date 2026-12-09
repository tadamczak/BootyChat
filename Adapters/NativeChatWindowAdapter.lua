local Factory={}
BootyChat.Adapters.NativeChatWindow=Factory
local Assert=assert
local function error(message) Assert(false,message) end
function Factory.New(lease,ports)
local UI=(BootyChat.UI or BootyLib.UI).ComponentsAPI
local ReportFailure=ports.ReportFailure
local Global=lease.Global
local Enabled=lease.Enabled
local Call=lease.Call
local Equal=lease.Equal
local FontPath=lease.FontPath
local FontFlags=lease.FontFlags
local PropertyEqual=lease.PropertyEqual
local ReadFont=lease.ReadFont
local SetFont=lease.SetFont
local ReadFading=lease.ReadFading
local SetFading=lease.SetFading
local ReadTimeVisible=lease.ReadTimeVisible
local SetTimeVisible=lease.SetTimeVisible
local ReadFadeDuration=lease.ReadFadeDuration
local SetFadeDuration=lease.SetFadeDuration
local ReadSpacing=lease.ReadSpacing
local SetSpacing=lease.SetSpacing
local ReadWidth=lease.ReadWidth
local SetWidth=lease.SetWidth
local ReadHeight=lease.ReadHeight
local SetHeight=lease.SetHeight
local ReadWheel=lease.ReadWheel
local SetWheel=lease.SetWheel
local Require=lease.Require
local Must=lease.Must
local Property=lease.Property
local Shadow=lease.Shadow
local ReleaseSlot=lease.ReleaseSlot
local Texture=lease.Texture
local ReleaseTexture=lease.ReleaseTexture
local Button=lease.Button
local ReleaseButton=lease.ReleaseButton
local NewRecord=lease.NewRecord
local Attempt=lease.Attempt
local HideSurface=lease.HideSurface
local Disable=lease.Disable
local Release=lease.Release
local records={}
local fonts=BootyChat.Adapters.NativeChatConstants.fonts
local textureNames=BootyChat.Adapters.NativeChatConstants.textureNames
local function Wheel(record, options)
    -- A later handler may wrap our old callback. Leave it in control for this
    -- activation instead of wrapping it again or stopping unrelated appearance.
    local lease = record.wheel
    if lease and record.frame:GetScript("OnMouseWheel") ~= lease.guard then
        lease.enabled = false
        record.wheel, record.leases.wheel = nil, nil
        record.wheelDeferred = true
        ports.ForeignChange()
        ports.DeferWheel()
    end
    if record.wheelDeferred then return end
    if not options.wheel then
        if record.wheel then
            record.wheel.enabled = false
            local restored, reason = ReleaseSlot(record.frame, "OnMouseWheel", record.wheel.original, record.wheel.guard, true)
            if not restored then error(reason) end
            record.wheel = nil
        end
        Property(record, "wheel", ReadWheel, SetWheel, nil)
        return
    end
    Require(record.frame, {"IsMouseWheelEnabled", "EnableMouseWheel", "ScrollUp", "ScrollDown", "ScrollToTop", "ScrollToBottom"}, record.name)
    lease = record.wheel
    if not lease then
        lease = {original = record.frame:GetScript("OnMouseWheel")}
        record.wheel = lease
        lease.guard = function()
            if not lease.enabled then if lease.original then return lease.original() end; return end
            local direction = tonumber(arg1) or 0
            if direction == 0 then return end
            local frame, count = record.frame, lease.speed
            local callback = direction > 0 and frame.ScrollUp or frame.ScrollDown
            if lease.shift and type(IsShiftKeyDown) == "function" and Enabled(IsShiftKeyDown()) then
                callback = direction > 0 and frame.ScrollToTop or frame.ScrollToBottom
                local ok, reason = Call(callback, frame)
                if not ok or reason == false then ReportFailure(ok and "Native chat scrolling was declined." or reason) end
                return
            end
            if lease.original then
                local ok, reason = Call(lease.original)
                if not ok then ReportFailure(reason) end
                count = count - 1
            end
            for index = 1, count do
                local ok, reason = Call(callback, frame)
                if not ok or reason == false then ReportFailure(ok and "Native chat scrolling was declined." or reason) end
            end
        end
        Must(record.frame.SetScript, record.frame, "OnMouseWheel", lease.guard)
        if record.frame:GetScript("OnMouseWheel") ~= lease.guard then error("Native mousewheel script was declined.") end
    end
    lease.speed, lease.shift, lease.enabled = options.wheelSpeed, options.shiftScroll, true
    Property(record, "wheel", ReadWheel, SetWheel, true)
end
local function Appearance(record, options)
    local custom = options.goldBorder or options.backgroundAlpha >= 0
    if custom then
        if not record.surface then
            if not UI.Window or type(UI.Window.ApplyProjectSurface) ~= "function" then error("BootyLib project window surface is unavailable.") end
            record.surface = UI.CreateContainer(nil, record.frame)
        end
        if not record.surfaceReady then
            Require(record.surface, {"EnableMouse", "SetFrameStrata", "SetFrameLevel"}, "Project chat surface")
            Must(record.surface.EnableMouse, record.surface, false)
            Must(record.surface.SetFrameStrata, record.surface, record.frame:GetFrameStrata())
            Must(record.surface.SetFrameLevel, record.surface, math.max(0, record.frame:GetFrameLevel() - 1))
            -- Keep a pooled allocation, but retry every unfinished setup step.
            record.surfaceReady = true
        end
        Must(record.surface.ClearAllPoints, record.surface)
        Must(record.surface.SetPoint, record.surface, "TOPLEFT", record.frame, "TOPLEFT", -options.backgroundMarginLeft, options.backgroundMarginTop)
        Must(record.surface.SetPoint, record.surface, "BOTTOMRIGHT", record.frame, "BOTTOMRIGHT", options.backgroundMarginRight, -options.backgroundMarginBottom)
        UI.Window.ApplyProjectSurface(record.surface,options.borderScalePct/100)
        local color = options.backgroundColor
        Must(record.surface.SetBackdropColor, record.surface, color[1], color[2], color[3], options.backgroundTexture=="color" and (not options.goldBorder or options.borderTexture=="project") and math.max(0, options.backgroundAlpha) or 0)
        local r, g, b = record.surface:GetBackdropBorderColor()
        Must(record.surface.SetBackdropBorderColor, record.surface, r, g, b, 0)
        if options.goldBorder and options.borderTexture=="project" then
            if not record.projectBorder then
                record.projectBorder=UI.CreateContainer(nil,record.surface)
            end
            if not record.projectBorderReady then
                Must(record.projectBorder.EnableMouse,record.projectBorder,false)
                Must(record.projectBorder.SetFrameStrata,record.projectBorder,record.surface:GetFrameStrata())
                Must(record.projectBorder.SetFrameLevel,record.projectBorder,record.surface:GetFrameLevel())
                record.projectBorderReady=true
            end
            UI.Window.ApplyProjectSurface(record.projectBorder,options.borderScalePct/100,record.surface)
            Must(record.projectBorder.SetBackdropColor,record.projectBorder,0,0,0,0)
            Must(record.projectBorder.SetBackdropBorderColor,record.projectBorder,r,g,b,options.borderAlpha)
            Must(record.projectBorder.Show,record.projectBorder)
        elseif record.projectBorder then Must(record.projectBorder.Hide,record.projectBorder) end
        UI.ExtractedSurface.Apply(record.surface,options.backgroundTexture,options.borderTexture,options.goldBorder,options.borderScalePct,options.backgroundAlpha,options.borderAlpha,record.frame,options.backgroundMarginLeft+options.backgroundMarginRight,options.backgroundMarginTop+options.backgroundMarginBottom,color)
        Must(record.surface.Show, record.surface)
    elseif record.surface then Must(record.surface.Hide, record.surface) end
    for _, name in ipairs(textureNames) do
        if custom and (name ~= "Background" or options.backgroundAlpha >= 0) then Texture(record, name, true)
        else
            local restored, reason = ReleaseTexture(record, name)
            if not restored then error(reason) end
        end
    end
end
local function ApplyMessageText(record, options)
    local original = record.leases.font and record.leases.font.original or ReadFont(record.frame)
    local font, size, outline = options.font == "native" and original[1] or fonts[options.font],
        options.fontSize == 0 and original[2] or options.fontSize,
        options.fontOutline == "native" and original[3] or options.fontOutline == "none" and "" or options.fontOutline
    Property(record, "font", ReadFont, SetFont, {font, size, outline})
    Shadow(record, options.shadowMode, options.shadowColor, options.shadowAlpha, options.shadowX, options.shadowY)
    local fading
    if options.fadingMode ~= "native" then
        Require(record.frame, {"GetFading", "SetFading"}, record.name)
        fading = options.fadingMode == "on"
    end
    Property(record, "fading", ReadFading, SetFading, fading)
    if options.timeVisible > 0 then Require(record.frame, {"GetTimeVisible", "SetTimeVisible"}, record.name) end
    if options.fadeDuration > 0 then Require(record.frame, {"GetFadeDuration", "SetFadeDuration"}, record.name) end
    if options.lineSpacing >= 0 then Require(record.frame, {"GetSpacing", "SetSpacing"}, record.name) end
    Property(record, "timeVisible", ReadTimeVisible, SetTimeVisible, options.timeVisible > 0 and options.timeVisible or nil)
    Property(record, "fadeDuration", ReadFadeDuration, SetFadeDuration, options.fadeDuration > 0 and options.fadeDuration or nil)
    Property(record, "spacing", ReadSpacing, SetSpacing, options.lineSpacing >= 0 and options.lineSpacing or nil)
end
local function ApplyBody(record,options)
    -- FCF_DockUpdate anchors secondary docked frames to DEFAULT_CHAT_FRAME.
    -- Keep their preferences durable, but let that native owner set geometry.
    local geometryOwner = not Enabled(record.frame.isDocked) or record.frame == Global("DEFAULT_CHAT_FRAME")
    if geometryOwner and options.width > 0 then Require(record.frame, {"GetWidth", "SetWidth"}, record.name) end
    if geometryOwner and options.height > 0 then Require(record.frame, {"GetHeight", "SetHeight"}, record.name) end
    local widthChanged = Property(record, "width", ReadWidth, SetWidth, geometryOwner and options.width > 0 and options.width or nil)
    local heightChanged = Property(record, "height", ReadHeight, SetHeight, geometryOwner and options.height > 0 and options.height or nil)
    if Enabled(record.frame.isDocked) and (widthChanged or heightChanged) then ports.DockChanged() end
    Appearance(record, options)
    Wheel(record, options)
    if options.hideButtons then
        for _, suffix in ipairs({"UpButton", "DownButton", "BottomButton"}) do Button(record, record.name .. suffix) end
        if record.name == "ChatFrame1" then Button(record, "ChatFrameMenuButton") end
    else
        for name in pairs(record.buttons) do
            local restored, reason = ReleaseButton(record, name)
            if not restored then error(reason) end
        end
    end
end
local function ReleaseWheel(record)
    local current = record.frame:GetScript("OnMouseWheel")
    if current ~= record.wheel.guard and current ~= record.wheel.original then record.leases.wheel = nil end
    return ReleaseSlot(record.frame, "OnMouseWheel", record.wheel.original, record.wheel.guard, true)
end

local Adapter={}
function Adapter.Find(id) return Global("ChatFrame"..id) end
function Adapter.ApplyText(id,frame,options)
    local record=records[id]
    if record and record.frame~=frame then error("ChatFrame"..id.." was replaced.") end
    if not record then record=NewRecord(frame,"ChatFrame"..id);records[id]=record end
    ApplyMessageText(record,options)
end
function Adapter.Apply(id,options) ApplyBody(records[id],options) end
function Adapter.Refresh()
            for id, record in pairs(records) do
                local lease = record.leases.font
                if lease then
                    local current = ReadFont(record.frame)
                    if not PropertyEqual("font", current, lease.applied) then
                        local _, nativeSize = GetChatWindowInfo(id)
                        if FontPath(current[1]) ~= FontPath(lease.applied[1]) or FontFlags(current[3]) ~= FontFlags(lease.applied[3]) or
                            not Equal(current[2], nativeSize, 0.001) or not nativeSize or nativeSize <= 0 then
                            error(record.name .. " font has another owner.")
                        end
                        lease.original[2], lease.applied = nativeSize, current
                    end
                end
                -- UPDATE_CHAT_WINDOWS is the native geometry boundary. Keep
                -- those new native values as the disable/restoration target.
                for _, key in ipairs({"width", "height"}) do
                    local geometry = record.leases[key]
                    if geometry then
                        local current = geometry.read(record.frame)
                        if not PropertyEqual(key, current, geometry.applied) then geometry.original, geometry.applied = current, current end
                    end
                end
            end

end
function Adapter.Disable()
    for _,record in pairs(records) do Disable(record);if record.wheel then record.wheel.enabled=false end;record.wheelDeferred=nil end
end
function Adapter.ReleaseWheel(id)
    local record=records[id];if not record or not record.wheel then return true end
    local ok,reason=Attempt(ReleaseWheel,record);if ok then record.wheel=nil end;return ok,reason
end
function Adapter.Release(id)
    local record=records[id];if not record then return true end
    local ok,failure=Release(record,record.wheel and "wheel" or nil)
    for _,key in ipairs({"surface","projectBorder"}) do if record[key] then local hidden,reason=HideSurface(record[key]);if not hidden then failure=failure or reason end end end
    return failure==nil,failure
end
return Adapter
end
