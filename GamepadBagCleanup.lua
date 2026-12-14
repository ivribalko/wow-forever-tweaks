-- Adds an isolated R3 cleanup shortcut and visual hint to the inventory footer.
local driver = CreateFrame("Frame")
local owner, button, hint
local KEY = "PADRSTICK"
local CLICK = "CLICK ForeverTweaksBagCleanup:LeftButton"

local function GetFooter()
    local bags = ContainerFrameCombinedBags
    return bags and bags:IsShown() and bags.gamepadFooter
end

local function InventoryHasFocus(footer)
    if not footer or not footer.isShown or not footer.inputLegend
        or not footer.inputLegend:IsVisible() then return false end
    local manager = GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
    local stack = manager and manager.bindingSetStack
    local top = stack and stack[#stack]
    -- A popup, item menu, or Bind picker takes priority over bag cleanup.
    return top and footer.bindings and top.name == footer.bindings.name
        and not GetCurrentKeyBoardFocus()
        and not GamepadSharedUtility.IsSuspendFooterShown()
end

local function CanCleanUp(footer)
    return not InCombatLockdown() and InventoryHasFocus(footer) and not GetCursorInfo()
end

local function RefreshHint(legend, visible, enabled)
    local container = legend and legend.promptContainerFrame
    if not visible or not container or not container:IsVisible() then
        if hint then hint:Hide() end
        return
    end
    if not hint then
        hint = CreateFrame("Frame", nil, UIParent)
        hint:EnableMouse(false)
        hint:SetHeight(24)
        hint.Icon = hint:CreateTexture(nil, "ARTWORK")
        hint.Icon:SetSize(24, 24)
        hint.Icon:SetPoint("LEFT")
        local label = hint:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetPoint("LEFT", hint.Icon, "RIGHT", 5, 0)
        label:SetText(BAG_CLEANUP_BAGS or "Clean Up Bags")
        hint:SetWidth(label:GetStringWidth() + 29)
    end
    -- Copy coordinates only. Parenting to the prompt container or resizing
    -- its legend can run native layout callbacks from addon code.
    local left, bottom, width, height = container:GetRect()
    if not left or not bottom then hint:Hide(); return end
    local x, y = 10, -10
    for _, key in ipairs(legend.promptFramesAddOrder) do
        local prompt = legend.promptFrames[key]
        if prompt:IsShown() then
            local _, _, _, px, py = prompt:GetPoint(1)
            x, y = px + prompt:GetWidth() + 15, py
        end
    end
    if x + hint:GetWidth() + 10 > width then
        x, y = 10, y - 35
    end
    local top = bottom + height + y
    if top - hint:GetHeight() < bottom then
        top = bottom + height + hint:GetHeight() + 5
        x = 10
    end
    hint:SetScale(container:GetEffectiveScale() / UIParent:GetEffectiveScale())
    hint:SetFrameStrata(legend:GetFrameStrata())
    hint:SetFrameLevel(container:GetFrameLevel() + 5)
    hint:ClearAllPoints()
    hint:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left + x, top)
    local atlas = InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(GAMEPAD_STICK_RIGHT_PRESS)
    if atlas then hint.Icon:SetAtlas(atlas) end
    hint:SetAlpha(container:GetEffectiveAlpha() * (enabled and 1 or 0.4))
    hint:Show()
end

local function Refresh()
    if not owner and not InCombatLockdown() then
        owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
        owner:SetAttribute("_onstate-combat", [[
            if newstate == "combat" then self:ClearBindings() end
        ]])
        RegisterStateDriver(owner, "combat", "[combat] combat; peace")
        button = CreateFrame("Button", "ForeverTweaksBagCleanup", UIParent)
        button:EnableMouse(false)
        button:RegisterForClicks("AnyDown")
        button:SetScript("OnClick", function()
            if CanCleanUp(GetFooter()) then C_Container.SortBags() end
        end)
    end
    local footer = GetFooter()
    local focused = InventoryHasFocus(footer)
    local enabled = CanCleanUp(footer)
    local legend = footer and footer.inputLegend
    RefreshHint(legend, focused, enabled)
    if not owner or InCombatLockdown() then return end
    if enabled then
        if GetBindingAction(KEY, true) ~= CLICK then
            owner:Execute([[self:SetBindingClick(true, "PADRSTICK", "ForeverTweaksBagCleanup", "LeftButton")]])
        end
    else
        owner:Execute([[self:ClearBindings()]])
    end
end

driver:RegisterEvent("PLAYER_LOGIN")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:RegisterEvent("PLAYER_REGEN_DISABLED")
driver:SetScript("OnEvent", Refresh)
-- Reconcile native footer rebuilds before rendering instead of displaying a
-- partial panel until a timer expires. Keep native focus/layout callbacks untouched.
driver:SetScript("OnUpdate", function()
    if IsLoggedIn() then Refresh() end
end)
