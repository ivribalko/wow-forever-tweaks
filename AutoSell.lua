-- Per-character item preferences shared by the More toggle and vendor visits.
local _, addon = ...
local driver = CreateFrame("Frame")
local row, icon, label, context, bound
local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS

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
        ForeverTweaksAutoSell[c.id] = nil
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
