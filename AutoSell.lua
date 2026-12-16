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

local function Sellable(bag, slot, info)
    if info.isLocked or info.hasNoValue then return false end
    local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
    if quest and (quest.isQuestItem or quest.questID or quest.isActive) then return false end
    local price, class = select(11, C_Item.GetItemInfo(info.hyperlink or info.itemID))
    return price and price > 0 and class ~= Enum.ItemClass.Questitem
end

local function Busy()
    return InCombatLockdown() or GetCursorInfo() or SpellIsTargeting()
end

local function UpdateLabel(id)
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
    if Marked(c.id) then
        ForeverTweaksAutoSell[c.id] = false
    elseif Sellable(c.bag, c.slot, info) then
        ForeverTweaksAutoSell = ForeverTweaksAutoSell or {}
        ForeverTweaksAutoSell[c.id] = true
    end
    UpdateLabel(c.id)
end

local function Initialize()
    row = CreateFrame("Button", "ForeverTweaksAutoSellToggle", UIParent, "SecureHandlerStateTemplate,BackdropTemplate")
    row:SetFrameStrata("TOOLTIP")
    row:SetHeight(32)
    row:SetClampedToScreen(true)
    row:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    row:SetBackdropColor(0, 0, 0, 0.95)
    row:SetBackdropBorderColor(1, 0.82, 0)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("LEFT", 6, 0)
    label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", icon, "RIGHT", 5, 0)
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
    if not info or not info.itemID or not (Marked(info.itemID) or Sellable(bag, slot, info)) then return end
    local guid = addon.InventoryItemGUID(bag, slot)
    local left, bottom, width, height = menu:GetRect()
    if not guid or not left or not bottom or not width or not height then return end
    context = { menu = menu, owner = owner, bag = bag, slot = slot, id = info.itemID, guid = guid }
    UpdateLabel(info.itemID)
    local atlas = InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(GAMEPAD_FACE_TOP)
    if atlas then icon:SetAtlas(atlas) end
    local scale = menu:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local extra = (ForeverTweaksDisenchant and ForeverTweaksDisenchant:IsShown()
        or ForeverTweaksComprehend and ForeverTweaksComprehend:IsShown()) and 36 or 0
    local y = (bottom + height) * scale + 4 + extra
    if y + 32 > UIParent:GetHeight() then y = bottom * scale - 36 end
    row:SetWidth(math.max(width * scale, label:GetStringWidth() + 47))
    row:ClearAllPoints()
    row:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, y)
    row:SetFrameLevel(math.max(10000, menu:GetFrameLevel() + 30))
    row:Show()
    return true
end

driver:SetScript("OnUpdate", function()
    if not IsLoggedIn() or InCombatLockdown() then bound = nil; return end
    local menu = addon.GetInventoryMenu()
    if not row then
        if not menu then return end
        Initialize()
    end
    if not Display(menu) then
        context = nil
        row:Hide()
    end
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

local function SavePriceDecision(id, link, vendor, auction)
    local sell = (auction - vendor) * 5 <= vendor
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
    local name, link, _, _, _, _, _, _, _, _, vendor, class, _, _, _, _, reagent =
        C_Item.GetItemInfo(info.hyperlink or id)
    if not name or info.isLocked then
        attempt = (attempt or 0) + 1
        if attempt <= 5 then
            C_Timer.After(0.4, function() CheckPickup(bag, slot, id, attempt) end)
        end
        return
    end
    if class ~= Enum.ItemClass.Consumable and class ~= Enum.ItemClass.Reagent and not reagent then return end
    if not Sellable(bag, slot, info) then return end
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
