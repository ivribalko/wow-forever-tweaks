-- Route group finder shortcuts to native buttons outside combat.
local _, addon = ...
local owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
owner:SetAttribute("_onstate-combat", [[
    if newstate == "combat" then self:ClearBindings() end
]])
RegisterStateDriver(owner, "combat", "[combat] combat; peace")

local function CreateHint(key)
    local hint = CreateFrame("Frame", nil, UIParent, "InputIconTextureFrameTemplate")
    hint:SetInputKey(key)
    hint:SetFrameStrata("TOOLTIP")
    hint:Hide()
    return hint
end

local postHint, styleHint = CreateHint("PAD3"), CreateHint("PAD3")

-- The radio buttons are anonymous and pooled. Remember the native row only
-- for this menu instance, without invoking its responder from addon Lua.
local relaxedRow, relaxedDescription, relaxedMenu
Menu.ModifyMenu("MENU_LFG_FRAME_GROUP_PLAYSTYLE", function(dropdown, root)
    local view = LFGListingFrame and LFGListingFrame.ActivityView
    if not view or dropdown ~= view.PlayStyleDropdown then return end
    for _, option in root:EnumerateElementDescriptions() do
        if option:GetData() == Enum.LFGEntryGeneralPlaystyle.FunRelaxed then
            option:AddInitializer(function(row, description, menu)
                relaxedRow, relaxedDescription, relaxedMenu = row, description, menu
            end)
            break
        end
    end
end)

local proxy = CreateFrame("Button", "ForeverTweaksLFGRelaxed", UIParent, "SecureActionButtonTemplate")
proxy:RegisterForClicks("AnyUp")
proxy:SetAttribute("useOnKeyDown", false)
proxy:SetAttribute("type", "click")

local function HasGroupFinderFocus()
    local manager = GamepadMode and GamepadMode.FrameControlsManager
    local focus = manager and manager.isUIFocused and manager.focusedFrame
    while focus and focus ~= LFGParentFrame do
        focus = focus:GetParent()
    end
    return focus
end

local previousHint, nextHint = CreateHint("PADLSHOULDER"), CreateHint("PADRSHOULDER")
local sideTabs = { "ListingTab", "BrowsingTab", "WhoListingTab" }

local function VisibleTab(index)
    local tab = LFGParentFrame[sideTabs[index]]
    if tab and tab:IsVisible() then return tab, true end
    tab = LFGParentFrame["Tab" .. index]
    if tab and tab:IsVisible() then return tab, false end
end

local function CanSwitchTabs()
    return LFGParentFrame and LFGParentFrame:IsVisible() and C_GamePad.IsEnabled()
        and not InCombatLockdown() and not GetCurrentKeyBoardFocus() and not GetCursorInfo()
        and not StaticPopup_IsAnyDialogShown() and not Menu.GetManager():GetOpenMenu()
        and HasGroupFinderFocus() and not GamepadSharedUtility.IsSuspendFooterShown()
end

-- The side tabs are frames with mouse-up handlers. Use the same native
-- tab actions as LFGVanilla_ShowFrame without reopening the panel.
local switch = CreateFrame("Button", "ForeverTweaksLFGSwitchTab", UIParent)
switch:EnableMouse(false)
switch:RegisterForClicks("AnyDown")
switch:SetScript("OnClick", function(_, button)
    if not CanSwitchTabs() then return end
    local current = LFGParentFrame.selectedTab or 1
    local step = button == "LeftButton" and -1 or 1
    for offset = 1, #sideTabs - 1 do
        local index = (current - 1 + step * offset) % #sideTabs + 1
        local tab = VisibleTab(index)
        if tab and (not tab.IsEnabled or tab:IsEnabled()) then
            _G["LFGParentFrameTab" .. index .. "_OnClick"]()
            return
        end
    end
end)

local function TabHint(hint, tab, point, anchor, x, y)
    if hint.target ~= tab then
        hint.target = tab
        hint:ClearAllPoints()
        hint:SetPoint(point, tab, anchor, x, y)
    end
    addon.SyncOverlayAlpha(hint, LFGParentFrame, tab)
    hint:Show()
end

local function UpdateTabHints()
    local first, last, vertical
    if CanSwitchTabs() then
        for index = 1, #sideTabs do
            local tab, side = VisibleTab(index)
            if tab then
                first, last, vertical = first or tab, tab, side
            end
        end
    end
    if first == last then
        previousHint:Hide()
        nextHint:Hide()
        return false
    end
    if vertical then
        TabHint(previousHint, first, "BOTTOM", "TOP", 0, 2)
        TabHint(nextHint, last, "TOP", "BOTTOM", 0, -2)
    else
        TabHint(previousHint, first, "RIGHT", "LEFT", -2, 0)
        TabHint(nextHint, last, "LEFT", "RIGHT", 2, 0)
    end
    return true
end

local function Shortcut()
    if not LFGListingFrame or not LFGListingFrame:IsVisible() or InCombatLockdown()
        or not C_GamePad.IsEnabled() or GetCurrentKeyBoardFocus() or GetCursorInfo()
        or StaticPopup_IsAnyDialogShown() then return end

    local view = LFGListingFrame.ActivityView
    local dropdown = view.PlayStyleDropdown
    if dropdown and dropdown:IsMenuOpen() then
        if not view.generalPlaystyle and relaxedRow and relaxedMenu == Menu.GetManager():GetOpenMenu()
            and relaxedRow:IsVisible() and relaxedRow:IsEnabled()
            and relaxedRow.GetElementDescription and relaxedRow:GetElementDescription() == relaxedDescription then
            return relaxedRow, proxy:GetName()
        end
        return
    end

    local button = LFGListingFrame.PostButton
    if not button or not button:IsVisible()
        or button:GetText() ~= LFG_POST_GROUP_SOLO or Menu.GetManager():GetOpenMenu()
        or (GamepadSharedUtility and GamepadSharedUtility.IsSuspendFooterShown()) then return end

    if HasGroupFinderFocus() and button:IsEnabled() and (not dropdown or view.generalPlaystyle) then
        return button, button:GetName()
    end
end

-- Let the native UI open the menu and generate its responders. Only
-- forward the click if the pooled row still belongs to that open menu.
proxy:SetScript("PreClick", function(self)
    if InCombatLockdown() then return end
    local target = Shortcut()
    self:SetAttribute("clickbutton", target == relaxedRow and target or nil)
end)
proxy:SetScript("PostClick", function(self)
    if not InCombatLockdown() then self:SetAttribute("clickbutton", nil) end
end)

local function UpdateHint(hint, target, opacity)
    if not target then
        hint:Hide()
        return
    end
    if hint.target ~= target then
        hint.target = target
        hint:ClearAllPoints()
        if hint == postHint then
            hint:SetPoint("LEFT", target, "LEFT", 2, 0)
        else
            hint:SetPoint("RIGHT", target, "RIGHT", -2, 0)
        end
    end
    addon.SyncOverlayAlpha(hint, LFGListingFrame, target, opacity)
    hint:Show()
end

-- Keep List Self visible as the next step while Square selects a playstyle.
local function UpdateHints(active)
    local post = LFGListingFrame and LFGListingFrame.PostButton
    if not post or not post:IsVisible() or not C_GamePad.IsEnabled() then
        postHint:Hide()
        styleHint:Hide()
        return
    end
    UpdateHint(postHint, post:GetText() == LFG_POST_GROUP_SOLO and post, active == post and 1 or 0.55)
    UpdateHint(styleHint, active ~= post and active, 1)
end

local bound, tabsBound
owner:SetScript("OnUpdate", function()
    local button, name = Shortcut()
    UpdateHints(button)
    local tabs = UpdateTabHints()
    if InCombatLockdown() then
        bound, tabsBound = nil, false
        return
    end
    if bound ~= button or tabsBound ~= tabs then
        owner:Execute("self:ClearBindings()")
        bound, tabsBound = button, tabs
        if tabs then
            owner:Execute([[
                self:SetBindingClick(true, "PADLSHOULDER", "ForeverTweaksLFGSwitchTab", "LeftButton")
                self:SetBindingClick(true, "PADRSHOULDER", "ForeverTweaksLFGSwitchTab", "RightButton")
            ]])
        end
    end
    if button and GetBindingAction("PAD3", true) ~= "CLICK " .. name .. ":LeftButton" then
        owner:Execute(string.format("self:SetBindingClick(true, 'PAD3', %q, 'LeftButton')", name))
    end
end)
