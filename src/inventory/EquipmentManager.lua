local events = CreateFrame("Frame")
local pane
local owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
owner:SetAttribute("_onstate-combat", [[
    if newstate == "combat" then self:ClearBindings() end
]])
RegisterStateDriver(owner, "combat", "[combat] combat; peace")

local hint = CreateFrame("Frame", nil, UIParent, "InputIconTextureFrameTemplate")
hint:SetInputKey("PAD3")
hint:Hide()

local function RestoreLayout()
    if not pane:IsVisible() or InCombatLockdown() then return end

    -- Both input transitions replace the XML anchors with a single top-left
    -- anchor and a fixed height, leaving the list without a width.
    local list, bar = pane.ScrollBox, pane.ScrollBar
    if list:GetNumPoints() ~= 1 then return end
    local point, _, _, x, y = list:GetPoint(1)
    local transition = x == 4 and (y == -5 or y == -27)
    if point ~= "TOPLEFT" or (not transition and (list:GetWidth() or 0) > 0) then return end

    -- Restore the Forever character pane layout, including room for New Set.
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", pane, "TOPLEFT", 5, -8)
    list:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -20, 105)

    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", list, "TOPRIGHT", -5, -12)
    bar:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", 0, 0)
    -- Let the native size change schedule row creation and controller registration.
end

-- Square opens the character viewer on the left. Only use it on the
-- equipment side, including when there is no saved row to focus yet.
local function CanCreateSet()
    local footer = CharacterFrame.rightFooter
    local button = pane.NewSet
    return not InCombatLockdown() and pane:IsVisible() and button and button:IsVisible()
        and button:IsEnabled() and button:GetName() and InputUtil.IsGamepadUIEnabled()
        and footer and footer.isShown and SmartNavigation:GetActiveFrame() == CharacterFrame
        and not GamepadSharedUtility.IsSuspendFooterShown()
        and not (GearManagerPopupFrame and GearManagerPopupFrame:IsShown())
        and not GetCurrentKeyBoardFocus() and not GetCursorInfo()
        and not StaticPopup_IsAnyDialogShown() and not Menu.GetManager():GetOpenMenu()
end

local bound = false
local function ClearShortcut()
    if not bound then return end
    hint:Hide()
    if not InCombatLockdown() then
        owner:Execute("self:ClearBindings()")
    end
    bound = false
end

local function UpdatePane()
    -- Input transitions reset both sets of anchors even with the pane open.
    if pane.ScrollBox:GetNumPoints() == 1 then RestoreLayout() end
    if not CanCreateSet() then
        ClearShortcut()
        return
    end
    if not bound then
        local button = pane.NewSet
        owner:Execute(string.format("self:SetBindingClick(true, 'PAD3', %q, 'LeftButton')", button:GetName()))
        hint:ClearAllPoints()
        hint:SetPoint("LEFT", button, "LEFT", 2, 0)
        hint:SetFrameStrata(button:GetFrameStrata())
        hint:SetFrameLevel(button:GetFrameLevel() + 1)
        hint:Show()
        bound = true
    end
end

local function OnShow()
    -- Sidebar selection looks up the first visible row immediately after Show.
    RestoreLayout()
    events:SetScript("OnUpdate", UpdatePane)
end

local function OnHide()
    events:SetScript("OnUpdate", nil)
    ClearShortcut()
end

local function Attach()
    pane = PaperDollFrame and PaperDollFrame.EquipmentManagerPane
    if not pane or not pane.ScrollBox or not pane.ScrollBar then return end
    events:UnregisterEvent("ADDON_LOADED")
    pane:HookScript("OnShow", OnShow)
    pane:HookScript("OnHide", OnHide)
    if pane:IsVisible() then OnShow() end
end

events:SetScript("OnEvent", Attach)
events:RegisterEvent("ADDON_LOADED")
Attach()
