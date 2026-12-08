-- Combine catalogued quest starts and native quest records by map.
local _, addon = ...
local filterCheckbox, countLabel
local counts = {}
local emptyList = {}

-- Classic and Forever outdoor-zone recommendations when client levels are absent.
-- Sources are linked in AGENTS.md; keys are UI map IDs, not area IDs.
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
    return ForeverTweaksQuestCountsEnabled == true
end
local function ToggleQuestCounts()
    ForeverTweaksQuestCountsEnabled = not QuestCountsEnabled()
    counts = {}
end

-- Observe the dropdown without adding descriptions, callbacks, or native children.
local function RefreshCheckbox()
    local map = WorldMapFrame
    local dropdown = map and map.WorldMapTrackingOptionsButton
    local menu = dropdown and dropdown.menu
    if not map or not map:IsShown() or not menu or not menu:IsShown() then
        if filterCheckbox then
            filterCheckbox:Hide()
        end
        return
    end

    local left, bottom, width, height = menu:GetRect()
    if not left or not bottom or not width or not height then
        return
    end
    if not filterCheckbox then
        local checkbox = CreateFrame("CheckButton", nil, UIParent, "BackdropTemplate")
        -- The native menu dismisses on an outside mouse-down. Handle the press
        -- before polling hides this independent row; mouse-up can arrive later.
        checkbox:RegisterForClicks("LeftButtonDown")
        checkbox:SetHeight(32)
        checkbox:SetClampedToScreen(true)
        checkbox:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        checkbox:SetBackdropColor(0, 0, 0, 0.95)
        checkbox:SetBackdropBorderColor(1, 0.82, 0)
        local box = checkbox:CreateTexture(nil, "ARTWORK")
        box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
        box:SetSize(26, 26)
        box:SetPoint("LEFT", 6, 0)
        local check = checkbox:CreateTexture(nil, "OVERLAY")
        check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        check:SetAllPoints(box)
        checkbox:SetCheckedTexture(check)
        local label = checkbox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("LEFT", box, "RIGHT", 2, 0)
        label:SetText("Available Quests")
        checkbox:SetScript("OnClick", function(self)
            ToggleQuestCounts()
            self:SetChecked(QuestCountsEnabled())
        end)
        filterCheckbox = checkbox
    end

    -- Copy geometry numerically; the control remains outside the native menu tree.
    local scale = menu:GetEffectiveScale() / UIParent:GetEffectiveScale()
    filterCheckbox:SetScale(scale)
    filterCheckbox:SetWidth(width)
    filterCheckbox:SetFrameStrata(menu:GetFrameStrata())
    filterCheckbox:SetFrameLevel(menu:GetFrameLevel() + 30)
    filterCheckbox:ClearAllPoints()
    filterCheckbox:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom + height + 68)
    filterCheckbox:SetChecked(QuestCountsEnabled())
    filterCheckbox:Show()
end

local function CanOffer(start, level, faction, race, class)
    if (start.minLevel and level < start.minLevel) or (start.faction and faction ~= start.faction)
        or (start.races and not tContains(start.races, race))
        or (start.classes and not tContains(start.classes, class))
        or C_QuestLog.IsOnQuest(start.questID) then return false end
    for _, id in ipairs(start.altQuests or emptyList) do
        if C_QuestLog.IsQuestFlaggedCompleted(id) or C_QuestLog.IsOnQuest(id) then return false end
    end
    for _, id in ipairs(start.sourceQuestGroup or emptyList) do
        if not C_QuestLog.IsQuestFlaggedCompleted(id) then return false end
    end
    if start.sourceQuestSingle then
        for _, id in ipairs(start.sourceQuestSingle) do
            if C_QuestLog.IsQuestFlaggedCompleted(id) then return true end
        end
        return false
    end
    return true
end

local requested = {}
local function GetQuestData(mapID)
    local cached = counts[mapID]
    if cached then return cached end
    local now = GetTime()
    if C_QuestLine and C_QuestLine.RequestQuestLinesForMap
        and now >= (requested[mapID] or 0) then
        requested[mapID] = now + 30
        C_QuestLine.RequestQuestLinesForMap(mapID)
    end
    local offers = C_QuestLine and C_QuestLine.GetAvailableQuestLines
        and C_QuestLine.GetAvailableQuestLines(mapID)
    local quests = C_QuestLog.GetQuestsOnMap(mapID)
    local showLowLevel = not C_Minimap.IsFilteredOut(Enum.MinimapTrackingFilter.TrivialQuests)
    local seen, points = {}, {}
    local count = 0
    local function Add(entry)
        local id = entry.questID
        if not id or id <= 0 or C_QuestLog.IsQuestFlaggedCompleted(id)
            or (C_QuestLog.IsOnQuest(id) and C_QuestLog.IsComplete(id)) then return end
        if not showLowLevel and C_QuestLog.IsQuestTrivial(id) then return end
        if not seen[id] then
            seen[id] = true
            count = count + 1
        end
        local x, y = entry.x, entry.y
        if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 and (x > 0 or y > 0) then
            points[#points + 1] = { x = x, y = y }
        end
    end
    -- Match the native offer provider's source priority. One quest may occur in all three.
    local offerIDs = {}
    local function AddOffer(offer)
        if not offer or not offer.questID or offerIDs[offer.questID] or offer.inProgress then return end
        if offer.isHidden and not C_Minimap.IsTrackingHiddenQuests() then return end
        if offer.startMapID and offer.startMapID > 0 and offer.startMapID ~= mapID
            and not C_Map.GetMapRectOnMap(offer.startMapID, mapID) then return end
        offerIDs[offer.questID] = true
        Add(offer)
    end
    for _, offer in ipairs(offers or {}) do AddOffer(offer) end
    local forced = C_QuestLine and C_QuestLine.GetForceVisibleQuests(mapID)
    for _, id in ipairs(forced or {}) do
        if not offerIDs[id] then AddOffer(C_QuestLine.GetQuestLineInfo(id, mapID)) end
    end
    local tasks = C_TaskQuest.GetQuestsOnMap(mapID)
    for _, task in ipairs(tasks or {}) do
        if task.isQuestStart then AddOffer(task) end
    end
    for _, quest in ipairs(quests or {}) do
        if not quest.isMapIndicatorQuest then Add(quest) end
    end
    local starts = addon.questStarts[mapID]
    if starts then
        local level, faction = UnitLevel("player"), UnitFactionGroup("player")
        local _, _, race = UnitRace("player")
        local _, _, class = UnitClass("player")
        for _, start in ipairs(starts) do
            if not seen[start.questID] and CanOffer(start, level, faction, race, class) then
                Add(start)
            end
        end
    end
    table.sort(points, function(a, b)
        if a.x == b.x then return a.y < b.y end
        return a.x < b.x
    end)
    cached = { count = (starts or offers or quests or tasks or forced) and count, points = points }
    counts[mapID] = cached
    return cached
end

local markers = {}
local lastData, lastWidth, lastHeight, lastScale
local function RefreshMarkers()
    local map = WorldMapFrame
    local canvas = map and map.ScrollContainer and map.ScrollContainer.Child
    local data = QuestCountsEnabled() and map and map:IsShown() and map.mapID and canvas
        and GetQuestData(map.mapID)
    if not data and not lastData then return end
    local shown = 0
    if data then
        local width, height = canvas:GetSize()
        local scale = map:GetEffectiveScale() / canvas:GetEffectiveScale()
        if data == lastData and width == lastWidth and height == lastHeight
            and scale == lastScale then return end
        lastWidth, lastHeight, lastScale = width, height, scale
        local anchors = {}
        for _, point in ipairs(data.points) do
            local nearby = false
            for _, anchor in ipairs(anchors) do
                local dx = (point.x - anchor.x) * width / scale
                local dy = (point.y - anchor.y) * height / scale
                if dx * dx + dy * dy <= 40 * 40 then
                    nearby = true
                    break
                end
            end
            if not nearby then
                shown = shown + 1
                anchors[shown] = point
                local marker = markers[shown]
                if not marker then
                    marker = CreateFrame("Frame", nil, canvas)
                    marker:EnableMouse(false)
                    marker:SetSize(16, 16)
                    local icon = marker:CreateTexture(nil, "OVERLAY")
                    icon:SetAllPoints()
                    icon:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
                    markers[shown] = marker
                end
                marker:SetFrameLevel(canvas:GetFrameLevel() + 40)
                marker:SetScale(scale)
                marker:ClearAllPoints()
                marker:SetPoint("CENTER", canvas, "TOPLEFT", point.x * width / scale, -point.y * height / scale)
                marker:Show()
            end
        end
    end
    lastData = data
    for i = shown + 1, #markers do markers[i]:Hide() end
end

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
    local count = data.count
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
events:RegisterEvent("QUESTLINE_UPDATE")
events:RegisterEvent("QUEST_POI_UPDATE")
events:RegisterEvent("MINIMAP_UPDATE_TRACKING")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:RegisterEvent("QUEST_TURNED_IN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("QUEST_DATA_LOAD_RESULT")
events:SetScript("OnEvent", function(_, event, requestRequired)
    counts = {}
    if event == "QUESTLINE_UPDATE" and requestRequired then requested = {} end
end)
local elapsed = 0
events:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed >= 0.1 then
        elapsed = 0
        RefreshCount()
        RefreshMarkers()
        RefreshCheckbox()
    end
end)
