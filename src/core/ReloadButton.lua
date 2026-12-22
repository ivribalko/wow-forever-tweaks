-- Compact shortcuts below the minimap share the day/night indicator's rim.
local function HideTooltip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

local row = CreateFrame("Frame", nil, Minimap)
row:SetPoint("TOP", Minimap, "BOTTOM", 0, -6)
row:SetHeight(24)
local rowWidth = 0

local function MinimapButton(name, atlas, icon, title, hint)
    local button = CreateFrame("Button", name, row)
    button:SetSize(24, 24)
    if rowWidth > 0 then rowWidth = rowWidth + 4 end
    button:SetPoint("LEFT", row, "LEFT", rowWidth, 0)
    rowWidth = rowWidth + button:GetWidth()
    row:SetWidth(rowWidth)
    button:SetFrameLevel(Minimap:GetFrameLevel() + 10)
    button:RegisterForClicks("LeftButtonUp")

    local function Rim(layer)
        local rim = button:CreateTexture(nil, layer)
        rim:SetAllPoints()
        rim:SetAtlas("UI-HUD-Minimap-Frame-Cycle", false)
        return rim
    end

    local function Symbol(layer, brightness)
        local texture = button:CreateTexture(nil, layer)
        texture:SetSize(16, 16)
        texture:SetPoint("CENTER")
        if atlas then
            texture:SetAtlas(atlas, false)
        else
            texture:SetTexture(icon)
            texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        texture:SetVertexColor(brightness, brightness, brightness)
        return texture
    end

    Rim("BACKGROUND")
    button:SetNormalTexture(Symbol("ARTWORK", 1))
    button:SetPushedTexture(Symbol("ARTWORK", 0.65))
    local highlight = Rim("HIGHLIGHT")
    highlight:SetAlpha(0.35)
    button:SetHighlightTexture(highlight, "ADD")
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(title)
        GameTooltip:AddLine(hint, 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", HideTooltip)
    button:SetScript("OnHide", HideTooltip)
    return button
end

local function ReloadInterface()
    if C_UI and C_UI.Reload then
        C_UI.Reload()
    else
        ReloadUI()
    end
end
local reload = MinimapButton("ForeverTweaksReloadButton", "UI-RefreshButton", nil,
    "Reload Interface", "Left-click or hold L1 + R1 + L2 + R2 together.")
reload:SetScript("OnClick", ReloadInterface)

local buffs = MinimapButton("ForeverTweaksTrackedBuffsButton", nil, "Interface\\Icons\\INV_Misc_PocketWatch_01",
    "Edit Tracked Buffs", "Open Advanced Cooldown Settings outside combat.")
buffs:SetScript("OnClick", function(self)
    HideTooltip(self)
    if InCombatLockdown() then
        UIErrorsFrame:AddMessage("Open Advanced Cooldown Settings outside combat.", 1, 0.2, 0.2)
        return
    end
    local settings = CooldownViewerSettings
    if not settings or not settings.ShowUIPanel or not settings.SetDisplayMode then
        UIErrorsFrame:AddMessage("Advanced Cooldown Settings are unavailable.", 1, 0.2, 0.2)
        return
    end
    -- OnShow selects spells by default, so switch tabs after opening the panel.
    if not settings:IsShown() then settings:ShowUIPanel() end
    if settings:IsShown() then settings:SetDisplayMode("auras") end
end)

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
