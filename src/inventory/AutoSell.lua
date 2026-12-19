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

local function Marked(id)
    return ForeverTweaksAutoSell and ForeverTweaksAutoSell[id] == true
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
    return eligible and class ~= Enum.ItemClass.Questitem and Sellable(bag, slot, info), name, link, vendor
end

local function Busy()
    return InCombatLockdown() or GetCursorInfo() or SpellIsTargeting()
end

local favoriteStar
local function UpdateLabel(id)
    favoriteStar:SetShown(context.gear)
    label:ClearAllPoints()
    label:SetPoint("LEFT", context.gear and favoriteStar or icon, "RIGHT", context.gear and 1 or 5, 0)
    if context.gear then
        local active = addon.IsFavorite(context.guid)
        favoriteStar:SetDesaturated(not active)
        local shade = active and 1 or 0.7
        favoriteStar:SetVertexColor(shade, shade, shade)
        label:SetText("Favorite")
        return
    end
    label:SetText(Marked(id) and "Always Auto-Sell: |cff40ff40On|r" or "Always Auto-Sell: Off")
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
    local info = C_Container.GetContainerItemInfo(c.bag, c.slot)
    if not info or info.itemID ~= c.id or addon.InventoryItemGUID(c.bag, c.slot) ~= c.guid then return end
    if c.gear then
        if info.isLocked then return end
        addon.ToggleFavorite(c.guid)
    elseif Marked(c.id) then
        ForeverTweaksAutoSell[c.id] = false
    elseif Sellable(c.bag, c.slot, info) then
        ForeverTweaksAutoSell = ForeverTweaksAutoSell or {}
        ForeverTweaksAutoSell[c.id] = true
    end
    UpdateLabel(c.id)
end

local function Initialize()
    row = CreateFrame("Button", "ForeverTweaksAutoSellToggle", addon.InventoryActionPanel, "SecureHandlerStateTemplate")
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("LEFT", 2, 0)
    label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    favoriteStar = row:CreateTexture(nil, "ARTWORK")
    favoriteStar:SetAtlas(addon.FavoriteAtlas)
    favoriteStar:SetSize(20, 20)
    favoriteStar:SetPoint("LEFT", icon, "RIGHT", 1, 0)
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
    local bag, slot = owner:GetBagID(), owner:GetID()
    if bag < 0 or bag > lastBag then return end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info or not info.itemID or info.isLocked then return end
    local gear = C_Item.IsEquippableItem(info.itemID)
    if not gear and not Marked(info.itemID) and not Sellable(bag, slot, info) then return end
    local guid = addon.InventoryItemGUID(bag, slot)
    if not guid then return end
    context = { menu = menu, owner = owner, bag = bag, slot = slot, id = info.itemID, guid = guid, gear = gear }
    UpdateLabel(info.itemID)
    local atlas = InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(GAMEPAD_FACE_TOP)
    if atlas then icon:SetAtlas(atlas) end
    row.minWidth = label:GetStringWidth() + 47 + (gear and 17 or 0)
    row:Show()
    return true
end

driver:SetScript("OnUpdate", function()
    if not IsLoggedIn() or InCombatLockdown() then bound = nil; return end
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
        SecureHandlerExecute(row, [[self:SetBindingClick(true, "PAD4", "ForeverTweaksAutoSellToggle", "Gamepad")]])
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
        if info and info.itemID == item.id and Marked(item.id)
            and addon.InventoryItemGUID(item.bag, item.slot) == item.guid
            and not addon.IsFavorite(item.guid)
            and Sellable(item.bag, item.slot, info) then
            C_Container.UseContainerItem(item.bag, item.slot)
            if #queue > 0 then C_Timer.After(0.2, function() SellNext(queue) end) end
            return
        end
    end
end

driver:RegisterEvent("MERCHANT_SHOW")
driver:RegisterEvent("MERCHANT_CLOSED")
driver:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_CLOSED" then visit = nil; return end
    if visit or Busy() or not ForeverTweaksAutoSell or not next(ForeverTweaksAutoSell) then return end
    local queue = {}
    visit = queue
    for bag = 0, lastBag do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and Marked(info.itemID) then
                local guid = addon.InventoryItemGUID(bag, slot)
                if guid then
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
