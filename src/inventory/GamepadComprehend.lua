-- Observes inventory More and draws the secure Comprehend row in the shared panel.
-- Comprehension client-data reference: https://theforeverera.com/en/guides/professions/comprehension/
-- Training spell: https://www.wowhead.com/forever/spell=1296017/comprehend-scroll
local COMPREHEND = 1296017
-- Comprehend Scroll's training spell and four client ranks share a localized name.
local COMPREHEND_SPELLS = { 1296017, 1309973, 1309965, 1310029, 1310030 }
-- Only untranslated mage scrolls; ordinary and already-deciphered scrolls are excluded.
local SCROLLS = {
    [211780] = true, [211784] = true, [211785] = true, [211786] = true,
    [211787] = true, [211853] = true, [211854] = true, [211855] = true,
    [213543] = true, [213544] = true, [213545] = true, [213546] = true,
    [213547] = true, [281015] = true, [281016] = true, [281017] = true,
    [281018] = true,
}
local action, context, icon, label

local function KnowsComprehend()
    for _, spellID in ipairs(COMPREHEND_SPELLS) do
        if C_SpellBook.IsSpellKnown(spellID) then return true end
    end
    return false
end

local _, addon = ...
local GetInventoryMenu = addon.GetInventoryMenu
local ItemGUID = addon.InventoryItemGUID
local MenuHasFocus = addon.InventoryMenuHasFocus

local function IsComprehendableItem(current)
    if not current or not current.guid then return false end
    local info = C_Container.GetContainerItemInfo(current.bag, current.slot)
    if not info or ItemGUID(current.bag, current.slot) ~= current.guid then return false end
    -- The server validates the current Comprehension skill requirement.
    return SCROLLS[info.itemID] == true and not addon.IsFavorite(current.guid, info.itemID)
end

local function CanComprehend(current)
    if InCombatLockdown() or not KnowsComprehend() or GetCursorInfo()
        or SpellIsTargeting() or not current or current.used
        or not IsComprehendableItem(current) then return false end
    local info = C_Container.GetContainerItemInfo(current.bag, current.slot)
    return info and not info.isLocked
end

local function ClearAction()
    SecureHandlerExecute(action, [[self:ClearBindings()]])
    action:SetAttribute("type", nil)
    action:SetAttribute("target-bag", nil)
    action:SetAttribute("target-slot", nil)
end

local function Initialize()
    action = CreateFrame("Button", "ForeverTweaksComprehend", addon.InventoryActionPanel,
        "SecureActionButtonTemplate,SecureHandlerStateTemplate")
    -- An outside mouse-down dismisses native menus. Act on that press before
    -- the next visual refresh hides this row, rather than waiting for release.
    action:RegisterForClicks("AnyDown")
    action:SetAttribute("useOnKeyDown", true)
    action:SetAttribute("spell", C_Spell.GetSpellName(COMPREHEND))
    action:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    icon = action:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("LEFT", 2, 0)
    label = action:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", icon, "RIGHT", 5, 0)
    label:SetText("Comprehend")
    action:SetAttribute("_onstate-combat", [[
        if newstate == "combat" then
            self:ClearBindings()
            self:SetAttribute("type", nil)
            self:SetAttribute("target-bag", nil)
            self:SetAttribute("target-slot", nil)
            self:Hide()
        end
    ]])
    RegisterStateDriver(action, "combat", "[combat] combat; peace")
    action:SetScript("PreClick", function(self, button)
        self.activated = nil
        if InCombatLockdown() then return end
        local menu = GetInventoryMenu()
        local gamepadClick = button == "Gamepad" and context and menu == context.menu and MenuHasFocus(menu)
        -- A mouse-down may already have dismissed the native menu in this event.
        -- Accept only the still-visible row under the pointer, with no replacement
        -- menu, and revalidate the exact captured item before casting.
        local mouseClick = button == "LeftButton" and self:IsShown() and self:IsMouseOver()
            and context and (menu == context.menu or not Menu.GetManager():GetOpenMenu())
        if (gamepadClick or mouseClick) and CanComprehend(context) then
            self:SetAttribute("type", "spell")
            self:SetAttribute("target-bag", context.bag)
            self:SetAttribute("target-slot", context.slot)
            self.activated = context
        else
            ClearAction()
        end
    end)
    action:SetScript("PostClick", function(self)
        local activated = self.activated
        self.activated = nil
        if not activated then return end
        activated.used = true
        if not InCombatLockdown() then
            ClearAction()
            self:Hide()
        end
        -- Native dismissal and focus restoration stay entirely native. Triangle
        -- leaves More open; the user can close it with the normal Back action.
    end)
    action:Hide()
end

function addon.RefreshComprehend(menu)
    if not action then Initialize() end
    if menu and not KnowsComprehend() then menu = nil end
    if not menu then
        context = nil
        if action:IsShown() or action:GetAttribute("type") then ClearAction(); action:Hide() end
        return
    end
    local owner = menu:GetOwnerRegion()
    if not context or context.menu ~= menu or context.owner ~= owner then
        local bag, slot = owner:GetBagID(), owner:GetID()
        context = { menu = menu, owner = owner, bag = bag, slot = slot, guid = ItemGUID(bag, slot) }
    end
    if context.used or not IsComprehendableItem(context) then
        ClearAction()
        action:Hide()
        return
    end
    action.minWidth = label:GetStringWidth() + 47
    local atlas = InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(GAMEPAD_FACE_TOP)
    if atlas then icon:SetAtlas(atlas) end
    action:SetAttribute("spell", C_Spell.GetSpellName(COMPREHEND))
    local enabled = CanComprehend(context)
    action:SetAlpha(enabled and 1 or 0.4)
    action:Show()
    if enabled then
        action:SetAttribute("type", "spell")
        action:SetAttribute("target-bag", context.bag)
        action:SetAttribute("target-slot", context.slot)
        if MenuHasFocus(menu) then
            SecureHandlerExecute(action, [[self:SetBindingClick(true, "PAD4", "ForeverTweaksComprehend", "Gamepad")]])
        else
            SecureHandlerExecute(action, [[self:ClearBindings()]])
        end
    else
        ClearAction()
    end
    return action
end

--@alpha@
-- Keep only changing visibility gates; never save item identities or native tables.
local diagnosticElapsed, diagnosticState = 0, nil
local function CaptureVisibility()
    local menu = Menu and Menu.GetManager():GetOpenMenu()
    local owner = menu and menu:GetOwnerRegion()
    local bags = ContainerFrameCombinedBags
    local tags = Menu and Menu.GetOpenMenuTags() or {}
    local state = table.concat({
        "known=" .. tostring(KnowsComprehend()),
        "combat=" .. tostring(InCombatLockdown()),
        "bags=" .. tostring(bags and bags:IsShown() or false),
        "menu=" .. tostring(menu and menu:IsShown() or false),
        "tags=" .. table.concat(tags, ","),
        "ownerBagAPI=" .. tostring(owner and type(owner.GetBagID) == "function" or false),
        "inventoryOwner=" .. tostring(addon.IsInventoryButton(owner)),
        "detected=" .. tostring(GetInventoryMenu() ~= nil),
        "focused=" .. tostring(MenuHasFocus(menu) or false),
        "row=" .. tostring(action and action:IsShown() or false),
        "visible=" .. tostring(action and action:IsVisible() or false),
        "alpha=" .. tostring(action and action:GetEffectiveAlpha() or 0),
        "rowX=" .. tostring(action and action:GetLeft()),
        "rowY=" .. tostring(action and action:GetBottom()),
        "used=" .. tostring(context and context.used or false),
        "eligible=" .. tostring(CanComprehend(context) or false),
        "triangle=" .. tostring(GetBindingAction("PAD4", true)),
    }, "; ")
    if state == diagnosticState then return end
    diagnosticState = state
    if type(ForeverTweaksDiagnostics) ~= "table" then ForeverTweaksDiagnostics = {} end
    local records = ForeverTweaksDiagnostics.comprehendVisibility
    if type(records) ~= "table" then
        records = {}
        ForeverTweaksDiagnostics.comprehendVisibility = records
    end
    records[#records + 1] = { elapsed = GetTime(), state = state }
    while #records > 12 do table.remove(records, 1) end
end
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(self, elapsed)
    diagnosticElapsed = diagnosticElapsed + elapsed
    if IsLoggedIn() and diagnosticElapsed >= 0.2 then
        diagnosticElapsed = 0
        pcall(CaptureVisibility)
    end
end)
--@end-alpha@
