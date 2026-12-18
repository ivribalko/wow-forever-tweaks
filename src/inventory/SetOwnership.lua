-- Count stored items by ID and match set rows by localized name.
local inventory, accountBank
local owned, copies = {}, {}

local function indexItems(items, equipped)
    for _, item in pairs(items or {}) do
        if item.id and not equipped then
            copies[item.id] = (copies[item.id] or 0) + (item.count or 1)
        end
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
        indexItems(inventory.gear, true)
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

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
    if tooltip:IsForbidden() or not tooltip.GetPrimaryTooltipData then return end
    if tooltip:GetPrimaryTooltipData() ~= data then return end
    active[tooltip] = nil
    local id = data.id
    if not issecretvalue(id) and type(id) == "number" and id > 0 then
        refreshOwnership()
        local limit = C_Item.GetItemMaxStackSizeByID(id)
        if issecretvalue(limit) or not limit or limit < 1 then limit = "?" end
        local value = (copies[id] or 0) .. "/" .. limit
        tooltip:AddDoubleLine("Have/Stack", value, 1, 0.82, 0, 1, 1, 1)
    end

    local prefix = tooltip:GetName()
    if not prefix then return end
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

local function showCheck(index, tooltip, region)
    local mark = marks[index]
    if not mark then
        mark = CreateFrame("Frame", nil, tooltip)
        mark:EnableMouse(false)
        mark:SetFrameStrata("TOOLTIP")
        local icon = mark:CreateTexture(nil, "OVERLAY")
        icon:SetAllPoints()
        icon:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        marks[index] = mark
    end
    local size = math.min(16, region:GetHeight() + 2)
    mark:SetSize(size, size)
    if mark.row ~= region then
        mark:ClearAllPoints()
        -- Pooled checks can move between reward and comparison tooltips.
        -- Inherit opacity directly so R3 also hides checks after this update.
        if mark:GetParent() ~= tooltip then mark:SetParent(tooltip) end
        mark:SetPoint("CENTER", region, "LEFT", 0, 0)
        mark.row = region
    end
    mark:SetFrameLevel(tooltip:GetFrameLevel() + 5)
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
