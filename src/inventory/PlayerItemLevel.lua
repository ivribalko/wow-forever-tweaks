-- Show the mean level of equipped items on the primary player tooltip.
local cache = {}
local nextInspect = 0
local pending, ready
local watcher = CreateFrame("Frame")
local label = "Item Level "
local getLevel = C_Item.GetDetailedItemLevelInfo

local function readable(value)
    return not (issecretvalue and issecretvalue(value))
end

local function average(unit)
    local total, count = 0, 0
    for slot = 1, 18 do
        if slot ~= 4 then -- Skip shirts. Tabards start at slot 19.
            local id = GetInventoryItemID(unit, slot)
            if not readable(id) then return end
            if id and id > 0 then
                local link = GetInventoryItemLink(unit, slot)
                if not readable(link) or not link then return end
                local level = getLevel(link)
                if not readable(level) or not level or level <= 0 then return end
                total, count = total + level, count + 1
            end
        end
    end
    if count > 0 then return string.format("%.1f", total / count) end
end

local function player()
    local _, unit = GameTooltip:GetUnit()
    if not readable(unit) or not unit then return end
    local isPlayer = UnitIsPlayer(unit)
    if not readable(isPlayer) or not isPlayer then return end
    local faction = UnitFactionGroup(unit)
    local ownFaction = UnitFactionGroup("player")
    if not readable(faction) or not readable(ownFaction) or not faction or faction ~= ownFaction then return end
    local guid = UnitGUID(unit)
    if readable(guid) and guid then return unit, guid end
end

watcher:RegisterEvent("INSPECT_READY")
watcher:SetScript("OnEvent", function(_, _, guid)
    if readable(guid) and pending and pending.guid == guid then ready = true end
end)

local function resolve(unit, guid)
    local ownGUID = UnitGUID("player")
    if not readable(ownGUID) then return end
    if guid == ownGUID then return average(unit) end
    local now = GetTime()
    local entry = cache[guid]
    if entry and entry.expires > now then return entry.value end
    if InspectFrame and InspectFrame:IsShown() then
        pending, ready = nil, nil
        return
    end
    if pending and pending.guid == guid and ready then
        local value = average(unit)
        if value then
            cache[guid] = { value = value, expires = now + 600 }
            pending, ready = nil, nil
            return value
        end
    end
    if now < nextInspect or (pending and pending.guid == guid and now < pending.timeout) then return end
    if InCombatLockdown() then return end
    local allowed = CanInspect(unit)
    if not readable(allowed) or not allowed then return end
    local nearby = CheckInteractDistance(unit, 1)
    if not readable(nearby) or not nearby then return end
    for key, record in pairs(cache) do
        if record.expires <= now then cache[key] = nil end
    end
    pending, ready = { guid = guid, timeout = now + 5 }, nil
    nextInspect = now + 2
    NotifyInspect(unit)
end

-- Keep inspection and layout outside native tooltip processing. The shared
-- tooltip also hosts controller aura controls and can change owners mid-read.
local badge = CreateFrame("GameTooltip", "ForeverTweaksPlayerItemLevelTooltip", UIParent, "GameTooltipTemplate")
badge:EnableMouse(false)

local activeGUID, nextRefresh
local function update()
    if GameTooltip:IsForbidden() or not GameTooltip:IsVisible() then return end
    local data = GameTooltip:GetPrimaryTooltipData()
    if not readable(data) or not data or not readable(data.type)
        or data.type ~= Enum.TooltipDataType.Unit or not readable(data.guid) then return end
    local unit, guid = player()
    if not unit then return end
    local bottom, top, left = GameTooltip:GetBottom(), GameTooltip:GetTop(), GameTooltip:GetLeft()
    if not readable(bottom) or not readable(top) or not readable(left)
        or not bottom or not top or not left then return end

    local now = GetTime()
    local scale = GameTooltip:GetEffectiveScale() / UIParent:GetEffectiveScale()
    badge:SetScale(scale)
    if guid ~= activeGUID or now >= nextRefresh or not badge:IsShown() then
        activeGUID, nextRefresh = guid, now + 0.2
        local text = label .. (resolve(unit, guid) or "?")
        if not badge:IsShown() then badge:SetOwner(UIParent, "ANCHOR_NONE") end
        badge:SetText(text, 1, 1, 1)
        badge:Show()
    end
    local width = GameTooltip:GetWidth()
    if not readable(width) or not width or width <= 0 then return end
    badge:SetWidth(width)
    local bar = GameTooltip.StatusBar
    if bar and bar:IsShown() then
        local barBottom = bar:GetBottom()
        if readable(barBottom) and barBottom then bottom = math.min(bottom, barBottom) end
    end
    local x = math.max(0, math.min(left, UIParent:GetWidth() / scale - badge:GetWidth()))
    local y = bottom - badge:GetHeight() - 2
    badge:ClearAllPoints()
    badge:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y >= 0 and y or top + 2)
    badge:SetAlpha(GameTooltip:GetEffectiveAlpha())
    return true
end

watcher:SetScript("OnUpdate", function()
    if not update() then
        activeGUID = nil
        badge:Hide()
    end
end)
