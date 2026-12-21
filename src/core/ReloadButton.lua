-- A compact minimap button that reloads the interface on a left click.
local button = CreateFrame("Button", "ForeverTweaksReloadButton", Minimap)
button:SetSize(24, 24)
button:SetPoint("TOP", Minimap, "BOTTOM", 14, -6)
button:SetFrameLevel(Minimap:GetFrameLevel() + 10)
button:RegisterForClicks("LeftButtonUp")
-- Use the day/night indicator's native rim around Blizzard's refresh symbol.
local border = button:CreateTexture(nil, "BACKGROUND")
border:SetAllPoints()
border:SetAtlas("UI-HUD-Minimap-Frame-Cycle", false)

local function CreateReloadTexture(layer, brightness)
    local texture = button:CreateTexture(nil, layer)
    texture:SetSize(16, 16)
    texture:SetPoint("CENTER")
    texture:SetAtlas("UI-RefreshButton", false)
    texture:SetVertexColor(brightness, brightness, brightness)
    return texture
end

button:SetNormalTexture(CreateReloadTexture("ARTWORK", 1))
button:SetPushedTexture(CreateReloadTexture("ARTWORK", 0.65))
local highlight = button:CreateTexture(nil, "HIGHLIGHT")
highlight:SetAllPoints()
highlight:SetAtlas("UI-HUD-Minimap-Frame-Cycle", false)
highlight:SetAlpha(0.35)
button:SetHighlightTexture(highlight, "ADD")
local function ReloadInterface()
    if C_UI and C_UI.Reload then
        C_UI.Reload()
    else
        ReloadUI()
    end
end
button:SetScript("OnClick", ReloadInterface)
button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Reload Interface")
    GameTooltip:AddLine("Left-click or hold L1 + R1 + L2 + R2 together.", 1, 1, 1)
    GameTooltip:Show()
end)
local function HideReloadTooltip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end
button:SetScript("OnLeave", HideReloadTooltip)
button:SetScript("OnHide", HideReloadTooltip)

local reloadButtons = {}
for _, binding in ipairs({ "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER" }) do
    local index = C_GamePad.ButtonBindingToIndex(binding)
    if not index then return end
    reloadButtons[binding] = index + 1
end

-- Reload requires a hardware event. Keep ordinary controller input flowing.
local listener = CreateFrame("Frame", nil, UIParent)
listener:EnableGamePadButton(true)
listener:SetPropagateKeyboardInput(true)
listener:SetScript("OnGamePadButtonDown", function(_, key)
    if not reloadButtons[key] then return end
    local state = C_GamePad.GetDeviceMappedState()
    if not state then return end
    for binding, index in pairs(reloadButtons) do
        if binding ~= key and not state.buttons[index] then return end
    end
    ReloadInterface()
end)
