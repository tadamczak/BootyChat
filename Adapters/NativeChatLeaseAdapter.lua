local Factory={}
BootyChat.Adapters.NativeChatLease=Factory
local Assert=assert
local function error(message) Assert(false,message) end
function Factory.New(ports)
local ReportFailure=ports.ReportFailure
local function Global(name) return type(getglobal) == "function" and getglobal(name) or _G[name] end
local function Enabled(value) return value ~= nil and value ~= false and value ~= 0 end
local function Call(callback, ...)
    local previousThis, previousEvent, previousArg = this, event, arg1
    -- Lua 5.0's implicit arg.n keeps the exact count, including a trailing nil.
    -- Native C methods see every argument; padding a setter can clear its script.
    local ok, first, second, third, fourth, fifth = pcall(callback, unpack(arg))
    this, event, arg1 = previousThis, previousEvent, previousArg
    return ok, first, second, third, fourth, fifth
end
local function Equal(a, b, tolerance)
    if a == b then return true end
    if type(a) ~= type(b) then return false end
    if type(a) == "table" then
        -- Native frame references are identities, including clients/doubles
        -- that expose them as tables with cyclic parent/child relationships.
        if type(a.GetName) == "function" or type(b.GetName) == "function" then return false end
        for key, value in pairs(a) do if not Equal(value, b[key], tolerance) then return false end end
        for key in pairs(b) do if a[key] == nil then return false end end
        return true
    end
    if type(a) == "number" then return math.abs(a - b) < (tolerance or 0.00001) end
    return a == b
end
local function FontPath(value) return type(value) == "string" and string.lower(string.gsub(value, "/", "\\")) or value end
local function FontFlags(value)
    value = string.upper(value or "")
    local outline = string.find(value, "THICKOUTLINE", 1, true) and "THICKOUTLINE" or
        string.find(value, "OUTLINE", 1, true) and "OUTLINE" or ""
    local remaining = string.gsub(string.gsub(string.gsub(value, "THICKOUTLINE", ""), "OUTLINE", ""), "MONOCHROME", "")
    remaining = string.gsub(remaining, "[%s,]", "")
    if remaining ~= "" then return value end
    return outline .. (string.find(value, "MONOCHROME", 1, true) and ",MONOCHROME" or "")
end
local function PropertyEqual(key, a, b)
    if key == "font" and type(a) == "table" and type(b) == "table" then
        -- FontString font heights are native floats (1.12 font-height getter).
        -- Compare equivalent resource/flag spellings, not their serialization.
        return FontPath(a[1]) == FontPath(b[1]) and Equal(a[2], b[2], 0.001) and FontFlags(a[3]) == FontFlags(b[3])
    end
    -- Native layout getters use float rectangles and scale conversion. Keep
    -- sub-millipixel readback noise separate from actual ownership changes.
    local tolerance = (key == "width" or key == "height" or key == "points" or key == "geometry") and 0.001 or nil
    return Equal(a, b, tolerance)
end
local function WriteFailure(record, key, desired, actual, restoring)
    local action = restoring and "restoration" or "write"
    if type(desired) == "number" and type(actual) == "number" then
        return string.format("%s %s %s was declined (wanted %.9f, read %.9f).", record.name, key, action, desired, actual)
    end
    if key == "font" and type(desired) == "table" and type(actual) == "table" then
        return string.format("%s font %s was declined (wanted %s / %.9f / %s, read %s / %.9f / %s).",
            record.name, action, tostring(desired[1]), desired[2] or 0, tostring(desired[3]),
            tostring(actual[1]), actual[2] or 0, tostring(actual[3]))
    end
    return record.name .. " " .. key .. " " .. action .. " was declined."
end
local function ReadFont(frame)
    local path, size, flags = frame:GetFont()
    return {path, size, flags or ""}
end
local function SetFont(frame, value) return frame:SetFont(value[1], value[2], value[3]) end
local function ReadTextColor(frame)
    local r, g, b, a = frame:GetTextColor()
    return {r, g, b, a or 1}
end
local function ReadShadowColor(frame)
    local r, g, b, a = frame:GetShadowColor()
    return {r, g, b, a or 1}
end
local function SetShadowColor(frame, value) return frame:SetShadowColor(value[1], value[2], value[3], value[4]) end
local function ReadShadowOffset(frame)
    local x, y = frame:GetShadowOffset()
    return {x, y}
end
local function SetShadowOffset(frame, value) return frame:SetShadowOffset(value[1], value[2]) end
local function ReadFading(frame) return Enabled(frame:GetFading()) end
local function SetFading(frame, value) return frame:SetFading(value and 1 or nil) end
local function ReadTimeVisible(frame) return frame:GetTimeVisible() end
local function SetTimeVisible(frame, value) return frame:SetTimeVisible(value) end
local function ReadFadeDuration(frame) return frame:GetFadeDuration() end
local function SetFadeDuration(frame, value) return frame:SetFadeDuration(value) end
local function ReadSpacing(frame) return frame:GetSpacing() end
local function SetSpacing(frame, value) return frame:SetSpacing(value) end
local function ReadWidth(frame) return frame:GetWidth() end
local function SetWidth(frame, value) return frame:SetWidth(value) end
local function ReadHeight(frame) return frame:GetHeight() end
local function SetHeight(frame, value) return frame:SetHeight(value) end
local function ReadHitRect(frame) return {frame:GetHitRectInsets()} end
local function SetHitRect(frame,value) return frame:SetHitRectInsets(unpack(value)) end
-- Both getter/setter pairs are present in the 1.12.1 engine method tables:
-- ClassicAPI/docs/BlizzardScriptAPI.md (Frame and EditBox), not Classic APIs.
local function ReadWheel(frame) return Enabled(frame:IsMouseWheelEnabled()) end
local function SetWheel(frame, value) return frame:EnableMouseWheel(value and 1 or nil) end
local function ReadArrows(frame) return Enabled(frame:GetAltArrowKeyMode()) end
local function SetArrows(frame, value) return frame:SetAltArrowKeyMode(value and 1 or nil) end
local function ReadPoints(frame)
    local result = {}
    for index = 1, frame:GetNumPoints() do
        local point, relative, relativePoint, x, y = frame:GetPoint(index)
        result[index] = {point, relative, relativePoint, x, y}
    end
    return result
end
local function SetPoints(frame, points)
    if frame:ClearAllPoints() == false then return false end
    for index = 1, table.getn(points) do
        local point = points[index]
        if frame:SetPoint(point[1], point[2], point[3], point[4], point[5]) == false then return false end
    end
end
local function CopyPoints(points)
    local result = {}
    for index, point in ipairs(points) do result[index] = {point[1], point[2], point[3], point[4], point[5]} end
    return result
end
local function Require(frame, methods, name)
    for _, method in ipairs(methods) do
        if type(frame[method]) ~= "function" then error(name .. " lacks " .. method .. ".") end
    end
end
local function Must(callback, ...)
    local ok, result = Call(callback, unpack(arg))
    if not ok then error(tostring(result)) end
    if result == false then error("A native chat write was declined.") end
    return result
end
local function ReleaseProperty(record, key)
    local lease = record.leases[key]
    if not lease then return true, nil, false end
    local ok, current = Call(lease.read, record.frame)
    if not ok then return false, tostring(current) end
    if PropertyEqual(key, current, lease.original) then record.leases[key] = nil; return true, nil, false end
    if not PropertyEqual(key, current, lease.applied) then
        -- A later owner changed this value. Its state is authoritative.
        ports.ForeignChange()
        record.leases[key] = nil
        return true, nil, false
    end
    local written, failure = Call(lease.write, record.frame, lease.original)
    local inspected, actual = Call(lease.read, record.frame)
    if written and failure ~= false and inspected and PropertyEqual(key, actual, lease.original) then
        record.leases[key] = nil
        return true, nil, true
    end
    -- A compound restore can write some anchors and then be declined. Retain
    -- that observed result as our last write so Stop can retry it safely.
    if inspected then lease.applied = actual end
    return false, tostring(not written and failure or not inspected and actual or
        WriteFailure(record, key, lease.original, actual, true))
end
local function Property(record, key, read, write, desired)
    if desired == nil then
        local restored, reason, changed = ReleaseProperty(record, key)
        if not restored then error(reason) end
        return changed or false
    end
    local lease = record.leases[key]
    local inspected, actual = Call(read, record.frame)
    if not inspected then error(tostring(actual)) end
    if lease and not PropertyEqual(key, actual, lease.applied) then
        error(record.name .. " " .. key .. " has another owner.")
    end
    if not lease then
        lease = {read = read, write = write, original = actual, applied = actual}
        record.leases[key] = lease
    end
    if PropertyEqual(key, actual, desired) then return false end
    lease.applied = desired
    local written, failure = Call(write, record.frame, desired)
    local inspected, after = Call(read, record.frame)
    -- A setter may mutate and then fail. Retain its actual partial write so
    -- rollback can distinguish our change from a subsequent foreign change.
    if inspected then lease.applied = after end
    if not written then error(tostring(failure)) end
    if failure == false or not inspected or not PropertyEqual(key, after, desired) then
        error(not inspected and tostring(after) or WriteFailure(record, key, desired, after))
    end
    return true
end
local function Shadow(record, mode, color, alpha, x, y)
    local custom = mode == "custom"
    if custom then Require(record.frame, {"GetShadowColor", "SetShadowColor", "GetShadowOffset", "SetShadowOffset"}, record.name) end
    Property(record, "shadowColor", ReadShadowColor, SetShadowColor, custom and {color[1], color[2], color[3], alpha} or nil)
    Property(record, "shadowOffset", ReadShadowOffset, SetShadowOffset, custom and {x, y} or nil)
end
local function ReleaseSlot(owner, key, original, guard, script)
    local current = script and owner:GetScript(key) or owner[key]
    if current == original then return true end
    if current ~= guard then ports.ForeignChange(); return true end
    if script then
        local ok, reason = Call(owner.SetScript, owner, key, original)
        if not ok then return false, tostring(reason) end
        if reason == false or owner:GetScript(key) ~= original then return false, key .. " restoration was declined." end
    else owner[key] = original end
    return true
end
local function Texture(record, name, hidden, supplied)
    local lease = record.textures[name]
    if not hidden then return end
    local texture = supplied or Global(record.name .. name)
    if not texture then return end
    if lease and lease.texture ~= texture then error(record.name .. name .. " was replaced.") end
    if not lease then
        Require(texture, {"GetAlpha", "SetAlpha"}, record.name .. name)
        lease = {texture = texture, setter = texture.SetAlpha, nativeAlpha = texture:GetAlpha()}
        record.textures[name] = lease
        lease.guard = function(owner, alpha)
            if not lease.enabled or owner ~= lease.texture then return lease.setter(owner, alpha) end
            lease.nativeAlpha = alpha
            local ok, result = Call(lease.setter, owner, 0)
            if not ok or result == false then ReportFailure(ok and "Native chat texture hiding was declined." or result) end
            return result
        end
        lease.enabled = true
        texture.SetAlpha = lease.guard
    elseif texture.SetAlpha ~= lease.guard then error(record.name .. name .. " alpha has another owner.") end
    lease.enabled = true
    Must(lease.setter, texture, 0)
    if texture:GetAlpha() ~= 0 then error("Native chat texture hiding was declined.") end
end
local function ReleaseTexture(record, name)
    local lease = record.textures[name]
    if not lease then return true end
    lease.enabled = false
    local current = lease.texture:GetAlpha()
    local ok, reason = true, nil
    if lease.texture.SetAlpha == lease.guard and current == 0 and current ~= lease.nativeAlpha then
        ok, reason = Call(lease.setter, lease.texture, lease.nativeAlpha)
        if ok and reason ~= false and not Equal(lease.texture:GetAlpha(), lease.nativeAlpha) then ok, reason = false, "Native chat texture restoration was declined." end
        if reason == false then ok, reason = false, "Native chat texture restoration was declined." end
    elseif current ~= lease.nativeAlpha then ports.ForeignChange() end
    -- A disabled guard must retain ownership until the refused value restore
    -- can be retried; releasing its method slot would lose that evidence.
    if not ok then return false, tostring(reason) end
    local released, slotReason = ReleaseSlot(lease.texture, "SetAlpha", lease.setter, lease.guard)
    if released then record.textures[name] = nil; return true end
    return false, tostring(slotReason)
end
local function Button(record, name)
    local button = Global(name)
    if not button then return end
    local lease = record.buttons[name]
    if lease and lease.frame ~= button then error(name .. " was replaced.") end
    if not lease then
        Require(button, {"Show", "Hide", "IsShown"}, name)
        lease = {frame = button, show = button.Show, hide = button.Hide, nativeShown = Enabled(button:IsShown())}
        record.buttons[name] = lease
        lease.showGuard = function(owner)
            if not lease.enabled or owner ~= lease.frame then return lease.show(owner) end
            lease.nativeShown = true
            local ok, reason = Call(lease.hide, owner)
            if not ok or reason == false then ReportFailure(ok and "Native chat button hiding was declined." or reason) end
            return reason
        end
        lease.hideGuard = function(owner)
            if lease.enabled and owner == lease.frame then
                lease.nativeShown = false
                local ok, reason = Call(lease.hide, owner)
                if not ok or reason == false then ReportFailure(ok and "Native chat button hiding was declined." or reason) end
                return reason
            end
            return lease.hide(owner)
        end
        button.Show, button.Hide = lease.showGuard, lease.hideGuard
    elseif button.Show ~= lease.showGuard or button.Hide ~= lease.hideGuard then error(name .. " visibility has another owner.") end
    lease.enabled = true
    Must(lease.hide, button)
    if Enabled(button:IsShown()) then error(name .. " hiding was declined.") end
end
local function ReleaseButton(record, name)
    local lease = record.buttons[name]
    if not lease then return true end
    lease.enabled = false
    local ok, reason = true, nil
    if lease.frame.Show == lease.showGuard and lease.frame.Hide == lease.hideGuard and
        not Enabled(lease.frame:IsShown()) and lease.nativeShown then
        ok, reason = Call(lease.show, lease.frame)
        if ok and reason ~= false and not Enabled(lease.frame:IsShown()) then ok, reason = false, name .. " visibility restoration was declined." end
        if reason == false then ok, reason = false, name .. " visibility restoration was declined." end
    end
    if not ok then return false, tostring(reason) end
    local showOK, showReason = ReleaseSlot(lease.frame, "Show", lease.show, lease.showGuard)
    local hideOK, hideReason = ReleaseSlot(lease.frame, "Hide", lease.hide, lease.hideGuard)
    if ok and showOK and hideOK then record.buttons[name] = nil; return true end
    return false, tostring(not ok and reason or not showOK and showReason or hideReason)
end
local function NewRecord(frame, name, fontOnly)
    Require(frame, fontOnly and {"GetFont", "SetFont"} or {"GetFont", "SetFont", "GetScript", "SetScript"}, name)
    return {frame = frame, name = name, leases = {}, textures = {}, buttons = {}}
end
local function Attempt(callback, ...)
    local ran, ok, reason = Call(callback, unpack(arg))
    if not ran then return false, tostring(ok) end
    return ok, reason
end
local function HideSurface(surface)
    local ok, reason = Call(surface.Hide, surface)
    if not ok then return false, tostring(reason) end
    local inspected, shown = Call(surface.IsShown, surface)
    if not inspected then return false, tostring(shown) end
    if reason == false or Enabled(shown) then return false, "Chat surface hiding was declined." end
    return true
end
local function Disable(record)
    for _,lease in pairs(record.textures) do lease.enabled=false end
    for _,lease in pairs(record.buttons) do lease.enabled=false end
end
local function Release(record,retainedKey)
    local failure
    for key in pairs(record.leases) do
        if key~=retainedKey then
            local ok,reason=Attempt(ReleaseProperty,record,key);if not ok then failure=failure or reason end
        end
    end
    for name in pairs(record.textures) do local ok,reason=Attempt(ReleaseTexture,record,name);if not ok then failure=failure or reason end end
    for name in pairs(record.buttons) do local ok,reason=Attempt(ReleaseButton,record,name);if not ok then failure=failure or reason end end
    return failure==nil,failure
end
return {
    Global=Global,
    Enabled=Enabled,
    Call=Call,
    Equal=Equal,
    FontPath=FontPath,
    FontFlags=FontFlags,
    PropertyEqual=PropertyEqual,
    WriteFailure=WriteFailure,
    ReadFont=ReadFont,
    SetFont=SetFont,
    ReadTextColor=ReadTextColor,
    ReadShadowColor=ReadShadowColor,
    SetShadowColor=SetShadowColor,
    ReadShadowOffset=ReadShadowOffset,
    SetShadowOffset=SetShadowOffset,
    ReadFading=ReadFading,
    SetFading=SetFading,
    ReadTimeVisible=ReadTimeVisible,
    SetTimeVisible=SetTimeVisible,
    ReadFadeDuration=ReadFadeDuration,
    SetFadeDuration=SetFadeDuration,
    ReadSpacing=ReadSpacing,
    SetSpacing=SetSpacing,
    ReadWidth=ReadWidth,
    SetWidth=SetWidth,
    ReadHeight=ReadHeight,
    SetHeight=SetHeight,
    ReadHitRect=ReadHitRect,
    SetHitRect=SetHitRect,
    ReadWheel=ReadWheel,
    SetWheel=SetWheel,
    ReadArrows=ReadArrows,
    SetArrows=SetArrows,
    ReadPoints=ReadPoints,
    SetPoints=SetPoints,
    CopyPoints=CopyPoints,
    Require=Require,
    Must=Must,
    ReleaseProperty=ReleaseProperty,
    Property=Property,
    Shadow=Shadow,
    ReleaseSlot=ReleaseSlot,
    Texture=Texture,
    ReleaseTexture=ReleaseTexture,
    Button=Button,
    ReleaseButton=ReleaseButton,
    NewRecord=NewRecord,
    Attempt=Attempt,
    HideSurface=HideSurface,
    Disable=Disable,
    Release=Release
}
end
