-- Show the mean level of equipped items on the primary player tooltip.
local cache = {}
local nextInspect = 0
local pending, ready
local watcher = CreateFrame("Frame")
local label = "Average Item Level: "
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
    local guid = UnitGUID(unit)
    if readable(guid) and guid then return unit, guid end
end

watcher:RegisterEvent("INSPECT_READY")
watcher:SetScript("OnEvent", function(_, _, guid)
    if readable(guid) and pending and pending.guid == guid then ready = true end
end)

local function resolve(unit, guid)
    if guid == UnitGUID("player") then return average(unit) end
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

local activeData, activeGUID, line
local function refresh()
    local unit, guid = player()
    if not GameTooltip:IsShown() or GameTooltip:GetPrimaryTooltipData() ~= activeData
        or guid ~= activeGUID or not line then
        watcher:Hide()
        return
    end
    local value = resolve(unit, guid)
    if value then
        watcher:Hide()
        line:SetText(label .. value)
        GameTooltip:Show()
    end
end

watcher:Hide()
local elapsed = 0
watcher:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed >= 0.2 then
        elapsed = 0
        refresh()
    end
end)

local unitType = Enum.TooltipDataType.Unit
TooltipDataProcessor.AddTooltipPreCall(unitType, function(tooltip)
    if tooltip == GameTooltip then
        watcher:Hide()
        activeData, activeGUID, line = nil, nil, nil
    end
end)

local function addLevel(tooltip)
    if tooltip ~= GameTooltip or activeGUID then return end
    local data = tooltip:GetPrimaryTooltipData()
    if not data or data.type ~= unitType then return end
    local unit, guid = player()
    if not unit then return end
    local value = resolve(unit, guid)
    tooltip:AddLine(label .. (value or "?"), 1, 1, 1)
    activeData, activeGUID = data, guid
    line = _G["GameTooltipTextLeft" .. tooltip:NumLines()]
    watcher:SetShown(not value)
end

TooltipDataProcessor.AddLinePostCall(Enum.TooltipDataLineType.UnitLevel, addLevel)
-- Some unit tooltips omit the level line.
TooltipDataProcessor.AddTooltipPostCall(unitType, addLevel)
