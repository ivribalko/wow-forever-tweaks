-- Route group finder shortcuts to native buttons outside combat.
local _, addon = ...
local owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
owner:SetAttribute("_onstate-combat", [[
    if newstate == "combat" then self:ClearBindings() end
]])
RegisterStateDriver(owner, "combat", "[combat] combat; peace")

local function CreateHint()
    local hint = CreateFrame("Frame", nil, UIParent)
    hint:SetSize(18, 18)
    hint:SetFrameStrata("TOOLTIP")
    hint:Hide()
    hint.icon = hint:CreateTexture(nil, "ARTWORK")
    hint.icon:SetAllPoints()
    return hint
end

local postHint, styleHint = CreateHint(), CreateHint()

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

    local manager = GamepadMode and GamepadMode.FrameControlsManager
    local focus = manager and manager.isUIFocused and manager.focusedFrame
    while focus and focus ~= LFGParentFrame do
        focus = focus:GetParent()
    end
    if focus and button:IsEnabled() and (not dropdown or view.generalPlaystyle) then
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

local function UpdateHint(hint, target, atlas, opacity)
    if not target or not atlas then
        hint:Hide()
        return
    end
    if hint.target ~= target then
        hint.target = target
        hint:ClearAllPoints()
        if hint == postHint then
            hint:SetPoint("LEFT", target, "LEFT", 5, 0)
        else
            hint:SetPoint("RIGHT", target, "RIGHT", -5, 0)
        end
    end
    if atlas ~= hint.atlas then
        hint.icon:SetAtlas(atlas)
        hint.atlas = atlas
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
    local atlas = InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture("PAD3")
    UpdateHint(postHint, post:GetText() == LFG_POST_GROUP_SOLO and post, atlas, active == post and 1 or 0.55)
    UpdateHint(styleHint, active ~= post and active, atlas, 1)
end

local bound
owner:SetScript("OnUpdate", function()
    local button, name = Shortcut()
    UpdateHints(button)
    if bound ~= button then
        if InCombatLockdown() then return end
        owner:Execute("self:ClearBindings()")
        bound = button
    end
    if button and GetBindingAction("PAD3", true) ~= "CLICK " .. name .. ":LeftButton" then
        owner:Execute(string.format("self:SetBindingClick(true, 'PAD3', %q, 'LeftButton')", name))
    end
end)
