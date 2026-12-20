-- Observes inventory More and draws the secure Disenchant row in the shared panel.
local DISENCHANT = 13262
local action, context, icon, label

local function KnowsDisenchant()
    return C_SpellBook.IsSpellKnown(DISENCHANT)
end

local _, addon = ...
local GetInventoryMenu = addon.GetInventoryMenu
local ItemGUID = addon.InventoryItemGUID
local MenuHasFocus = addon.InventoryMenuHasFocus

local function IsDisenchantableItem(current)
    if not current or not current.guid or addon.IsFavorite(current.guid) then return false end
    local info = C_Container.GetContainerItemInfo(current.bag, current.slot)
    if not info or ItemGUID(current.bag, current.slot) ~= current.guid then return false end
    -- The server decides exact item eligibility and required profession skill.
    local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(info.itemID)
    return info.quality and info.quality >= Enum.ItemQuality.Uncommon
        and info.quality <= Enum.ItemQuality.Epic
        and (classID == Enum.ItemClass.Weapon or classID == Enum.ItemClass.Armor)
end

local function CanDisenchant(current)
    if InCombatLockdown() or not KnowsDisenchant() or GetCursorInfo()
        or SpellIsTargeting() or not current or current.used
        or not IsDisenchantableItem(current) then return false end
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
    action = CreateFrame("Button", "ForeverTweaksDisenchant", addon.InventoryActionPanel,
        "SecureActionButtonTemplate,SecureHandlerStateTemplate")
    -- An outside mouse-down dismisses native menus. Act on that press before
    -- the next visual refresh hides this row, rather than waiting for release.
    action:RegisterForClicks("AnyDown")
    action:SetAttribute("useOnKeyDown", true)
    action:SetAttribute("spell", DISENCHANT)
    action:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    icon = action:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("LEFT", 2, 0)
    label = action:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", icon, "RIGHT", 5, 0)
    label:SetText(C_Spell.GetSpellName(DISENCHANT))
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
        if (gamepadClick or mouseClick) and CanDisenchant(context) then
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

function addon.RefreshDisenchant(menu)
    if not action then Initialize() end
    if menu and not KnowsDisenchant() then menu = nil end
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
    if context.used or not IsDisenchantableItem(context) then
        ClearAction()
        action:Hide()
        return
    end
    action.minWidth = label:GetStringWidth() + 47
    local atlas = InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(GAMEPAD_FACE_TOP)
    if atlas then icon:SetAtlas(atlas) end
    local enabled = CanDisenchant(context)
    action:SetAlpha(enabled and 1 or 0.4)
    action:Show()
    if enabled then
        action:SetAttribute("type", "spell")
        action:SetAttribute("target-bag", context.bag)
        action:SetAttribute("target-slot", context.slot)
        if MenuHasFocus(menu) then
            SecureHandlerExecute(action, [[self:SetBindingClick(true, "PAD4", "ForeverTweaksDisenchant", "Gamepad")]])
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
        "known=" .. tostring(KnowsDisenchant()),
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
        "eligible=" .. tostring(CanDisenchant(context) or false),
        "triangle=" .. tostring(GetBindingAction("PAD4", true)),
    }, "; ")
    if state == diagnosticState then return end
    diagnosticState = state
    if type(ForeverTweaksDiagnostics) ~= "table" then ForeverTweaksDiagnostics = {} end
    local records = ForeverTweaksDiagnostics.disenchantVisibility
    if type(records) ~= "table" then
        records = {}
        ForeverTweaksDiagnostics.disenchantVisibility = records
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
