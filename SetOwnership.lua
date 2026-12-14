-- Match gear IDs and localized set rows against equipment, bags, and last-seen bank tabs.
local inventory, accountBank
local owned, copies = {}, {}

local function indexItems(items)
    for _, item in pairs(items or {}) do
        if item.id then copies[item.id] = (copies[item.id] or 0) + 1 end
        local name = item.link and item.link:match("|h%[(.-)%]|h")
        name = name or (item.tooltip and item.tooltip[1])
        if name then owned[name] = true end
    end
end

local function indexBank(bank)
    for _, tab in pairs(bank or {}) do indexItems(tab.items) end
end

local function refreshOwnership()
    if inventory == ForeverTweaksInventory and accountBank == ForeverTweaksAccountBank then return end
    inventory, accountBank = ForeverTweaksInventory, ForeverTweaksAccountBank
    wipe(owned)
    wipe(copies)
    if inventory then
        indexItems(inventory.gear)
        for _, bag in pairs(inventory.bags or {}) do indexItems(bag) end
        indexBank(inventory.bank)
    end
    indexBank(accountBank)
end

local observer = CreateFrame("Frame")
local active, marks = {}, {}
observer:Hide()

local function readableText(value)
    if issecretvalue and issecretvalue(value) then return end
    if type(value) == "string" then return strtrim(value) end
end

-- Offers are outside the inventory. For ambiguous sources, avoid counting the item itself.
local offers = {
    GetLootItem = true, GetLootRollItem = true, GetWorldLootObject = true,
    GetQuestItem = true, GetQuestLogItem = true, GetMerchantItem = true,
    GetBuybackItem = true, GetInboxItem = true, GetTradeTargetItem = true,
    GetItemKey = true, GetRecipeResultItem = true,
}

local function gearTitle(tooltip, prefix, data)
    local id = data.id
    if (issecretvalue and issecretvalue(id)) or type(id) ~= "number" then return end
    local line = data.lines and data.lines[1]
    if not line or not line.lineIndex or not readableText(line.leftText) then return end
    local _, _, _, slot, _, class = C_Item.GetItemInfoInstant(id)
    if not slot or slot == "" or (class ~= Enum.ItemClass.Armor and class ~= Enum.ItemClass.Weapon) then return end
    local info = tooltip.GetPrimaryTooltipInfo and tooltip:GetPrimaryTooltipInfo()
    local required = info and offers[info.getterName] and 1 or 2
    return _G[prefix .. "TextLeft" .. line.lineIndex], id, required
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
    if tooltip:IsForbidden() or not tooltip.GetPrimaryTooltipData then return end
    local prefix = tooltip:GetName()
    if not prefix or tooltip:GetPrimaryTooltipData() ~= data then return end
    active[tooltip] = nil
    local title, id, required = gearTitle(tooltip, prefix, data)
    if title then
        active[tooltip] = { data = data, rows = {}, title = title, id = id, required = required }
    end
    -- Only match set names directly following an equipped/total heading.
    local remaining = 0
    for _, line in ipairs(data.lines or {}) do
        local text = readableText(line.leftText)
        if remaining > 0 and text and text ~= "" then
            remaining = remaining - 1
            local region = line.lineIndex and _G[prefix .. "TextLeft" .. line.lineIndex]
            if region then
                local entry = active[tooltip] or { data = data, rows = {} }
                entry.rows[region] = text
                active[tooltip] = entry
            end
        else
            remaining = tonumber(text and text:match("%(%d+%s*/%s*(%d+)%)$")) or 0
        end
    end
    if active[tooltip] then observer:Show() end
end)

local function showCheck(index, tooltip, region, isTitle)
    local mark = marks[index]
    if not mark then
        mark = CreateFrame("Frame")
        mark:EnableMouse(false)
        mark:SetFrameStrata("TOOLTIP")
        local icon = mark:CreateTexture(nil, "OVERLAY")
        icon:SetAllPoints()
        icon:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        marks[index] = mark
    end
    -- Titles lack the indentation available on set rows.
    local size = math.min(16, region:GetHeight() + 2)
    mark:SetSize(size, size)
    mark:SetScale(tooltip:GetEffectiveScale())
    mark:SetFrameLevel(tooltip:GetFrameLevel() + 5)
    if mark.row ~= region or mark.isTitle ~= isTitle then
        mark:ClearAllPoints()
        mark:SetPoint(isTitle and "RIGHT" or "CENTER", region, "LEFT", 0, 0)
        mark.isTitle = isTitle
        mark.row = region
    end
    mark:SetAlpha(tooltip:GetEffectiveAlpha())
    mark:Show()
end

local shown = 0
observer:SetScript("OnUpdate", function(self)
    refreshOwnership()
    local count = 0
    for tooltip, entry in pairs(active) do
        if tooltip:IsForbidden() or not tooltip:IsVisible() or tooltip:GetPrimaryTooltipData() ~= entry.data then
            active[tooltip] = nil
        else
            if entry.title and (copies[entry.id] or 0) >= entry.required and entry.title:IsVisible() then
                count = count + 1
                showCheck(count, tooltip, entry.title, true)
            end
            for region, name in pairs(entry.rows) do
                if owned[name] and region:IsVisible() and readableText(region:GetText()) == name then
                    count = count + 1
                    showCheck(count, tooltip, region)
                end
            end
        end
    end
    for i = count + 1, shown do
        marks[i]:Hide()
        marks[i]:ClearAllPoints()
        marks[i].row = nil
    end
    shown = count
    if not next(active) then self:Hide() end
end)
