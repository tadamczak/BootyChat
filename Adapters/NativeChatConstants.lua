local fonts = {friz = "Fonts\\FRIZQT__.TTF", arial = "Fonts\\ARIALN.TTF",
    morpheus = "Fonts\\MORPHEUS.TTF", skurri = "Fonts\\SKURRI.TTF"}
local textureNames = {"Background", "ResizeTopLeftTexture", "ResizeTopRightTexture",
    "ResizeBottomLeftTexture", "ResizeBottomRightTexture", "ResizeTopTexture",
    "ResizeBottomTexture", "ResizeLeftTexture", "ResizeRightTexture"}
local standardBorders = {
    dialog = {bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16, insets = {left = 5, right = 5, top = 5, bottom = 5}},
    tooltip = {bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 8, edgeSize = 8, insets = {left = 2, right = 2, top = 2, bottom = 2}},
    none = {bgFile = "Interface\\Buttons\\WHITE8X8", tile = true, tileSize = 8},
}
local tabTextureNames = {"Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled", "HighlightTexture"}
local tabBackgrounds={
    color={bgFile="Interface\\Buttons\\WHITE8X8",tile=true,tileSize=16},
    dialog={bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",tile=true,tileSize=16},
    tooltip={bgFile="Interface\\Tooltips\\UI-Tooltip-Background",tile=true,tileSize=16},
}

BootyChat.Adapters.NativeChatConstants={fonts=fonts,textureNames=textureNames,standardBorders=standardBorders,tabTextureNames=tabTextureNames,tabBackgrounds=tabBackgrounds}
