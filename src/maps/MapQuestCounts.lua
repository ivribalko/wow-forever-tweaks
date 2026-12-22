local _, addon = ...
local catalog = addon.questCatalog
if not catalog then return end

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

local quest, enums = catalog.quest, catalog.enums
local sortTypes = {}
local function RegisterSorts(label, keys)
    for key in keys:gmatch("%S+") do
        local sort = enums.sortKeys[key]
        if sort then sortTypes[sort] = label end
    end
end

RegisterSorts("Class", "DRUID PRIEST HUNTER ROGUE MAGE PALADIN SHAMAN WARRIOR WARLOCK")
RegisterSorts("Profession", "FIRST_AID COOKING TAILORING ENGINEERING LEATHERWORKING ALCHEMY BLACKSMITHING FISHING HERBALISM")
RegisterSorts("Seasonal", "SEASONAL WINTER_VEIL HARVEST_FESTIVAL CHILDRENS_WEEK LOVE_IS_IN_THE_AIR PILGRIMS_BOUNTY NOBLEGARDEN BREWFEST MIDSUMMER LUNAR_FESTIVAL DARKMOON_FAIRE DAY_OF_THE_DEAD HALLOWS_END")
RegisterSorts("Invasion", "INVASION")
RegisterSorts("War Effort", "AHN_QIRAJ_WAR")
RegisterSorts("PvP", "BATTLEGROUNDS")
RegisterSorts("Legendary", "LEGENDARY")
RegisterSorts("Reputation", "REPUTATION")
RegisterSorts("Normal", "TREASURE_MAP")

-- Type filtering needs tags before a marker can be hovered. Batch uncached
-- requests so opening a continent does not request the whole map at once.
local requested, pending = {}, {}
local function RequestTags()
    for _ = 1, 8 do
        local id = table.remove(pending)
        if not id then break end
        if not HaveQuestData(id) then C_QuestLog.RequestLoadQuestByID(id) end
    end
end

local function ShowOtherTypes()
    return ForeverTweaksOtherQuestTypesEnabled == true
end

local function EntranceAtlas(tag, raid)
    local types = Enum.QuestTag
    local id = tag and tag.tagID
    if id == types.Dungeon then return "Dungeon" end
    if raid or id == types.Raid or id == types.Raid10 or id == types.Raid25 then return "Raid" end
end

local typeIcons = {
    Escort = "|TInterface\\Icons\\INV_Boots_03:11:11|t",
    Elite = CreateAtlasMarkup("VignetteKillElite", 13, 13),
    PvP = CreateAtlasMarkup("questlog-questtypeicon-pvp", 13, 13),
    Profession = "|TInterface\\Icons\\INV_Hammer_04:11:11|t",
    Seasonal = CreateAtlasMarkup("ui-hud-calendar-1-up", 13, 13),
    Invasion = CreateAtlasMarkup("VignetteKill", 13, 13),
    ["War Effort"] = "|TInterface\\Icons\\INV_Crate_01:11:11|t",
    Legendary = CreateAtlasMarkup("legendaryavailablequesticon", 13, 13),
    Reputation = CreateAtlasMarkup("Flag-1", 13, 13),
    Breadcrumb = CreateAtlasMarkup("NPE_ArrowRight", 13, 13),
    Timed = CreateAtlasMarkup("questlog-questtypeicon-clockyellow", 13, 13),
}

local _, playerClass = UnitClass("player")
local classIcon = CreateAtlasMarkup(GetClassAtlas(playerClass), 10, 10)
local repeatAtlas = "Recurringactivequesticon"
local repeatIcon = CreateAtlasMarkup(repeatAtlas, 13, 13)

addon.RegisterMapFilter(1, "Show Available Quests", QuestCountsEnabled, ToggleQuestCounts, table.concat({
    "Show quest starts and zone counts for non-trivial quests up to two levels above you. Enable low-level quests to include trivial quests. Hover over a ! to see the list.",
    "",
    "Shown by default",
    "Normal quests have no icon.",
    typeIcons.Elite .. " Elite (group recommended)    " .. classIcon .. " Class",
    CreateAtlasMarkup("Dungeon", 13, 13) .. " Dungeon    " .. CreateAtlasMarkup("Raid", 13, 13) .. " Raid    " .. typeIcons.Timed .. " Timed",
    typeIcons.Legendary .. " Legendary",
    typeIcons.Escort .. " Escort — Protect a character on the way to a destination.",
}, "\n"))

addon.RegisterMapFilter(1.5, "Include Other Quests", ShowOtherTypes, function()
    ForeverTweaksOtherQuestTypesEnabled = not ShowOtherTypes()
    counts = {}
end, table.concat({
    "Include other quest types and donations in map markers and counts. Level filters still apply. A quest can have more than one icon.",
    "",
    typeIcons.PvP .. " PvP, including dungeon and raid quests with PvP objectives",
    typeIcons.Profession .. " Profession    " .. typeIcons.Reputation .. " Reputation",
    typeIcons.Seasonal .. " Seasonal    " .. typeIcons.Invasion .. " Invasion",
    typeIcons["War Effort"] .. " War Effort supplies and signets",
    typeIcons.Breadcrumb .. " Breadcrumb",
    repeatIcon .. " Repeatable, daily, weekly or monthly",
}, "\n"))

-- Match the filter and icon keys even when the client localizes tag names.
local nativeTypes = {
    [Enum.QuestTag.PvP] = "PvP",
    [Enum.QuestTag.Legendary] = "Legendary",
}

-- Forever files these quests under their zones. Identify the starting maps
-- by item ID so localized titles work too.
local treasureMaps = { [1357] = true, [9254] = true }
-- QuestieDB lists the Darkmoon Faire introductions under their starting cities.
local faireIntros = { [7905] = true, [7926] = true }

-- Some first turn-ins unlock a repeatable version with the same title.
-- Only inherit the icon so the first quest keeps its original filters.
local function HasRepeatableFollowUp(entry)
    local nextID = quest.nextQuestInChain(entry.id)
    return nextID and nextID > 0 and quest.name(nextID) == entry.name
        and bit.band(quest.specialFlags(nextID) or 0, enums.specialFlags.REPEATABLE) ~= 0
end

local function DescribeQuest(entry)
    local showTypes = ShowOtherTypes()
    local id = entry.id
    -- Both versions of Proving Grounds use a battleground raid group.
    if id == 7161 or id == 7162 then
        if not showTypes then return false end
        entry.primary = "PvP"
        entry.text = ("[%s%d] %s"):format(typeIcons.PvP, entry.level, entry.name)
        return true
    end
    local category = faireIntros[id] and "Seasonal" or sortTypes[quest.zoneOrSort(id)]
    if not showTypes and (category == "Invasion" or category == "Seasonal" or category == "War Effort"
        or entry.name:lower():match("^a donation of%s")) then return false end
    -- Treat treasure-map starts as ordinary quests even when repeatable.
    local starters = quest.startedBy(id)
    for _, item in ipairs(starters and starters[3] or emptyList) do
        if treasureMaps[item] then category = "Normal" end
    end
    local labels, seen = {}, {}
    local function Add(label)
        if label and label ~= "" and not seen[label] then
            seen[label] = true
            labels[#labels + 1] = label
        end
    end
    local loaded = not HaveQuestData or HaveQuestData(id)
    if not loaded and not requested[id] then
        requested[id] = true
        pending[#pending + 1] = id
    end
    local tag = C_QuestLog.GetQuestTagInfo(id)
    -- Keep group quests visible without adding a second icon to elite quests.
    local groupTag = tag and tag.tagID == Enum.QuestTag.Group
    local groupQuest = groupTag or (C_QuestLog.GetSuggestedGroupSize(id) or 0) > 1
    if groupTag then tag = nil end
    local nativeType = tag and (nativeTypes[tag.tagID] or tag.tagName)
    -- QuestieDB groups Field of Honor weeks 1–6 by location, even without a PvP tag.
    local fieldOfHonor = id >= 96912 and id <= 96917
    if fieldOfHonor or category == "PvP" or nativeType == "PvP" then
        if not showTypes then return false end
        Add("PvP")
    elseif category == "Normal" then
        entry.primary = "Normal"
        entry.text = ("[%d] %s"):format(entry.level, entry.name)
        return true
    end
    Add(nativeType)
    local flags = quest.questFlags(id) or 0
    if bit.band(flags, enums.questFlags.RAID) ~= 0 then Add("Raid") end
    if (tag and tag.isElite) or C_QuestLog.IsEliteQuest(id) then Add("Elite") end
    -- Forever has no dedicated escort flag. Only infer it from an explicit objective.
    for _, line in ipairs(quest.objectivesText(id) or emptyList) do
        if line:match("^Escort%s") then Add("Escort") end
    end
    Add(category)
    if (quest.requiredClasses(id) or 0) > 0 then Add("Class") end
    if quest.requiredSkill(id) or quest.requiredRanks(id) or (quest.requiredSpecialization(id) or 0) > 0 then
        Add("Profession")
    end
    if (quest.breadcrumbForQuestId(id) or 0) > 0 then Add("Breadcrumb") end
    if (C_QuestLog.GetTimeAllowed(id) or 0) > 0 then Add("Timed") end
    if bit.band(flags, enums.questFlags.DAILY) ~= 0 then Add("Daily") end
    if bit.band(flags, enums.questFlags.WEEKLY) ~= 0 then Add("Weekly") end
    if bit.band(flags, enums.questFlags.MONTHLY) ~= 0 then Add("Monthly") end
    if bit.band(quest.specialFlags(id) or 0, enums.specialFlags.REPEATABLE) ~= 0
        or C_QuestLog.IsRepeatableQuest(id) then Add("Repeatable") end
    if #labels == 0 then Add(loaded and "Normal" or "Unknown") end
    -- Match any default type, even when it is a secondary tag.
    local atlas = EntranceAtlas(tag, seen.Raid)
    if not (showTypes or seen.Normal or seen.Escort or groupQuest or seen.Timed
        or seen.Elite or seen.Class or seen.Legendary or atlas) then
        return false
    end
    entry.primary = labels[1]
    local icons = atlas and CreateAtlasMarkup(atlas, 13, 13) or ""
    local nativeAtlas = tag and QUEST_TAG_ATLAS and QUEST_TAG_ATLAS[tag.tagID]
    if nativeAtlas and not atlas and not typeIcons[nativeType] then
        icons = icons .. CreateAtlasMarkup(nativeAtlas, 13, 13)
    end
    for _, label in ipairs(labels) do
        if typeIcons[label] then icons = icons .. typeIcons[label] end
    end
    if seen.Class then icons = icons .. classIcon end
    if seen.Repeatable or seen.Daily or seen.Weekly or seen.Monthly or HasRepeatableFollowUp(entry) then
        entry.isRepeatable = true
        icons = icons .. repeatIcon
    end
    entry.text = ("[%s%d] %s"):format(icons, entry.level, entry.name)
    return true
end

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

    local data = { count = 0, points = {}, entries = {} }
    local level = UnitLevel("player")
    local minimumLevel = showLowLevel and 1 or UnitEffectiveLevel("player") - UnitQuestTrivialLevelRange("player")
    local function Add(id, points)
        if not points or C_QuestLog.IsQuestFlaggedCompleted(id) then return end
        local difficulty = catalog.quest.questLevel(id)
        if not difficulty or difficulty < minimumLevel or difficulty > level + 2 then return end
        local title = catalog.quest.name(id)
        if not title or title == "" then return end
        local entry = { id = id, level = difficulty, name = title }
        if not DescribeQuest(entry) then return end
        data.count = data.count + 1
        table.insert(data.entries, entry)
        for _, point in ipairs(points) do
            data.points[#data.points + 1] = { x = point.x, y = point.y, id = id, entry = entry }
        end
    end
    for id, points in pairs(indexedStarts[mapID] or emptyList) do
        if not C_QuestLog.IsOnQuest(id) and catalog.CanStart(id, level) then Add(id, points) end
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
                x = anchor.x, y = anchor.y, entries = quests.entries,
                zone = zone,
            })
        end
    end
    counts.region = data
    return data
end

local function HideTooltip(marker)
    if marker.tooltip and marker.tooltip:IsOwned(marker) then marker.tooltip:Hide() end
    marker.tooltip = nil
end

local function ZoneHeading(zone)
    local low, high = C_Map.GetMapLevels(zone.mapID)
    local fallback = zoneLevels[zone.mapID]
    if fallback and (not low or not high or low <= 0 or high <= 0) then
        low, high = fallback[1], fallback[2]
    end
    local heading = zone.name
    if low and high and low > 0 and high > 0 then
        local levels = low == high and tostring(low) or (low .. "–" .. high)
        heading = heading .. " (" .. levels .. ")"
    end
    return heading
end

local function ByType(a, b)
    if a.primary ~= b.primary then
        if a.primary == "Normal" or b.primary == "Unknown" then return true end
        if b.primary == "Normal" or a.primary == "Unknown" then return false end
        return a.primary < b.primary
    end
    if a.level ~= b.level then return a.level < b.level end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
end

local function ShowTooltip(marker)
    local tooltip = marker.zone and GameTooltip or GameNoHeaderTooltip
    if marker.tooltip ~= tooltip then HideTooltip(marker) end
    marker.tooltip = tooltip
    tooltip:SetOwner(marker, "ANCHOR_RIGHT")
    tooltip:ClearLines()
    if marker.zone then
        tooltip:SetText(ZoneHeading(marker.zone))
    end
    table.sort(marker.entries, ByType)
    for _, entry in ipairs(marker.entries) do tooltip:AddLine(entry.text, 1, 1, 1, false) end
    tooltip:Show()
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
            group = { x = point.x, y = point.y, seen = {}, entries = {} }
            groups[#groups + 1] = group
        end
        if not group.seen[point.id] then
            group.seen[point.id] = true
            table.insert(group.entries, point.entry)
        end
    end
    return groups
end

-- Keep the label independent of the native map layout.
local countLabel
local function RefreshCount(map, zone, data)
    local scroll = map and map.ScrollContainer
    if not data or not scroll or zone.mapType ~= Enum.UIMapType.Zone then
        if countLabel then countLabel:Hide() end
        return
    end
    if not countLabel then
        countLabel = CreateFrame("Frame", nil, map)
        countLabel:EnableMouse(false)
        countLabel:SetFrameStrata("TOOLTIP")
        countLabel.text = countLabel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        countLabel.text:SetPoint("TOPLEFT")
        countLabel.text:SetJustifyH("LEFT")
    end
    local mapScale = map:GetEffectiveScale()
    local labelLeft = (scroll:GetLeft() or 0) * scroll:GetEffectiveScale() + 68 * mapScale
    local labelTop = scroll:GetTop()
    if not labelTop then return countLabel:Hide() end
    -- Inherit map fades while keeping the screen anchor independent of native layout.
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
    local scale = textScale / mapScale
    local x = labelLeft / textScale
    local y = (labelTop * scroll:GetEffectiveScale() - 8 * mapScale) / textScale
    if not data.label then
        local count = data.count
        local summary = count == 0 and "No quests" or ("%d quest%s"):format(count, count == 1 and "" or "s")
        data.label = ZoneHeading(zone) .. "\n" .. summary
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

local markers = {}
local lastData, lastWidth, lastHeight, lastScale, lastMarkerLevel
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
    RefreshCount(map, info, data)
    local shown = 0
    if data then
        local width, height = canvas:GetSize()
        local scale = map:GetEffectiveScale() / canvas:GetEffectiveScale()
        -- Follow the native quest layer above town artwork and flight points.
        local markerLevel = map:GetPinFrameLevelsManager():GetValidFrameLevel("PIN_FRAME_LEVEL_QUEST_OFFER")
        if data == lastData and width == lastWidth and height == lastHeight
            and scale == lastScale and markerLevel == lastMarkerLevel then return end
        lastWidth, lastHeight, lastScale, lastMarkerLevel = width, height, scale, markerLevel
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
                icon:SetAtlas("QuestNormal", false)
                marker.icon = icon
                marker.repeatIcon = marker:CreateTexture(nil, "ARTWORK")
                marker.repeatIcon:SetSize(9, 9)
                marker.repeatIcon:SetAtlas(repeatAtlas, false)
                markers[index] = marker
            end
            marker.zone, marker.entries = group.zone, group.entries
            -- A shared pin can offer both kinds of quest. Reset both icons on reuse.
            local normal, recurring = false, false
            for _, entry in ipairs(group.entries) do
                if entry.isRepeatable then recurring = true else normal = true end
                if normal and recurring then break end
            end
            local offset = normal and recurring and 4.5 or 0
            marker.icon:SetPoint("CENTER", marker, "CENTER", -offset, 0)
            marker.repeatIcon:SetPoint("CENTER", marker, "CENTER", offset, 0)
            marker.icon:SetShown(normal)
            marker.repeatIcon:SetShown(recurring)
            marker:SetFrameLevel(markerLevel)
            marker:SetScale(scale)
            marker:ClearAllPoints()
            marker:SetPoint("CENTER", canvas, "TOPLEFT", group.x * width / scale, -group.y * height / scale)
            marker:Show()
            if marker.tooltip and marker.tooltip:IsOwned(marker) then ShowTooltip(marker) end
        end
    end
    lastData = data
    for index = shown + 1, #markers do markers[index]:Hide() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("MINIMAP_UPDATE_TRACKING")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:RegisterEvent("QUEST_TURNED_IN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("UPDATE_FACTION")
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
        RefreshMarkers()
        if QuestCountsEnabled() and WorldMapFrame and WorldMapFrame:IsShown() then RequestTags() end
    end
end)
