local _, addon = ...
local catalog = addon.questCatalog
if not catalog then return end

local countLabel
local counts = {}
local emptyList = {}

-- Classic and Forever outdoor-zone recommendations when client levels are absent.
-- See Reference.md for level sources. Keys are UI map IDs, not area IDs.
local zoneLevels = {
    [1411] = {1, 10}, [1412] = {1, 10}, [1413] = {10, 25},
    [1416] = {30, 40}, [1417] = {30, 40}, [1418] = {35, 45},
    [1419] = {47, 55}, [1420] = {1, 10}, [1421] = {10, 20},
    [1422] = {50, 60}, [1423] = {55, 60}, [1424] = {20, 30},
    [1425] = {40, 50}, [1426] = {1, 10}, [1427] = {43, 50},
    [1428] = {50, 60}, [1429] = {1, 10}, [1430] = {50, 60},
    [1431] = {20, 30}, [1432] = {10, 20}, [1433] = {15, 25},
    [1434] = {30, 45}, [1435] = {35, 45}, [1436] = {10, 20},
    [1437] = {20, 30}, [1438] = {1, 10}, [1439] = {10, 20},
    [1440] = {15, 30}, [1441] = {25, 35}, [1442] = {15, 27},
    [1443] = {30, 40}, [1444] = {40, 50}, [1445] = {35, 45},
    [1446] = {40, 50}, [1447] = {48, 55}, [1448] = {48, 55},
    [1449] = {48, 55}, [1451] = {55, 60}, [1452] = {55, 60},
    [2482] = {55, 60}, -- Mount Hyjal
    [2521] = {1, 12}, -- Zephras Isle
    [2548] = {36, 44}, -- Riverglades
    [2652] = {38, 45}, -- Shen'dralas (reported quest-level range)
}
local function QuestCountsEnabled()
    return ForeverTweaksQuestCountsEnabled ~= false
end
local function ToggleQuestCounts()
    ForeverTweaksQuestCountsEnabled = not QuestCountsEnabled()
    counts = {}
end

addon.RegisterMapFilter(1, "Available Quests", QuestCountsEnabled, ToggleQuestCounts)

local indexedStarts, showLowLevel
local function GetQuestData(mapID)
    if indexedStarts ~= catalog.starts then
        indexedStarts, counts = catalog.starts, {}
    end
    if not indexedStarts then
        catalog.RequestStarts()
        return
    end
    if counts[mapID] then return counts[mapID] end

    local data = { count = 0, points = {}, titles = {} }
    local level = UnitLevel("player")
    local function Add(id, points, active)
        if not points or C_QuestLog.IsQuestFlaggedCompleted(id) then return end
        -- Low-level tracking widens only the lower end of the yellow range.
        local difficulty = catalog.quest.questLevel(id)
        if not difficulty or difficulty <= 0 or difficulty > level + 2
            or (not showLowLevel and difficulty < level - 4) then return end
        local title = catalog.quest.name(id)
        if not title or title == "" then return end
        title = ("[%d] %s"):format(difficulty, title)
        if active then title = title .. " (in progress)" end
        data.count = data.count + 1
        table.insert(data.titles, title)
        for _, point in ipairs(points) do
            data.points[#data.points + 1] = { x = point.x, y = point.y, id = id, title = title }
        end
    end
    for id, points in pairs(indexedStarts[mapID] or emptyList) do
        if not C_QuestLog.IsOnQuest(id) and catalog.CanStart(id, level) then Add(id, points) end
    end
    for index = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and not info.isHidden and info.questID
            and not C_QuestLog.IsComplete(info.questID) then
            Add(info.questID, catalog.Destinations(info.questID)[mapID], true)
        end
    end
    table.sort(data.points, function(a, b)
        if a.x ~= b.x then return a.x < b.x end
        if a.y ~= b.y then return a.y < b.y end
        return a.id < b.id
    end)
    counts[mapID] = data
    return data
end

-- Zone rectangles can overlap. Use the same hit test as native map navigation
-- so zooming at the marker opens the map that supplied its quest list.
local regionAnchors = {}
local function RegionAnchor(mapID, zoneID, points)
    local cached = regionAnchors[zoneID]
    if cached and cached.mapID == mapID then return cached end
    local left, right, top, bottom = C_Map.GetMapRectOnMap(zoneID, mapID)
    if not left or not right or not top or not bottom or left >= right or top >= bottom then return end
    local function Probe(u, v)
        local x, y = left + u * (right - left), top + v * (bottom - top)
        if x <= 0 or x >= 1 or y <= 0 or y >= 1 then return end
        local hit = C_Map.GetMapInfoAtPosition(mapID, x, y)
        if hit and hit.mapID == zoneID then
            local anchor = { mapID = mapID, x = x, y = y }
            regionAnchors[zoneID] = anchor
            return anchor
        end
    end
    local anchor = Probe(0.5, 0.5)
    if anchor then return anchor end
    for _, point in ipairs(points) do
        anchor = Probe(point.x, point.y)
        if anchor then return anchor end
    end
    -- Coastal quests can all lie outside the clickable part of a zone.
    for row = 1, 5 do
        for column = 1, 5 do
            anchor = Probe(column / 6, row / 6)
            if anchor then return anchor end
        end
    end
end

local function GetRegionData(mapID)
    if not catalog.starts then
        catalog.RequestStarts()
        return
    end
    local cached = counts.region
    if cached and cached.mapID == mapID and indexedStarts == catalog.starts then return cached end

    local zones = C_Map.GetMapChildrenInfo(mapID, Enum.UIMapType.Zone, true)
    if not zones or #zones == 0 then return end
    local data = { mapID = mapID, groups = {} }
    for _, zone in ipairs(zones) do
        local quests = GetQuestData(zone.mapID)
        local anchor = quests.count > 0 and RegionAnchor(mapID, zone.mapID, quests.points)
        if anchor then
            table.insert(data.groups, {
                x = anchor.x, y = anchor.y, titles = quests.titles,
                heading = ("%s (%d)"):format(zone.name, quests.count),
            })
        end
    end
    counts.region = data
    return data
end

local function HideTooltip(marker)
    if GameTooltip:IsOwned(marker) then GameTooltip:Hide() end
end

local function ShowTooltip(marker)
    GameTooltip:SetOwner(marker, "ANCHOR_RIGHT")
    GameTooltip:SetText(marker.heading or "Unfinished quests")
    for _, title in ipairs(marker.titles) do GameTooltip:AddLine(title, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function GroupPoints(points, width, height, scale)
    local groups = {}
    for _, point in ipairs(points) do
        local group
        for i = #groups, 1, -1 do
            local anchor = groups[i]
            local dx = (point.x - anchor.x) * width / scale
            if dx > 24 then break end
            local dy = (point.y - anchor.y) * height / scale
            if dx * dx + dy * dy <= 24 * 24 then
                group = anchor
                break
            end
        end
        if not group then
            group = { x = point.x, y = point.y, seen = {}, titles = {} }
            groups[#groups + 1] = group
        end
        if not group.seen[point.id] then
            group.seen[point.id] = true
            table.insert(group.titles, point.title)
        end
    end
    return groups
end

local markers = {}
local lastData, lastWidth, lastHeight, lastScale
local function RefreshMarkers()
    local map = WorldMapFrame
    local canvas = map and map.ScrollContainer and map.ScrollContainer.Child
    local info = QuestCountsEnabled() and canvas and map:IsShown() and map.mapID and C_Map.GetMapInfo(map.mapID)
    local data
    if info and info.mapType == Enum.UIMapType.Continent then
        data = GetRegionData(map.mapID)
    elseif info and info.mapType >= Enum.UIMapType.Zone then
        data = GetQuestData(map.mapID)
    end
    local shown = 0
    if data then
        local width, height = canvas:GetSize()
        local scale = map:GetEffectiveScale() / canvas:GetEffectiveScale()
        if data == lastData and width == lastWidth and height == lastHeight and scale == lastScale then return end
        lastWidth, lastHeight, lastScale = width, height, scale
        local groups = data.groups or GroupPoints(data.points, width, height, scale)
        for index, group in ipairs(groups) do
            shown = index
            local marker = markers[index]
            if not marker then
                marker = CreateFrame("Frame", nil, canvas)
                marker:SetSize(18, 18)
                marker:SetMouseClickEnabled(false)
                marker:SetMouseMotionEnabled(true)
                marker:SetScript("OnEnter", ShowTooltip)
                marker:SetScript("OnLeave", HideTooltip)
                marker:SetScript("OnHide", HideTooltip)
                local icon = marker:CreateTexture(nil, "ARTWORK")
                -- Keep the larger hover target for the small map icon.
                icon:SetSize(9, 9)
                icon:SetPoint("CENTER")
                icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
                markers[index] = marker
            end
            table.sort(group.titles)
            marker.heading, marker.titles = group.heading, group.titles
            marker:SetFrameLevel(canvas:GetFrameLevel() + 40)
            marker:SetScale(scale)
            marker:ClearAllPoints()
            marker:SetPoint("CENTER", canvas, "TOPLEFT", group.x * width / scale, -group.y * height / scale)
            marker:Show()
            if GameTooltip:IsOwned(marker) then ShowTooltip(marker) end
        end
    end
    lastData = data
    for index = shown + 1, #markers do markers[index]:Hide() end
end

-- Updating the native region label triggered a protected call when the map closed.
-- A separate mouse-hover label uses only frame geometry and client map APIs.
-- Do not inspect providers, hook native scripts, or invoke native map Lua methods.
local function HideCount()
    if countLabel and countLabel:IsShown() then countLabel:Hide() end
end

local function RefreshCount()
    local map = WorldMapFrame
    local scroll = map and map.ScrollContainer
    local canvas = scroll and scroll.Child
    if not QuestCountsEnabled() or not map or not map:IsShown()
        or not scroll or not canvas then return HideCount() end
    local mapID = map.mapID
    if not mapID then return HideCount() end
    local current = C_Map.GetMapInfo(mapID)
    local region
    -- Area maps retain their own summary, including while hovering map pins.
    if current and current.mapType and current.mapType >= Enum.UIMapType.Zone then
        region = current
    elseif scroll:IsMouseMotionFocus() then
        local left, top = canvas:GetLeft(), canvas:GetTop()
        local width, height = canvas:GetWidth(), canvas:GetHeight()
        if not left or not top or width <= 0 or height <= 0 then return HideCount() end
        local cursorX, cursorY = GetCursorPosition()
        local scale = canvas:GetEffectiveScale()
        if scale <= 0 then return HideCount() end
        local x = (cursorX / scale - left) / width
        local y = (top - cursorY / scale) / height
        if x < 0 or x > 1 or y < 0 or y > 1 then return HideCount() end
        region = C_Map.GetMapInfoAtPosition(mapID, x, y)
        if region and region.mapID == mapID then return HideCount() end
    end
    if not region or not region.name then return HideCount() end
    local data = GetQuestData(region.mapID)
    local count = data and data.count
    if count == nil then return HideCount() end
    if not countLabel then
        countLabel = CreateFrame("Frame", nil, UIParent)
        countLabel:EnableMouse(false)
        countLabel:SetFrameStrata("TOOLTIP")
        countLabel.text = countLabel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        countLabel.text:SetPoint("TOPLEFT")
        countLabel.text:SetJustifyH("LEFT")
    end
    local uiScale = UIParent:GetEffectiveScale()
    local mapScale = map:GetEffectiveScale()
    local labelLeft = (scroll:GetLeft() or 0) * scroll:GetEffectiveScale() + 68 * mapScale
    local labelTop = scroll:GetTop()
    if not labelTop then return HideCount() end
    -- Copy coordinate text geometry only; keep the overlay outside native layout.
    local fontSource = GameFontHighlightSmall
    local textScale = mapScale
    for _, panel in ipairs(map.overlayFrames or {}) do
        if panel.CursorCoords and panel.PlayerCoords then
            local label = panel.CursorCoords.Label
            if not label or not label:IsVisible() then label = panel.PlayerCoords.Label end
            if label and label:GetLeft() then
                labelLeft = label:GetLeft() * label:GetEffectiveScale()
                textScale = label:GetEffectiveScale()
                fontSource = label
            end
            break
        end
    end
    local scale = textScale / uiScale
    local x = labelLeft / textScale
    local y = (labelTop * scroll:GetEffectiveScale() - 8 * mapScale) / textScale
    if not data.label then
        local minLevel, maxLevel = C_Map.GetMapLevels(region.mapID)
        if not minLevel or not maxLevel or minLevel <= 0 or maxLevel <= 0 then
            local fallback = zoneLevels[region.mapID]
            if fallback then minLevel, maxLevel = fallback[1], fallback[2] end
        end
        local name = region.name
        if minLevel and maxLevel and minLevel > 0 and maxLevel > 0 then
            local levels = minLevel == maxLevel and tostring(minLevel)
                or (minLevel .. "–" .. maxLevel)
            name = name .. " (" .. levels .. ")"
        end
        local summary = count == 0 and "No quests" or ("%d quest%s"):format(count, count == 1 and "" or "s")
        data.label = name .. "\n" .. summary
    end
    local font, size, flags = fontSource:GetFont()
    local fontChanged = countLabel.font ~= font or countLabel.fontSize ~= size or countLabel.flags ~= flags
    if fontChanged or countLabel.fontSource ~= fontSource then
        countLabel.fontSource, countLabel.font, countLabel.fontSize, countLabel.flags = fontSource, font, size, flags
        countLabel.text:SetFont(font, size, flags)
        countLabel.text:SetTextColor(fontSource:GetTextColor())
        countLabel.text:SetShadowColor(fontSource:GetShadowColor())
        countLabel.text:SetShadowOffset(fontSource:GetShadowOffset())
    end
    if countLabel.caption ~= data.label or fontChanged then
        countLabel.caption = data.label
        countLabel.text:SetText(data.label)
        countLabel:SetSize(countLabel.text:GetStringWidth(), countLabel.text:GetStringHeight())
    end
    if countLabel.scale ~= scale or countLabel.x ~= x or countLabel.y ~= y then
        countLabel.scale, countLabel.x, countLabel.y = scale, x, y
        countLabel:SetScale(scale)
        countLabel:ClearAllPoints()
        countLabel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    end
    if not countLabel:IsShown() then countLabel:Show() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("MINIMAP_UPDATE_TRACKING")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:RegisterEvent("QUEST_TURNED_IN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("QUEST_DATA_LOAD_RESULT")
events:SetScript("OnEvent", function()
    counts = {}
end)
local elapsed = 0
events:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed >= 0.1 then
        elapsed = 0
        if QuestCountsEnabled() and WorldMapFrame and WorldMapFrame:IsShown() then
            local enabled = not C_Minimap.IsFilteredOut(Enum.MinimapTrackingFilter.TrivialQuests)
            if enabled ~= showLowLevel then
                showLowLevel, counts = enabled, {}
            end
        end
        RefreshCount()
        RefreshMarkers()
    end
end)
