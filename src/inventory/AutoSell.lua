-- Per-character item preferences shared by the More toggle and vendor visits.
local addonName, addon = ...
local driver = CreateFrame("Frame")
local row, icon, label, context, bound
local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS

local function Undecided(id)
    return not ForeverTweaksAutoSell or ForeverTweaksAutoSell[id] == nil
end

local function AuctionPrice(id)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not api or not api.GetAuctionPriceByItemID then return end
    local ok, price = pcall(api.GetAuctionPriceByItemID, addonName, id)
    if ok and type(price) == "number" and price > 0 then return price end
end

local function Marked(id, guid)
    local sales = ForeverTweaksAutoSell
    return sales and (sales[guid] == true or (sales[id] == true and not C_Item.IsEquippableItem(id)))
end

addon.IsAutoSellMarked = Marked

local function Sellable(bag, slot, info)
    if info.isLocked or info.hasNoValue then return false end
    local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
    -- Match the native bag quest border and quest-start exclamation mark.
    if quest and (quest.isQuestItem or quest.questID) then return false end
    local price = select(11, C_Item.GetItemInfo(info.hyperlink or info.itemID))
    return price and price > 0
end

local function PickupEligible(bag, slot, info)
    local name, link, _, _, _, _, _, _, _, _, vendor, class, _, _, _, _, reagent =
        C_Item.GetItemInfo(info.hyperlink or info.itemID)
    local eligible = class == Enum.ItemClass.Consumable or class == Enum.ItemClass.Reagent or reagent
    return eligible and not C_Item.IsEquippableItem(info.itemID) and class ~= Enum.ItemClass.Questitem and Sellable(bag, slot, info), name, link, vendor
end

local function Busy()
    return InCombatLockdown() or GetCursorInfo() or SpellIsTargeting()
end

-- Both the controller Sell prompt and mouse right-click use the native bag
-- action. Lock favorites before input arrives, without replacing that action.
local merchantOpen = false
local vendorLocks = {}
local refreshPending = false

local function ReleaseVendorLock(guid)
    vendorLocks[guid] = nil
    C_Item.UnlockItemByGUID(guid)
end

local function RefreshVendorLocks()
    if not merchantOpen then return end
    local keep = {}
    for bag = 0, lastBag do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and not info.hasNoValue then
                local guid = addon.InventoryItemGUID(bag, slot)
                if guid and addon.IsFavorite(guid, info.itemID) then
                    keep[guid] = true
                    -- Leave existing locks owned by the game or other addons alone.
                    if not info.isLocked then
                        C_Item.LockItemByGUID(guid)
                        vendorLocks[guid] = true
                    end
                end
            end
        end
    end
    for guid in pairs(vendorLocks) do
        if not keep[guid] then ReleaseVendorLock(guid) end
    end
    addon.RefreshInventoryMarks()
end

local function NextMark(c, info)
    if addon.IsFavorite(c.guid, c.id) then return false, false end
    if not Marked(c.id, c.guid) and Sellable(c.bag, c.slot, info) then return false, true end
    return true, false
end

local function ActionLabel(favorite, junk)
    return favorite and "Set as Favorite" or junk and "Set as Junk (Auto-Sell)" or "Remove Favorite"
end

local markIcon
local function UpdateLabel(c, info)
    local favorite, junk = NextMark(c, info)
    markIcon:SetShown(favorite or junk or false)
    if favorite or junk then
        markIcon:SetAtlas(favorite and addon.FavoriteAtlas or "bags-junkcoin")
        markIcon:SetDesaturated(not favorite)
    end
    label:ClearAllPoints()
    label:SetPoint("LEFT", (favorite or junk) and markIcon or icon, "RIGHT", 5, 0)
    label:SetText(ActionLabel(favorite, junk))
end

local function ItemContext(owner, menu)
    local bag, slot = owner:GetBagID(), owner:GetID()
    if not bag or bag < 0 or bag > lastBag or not slot or slot < 1 then return end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info or not info.itemID then return end
    local gear = C_Item.IsEquippableItem(info.itemID)
    local guid = addon.InventoryItemGUID(bag, slot)
    if not guid or (info.isLocked and not vendorLocks[guid]) then return end
    return { menu = menu, owner = owner, bag = bag, slot = slot, id = info.itemID, guid = guid, gear = gear }, info
end

local function CycleMark(c)
    local info = C_Container.GetContainerItemInfo(c.bag, c.slot)
    if not info or info.itemID ~= c.id or addon.InventoryItemGUID(c.bag, c.slot) ~= c.guid then return end
    if info.isLocked and not vendorLocks[c.guid] then return end
    local key = c.gear and c.guid or c.id
    local favorite, junk = NextMark(c, info)
    ForeverTweaksFavorites = ForeverTweaksFavorites or {}
    ForeverTweaksAutoSell = ForeverTweaksAutoSell or {}
    -- False preserves explicit opt-outs from automatic favorites and price decisions.
    ForeverTweaksFavorites[key] = favorite
    if c.gear then
        -- Equipping junk should promote it to a protected favorite.
        if junk then ForeverTweaksFavorites[key] = nil end
        ForeverTweaksAutoSell[key] = junk or nil
    else
        ForeverTweaksAutoSell[key] = junk or false
    end
    RefreshVendorLocks()
    return info
end

local function Toggle(self, button)
    local c = context
    if not c or Busy() or not self:IsVisible() then return end
    local menu = addon.GetInventoryMenu()
    if button == "Gamepad" then
        if menu ~= c.menu or not addon.InventoryMenuHasFocus(menu) then return end
    elseif button ~= "LeftButton" or not self:IsMouseOver()
        or (Menu.GetManager():GetOpenMenu() and menu ~= c.menu) then return end
    if menu and menu:GetOwnerRegion() ~= c.owner then return end
    local info = CycleMark(c)
    if info then UpdateLabel(c, info) end
end

local function Initialize()
    row = CreateFrame("Button", "ForeverTweaksAutoSellToggle", addon.InventoryActionPanel, "SecureHandlerStateTemplate")
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    icon = CreateFrame("Frame", nil, row, "InputIconTextureFrameTemplate")
    icon:SetInputKey(GAMEPAD_FACE_LEFT)
    icon:SetPoint("LEFT", 2, 0)
    label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    markIcon = row:CreateTexture(nil, "ARTWORK")
    markIcon:SetAtlas(addon.FavoriteAtlas)
    markIcon:SetSize(20, 20)
    markIcon:SetPoint("LEFT", icon, "RIGHT", 1, 0)
    row:RegisterForClicks("AnyDown")
    row:SetScript("OnClick", Toggle)
    row:SetAttribute("_onstate-combat", [[
        if newstate == "combat" then
            self:ClearBindings()
            self:Hide()
        end
    ]])
    RegisterStateDriver(row, "combat", "[combat] combat; peace")
    row:Hide()
end

local function Display(menu)
    if not menu or Busy() then return end
    local owner = menu:GetOwnerRegion()
    local info
    context, info = ItemContext(owner, menu)
    if not context then return end
    UpdateLabel(context, info)
    row.minWidth = label:GetStringWidth() + icon:GetWidth() + 27 + (markIcon:IsShown() and 21 or 0)
    row:Show()
    return true
end

-- The native bag footer suppresses More at merchants. Leave Triangle alone
-- on merchant stock, bag headers, repair targets and modal controls.
local vendorButton, vendorLabel, vendorContext, cleanupWidth
local function VendorTarget()
    if not merchantOpen or not MerchantFrame:IsVisible() or Busy() or InRepairMode()
        or GetCurrentKeyBoardFocus() or StaticPopup_IsAnyDialogShown() or Menu.GetManager():GetOpenMenu() then return end
    local bags = ContainerFrameCombinedBags
    local manager = GamepadMode and GamepadMode.FrameControlsManager
    if not bags or not manager or not manager.isUIFocused or manager.focusedFrame ~= bags then return end
    local footer = bags.gamepadFooter
    local legend = footer and footer.isShown and footer.inputLegend
    local container = legend and legend.promptContainerFrame
    if not container or not container:IsVisible() or GamepadSharedUtility.IsSuspendFooterShown() then return end
    local item = SmartNavigation:GetCurrentButton()
    if addon.IsInventoryButton(item) and item:IsVisible() then return item, container end
end

local function CreateVendorButton()
    vendorButton = CreateFrame("Button", "ForeverTweaksVendorMark", UIParent, "SecureHandlerStateTemplate")
    vendorButton:EnableMouse(false)
    vendorButton:SetFrameStrata("TOOLTIP")
    vendorButton:SetHeight(44)
    for layer, atlas in pairs({ BACKGROUND = "gamepad-footer-slot-bg", BORDER = "gamepad-footer-slot-frameneutral" }) do
        local texture = vendorButton:CreateTexture(nil, layer)
        texture:SetAtlas(atlas)
        texture:SetAllPoints()
    end
    local key = CreateFrame("Frame", nil, vendorButton, "InputIconTextureFrameTemplate")
    key:SetInputKey(GAMEPAD_FACE_TOP)
    key:SetPoint("LEFT", 10, 0)
    vendorLabel = vendorButton:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    vendorLabel:SetPoint("LEFT", key, "RIGHT", 5, 0)
    vendorLabel:SetText(BAG_CLEANUP_BAGS or "Clean Up Bags")
    cleanupWidth = vendorLabel:GetStringWidth() + 49
    vendorButton:RegisterForClicks("AnyDown")
    vendorButton:SetScript("OnClick", function()
        local c = vendorContext
        if c and VendorTarget() == c.owner and c.owner:GetBagID() == c.bag and c.owner:GetID() == c.slot then
            CycleMark(c)
        end
    end)
    vendorButton:SetAttribute("_onstate-combat", [[
        if newstate == "combat" then self:ClearBindings() self:Hide() end
    ]])
    RegisterStateDriver(vendorButton, "combat", "[combat] combat; peace")
end

local function RefreshVendorShortcut()
    local item, container = VendorTarget()
    local c, info
    if item then c, info = ItemContext(item) end
    local left, bottom, width, height
    if c then left, bottom, width, height = container:GetRect() end
    if not height then
        if vendorContext then
            SecureHandlerExecute(vendorButton, [[self:ClearBindings()]])
            vendorButton:Hide()
            vendorContext = nil
        end
        return
    end
    if not vendorButton then CreateVendorButton() end
    vendorLabel:SetText(ActionLabel(NextMark(c, info)))
    local scale = container:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local size = vendorLabel:GetStringWidth() + 49
    -- Leave room for the companion addon's independent bag cleanup prompt.
    local x, y = left + width + 4, bottom + height
    local screenWidth = UIParent:GetWidth() / scale
    local cleanupAbove = FullscreenMenusBagCleanup and x + cleanupWidth > screenWidth
    if FullscreenMenusBagCleanup then x = x + cleanupWidth + 4 end
    if x + size > screenWidth then
        x, y = math.max(0, left + width - size), y + 48
        if cleanupAbove and x < left + cleanupWidth + 4 then y = y + 48 end
    end
    vendorButton:SetScale(scale)
    vendorButton:SetWidth(size)
    vendorButton:ClearAllPoints()
    vendorButton:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    addon.SyncOverlayAlpha(vendorButton, ContainerFrameCombinedBags, container)
    vendorButton:Show()
    if not vendorContext then
        SecureHandlerExecute(vendorButton, [[self:SetBindingClick(true, "PAD4", "ForeverTweaksVendorMark", "Gamepad")]])
    end
    vendorContext = c
end

driver:SetScript("OnUpdate", function()
    if not IsLoggedIn() or InCombatLockdown() then bound, vendorContext = nil, nil; return end
    if merchantOpen or vendorContext then RefreshVendorShortcut() end
    local menu = addon.GetInventoryMenu()
    if menu and not menu:GetRect() then menu = nil end
    if not row then
        if not menu then return end
        Initialize()
    end
    local disenchant = addon.RefreshDisenchant(menu)
    local comprehend = addon.RefreshComprehend(menu)
    if not Display(menu) then
        context = nil
        row:Hide()
    end
    addon.LayoutInventoryActions(menu, disenchant or comprehend, context and row)
    local focused = context and addon.InventoryMenuHasFocus(menu)
    if focused and not bound then
        SecureHandlerExecute(row, [[self:SetBindingClick(true, "PAD3", "ForeverTweaksAutoSellToggle", "Gamepad")]])
        bound = true
    elseif bound and not focused then
        SecureHandlerExecute(row, [[self:ClearBindings()]])
        bound = nil
    end
end)

-- Snapshot once per visit so buybacks and newly acquired items stay in bags.
local visit
local function SellNext(queue)
    if visit ~= queue or Busy() or not MerchantFrame or not MerchantFrame:IsVisible() then return end
    while #queue > 0 do
        local item = table.remove(queue)
        local info = C_Container.GetContainerItemInfo(item.bag, item.slot)
        if info and info.itemID == item.id and Marked(item.id, item.guid)
            and addon.InventoryItemGUID(item.bag, item.slot) == item.guid
            and not addon.IsFavorite(item.guid, item.id)
            and Sellable(item.bag, item.slot, info) then
            C_Container.UseContainerItem(item.bag, item.slot)
            if #queue > 0 then C_Timer.After(0.2, function() SellNext(queue) end) end
            return
        end
    end
end

driver:RegisterEvent("MERCHANT_SHOW")
driver:RegisterEvent("MERCHANT_CLOSED")
driver:RegisterEvent("PLAYER_LEAVING_WORLD")
driver:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_CLOSED" or event == "PLAYER_LEAVING_WORLD" then
        merchantOpen = false
        visit = nil
        driver:UnregisterEvent("BAG_UPDATE_DELAYED")
        driver:UnregisterEvent("ITEM_UNLOCKED")
        for guid in pairs(vendorLocks) do ReleaseVendorLock(guid) end
        return
    end
    if event == "MERCHANT_SHOW" then
        merchantOpen = true
        driver:RegisterEvent("BAG_UPDATE_DELAYED")
        driver:RegisterEvent("ITEM_UNLOCKED")
    end
    if event == "ITEM_UNLOCKED" then
        -- Unlock events are synchronous and can arrive in batches during sorting.
        if not refreshPending then
            refreshPending = true
            C_Timer.After(0, function()
                refreshPending = false
                RefreshVendorLocks()
            end)
        end
        return
    end
    RefreshVendorLocks()
    if event ~= "MERCHANT_SHOW" then return end
    if visit or Busy() or not ForeverTweaksAutoSell or not next(ForeverTweaksAutoSell) then return end
    local queue = {}
    visit = queue
    for bag = 0, lastBag do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info then
                local guid = addon.InventoryItemGUID(bag, slot)
                if guid and Marked(info.itemID, guid) then
                    queue[#queue + 1] = { bag = bag, slot = slot, id = info.itemID, guid = guid }
                end
            end
        end
    end
    if #queue > 0 then C_Timer.After(0.1, function() SellNext(queue) end) end
end)

local expensiveItemPrice = 10000 -- 1 gold per item, in copper

local function SavePriceDecision(id, link, vendor, auction)
    local sell = vendor < expensiveItemPrice and auction < expensiveItemPrice
        and (auction - vendor) * 5 <= vendor
    ForeverTweaksAutoSell = ForeverTweaksAutoSell or {}
    ForeverTweaksAutoSell[id] = sell
    if sell then
        local loot = ChatTypeInfo.LOOT
        DEFAULT_CHAT_FRAME:AddMessage("Marked for auto-sell: " .. link .. ".", loot.r, loot.g, loot.b)
    end
end

local function CheckPickup(bag, slot, id, attempt)
    if not Undecided(id) then return end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info or info.itemID ~= id then return end
    local eligible, name, link, vendor = PickupEligible(bag, slot, info)
    if not name or info.isLocked then
        attempt = (attempt or 0) + 1
        if attempt <= 5 then
            C_Timer.After(0.4, function() CheckPickup(bag, slot, id, attempt) end)
        end
        return
    end
    if not eligible then return end
    local auction = AuctionPrice(id)
    if not auction then return end
    SavePriceDecision(id, link or name, vendor, auction)
end

-- Compare bag totals so sorting and splitting stacks do not count as pickups.
local counts
local function ScanPickups(_, event)
    if event == "PLAYER_LEAVING_WORLD" then counts = nil; return end
    if event == "BAG_UPDATE_DELAYED" and (not counts or GetCursorInfo() == "item") then return end
    local previous = counts
    counts = {}
    local check = previous and event == "BAG_UPDATE_DELAYED" and not visit
        and not (BankFrame and BankFrame:IsShown())
    for bag = 0, lastBag do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            if id then
                local before = counts[id] or 0
                counts[id] = before + info.stackCount
                if check and Undecided(id) and before <= (previous[id] or 0)
                    and counts[id] > (previous[id] or 0) then
                    CheckPickup(bag, slot, id)
                end
            end
        end
    end
end

local pickups = CreateFrame("Frame")
pickups:RegisterEvent("PLAYER_ENTERING_WORLD")
pickups:RegisterEvent("PLAYER_LEAVING_WORLD")
pickups:RegisterEvent("BAG_UPDATE_DELAYED")
pickups:SetScript("OnEvent", ScanPickups)
