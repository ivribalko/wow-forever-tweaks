-- Keep trade controls separate from native panel layout and navigation.
local driver = CreateFrame("Frame")
local owner, hint, bound
local click = "CLICK ForeverTweaksTrade:LeftButton"

local function Active()
    if not TradeFrame or not TradeFrame:IsVisible() or not TradeFrameTradeButton:IsVisible()
        or not InputUtil.IsGamepadUIEnabled() or InCombatLockdown()
        or GetCurrentKeyBoardFocus() or GetCursorInfo() or SpellIsTargeting()
        or GamepadSharedUtility.IsSuspendFooterShown() then return false end

    for i = 1, STATICPOPUP_NUMDIALOGS or 4 do
        local popup = _G["StaticPopup" .. i]
        if popup and popup:IsVisible() then return false end
    end

    -- Trade opens the combined bags. Only their normal footer may share focus.
    local bags = ContainerFrameCombinedBags
    local footer = bags and bags.gamepadFooter
    local manager = GamepadSharedUtility.InputBindingManager
    local stack = manager and manager.bindingSetStack
    local top = stack and stack[#stack]
    if footer and footer.isShown and footer.inputLegend and footer.inputLegend:IsVisible() then
        return top and footer.bindings and top.name == footer.bindings.name
    end
    local focus = GamepadMode and GamepadMode.FrameControlsManager
    return focus and focus.isUIFocused and focus.focusedFrame == TradeFrame
end

local function CanAccept()
    return TradeFrame.acceptState ~= 1 and TradeFrameTradeButton:IsEnabled()
end

local function Initialize()
    owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    owner:SetAttribute("_onstate-combat", [[
        if newstate == "combat" then self:ClearBindings() end
    ]])
    RegisterStateDriver(owner, "combat", "[combat] combat; peace")
    local action = CreateFrame("Button", "ForeverTweaksTrade", UIParent)
    action:EnableMouse(false)
    action:RegisterForClicks("LeftButtonDown")
    action:SetScript("OnClick", function()
        if bound and Active() and CanAccept() then
            TradeFrameTradeButton:Click("LeftButton")
        end
    end)

    hint = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    hint:SetFrameStrata("DIALOG")
    hint:SetPoint("TOP", TradeFrame, "BOTTOM", 0, -4)
    hint:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    hint:SetBackdropColor(0, 0, 0, 0.85)
    hint.icon = hint:CreateTexture(nil, "ARTWORK")
    hint.icon:SetSize(24, 24)
    hint.icon:SetPoint("LEFT", 10, 0)
    local label = hint:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", hint.icon, "RIGHT", 5, 0)
    label:SetText(TRADE)
    hint:SetSize(label:GetStringWidth() + 49, 36)
end

local function Refresh()
    local active = Active()
    if active and not owner then Initialize() end
    if active and CanAccept() then
        if GetBindingAction("PAD3", true) ~= click then
            owner:Execute([[self:SetBindingClick(true, "PAD3", "ForeverTweaksTrade", "LeftButton")]])
        end
        bound = GetBindingAction("PAD3", true) == click
    elseif bound then
        if not InCombatLockdown() then owner:Execute([[self:ClearBindings()]]) end
        bound = false
    end
    if active then
        local atlas = InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(GAMEPAD_FACE_LEFT)
        if atlas and hint.icon:GetAtlas() ~= atlas then hint.icon:SetAtlas(atlas) end
        hint:SetAlpha(bound and 1 or 0.45)
        hint:Show()
    elseif hint then
        hint:Hide()
    end
end

driver:SetScript("OnUpdate", Refresh)
