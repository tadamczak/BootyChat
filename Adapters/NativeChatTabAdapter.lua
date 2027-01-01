local Factory={}
BootyChat.Adapters.NativeChatTab=Factory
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
local ReadTextColor=lease.ReadTextColor
local SetWidth=lease.SetWidth
local ReadHeight=lease.ReadHeight
local SetHeight=lease.SetHeight
local ReadHitRect=lease.ReadHitRect
local SetHitRect=lease.SetHitRect
local ReadPoints=lease.ReadPoints
local SetPoints=lease.SetPoints
local CopyPoints=lease.CopyPoints
local Require=lease.Require
local Must=lease.Must
local ReleaseProperty=lease.ReleaseProperty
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
local records={}
local tabResizeLease,tabMovementLease,mouseOverLease
local ApplyCaption,ApplyHighlight
local TabIsOpen
local function ApplyPresentation(record) ApplyCaption(record);ApplyHighlight(record) end
local function HideClosedTabs()
    for _,record in pairs(records) do
        local visibility=record.tabVisibility
        if visibility and visibility.enabled and visibility.frame.Show==visibility.showGuard and
            visibility.frame.Hide==visibility.hideGuard and visibility.frame.SetAlpha==visibility.alphaGuard and not TabIsOpen(record) then
            visibility.nativeShown=false
            Must(visibility.hide,visibility.frame)
            if Enabled(visibility.frame:IsShown()) then error("Native tab visibility write was declined.") end
        end
    end
end
local fonts=BootyChat.Adapters.NativeChatConstants.fonts
local standardBorders=BootyChat.Adapters.NativeChatConstants.standardBorders
local tabTextureNames=BootyChat.Adapters.NativeChatConstants.tabTextureNames
local tabBackgrounds=BootyChat.Adapters.NativeChatConstants.tabBackgrounds
local function ReadTabGeometry(layout)
    local value = {}
    for key, region in pairs(layout.parts) do value[key] = region:GetWidth() end
    return value
end
local function WriteTabGeometry(layout, value)
    if value == layout.desired then
        -- Reuse Blizzard's tab geometry owner (1.12 UIPanelTemplates.lua).
        -- An absolute measured width avoids stale/clipped GetWidth captions.
        return (tabResizeLease and tabResizeLease.original or PanelTemplates_TabResize)(10, layout.parts.tab, value.tab)
    end
    for key, region in pairs(layout.parts) do
        if region:SetWidth(value[key]) == false then return false end
    end
end
local function FitTab(record, tab, label, options)
    Require(label, {"GetStringWidth", "GetWidth", "SetWidth"}, record.name .. "TabText")
    local left = Global(record.name .. "TabLeft")
    if not left or type(left.GetWidth) ~= "function" or type(PanelTemplates_TabResize) ~= "function" then
        error("Native chat tab sizing is unavailable.")
    end
    if not record.tabLayout then
        local layout = {parts = {tab = tab, text = label}}
        for key, suffix in pairs({middle = "Middle", middleDisabled = "MiddleDisabled", highlight = "HighlightTexture"}) do
            local region = Global(record.name .. "Tab" .. suffix)
            if region then Require(region, {"GetWidth", "SetWidth"}, record.name .. "Tab" .. suffix); layout.parts[key] = region end
        end
        Require(tab, {"GetWidth", "SetWidth"}, record.name .. "Tab")
        record.tabLayout = {frame = layout, name = record.name .. "Tab", leases = {}, textures = {}, buttons = {}}
    end
    local layout = record.tabLayout.frame
    local middle = math.max(1, label:GetStringWidth() + 10)
    local width = options.tabWidth > 0 and math.max(options.tabWidth,2*left:GetWidth()+1) or middle + 2 * left:GetWidth()
    middle=width-2*left:GetWidth()
    local desired = {tab = width, text = middle}
    for key in pairs(layout.parts) do
        if key ~= "tab" and key ~= "text" then desired[key] = key == "highlight" and width or middle end
    end
    layout.desired = desired
    return Property(record.tabLayout, "geometry", ReadTabGeometry, WriteTabGeometry, desired)
end
local function InstallTabResize()
    if tabResizeLease then
        if PanelTemplates_TabResize~=tabResizeLease.guard then error("Native tab resize has another owner.") end
        return
    end
    Require(_G,{"PanelTemplates_TabResize"},"Native tab resize")
    local lease={original=PanelTemplates_TabResize}
    lease.guard=function(padding,tab,absoluteSize,maxWidth)
        local record
        if ports.IsActive() and not lease.applying then
            for _,candidate in pairs(records) do if candidate.tab==(tab or this) then record=candidate;break end end
        end
        if not record then return lease.original(padding,tab,absoluteSize,maxWidth) end
        local geometry=record.tabLayout and record.tabLayout.leases.geometry
        if geometry and not PropertyEqual("geometry",ReadTabGeometry(record.tabLayout.frame),geometry.applied) then
            return ReportFailure(record.name.." tab geometry has another owner.")
        end
        local ok,result=Call(lease.original,padding,tab,absoluteSize,maxWidth)
        if geometry then
            local actual=ReadTabGeometry(record.tabLayout.frame)
            geometry.original,geometry.applied=actual,actual
        end
        if not ok or result==false then return ReportFailure(ok and "Native tab resize was declined." or result) end
        -- Only a completed native resize may replace the restoration target.
        -- Direct foreign geometry writes still fail the ownership check.
        if record.tabOptions and (not Enabled(record.frame.isDocked) or record.tabOptions.tabWidth>0 and not absoluteSize) then
            lease.applying=true
            local fitted,reason=Call(FitTab,record,record.tab,record.tabText.frame,record.tabOptions)
            lease.applying=false
            if not fitted then return ReportFailure(reason) end
        end
        if record.tabOptions then
            local fitted,reason=Call(ApplyPresentation,record)
            if not fitted then return ReportFailure(reason) end
        end
        -- Native close removes a frame from the dock before resizing survivors.
        -- Finish that visibility handoff without waiting for a later event.
        local visible,reason=Call(HideClosedTabs)
        if not visible then return ReportFailure(reason) end
        return result
    end
    PanelTemplates_TabResize=lease.guard;tabResizeLease=lease
end
local function RefreshTabColor(record)
    local lease = record.tabColor
    if not lease or not lease.enabled then return end
    if lease.frame.SetTextColor ~= lease.guard then error(record.name .. " tab color has another owner.") end
    local selected = Global("SELECTED_DOCK_FRAME") or Global("SELECTED_CHAT_FRAME")
    local color = not Enabled(record.frame.isDocked) or selected == record.frame
    color = color and lease.activeColor or lease.inactiveColor
    local alpha = lease.nativeColor[4]
    local r, g, b, a = lease.frame:GetTextColor()
    if Equal(r, color[1]) and Equal(g, color[2]) and Equal(b, color[3]) and Equal(a or 1, alpha) then
        lease.applied = {r, g, b, a or 1}
        return
    end
    local written, reason = Call(lease.setter, lease.frame, color[1], color[2], color[3], alpha)
    local inspected, actual = Call(ReadTextColor, lease.frame)
    if inspected then lease.applied = actual end
    if not written then error(tostring(reason)) end
    if reason == false or not inspected then error(not inspected and tostring(actual) or "Native chat tab color was declined.") end
    if not Equal(actual, {color[1], color[2], color[3], alpha}) then error("Native chat tab color was declined.") end
end
local function RefreshTabColors()
    for _, record in pairs(records) do RefreshTabColor(record) end
end
local function ReleaseTabColor(record)
    local lease = record.tabColor
    if not lease then return true end
    lease.enabled = false
    local current = ReadTextColor(lease.frame)
    local ok, reason = true, nil
    if Equal(current, lease.nativeColor) then
        -- A previous refused write may already have restored the value.
    elseif lease.frame.SetTextColor == lease.guard and lease.applied and Equal(current, lease.applied) then
        ok, reason = Call(lease.setter, lease.frame, lease.nativeColor[1], lease.nativeColor[2], lease.nativeColor[3], lease.nativeColor[4])
        if ok and reason ~= false and not Equal(ReadTextColor(lease.frame), lease.nativeColor) then ok, reason = false, "Native chat tab color restoration was declined." end
        if reason == false then ok, reason = false, "Native chat tab color restoration was declined." end
    elseif not Equal(current, lease.nativeColor) then ports.ForeignChange() end
    if not ok then return false, tostring(reason) end
    local released, slotReason = ReleaseSlot(lease.frame, "SetTextColor", lease.setter, lease.guard)
    if released then record.tabColor = nil; return true end
    return false, tostring(slotReason)
end
local function ReleaseTabHooks(record)
    local failure
    if record.tabColorHooks then
        for name, lease in pairs(record.tabColorHooks) do
            lease.enabled = false
            local ran, ok, reason = Call(ReleaseSlot, record.frame, name, lease.original, lease.guard, true)
            if ran and ok then record.tabColorHooks[name] = nil
            else failure = failure or tostring(ran and reason or ok) end
        end
    end
    return failure == nil, failure
end
local function FinishTabMovement(record)
    if not record.dragging and MOVING_CHATFRAME~=record.frame then return end
    Must(record.frame.StopMovingOrSizing,record.frame)
    record.dragging=nil
    if MOVING_CHATFRAME==record.frame then MOVING_CHATFRAME=nil end
end
local function TabMovement(record,tab)
    Require(tab,{"GetScript","SetScript"},record.name.."Tab")
    Require(record.frame,{"StartMoving","StopMovingOrSizing"},record.name)
    record.tabMovementHooks=record.tabMovementHooks or {}
    for _,name in ipairs({"OnDragStart","OnDragStop","OnMouseUp","OnHide"}) do
        local hook=record.tabMovementHooks[name]
        if not hook then
            hook={original=tab:GetScript(name)}
            record.tabMovementHooks[name]=hook
            local starting=name=="OnDragStart"
            local mouseUp=name=="OnMouseUp"
            hook.guard=function()
                if not hook.enabled or not ports.IsActive() then
                    if hook.original then return hook.original() end
                    return
                end
                if MOVING_CHATFRAME==record.frame then record.dragging=true end
                local ok,result=true,nil
                if hook.original then ok,result=Call(hook.original) end
                if starting and ok then
                    -- Stock starts an undock drag, but its detached branch relies
                    -- on click-to-move. Support held dragging after reload too.
                    if MOVING_CHATFRAME==record.frame then record.dragging=true
                    elseif not MOVING_CHATFRAME and not Enabled(record.frame.isDocked) and not Enabled(record.frame.isLocked) then
                        record.dragging=true
                        local moved,reason=Call(record.frame.StartMoving,record.frame)
                        if not moved or reason==false then return ReportFailure(moved and "Native chat movement was declined." or reason) end
                        MOVING_CHATFRAME=record.frame
                    end
                elseif not starting and (not mouseUp or arg1=="LeftButton" or arg1=="RightButton") then
                    -- Do not depend on a release OnClick: dragging can suppress it.
                    local stopped,reason=Call(FinishTabMovement,record)
                    if not stopped then return ReportFailure(reason) end
                end
                if not ok then return ReportFailure(result) end
                return result
            end
            Must(tab.SetScript,tab,name,hook.guard)
        end
        if tab:GetScript(name)~=hook.guard then error(record.name.."Tab "..name.." has another owner.") end
        hook.enabled=true
    end
end
local function ReleaseTabMovement(record)
    local failure
    if record.tabMovementHooks then
        for name,hook in pairs(record.tabMovementHooks) do
            hook.enabled=false
            local ok,reason=ReleaseSlot(record.tab,name,hook.original,hook.guard,true)
            if ok then record.tabMovementHooks[name]=nil else failure=failure or reason end
        end
    end
    return failure==nil,failure
end
local function InstallTabMovement()
    if tabMovementLease then
        if FCF_Tab_OnClick~=tabMovementLease.guard then error("Native tab click has another owner.") end
        return
    end
    Require(_G,{"FCF_Tab_OnClick"},"Native tab click")
    local lease={original=FCF_Tab_OnClick}
    lease.guard=function(button)
        local tab=this
        if not ports.IsActive() then return lease.original(button) end
        local ok,result=Call(lease.original,button)
        if not ok then return ReportFailure(result) end
        -- Stock NORMAL/up clicks can restart movement after OnDragStop.
        -- Finish after that callback; keep the native tab scripts unchanged.
        if tab and (button=="RightButton" or button=="LeftButton" and tab:GetButtonState()=="NORMAL") then
            for _,record in pairs(records) do
                if record.tab==tab then
                    local stopped,reason=Call(FinishTabMovement,record)
                    if not stopped then return ReportFailure(reason) end
                    break
                end
            end
        end
        return result
    end
    FCF_Tab_OnClick=lease.guard;tabMovementLease=lease
end
local function TabColor(record, label, options)
    if options.tabColorMode ~= "custom" then
        local hooksOK, hooksReason = ReleaseTabHooks(record)
        local colorOK, colorReason = ReleaseTabColor(record)
        if not hooksOK or not colorOK then error(hooksReason or colorReason) end
        return
    end
    local lease = record.tabColor
    if not lease then
        Require(label, {"GetTextColor", "SetTextColor"}, record.name .. "TabText")
        lease = {frame = label, setter = label.SetTextColor, nativeColor = ReadTextColor(label)}
        record.tabColor = lease
        lease.guard = function(owner, r, g, b, a)
            if not lease.enabled or owner ~= lease.frame then
                if a == nil then return lease.setter(owner, r, g, b) end
                return lease.setter(owner, r, g, b, a)
            end
            lease.nativeColor = {r, g, b, a or 1}
            local ok, reason = Call(RefreshTabColor, record)
            if not ok then ReportFailure(reason) end
        end
        label.SetTextColor = lease.guard
    elseif label.SetTextColor ~= lease.guard then error(record.name .. " tab color has another owner.") end
    lease.activeColor, lease.inactiveColor, lease.enabled = options.tabActiveColor, options.tabInactiveColor, true
    record.tabColorHooks = record.tabColorHooks or {}
    for _, name in ipairs({"OnShow", "OnHide"}) do
        local hook = record.tabColorHooks[name]
        if not hook then
            hook = {original = record.frame:GetScript(name)}
            record.tabColorHooks[name] = hook
            hook.guard = function()
                if hook.original then
                    if not hook.enabled then return hook.original() end
                    local ok, reason = Call(hook.original)
                    if not ok then ReportFailure(reason) end
                end
                if not hook.enabled or not ports.IsActive() then return end
                local ok, reason = Call(RefreshTabColors)
                if not ok then ReportFailure(reason) end
            end
            Must(record.frame.SetScript, record.frame, name, hook.guard)
            if record.frame:GetScript(name) ~= hook.guard then error("Native chat visibility script was declined.") end
        elseif record.frame:GetScript(name) ~= hook.guard then error(record.name .. " " .. name .. " has another owner.") end
        hook.enabled = true
    end
    RefreshTabColor(record)
end
local function RelativeTabOffset(relative)
    if type(relative) == "string" then relative = Global(relative) end
    for _, other in pairs(records) do
        local lease = other.tabPosition
        if other.tab == relative and lease and lease.enabled then return lease.x, lease.y end
    end
    return 0, 0
end
local function TabPointOffsets(point, x, y)
    local relativeX, relativeY = RelativeTabOffset(point[2])
    return x - relativeX, y - relativeY
end
local function NativeTabPoint(owner, values)
    local point, relative, relativePoint, x, y = values[1], values[2], values[3], values[4], values[5]
    -- The native five-argument layout calls and the engine's local x/y
    -- shorthand share the same resolved parent anchor on readback.
    if type(relative) == "number" then x, y, relative, relativePoint = relative, relativePoint, owner:GetParent(), point
    else
        if relative == nil then relative = owner:GetParent() elseif type(relative) == "string" then relative = Global(relative) or relative end
        relativePoint = relativePoint or point
    end
    return {point, relative, relativePoint, x or 0, y or 0}
end
local function ReplaceTabPoint(points, point)
    local result, replaced = CopyPoints(points), nil
    for index, current in ipairs(result) do
        if current[1] == point[1] then result[index] = point; replaced = true; break end
    end
    if not replaced then result[table.getn(result) + 1] = point end
    return result
end
local function ReleaseTabPosition(record)
    local lease = record.tabPosition
    if not lease then return true end
    lease.enabled = false
    local current = ReadPoints(lease.frame)
    local owned = lease.frame.SetPoint == lease.setGuard and lease.frame.ClearAllPoints == lease.clearGuard
    if owned and PropertyEqual("points", current, lease.applied) then
        local ok, reason = Call(lease.clearer, lease.frame)
        lease.applied = ReadPoints(lease.frame)
        if not ok or reason == false then return false, tostring(ok and "Native tab position restoration was declined." or reason) end
        for _, point in ipairs(lease.native) do
            ok, reason = Call(lease.setter, lease.frame, unpack(point))
            lease.applied = ReadPoints(lease.frame)
            if not ok or reason == false then return false, tostring(ok and "Native tab position restoration was declined." or reason) end
        end
        if not PropertyEqual("points", ReadPoints(lease.frame), lease.native) then return false, "Native tab position restoration was declined." end
    elseif not owned or not PropertyEqual("points", current, lease.native) then ports.ForeignChange() end
    local setOK, setReason = ReleaseSlot(lease.frame, "SetPoint", lease.setter, lease.setGuard)
    local clearOK, clearReason = ReleaseSlot(lease.frame, "ClearAllPoints", lease.clearer, lease.clearGuard)
    if not setOK or not clearOK then return false, setReason or clearReason end
    record.tabPosition = nil
    return true
end
local function TabPosition(record, tab, options)
    local x, y = options.tabOffsetX or 0, options.tabOffsetY or 0
    local relativeShift
    local native = record.tabPosition and record.tabPosition.native or ReadPoints(tab)
    for _, point in ipairs(native) do
        local relativeX, relativeY = RelativeTabOffset(point[2])
        if relativeX ~= 0 or relativeY ~= 0 then relativeShift = true end
    end
    if x == 0 and y == 0 and not relativeShift then
        local ok, reason = ReleaseTabPosition(record)
        if not ok then error(reason) end
        return
    end
    Require(tab, {"GetNumPoints", "GetPoint", "SetPoint", "ClearAllPoints", "GetParent"}, record.name .. "Tab")
    local lease = record.tabPosition
    if lease and (tab.SetPoint ~= lease.setGuard or tab.ClearAllPoints ~= lease.clearGuard or
        not PropertyEqual("points", ReadPoints(tab), lease.applied)) then error(record.name .. " tab position has another owner.") end
    if not lease then
        lease = {frame = tab, setter = tab.SetPoint, clearer = tab.ClearAllPoints, native = ReadPoints(tab)}
        record.tabPosition = lease
        lease.setGuard = function(owner, ...)
            if not lease.enabled or owner ~= lease.frame then return lease.setter(owner, unpack(arg)) end
            local native = NativeTabPoint(owner, arg)
            local x, y = TabPointOffsets(native, lease.x, lease.y)
            local desired = {native[1], native[2], native[3], native[4] + x, native[5] + y}
            local expected = ReplaceTabPoint(ReadPoints(owner), desired)
            local ok, reason = Call(lease.setter, owner, unpack(desired))
            lease.applied = ReadPoints(owner)
            if not ok or reason == false then ReportFailure(ok and "Native chat tab position was declined." or reason) end
            if not PropertyEqual("points", lease.applied, expected) then ReportFailure("Native chat tab position write was declined.") end
            -- SetPoint replaces a matching anchor; readback captures the engine's
            -- actual anchor list rather than appending duplicate native points.
            lease.native = CopyPoints(lease.applied)
            for _, anchor in ipairs(lease.native) do
                local x, y = TabPointOffsets(anchor, lease.x, lease.y)
                anchor[4], anchor[5] = anchor[4] - x, anchor[5] - y
            end
            return reason
        end
        lease.clearGuard = function(owner)
            if not lease.enabled or owner ~= lease.frame then return lease.clearer(owner) end
            local ok, reason = Call(lease.clearer, owner)
            lease.applied = ReadPoints(owner)
            if not ok or reason == false then ReportFailure(ok and "Native chat tab position clearing was declined." or reason) end
            if table.getn(lease.applied) ~= 0 then ReportFailure("Native chat tab position clearing was declined.") end
            lease.native = {}
            return reason
        end
        tab.SetPoint, tab.ClearAllPoints = lease.setGuard, lease.clearGuard
    end
    lease.x, lease.y, lease.enabled = x, y, true
    local expected = CopyPoints(lease.native)
    for _, point in ipairs(expected) do
        local offsetX, offsetY = TabPointOffsets(point, x, y)
        point[4], point[5] = point[4] + offsetX, point[5] + offsetY
    end
    if PropertyEqual("points", ReadPoints(tab), expected) then lease.applied = expected; return end
    local cleared, reason = Call(lease.clearer, tab)
    lease.applied = ReadPoints(tab)
    if not cleared or reason == false then error(cleared and "Native tab position clearing was declined." or tostring(reason)) end
    for _, point in ipairs(expected) do
        local written, reason = Call(lease.setter, tab, unpack(point))
        lease.applied = ReadPoints(tab)
        if not written or reason == false then error(written and "Native tab position write was declined." or tostring(reason)) end
    end
    if not PropertyEqual("points", lease.applied, expected) then error(record.name .. " tab position write was declined.") end
end
local function TabStyle(options)
    local style = options.tabBorderStyle or (options.tabBorderMode == "on" and "project" or
        options.tabBorderMode == "off" and "none" or "inherit")
    if style == "inherit" then style = options.goldBorder and "project" or "native" end
    return style
end
local function ReadAlignH(frame) return frame:GetJustifyH() end
local function SetAlignH(frame,value) return frame:SetJustifyH(value) end
local function ReadAlignV(frame) return frame:GetJustifyV() end
local function SetAlignV(frame,value) return frame:SetJustifyV(value) end
ApplyCaption=function(record)
    if not record.tabText then return end
    local options,tab,text=record.tabOptions,record.tab,record.tabText
    local size=ReadFont(text.frame)[2]
    local height=math.max(1,math.min(tab:GetHeight(),size+2))
    local width=text.frame:GetWidth()
    if width<=0 then width=text.frame:GetStringWidth() end
    local x=math.min(options.tabTextPaddingX,math.max(0,tab:GetWidth()-width))
    local y=math.min(options.tabTextPaddingY,math.max(0,tab:GetHeight()-height))
    local h,v=options.tabTextAlignH,options.tabTextAlignV
    local point=(v=="MIDDLE" and "" or v)..(h=="CENTER" and "" or h)
    if point=="" then point="CENTER" end
    x=h=="LEFT" and x or h=="RIGHT" and -x or 0
    y=v=="TOP" and -y or v=="BOTTOM" and y or 0
    Require(text.frame,{"GetJustifyH","SetJustifyH","GetJustifyV","SetJustifyV"},text.name)
    -- Native resize remains the sole owner of caption width. A single anchor
    -- avoids changing its measured width through opposing anchor constraints.
    Property(text,"height",ReadHeight,SetHeight,height)
    Property(text,"points",ReadPoints,SetPoints,{{point,tab,point,x,y}})
    Property(text,"justifyH",ReadAlignH,SetAlignH,options.tabTextAlignH)
    Property(text,"justifyV",ReadAlignV,SetAlignV,options.tabTextAlignV)
end
local function Art(record,key,frame)
    record.tabArt=record.tabArt or {}
    local art=record.tabArt[key]
    if art and art.frame~=frame then error(record.name.." tab artwork was replaced.") end
    if not art then art={frame=frame,name=record.name.."Tab"..key,leases={},textures={},buttons={}};record.tabArt[key]=art end
    return art
end
local function ReadGlowColor(frame) local r,g,b,a=frame:GetVertexColor();return {r,g,b,a or 1} end
local function SetGlowColor(frame,value) return frame:SetVertexColor(value[1],value[2],value[3],value[4]) end
local function ReadTexture(frame) return frame:GetTexture() end
local function SetTexture(frame,value) return frame:SetTexture(value) end
local function ReadBlend(frame) return frame:GetBlendMode() end
local function SetBlend(frame,value) return frame:SetBlendMode(value) end
local function ReadGlowBounds(frame) return {points=ReadPoints(frame),height=frame:GetHeight()} end
local function SetGlowBounds(frame,value)
    if frame:ClearAllPoints()==false or frame:SetHeight(value.height)==false then return false end
    for _,point in ipairs(value.points) do if frame:SetPoint(unpack(point))==false then return false end end
end
local function HighlightArt(record,key,region,parent,mode,keepBounds)
    local art=Art(record,key,region)
    -- Restore dependent anchors/height together, including clients whose anchored
    -- getters derive height from the parent rather than the last SetHeight call.
    if not keepBounds then
        Property(art,"geometry",ReadGlowBounds,SetGlowBounds,{height=record.tab:GetHeight(),points={{"TOPLEFT",parent,"TOPLEFT",0,0},{"BOTTOMRIGHT",parent,"BOTTOMRIGHT",0,0}}})
    end
    local options=record.tabOptions
    if mode=="none" then Texture(record,"Tab"..key,true,region)
    else local ok,reason=ReleaseTexture(record,"Tab"..key);if not ok then error(reason) end end
    local custom=mode=="color"
    Property(art,"texture",ReadTexture,SetTexture,custom and "Interface\\Buttons\\WHITE8X8" or nil)
    Property(art,"blend",ReadBlend,SetBlend,custom and "BLEND" or nil)
    local color
    if custom then local c=options.tabHighlightColor;color={c[1],c[2],c[3],options.tabHighlightAlpha}
    elseif mode~="none" and options.tabHighlightAlpha~=1 then
        local c=art.leases.tint and art.leases.tint.original or ReadGlowColor(region)
        color={c[1],c[2],c[3],c[4]*options.tabHighlightAlpha}
    end
    Property(art,"tint",ReadGlowColor,SetGlowColor,color)
end
ApplyHighlight=function(record)
    local options,tab=record.tabOptions,record.tab
    local mode=options.tabHighlightMode
    if mode=="inherit" then mode=TabStyle(options)=="native" and options.tabBackground=="native" and "native" or "none" end
    -- ChatTabTemplate's HighlightTexture is anonymous in the stock client.
    local region=type(tab.GetHighlightTexture)=="function" and tab:GetHighlightTexture() or Global(record.name.."TabHighlightTexture")
    if region then HighlightArt(record,"HighlightTexture",region,tab,mode) end
    local flash=Global(record.name.."TabFlash")
    if flash and type(flash.GetRegions)=="function" then
        local art=Art(record,"FlashFrame",flash)
        Property(art,"points",ReadPoints,SetPoints,{{"TOPLEFT",tab,"TOPLEFT",0,0},{"BOTTOMRIGHT",tab,"BOTTOMRIGHT",0,0}})
        for index,texture in ipairs({flash:GetRegions()}) do
            -- The native flash texture already fills its frame. Move the frame,
            -- preserving that dependency instead of leasing a second rectangle.
            if texture:GetObjectType()=="Texture" then HighlightArt(record,"FlashTexture"..index,texture,flash,mode,true) end
        end
    end
end
local function TabAppearance(record, tab, options)
    local style=TabStyle(options)
    local project = style == "project"
    if tab.openBorder and tab.openBorder ~= record.tabBorder then
        if project then error(record.name .. " tab border has another owner.") end
    elseif project then
        if record.tabBorder and not tab.openBorder then tab.openBorder = record.tabBorder end
        local applied, failure = Call(UI.SetOpenButtonBorder, tab, true, "bottom")
        if tab.openBorder then record.tabBorder = tab.openBorder end
        if not applied then error(tostring(failure)) end
        if failure == false or not record.tabBorder then error("Project chat tab border was declined.") end
        if not Enabled(record.tabBorder:IsShown()) then error("Project chat tab border visibility was declined.") end
        local color = options.tabBorderColor or {1, 0.78, 0.2}
        Must(record.tabBorder.SetBackdropBorderColor, record.tabBorder, color[1], color[2], color[3], options.tabBorderAlpha or 1)
    end
    if not project and record.tabBorder then Must(record.tabBorder.Hide, record.tabBorder) end
    if style == "dialog" or style == "tooltip" then
        if not record.tabSurface then record.tabSurface = UI.CreateContainer(nil, tab) end
        local surface, color = record.tabSurface, options.tabBorderColor or {1, 0.78, 0.2}
        Must(surface.EnableMouse, surface, false)
        Must(surface.SetAllPoints, surface, tab)
        Must(surface.SetFrameStrata, surface, tab:GetFrameStrata())
        Must(surface.SetFrameLevel, surface, tab:GetFrameLevel() + 1)
        Must(surface.SetBackdrop, surface, standardBorders[style])
        Must(surface.SetBackdropColor, surface, 0, 0, 0, 0)
        Must(surface.SetBackdropBorderColor, surface, color[1], color[2], color[3], options.tabBorderAlpha or 1)
        Must(surface.Show, surface)
    elseif record.tabSurface then Must(record.tabSurface.Hide, record.tabSurface) end
    if options.tabBackground~="native" then
        if not record.tabBackground then
            record.tabBackground=UI.CreateContainer(nil,tab)
            Must(record.tabBackground.EnableMouse,record.tabBackground,false)
        end
        local surface=record.tabBackground
        Must(surface.SetAllPoints,surface,tab)
        Must(surface.SetFrameLevel,surface,math.max(0,tab:GetFrameLevel()-1))
        Must(surface.SetBackdrop,surface,tabBackgrounds[options.tabBackground])
        local color=options.tabBackgroundColor
        Must(surface.SetBackdropColor,surface,color[1],color[2],color[3],options.tabBackgroundAlpha)
        Must(surface.Show,surface)
    elseif record.tabBackground then Must(record.tabBackground.Hide,record.tabBackground) end
    for _, suffix in ipairs(tabTextureNames) do
        local name = "Tab" .. suffix
        local region=Global(record.name..name)
        if region and suffix~="HighlightTexture" then
            record.tabArt=record.tabArt or {}
            local art=record.tabArt[suffix]
            if not art then art={frame=region,name=record.name..name,leases={},textures={},buttons={}};record.tabArt[suffix]=art end
            Property(art,"height",ReadHeight,SetHeight,options.tabHeight>0 and options.tabHeight or nil)
        end
        if suffix=="HighlightTexture" then
            -- The actual named or anonymous highlight is handled independently below.
        elseif style ~= "native" or options.tabBackground~="native" then Texture(record, name, true)
        else local restored, reason = ReleaseTexture(record, name); if not restored then error(reason) end end
    end
    ApplyPresentation(record)
    TabPosition(record, tab, options)
end
local function ReleaseTabVisibility(record)
    local lease=record.tabVisibility
    if not lease then return true end
    lease.enabled=false
    if lease.frame.Show==lease.showGuard and lease.frame.Hide==lease.hideGuard and lease.frame.SetAlpha==lease.alphaGuard then
        Must(lease.alpha,lease.frame,lease.nativeAlpha)
        Must(lease.nativeShown and lease.show or lease.hide,lease.frame)
    end
    local ok,reason=ReleaseSlot(lease.frame,"Show",lease.show,lease.showGuard)
    if not ok then return false,reason end
    ok,reason=ReleaseSlot(lease.frame,"Hide",lease.hide,lease.hideGuard)
    if not ok then return false,reason end
    ok,reason=ReleaseSlot(lease.frame,"SetAlpha",lease.alpha,lease.alphaGuard)
    if ok then record.tabVisibility=nil end
    return ok,reason
end
TabIsOpen=function(record)
    local _,_,_,_,_,_,shown=GetChatWindowInfo(record.frame:GetID())
    if Enabled(shown) then return true end
    -- OnHide clears the shown flag when another docked window is selected.
    -- Membership, not visibility of its message pane, keeps its tab open.
    if type(DOCKED_CHAT_FRAMES)=="table" then
        for _,frame in ipairs(DOCKED_CHAT_FRAMES) do if frame==record.frame then return true end end
    end
    return false
end
local function TabVisibility(record,tab,options)
    if not options.tabsAlwaysVisible or not TabIsOpen(record) then
        local ok,reason=ReleaseTabVisibility(record);if not ok then error(reason) end;return
    end
    local lease=record.tabVisibility
    if not lease then
        lease={frame=tab,show=tab.Show,hide=tab.Hide,alpha=tab.SetAlpha,nativeShown=Enabled(tab:IsShown()),nativeAlpha=tab:GetAlpha(),enabled=true}
        record.tabVisibility=lease
        local function ShowOpen(owner)
            local open=TabIsOpen(record)
            local result
            if Enabled(open) then
                if not Enabled(owner:IsShown()) then result=lease.show(owner) end
            else result=lease.hide(owner) end
            if Enabled(owner:IsShown())~=Enabled(open) then error("Native tab visibility write was declined.") end
            return result
        end
        lease.showGuard=function(owner)
            if not lease.enabled or owner~=tab then return lease.show(owner) end
            lease.nativeShown=true;local ok,reason=Call(ShowOpen,owner)
            if not ok or reason==false then ReportFailure(ok and "Tab visibility was declined." or reason) end
        end
        lease.hideGuard=function(owner)
            if not lease.enabled or owner~=tab then return lease.hide(owner) end
            lease.nativeShown=false;local ok,reason=Call(ShowOpen,owner)
            if not ok or reason==false then ReportFailure(ok and "Tab visibility was declined." or reason) end
        end
        lease.alphaGuard=function(owner,value)
            if not lease.enabled or owner~=tab then return lease.alpha(owner,value) end
            lease.nativeAlpha=value
            if owner:GetAlpha()==1 then return end
            local ok,reason=Call(lease.alpha,owner,1)
            if not ok or reason==false then ReportFailure(ok and "Tab alpha was declined." or reason) end
            if owner:GetAlpha()~=1 then ReportFailure("Tab alpha write was declined.") end
        end
        tab.Show,tab.Hide,tab.SetAlpha=lease.showGuard,lease.hideGuard,lease.alphaGuard
    elseif tab.Show~=lease.showGuard or tab.Hide~=lease.hideGuard or tab.SetAlpha~=lease.alphaGuard then error(record.name.." tab visibility has another owner.") end
    Must(lease.alpha,tab,1);Must(lease.show,tab)
    if tab:GetAlpha()~=1 or not Enabled(tab:IsShown()) then error("Native tab visibility write was declined.") end
end
local function InstallTabHover()
    if mouseOverLease then
        if MouseIsOver~=mouseOverLease.guard then error("Native mouse-over has another owner.") end
        return
    end
    local lease={original=MouseIsOver,frames={}}
    Require(_G,{"MouseIsOver"},"Native mouse-over")
    lease.guard=function(frame,top,bottom,left,right)
        local record=lease.frames[frame]
        if ports.IsActive() and record and top==45 and bottom==-10 and left==-5 and right==5 and record.tabOptions.tabHeight>0 then
            top=record.tabOptions.tabHeight+math.max(0,record.tabOptions.tabOffsetY)
        end
        if right~=nil then return lease.original(frame,top,bottom,left,right) end
        if left~=nil then return lease.original(frame,top,bottom,left) end
        if bottom~=nil then return lease.original(frame,top,bottom) end
        if top~=nil then return lease.original(frame,top) end
        return lease.original(frame)
    end
    MouseIsOver=lease.guard;mouseOverLease=lease
end

local Adapter={}
function Adapter.Install() InstallTabResize();InstallTabMovement();InstallTabHover() end
function Adapter.Apply(id,frame,options)
    local record=records[id]
    if record and record.frame~=frame then error("ChatFrame"..id.." was replaced.") end
    if not record then record=NewRecord(frame,"ChatFrame"..id);records[id]=record end
    local tab = Global(record.name .. "Tab")
    if tab then
        if record.tab and record.tab ~= tab then error(record.name .. " tab was replaced.") end
        record.tab = tab
        record.tabOptions=options
        TabMovement(record,tab)
        if mouseOverLease then mouseOverLease.frames[record.frame]=record end
        TabVisibility(record,tab,options)
        if not record.tabRecord then
            Require(tab,{"GetHeight","SetHeight"},record.name.."Tab")
            record.tabRecord={frame=tab,name=record.name.."Tab",leases={},textures={},buttons={}}
        end
        Property(record.tabRecord,"height",ReadHeight,SetHeight,options.tabHeight>0 and options.tabHeight or nil)
        if options.tabHeight>0 or options.tabWidth>0 then Require(tab,{"GetHitRectInsets","SetHitRectInsets"},record.name.."Tab") end
        Property(record.tabRecord,"hitRect",ReadHitRect,SetHitRect,(options.tabHeight>0 or options.tabWidth>0) and {0,0,0,0} or nil)
        local label = Global(record.name .. "TabText") or type(tab.GetFontString) == "function" and tab:GetFontString()
        if label then
            if not record.tabText then record.tabText = NewRecord(label, record.name .. "TabText", true) end
            if record.tabText.frame ~= label then error(record.name .. " tab text was replaced.") end
            local native = record.tabText.leases.font and record.tabText.leases.font.original or ReadFont(label)
            local tabFont = options.tabFont == "inherit" and options.font or options.tabFont
            local tabSize = options.tabFontSize == -1 and options.fontSize or options.tabFontSize
            local tabOutline = options.tabFontOutline == "inherit" and options.fontOutline or options.tabFontOutline
            local fontChanged = Property(record.tabText, "font", ReadFont, SetFont,
                {tabFont == "native" and native[1] or fonts[tabFont], tabSize == 0 and native[2] or tabSize,
                    tabOutline == "native" and native[3] or tabOutline == "none" and "" or tabOutline})
            Shadow(record.tabText, options.tabShadowMode, options.tabShadowColor, options.tabShadowAlpha, options.tabShadowX, options.tabShadowY)
            TabColor(record, label, options)
            local docked = Enabled(record.frame.isDocked)
            if docked and options.tabWidth==0 then
                -- Native FCF_DockUpdate fits and caps docked tabs on every
                -- selection/resize. Preserve that single geometry owner.
                if fontChanged then ports.DockChanged() end
                if record.tabLayout then
                    local restored, reason, changed = ReleaseProperty(record.tabLayout, "geometry")
                    if not restored then error(reason) end
                    if changed then ports.DockChanged() end
                end
            else
                local resized=FitTab(record, tab, label,options)
                if docked and resized then ports.DockChanged() end
            end
            record.tabDocked = docked
            record.tabTitle = label:GetText()
        end
        TabAppearance(record, tab, options)
    end

end
function Adapter.Disable()
    for _,record in pairs(records) do
        Disable(record)
        if record.tabColor then record.tabColor.enabled=false end
        if record.tabColorHooks then for _,hook in pairs(record.tabColorHooks) do hook.enabled=false end end
        if record.tabPosition then record.tabPosition.enabled=false end
        if record.tabMovementHooks then for _,hook in pairs(record.tabMovementHooks) do hook.enabled=false end end
    end
end
function Adapter.ReleaseGlobals()
    local failure
    if mouseOverLease then
        local ok,reason=ReleaseSlot(_G,"MouseIsOver",mouseOverLease.original,mouseOverLease.guard)
        if ok then mouseOverLease=nil else failure=reason end
    end
    for _,record in pairs(records) do
        local ok,reason=Call(FinishTabMovement,record)
        if not ok then failure=failure or reason end
    end
    if tabMovementLease then
        local ok,reason=ReleaseSlot(_G,"FCF_Tab_OnClick",tabMovementLease.original,tabMovementLease.guard)
        if ok then tabMovementLease=nil else failure=failure or reason end
    end
    if tabResizeLease then
        local ok,reason=ReleaseSlot(_G,"PanelTemplates_TabResize",tabResizeLease.original,tabResizeLease.guard)
        if ok then tabResizeLease=nil else failure=reason end
    end

    return failure==nil,failure
end
function Adapter.ReleaseBindings(id)
    local record=records[id];if not record then return true end
    local failure
    local hooksOK,hooksReason=Attempt(ReleaseTabHooks,record)
    local movementOK,movementReason=Attempt(ReleaseTabMovement,record)
    if not movementOK then failure=movementReason end
    local visibleOK,visibleReason=Attempt(ReleaseTabVisibility,record)
    if not visibleOK then failure=visibleReason end
    local colorOK,colorReason=Attempt(ReleaseTabColor,record)
    if not hooksOK or not colorOK then failure=failure or hooksReason or colorReason end
    local positionOK,positionReason=Attempt(ReleaseTabPosition,record)
    if not positionOK then failure=failure or positionReason end
    return failure==nil,failure
end
function Adapter.ReleaseResources(id)
    local record=records[id];if not record then return true end
    local ok,failure=Release(record)
    if record.tabBorder then
        local hidden,reason=HideSurface(record.tabBorder)
        if not hidden then failure=failure or reason
        elseif record.tab and record.tab.openBorder==record.tabBorder then record.tab.openBorder=nil end
    end
    for _,key in ipairs({"tabSurface","tabBackground"}) do if record[key] then local hidden,reason=HideSurface(record[key]);if not hidden then failure=failure or reason end end end
    -- Release dependent child geometry while the owned tab dimensions still
    -- match the applied values, then restore their native parent dimensions.
    if record.tabArt then for _,art in pairs(record.tabArt) do local released,reason=Attempt(Release,art);if not released then failure=failure or reason end end end
    for _,key in ipairs({"tabText","tabRecord","tabLayout"}) do if record[key] then local released,reason=Attempt(Release,record[key]);if not released then failure=failure or reason end end end
    return failure==nil,failure
end
return Adapter
end
