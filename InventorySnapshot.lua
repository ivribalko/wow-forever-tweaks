local frame = CreateFrame("Frame")
local tooltipCache = {}

local function gearTooltip(link)
    if not link or not C_TooltipInfo or not C_TooltipInfo.GetHyperlink then return end
    if tooltipCache[link] then return tooltipCache[link] end

    local data = C_TooltipInfo.GetHyperlink(link)
    if not data or not data.lines then return end
    local lines = {}
    for _, line in ipairs(data.lines) do
        for _, key in ipairs({ "leftText", "rightText" }) do
            local text = line[key]
            if not (issecretvalue and issecretvalue(text)) and text and text ~= "" then
                lines[#lines + 1] = text
            end
        end
    end
    if #lines > 1 then
        tooltipCache[link] = lines
        return lines
    end
end

local function itemRecord(id, link, count)
    local item = { id = id, link = link, count = count }
    local _, _, _, equipLocation = C_Item.GetItemInfoInstant(link or id)
    if equipLocation and equipLocation ~= "" then
        item.tooltip = gearTooltip(link)
    end
    return item
end

local function readContainer(bag, shared)
    local size = C_Container.GetContainerNumSlots(bag)
    if not size or size == 0 then return end
    local items = {}
    for slot = 1, size do
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then
            local item = itemRecord(info.itemID, info.hyperlink, info.stackCount)
            local quest = not shared and C_Container.GetContainerItemQuestInfo(bag, slot)
            if quest and (quest.isQuestItem or quest.questID or quest.isActive) then
                item.quest = {
                    isQuestItem = quest.isQuestItem,
                    questID = quest.questID,
                    isActive = quest.isActive,
                }
            end
            items[slot] = item
        end
    end
    return items
end

local bankOpen = false

local function readBank(bankType, previous)
    if not C_Bank.CanViewBank(bankType) then return previous end
    local tabs = C_Bank.FetchPurchasedBankTabData(bankType)
    if not tabs or not next(tabs) then return previous end

    local snapshot = {}
    for _, tab in ipairs(tabs) do
        local items = readContainer(tab.ID, bankType == Enum.BankType.Account)
        if items then
            snapshot[tab.ID] = { updated = time(), items = items }
        elseif previous then
            -- A tab without readable slots may still be loading.
            snapshot[tab.ID] = previous[tab.ID]
        end
    end
    return snapshot
end

local function capture()
    local db = { bank = ForeverTweaksInventory and ForeverTweaksInventory.bank }
    db.class = select(2, UnitClass("player"))
    db.level = UnitLevel("player")

    local gear = {}
    for slot = INVSLOT_FIRST_EQUIPPED or 1, INVSLOT_LAST_EQUIPPED or 19 do
        local id = GetInventoryItemID("player", slot)
        if id then
            gear[slot] = itemRecord(id, GetInventoryItemLink("player", slot), GetInventoryItemCount("player", slot))
        end
    end
    local bags = {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS do
        bags[bag] = readContainer(bag)
    end
    if bags[0] then
        ForeverTweaksInventory = db
        db.updated = time()
        db.gear = gear
        db.bags = bags
    end
    if bankOpen then
        db.bank = readBank(Enum.BankType.Character, db.bank)
        ForeverTweaksAccountBank = readBank(Enum.BankType.Account, ForeverTweaksAccountBank)
    end
end

local function refresh()
    frame:SetScript("OnUpdate", nil)
    capture()
end

frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_ENTERING_WORLD" then
        self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
        self:RegisterEvent("BAG_UPDATE_DELAYED")
        self:RegisterEvent("PLAYER_LOGOUT")
        self:RegisterEvent("BANKFRAME_OPENED")
        self:RegisterEvent("BANKFRAME_CLOSED")
        self:RegisterEvent("BANK_TABS_CHANGED")
        self:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
        self:RegisterEvent("PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED")
    elseif event == "BANKFRAME_OPENED" then
        bankOpen = true
    elseif event == "BANKFRAME_CLOSED" then
        bankOpen = false
    elseif event == "PLAYER_LOGOUT" then
        refresh()
        return
    end
    if event == "PLAYER_ENTERING_WORLD" or event == "BANKFRAME_OPENED" then
        -- Retry once after item links have had time to load.
        C_Timer.After(2, function()
            tooltipCache = {}
            capture()
        end)
    end
    self:SetScript("OnUpdate", refresh)
end)
