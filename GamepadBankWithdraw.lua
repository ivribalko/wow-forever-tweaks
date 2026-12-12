-- Withdraw the controller-selected bank stack using the native right-click action.
local driver = CreateFrame("Frame")
local owner, hint
local bag, slot, itemID
local click = "CLICK ForeverTweaksBankWithdraw:LeftButton"

local function Selection()
    if not BankFrame or not BankFrame:IsVisible() or InCombatLockdown() then return end
    local manager = GamepadMode and GamepadMode.FrameControlsManager
    local panel = BankFrame.BankPanel
    if not panel or not manager or not manager.isUIFocused or not SmartNavigation
        or (manager.focusedFrame ~= BankFrame and manager.focusedFrame ~= panel)
        or GamepadSharedUtility.IsSuspendFooterShown() or GetCurrentKeyBoardFocus()
        or GetCursorInfo() or SpellIsTargeting() then return end

    local button = SmartNavigation:GetCurrentButton()
    if not button or button:GetParent() ~= panel or not button:IsVisible()
        or not button.GetBankTabID or not button.GetContainerSlotID then return end
    local bankType = button:GetBankType()
    if bankType ~= BankFrame:GetActiveBankType() or not C_Bank.CanUseBank(bankType) then return end
    local tab, index = button:GetBankTabID(), button:GetContainerSlotID()
    if not tab or not index then return end
    local info = C_Container.GetContainerItemInfo(tab, index)
    if info and info.itemID and not info.isLocked then return tab, index, info.itemID end
end

local function Initialize()
    owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    owner:SetAttribute("_onstate-combat", [[
        if newstate == "combat" then self:ClearBindings() end
    ]])
    RegisterStateDriver(owner, "combat", "[combat] combat; peace")
    local action = CreateFrame("Button", "ForeverTweaksBankWithdraw", UIParent)
    action:EnableMouse(false)
    action:RegisterForClicks("AnyDown")
    action:SetScript("OnClick", function()
        local tab, index, id = Selection()
        if tab and tab == bag and index == slot and id == itemID then
            C_Container.UseContainerItem(tab, index)
        end
    end)

    hint = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    hint:SetFrameStrata("DIALOG")
    hint:SetPoint("TOP", BankFrame, "BOTTOM", 0, -4)
    hint:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
    hint:SetBackdropColor(0, 0, 0, 0.85)
    hint.icon = hint:CreateTexture(nil, "ARTWORK")
    hint.icon:SetSize(24, 24)
    hint.icon:SetPoint("LEFT", 6, 0)
    local label = hint:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", hint.icon, "RIGHT", 5, 0)
    label:SetText("Move to Inventory")
    hint:SetSize(label:GetStringWidth() + 43, 32)
end

local function Refresh()
    local tab, index, id = Selection()
    if not tab then
        if bag then
            if not InCombatLockdown() then owner:Execute([[self:ClearBindings()]]) end
            hint:Hide()
            bag, slot, itemID = nil, nil, nil
        end
        return
    end
    if not owner then Initialize() end
    bag, slot, itemID = tab, index, id
    if GetBindingAction("PAD3", true) ~= click then
        owner:Execute([[self:SetBindingClick(true, "PAD3", "ForeverTweaksBankWithdraw", "LeftButton")]])
    end
    local atlas = InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(GAMEPAD_FACE_LEFT)
    if atlas and hint.icon:GetAtlas() ~= atlas then hint.icon:SetAtlas(atlas) end
    hint:SetShown(GetBindingAction("PAD3", true) == click)
end

-- Observe navigation without hooking native focus or changing bank item buttons.
driver:SetScript("OnUpdate", Refresh)
