local _, addon = ...
-- Copy location data without changing the map used by Blizzard's quest POIs.
local function ReadZone()
    local mapID = C_Map.GetBestMapForUnit("player")
    local inInstance = IsInInstance()
    local names, maps = {}, {}
    local function AddName(name)
        if name and name ~= "" then names[name] = true end
    end
    AddName(GetRealZoneText())
    AddName(GetZoneText())
    if inInstance then AddName(GetInstanceInfo()) end
    local info = mapID and C_Map.GetMapInfo(mapID)
    -- Outdoors, subzones share their zone's quests; never ascend to a continent.
    while not inInstance and info and info.mapType > Enum.UIMapType.Zone do
        local parent = C_Map.GetMapInfo(info.parentMapID)
        if not parent or parent.mapType < Enum.UIMapType.Zone then break end
        info = parent
        mapID = info.mapID
    end
    -- A mapless instance can report its outdoor entrance map; ignore that map.
    if info and info.mapType >= Enum.UIMapType.Zone
        and (not inInstance or info.mapType >= Enum.UIMapType.Dungeon) then
        AddName(info.name)
        maps[mapID] = true
        if inInstance then
            local group = C_Map.GetMapGroupID(mapID)
            for _, floor in ipairs(group and C_Map.GetMapGroupMembersInfo(group) or {}) do
                maps[floor.mapID] = true
            end
        end
    end
    return names, maps
end

local questCategory = 116 -- Quests & Zones
local function OpenBrowse()
    if InCombatLockdown() or not C_LFGInfo.CanPlayerUsePremadeGroup() then return end
    if not LFGBrowseFrame then GroupFinderVanillaStyle_LoadUI() end
    if not LFGBrowseFrame or LFGBrowseFrame.searching then return end

    LFGVanilla_ShowFrame(LFGPARENT_BROWSING_TAB_INDEX)
    return LFGBrowseFrame:IsVisible()
end

local function SearchZone()
    if not OpenBrowse() then return end
    local names = ReadZone()
    -- Include lower-level zones without changing the player's level filter.
    for _, id in ipairs(C_LFGList.GetAvailableActivities(questCategory)) do
        local activity = C_LFGList.GetActivityInfoTable(id)
        if activity and (names[activity.fullName] or names[activity.shortName]) then
            LFGBrowseFrame:SetSelectedSearchActivities({ id })
            return
        end
    end
    -- An empty activity selection would search every zone.
    LFGBrowseFrame.CategoryDropdown:SetValue(questCategory)
    LFGBrowseFrame.ActivityDropdown:Reset()
end

local function Normalize(name)
    return (name:lower():gsub("^the ", ""):gsub("[^%w%s\128-\255]", ""):gsub("%s+", " "))
end

local function LocalActivities(category, names)
    local ids, labels = {}, {}
    local function Matches(label)
        if not label or label == "" then return false end
        local text = Normalize(label) .. " "
        for name in pairs(names) do
            if text:sub(1, #name + 1) == name .. " " then return true end
        end
    end
    for _, id in ipairs(C_LFGList.GetAvailableActivities(category) or {}) do
        local info = C_LFGList.GetActivityInfoTable(id)
        if info and (Matches(info.fullName) or Matches(info.shortName)) then
            ids[#ids + 1] = id
            labels[#labels + 1] = info.fullName
        end
    end
    return { ids = ids, label = table.concat(labels, ", ") }
end

local function HideEyeTooltip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

local function CreateEye()
    local button = CreateFrame("Button", nil, Minimap)
    button:SetSize(24, 24)
    button:SetFrameLevel(ForeverTweaksReloadButton:GetFrameLevel())
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetAtlas("groupfinder-eye-single")
    button:SetNormalTexture(icon)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:SetScript("OnLeave", HideEyeTooltip)
    button:SetScript("OnHide", HideEyeTooltip)
    return button
end

local eye, instances = CreateEye(), CreateEye()
local eyes = { eye, instances }
eye:SetScript("OnClick", SearchZone)
eye:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Find groups in the current zone")
    GameTooltip:Show()
end)

local primary, secondary
instances:Hide()
instances:SetPoint("TOP", Minimap, "BOTTOM", 0, -6)
instances:GetNormalTexture():SetVertexColor(0.35, 0.8, 1)
instances:RegisterForClicks("LeftButtonUp", "RightButtonUp")
instances:SetScript("OnClick", function(_, key)
    local selection = primary
    if key == "RightButton" then selection = secondary end
    if selection and OpenBrowse() then
        LFGBrowseFrame:SetSelectedSearchActivities(selection.ids)
    end
end)
instances:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Find groups for local instances")
    GameTooltip:AddLine("Left-click: " .. primary.label, 1, 1, 1, true)
    if secondary then GameTooltip:AddLine("Right-click: " .. secondary.label, 1, 1, 1, true) end
    GameTooltip:Show()
end)

local lastOffset
local function LayoutEyes()
    local offset = primary and 28 or 14
    if offset == lastOffset then return end
    lastOffset = offset
    eye:ClearAllPoints()
    eye:SetPoint("TOP", Minimap, "BOTTOM", -offset, -6)
    ForeverTweaksReloadButton:ClearAllPoints()
    ForeverTweaksReloadButton:SetPoint("TOP", Minimap, "BOTTOM", offset, -6)
    instances:SetShown(primary ~= nil)
end

local function RefreshInstances()
    local names, maps = ReadZone()
    local localNames = {}
    if IsInInstance() then
        for name in pairs(names) do localNames[Normalize(name)] = true end
    else
        for mapID in pairs(maps) do
            for name in pairs(addon.GetZoneInstanceNames(mapID)) do localNames[Normalize(name)] = true end
        end
    end
    primary, secondary = nil, nil
    if next(localNames) then
        -- Blizzard only accepts activities from the first selected category.
        local dungeons = LocalActivities(2, localNames)
        local raids = LocalActivities(114, localNames)
        if #dungeons.ids > 0 then primary = dungeons end
        if #raids.ids > 0 then
            if primary then secondary = raids else primary = raids end
        end
    end
    LayoutEyes()
end

LayoutEyes()
local dirty, elapsed = false, 0
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
    "ZONE_CHANGED_INDOORS", "LFG_LIST_AVAILABILITY_UPDATE", "PLAYER_LEVEL_UP" }) do
    eye:RegisterEvent(event)
end
eye:SetScript("OnEvent", function() dirty = true end)
eye:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.1 then return end
    elapsed = 0
    if dirty and not InCombatLockdown() then
        dirty = false
        RefreshInstances()
    end
    local enabled = not InCombatLockdown() and not (LFGBrowseFrame and LFGBrowseFrame.searching)
    for _, button in ipairs(eyes) do
        button:SetEnabled(enabled)
        button:EnableMouse(button:GetEffectiveAlpha() > 0)
        button:GetNormalTexture():SetAlpha(enabled and 1 or 0.4)
    end
end)

local catalog = addon.questCatalog
if not catalog then return end

-- Filter and sort native quest watches without replacing tracker Lua methods.
local events = CreateFrame("Frame")
local queued = false
local sorting = false
local lastRejectedOrder, promotedQuest
local worldReady = false
local refreshGeneration = 0
local restoreLocationWatches = true
local manualQuest, manualComplete, selecting

local function FilterQuestWatches()
    local names, maps = ReadZone()
    if not next(names) and not next(maps) then return end
    if type(ForeverTweaksHiddenQuestWatches) ~= "table" then
        ForeverTweaksHiddenQuestWatches = {}
    end
    local hidden = ForeverTweaksHiddenQuestWatches
    local candidates = {}
    for id in pairs(hidden) do candidates[id] = true end
    if restoreLocationWatches then
        -- Login/reload can start with neither native watches nor saved hidden
        -- watches. Seed from the log instead of requiring a zone transition.
        local count, questCount = C_QuestLog.GetNumQuestLogEntries()
        local loaded = questCount and questCount > 0
        local restored = {}
        for index = 1, count do
            local info = C_QuestLog.GetInfo(index)
            if not info then
                loaded = false
            elseif not info.isHeader and not info.isHidden and info.questID then
                restored[info.questID] = true
            end
        end
        if loaded then
            for id in pairs(restored) do
                candidates[id] = true
                hidden[id] = true
            end
            restoreLocationWatches = false
        end
    end
    for index = 1, C_QuestLog.GetNumQuestWatches() do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(index)
        if id then candidates[id] = true end
    end
    for id in pairs(candidates) do
        -- Missing login data is not evidence that a saved quest was abandoned.
        -- QUEST_REMOVED clears saved intent when a quest actually leaves the log.
        if C_QuestLog.IsOnQuest(id) then
            local matches = catalog.IsLocal(id, maps)
            if matches == nil then
                -- Named dungeon headers cover instances without usable maps.
                local headerIndex = C_QuestLog.GetHeaderIndexForQuest(id)
                local header = headerIndex and C_QuestLog.GetInfo(headerIndex)
                matches = header and names[header.title]
            end
            if matches then
                if hidden[id] then
                    C_QuestLog.AddQuestWatch(id)
                    if C_QuestLog.GetQuestWatchType(id) ~= nil then hidden[id] = nil end
                end
            else
                -- Persist intent before removing the native watch, including reloads.
                hidden[id] = true
                if C_QuestLog.GetQuestWatchType(id) ~= nil then
                    C_QuestLog.RemoveQuestWatch(id)
                end
            end
        end
    end
end

local function ReadWatches()
    local entries = {}
    for index = 1, C_QuestLog.GetNumQuestWatches() do
        local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(index)
        if not questID then
            return
        end
        local level = catalog.quest.questLevel(questID)
        if (issecretvalue and issecretvalue(level)) or type(level) ~= "number" or level <= 0 then
            level = math.huge
        end
        entries[index] = { id = questID, level = level, index = index }
    end
    return entries
end

local sortDeferred = false
local function TrackerBusy()
    -- Blizzard reinserts fading rows in their previous order. Moving watches
    -- across a cached row can make the layout anchor it twice in one pass.
    return (QuestObjectiveTracker and (QuestObjectiveTracker.numCachedBlocks or 0) > 0)
        or (QuestFrame and QuestFrame:IsShown()) or (GossipFrame and GossipFrame:IsShown())
end

local function SortQuestWatches()
    queued = false
    if not worldReady or not IsLoggedIn() or InCombatLockdown() or sorting then
        return
    end
    sortDeferred = TrackerBusy() or false
    if sortDeferred then return end
    sorting = true
    FilterQuestWatches()
    sorting = false
    local entries = ReadWatches()
    if not entries or #entries < 2 then
        return
    end
    local selectedQuest = C_SuperTrack.GetSuperTrackedQuestID()
    -- Keep the promotion until selection changes. Sorting it back as soon as
    -- its block appears would push it offscreen again on the next layout.
    if promotedQuest ~= selectedQuest then promotedQuest = nil end
    local tracker = QuestObjectiveTracker
    if selectedQuest and selectedQuest > 0 and tracker and tracker:IsVisible()
        and not tracker:IsCollapsed() and tracker:HasSkippedBlocks()
        and not tracker:GetExistingBlock(selectedQuest)
        and C_QuestLog.GetQuestWatchType(selectedQuest) ~= nil then
        promotedQuest = selectedQuest
    end
    table.sort(entries, function(a, b)
        if a.id == promotedQuest or b.id == promotedQuest then
            return a.id == promotedQuest and b.id ~= promotedQuest
        end
        if a.level ~= b.level then
            return a.level < b.level
        end
        return a.index < b.index
    end)
    local desiredIDs = {}
    local changed = false
    for index, entry in ipairs(entries) do
        desiredIDs[index] = tostring(entry.id)
        changed = changed or entry.index ~= index
    end
    if not changed then
        lastRejectedOrder = nil
        return
    end
    local desiredOrder = table.concat(desiredIDs, ",")
    if desiredOrder == lastRejectedOrder then
        return
    end

    -- Native add/remove APIs keep the next tracker rebuild in Blizzard's context.
    -- AddQuestWatch inserts at the front, so replay the desired order backwards.
    sorting = true
    for index = #entries, 1, -1 do
        local entry = entries[index]
        C_QuestLog.RemoveQuestWatch(entry.id)
        C_QuestLog.AddQuestWatch(entry.id)
    end
    if selectedQuest and C_SuperTrack.GetSuperTrackedQuestID() ~= selectedQuest then
        C_SuperTrack.SetSuperTrackedQuestID(selectedQuest)
    end
    sorting = false

    -- Some client builds may impose their own insertion order. Do not keep cycling
    -- watches in response to the events generated by an unsuccessful reorder.
    local accepted = C_QuestLog.GetNumQuestWatches() == #entries
    for index, entry in ipairs(entries) do
        if C_QuestLog.GetQuestIDForQuestWatchIndex(index) ~= entry.id then
            accepted = false
            break
        end
    end
    if not accepted then
        lastRejectedOrder = desiredOrder
    else
        lastRejectedOrder = nil
    end
end

local function QueueSort()
    if sorting or queued then
        return
    end
    queued = true
    C_Timer.After(0, SortQuestWatches)
end

catalog.RefreshTracker = QueueSort

-- A resize or a longer objective can displace a quest without a watch change.
if QuestObjectiveTracker then
    hooksecurefunc(QuestObjectiveTracker, "EndLayout", function(tracker)
        if tracker:HasSkippedBlocks() then QueueSort() end
    end)
end

-- QuestieDB points are representative spawns. Convert them to world yards
-- so they can be compared with native squared distances on the same map.
local function QuestDistance(id, map, player)
    if C_QuestLog.GetDistanceSqToQuest then
        local distance, sameContinent = C_QuestLog.GetDistanceSqToQuest(id)
        if distance and distance >= 0 and sameContinent then return distance end
    end
    if not player then return end
    local closest
    for _, point in ipairs(catalog.Destinations(id)[map] or {}) do
        local _, target = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(point.x, point.y))
        if target then
            local dx, dy = target.x - player.x, target.y - player.y
            local distance = dx * dx + dy * dy
            if not closest or distance < closest then closest = distance end
        end
    end
    return closest
end

local function SelectClosestQuest()
    if not worldReady or sorting or queued or InCombatLockdown() or UnitIsDeadOrGhost("player")
        or (ForeverTweaksQuickMenuFrame and ForeverTweaksQuickMenuFrame:IsShown()) then return end
    if C_SuperTrack.IsSuperTrackingAnything() and not C_SuperTrack.IsSuperTrackingQuest() then return end
    local current = C_SuperTrack.GetSuperTrackedQuestID()
    if manualQuest then
        if current == manualQuest and C_QuestLog.IsOnQuest(current)
            and (manualComplete or not C_QuestLog.IsComplete(current)) then return end
        manualQuest = nil
    end
    local count = C_QuestLog.GetNumQuestWatches()
    if count == 0 then return end
    local map = C_Map.GetBestMapForUnit("player")
    local position = map and C_Map.GetPlayerMapPosition(map, "player")
    local player
    if position then
        local _, world = C_Map.GetWorldPosFromMapPos(map, position)
        player = world
    end
    local best, nearest, currentDistance
    for index = 1, count do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(index)
        if id and C_QuestLog.IsOnQuest(id) then
            local distance = QuestDistance(id, map, player)
            if id == current then currentDistance = distance end
            if distance and (not nearest or distance < nearest) then
                best, nearest = id, distance
            end
        end
    end
    -- Require a 20% improvement in linear distance before switching.
    if not best or best == current or (currentDistance and nearest >= currentDistance * 0.8 ^ 2) then return end
    selecting = true
    C_SuperTrack.SetSuperTrackedQuestID(best)
    selecting = false
end

-- Observe the setter directly so a delayed tracking event cannot turn our
-- own selection into a manual lock. Acceptance can also select a quest in
-- the same frame, before or after our QUEST_ACCEPTED handler.
local accepting
hooksecurefunc(C_SuperTrack, "SetSuperTrackedQuestID", function(id)
    if not worldReady or selecting or sorting or id == accepting then return end
    manualQuest = id and id > 0 and id or nil
    manualComplete = manualQuest and C_QuestLog.IsComplete(manualQuest)
end)

C_Timer.NewTicker(1, function()
    if not worldReady or InCombatLockdown() or TrackerBusy() then return end
    if sortDeferred then
        QueueSort()
    else
        SelectClosestQuest()
    end
end)

-- Zone changes also cause Blizzard to sort watches by its native criteria.
hooksecurefunc(C_QuestLog, "SortQuestWatches", QueueSort)
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
    "PLAYER_LEAVING_WORLD", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "SUPER_TRACKING_CHANGED", "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "ZONE_CHANGED",
    "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "QUEST_POI_UPDATE" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, questID)
    if event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
        manualQuest = nil
    end
    if event == "PLAYER_LEAVING_WORLD" then
        worldReady = false
        refreshGeneration = refreshGeneration + 1
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        worldReady = true
        refreshGeneration = refreshGeneration + 1
        local generation = refreshGeneration
        -- Map names, quest headers, and POIs can settle after the login events.
        -- Retry briefly even if the client emits no subsequent zone change.
        local remaining = 10
        local function RefreshLoginLocation()
            if generation ~= refreshGeneration or not worldReady then return end
            QueueSort()
            remaining = remaining - 1
            if remaining > 0 then C_Timer.After(1, RefreshLoginLocation) end
        end
        C_Timer.After(1, RefreshLoginLocation)
    elseif event == "QUEST_ACCEPTED" and questID then
        accepting = questID
        if manualQuest == questID then manualQuest = nil end
        C_Timer.After(0, function() accepting = nil end)
        ForeverTweaksHiddenQuestWatches = ForeverTweaksHiddenQuestWatches or {}
        ForeverTweaksHiddenQuestWatches[questID] = true
    elseif event == "QUEST_REMOVED" then
        if type(ForeverTweaksHiddenQuestWatches) == "table" then
            ForeverTweaksHiddenQuestWatches[questID] = nil
        end
    end
    QueueSort()
end)
