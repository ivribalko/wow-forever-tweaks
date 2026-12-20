-- QuestieDB is required only for the map and tracker. Other features can load independently.
local name, addon = ...
local db = GetLibQuestieDB and GetLibQuestieDB(6, name)
if not db then return end

local quest = db.Quest
local zones = db.Support.Get("ZoneDB").private
local mapIDs = {}
-- ZoneDB publishes Lua table literals. Read just the numeric entries, including overrides.
for _, source in ipairs({ zones.areaIdToUiMapId, zones.areaIdToUiMapIdOverride }) do
    for area, map in source:gmatch("%[(%d+)%]%s*=%s*(%d+)") do
        mapIDs[tonumber(area)] = tonumber(map)
    end
end

local catalog = { quest = quest, enums = db.Enum }
addon.questCatalog = catalog
local empty = {}
local destinations = {}

-- Use one representative spawn per source and map. A roaming creature can have
-- hundreds of spawn points, which would otherwise cover the entire map.
local function Locations(id, stage)
    local result, seen = {}, {}
    local function AddSpawns(spawns, itemMaps)
        for area, coords in pairs(spawns or empty) do
            local map = mapIDs[area]
            if map and map > 0 and not (itemMaps and itemMaps[map]) then
                for _, xy in ipairs(coords) do
                    local x, y = xy[1], xy[2]
                    if x and y and x > 0 and y > 0 and x <= 100 and y <= 100 then
                        result[map] = result[map] or {}
                        if itemMaps then itemMaps[map] = true end
                        table.insert(result[map], { id = id, x = x / 100, y = y / 100 })
                        break
                    end
                end
            end
        end
    end
    local function AddSources(entity, ids, itemMaps)
        for _, source in ipairs(ids or empty) do
            local key = entity == db.Npc and source or -source
            if not seen[key] then
                seen[key] = true
                AddSpawns(entity.spawns(source), itemMaps)
            end
        end
    end
    local function AddItem(item)
        -- A single item can drop from dozens of different creatures in one zone.
        local itemMaps = {}
        AddSources(db.Npc, db.Item.npcDrops(item), itemMaps)
        AddSources(db.Object, db.Item.objectDrops(item), itemMaps)
        AddSources(db.Npc, db.Item.vendors(item), itemMaps)
    end
    if stage == "active" then
        local objectives = quest.objectives(id) or empty
        for _, row in ipairs(objectives[1] or empty) do AddSpawns(db.Npc.spawns(row[1])) end
        for _, row in ipairs(objectives[2] or empty) do AddSpawns(db.Object.spawns(row[1])) end
        for _, row in ipairs(objectives[3] or empty) do AddItem(row[1]) end
        for _, row in ipairs(objectives[5] or empty) do AddSources(db.Npc, row[1]) end
        local trigger = quest.triggerEnd(id)
        if trigger then AddSpawns(trigger[2]) end
        -- Delivery quests may have no intermediate objective.
        if next(result) then return result end
    end
    local sources
    if stage == "start" then
        sources = quest.startedBy(id)
    else
        sources = quest.finishedBy(id)
    end
    if sources then
        AddSources(db.Npc, sources[1])
        AddSources(db.Object, sources[2])
        for _, item in ipairs(sources[3] or empty) do AddItem(item) end
    end
    return result
end

function catalog.Destinations(id)
    local stage = C_QuestLog.IsComplete(id) and "complete" or "active"
    local cached = destinations[id]
    if not cached or cached.stage ~= stage then
        cached = { stage = stage, maps = Locations(id, stage) }
        destinations[id] = cached
    end
    return cached.maps
end

function catalog.IsLocal(id, maps)
    if not next(maps) then return end
    local locations = catalog.Destinations(id)
    for map in pairs(maps) do
        if locations[map] then return true end
    end
    if next(locations) then return false end
    return maps[mapIDs[quest.zoneOrSort(id)]]
end

local function Started(id)
    return C_QuestLog.IsOnQuest(id) or C_QuestLog.IsQuestFlaggedCompleted(id)
end

local chainParents = {}

function catalog.CanStart(id, level)
    local max = quest.requiredMaxLevel(id)
    if level < quest.requiredLevel(id) or (max > 0 and level > max) then return false end
    local minimum = quest.requiredMinRep(id)
    if minimum then
        local faction = C_Reputation.GetFactionDataByID(minimum[1])
        if faction and faction.currentStanding and faction.currentStanding < minimum[2] then return false end
    end
    local parent = quest.parentQuest(id)
    local disabled = quest.disabledByQuest(id)
    local first = quest.availableStartingWith(id)
    local last = quest.availableUntilCompleted(id)
    local target = quest.breadcrumbForQuestId(id)
    local followUp = quest.nextQuestInChain(id)
    if (parent > 0 and not C_QuestLog.IsOnQuest(parent))
        or (followUp > 0 and Started(followUp))
        or (disabled > 0 and C_QuestLog.IsOnQuest(disabled))
        or (first > 0 and not Started(first)) or (last > 0 and Started(last))
        or (target > 0 and Started(target)) then return false end
    for _, other in ipairs(quest.exclusiveTo(id) or empty) do
        if Started(other) then return false end
    end
    local group = quest.preQuestGroup(id)
    for _, required in ipairs(group or empty) do
        if not C_QuestLog.IsQuestFlaggedCompleted(required) then return false end
    end
    local alternatives = quest.preQuestSingle(id)
    -- Explicit unlock rules take precedence over inferred chain links.
    if not alternatives and not group and parent == 0 and first == 0 then
        alternatives = chainParents[id]
    end
    if not alternatives then return true end
    for _, required in ipairs(alternatives) do
        if C_QuestLog.IsQuestFlaggedCompleted(required) then return true end
    end
    return false
end

-- Forever race masks extend beyond the 32 bits handled by bit.band.
local function Allows(mask, flag)
    return mask == 0 or (flag and math.floor(mask / flag) % 2 == 1)
end

-- Build lazily in small batches. Publish only complete indexes so opening the
-- map never shows a partial count or a misleading empty zone.
local building
function catalog.RequestStarts()
    if building or catalog.starts then return end
    local _, _, race = UnitRace("player")
    local _, _, class = UnitClass("player")
    if not race or not class then return end
    local raceFlag, classFlag = db.Enum.raceMaskById[race], 2 ^ (class - 1)
    local ids, index, starts = quest.GetAllIds(), 1, {}
    local parents = {}
    building = starts
    local function Step()
        if building ~= starts then return end
        local deadline = debugprofilestop() + 2
        while index <= #ids do
            local id = ids[index]
            index = index + 1
            if Allows(quest.requiredRaces(id), raceFlag) and Allows(quest.requiredClasses(id), classFlag) then
                -- Optional breadcrumbs can be skipped even when marked as chain links.
                local nextID = quest.nextQuestInChain(id)
                if nextID > 0 and nextID ~= id and quest.breadcrumbForQuestId(id) ~= nextID then
                    parents[nextID] = parents[nextID] or {}
                    table.insert(parents[nextID], id)
                end
                for map, points in pairs(Locations(id, "start")) do
                    starts[map] = starts[map] or {}
                    starts[map][id] = points
                end
            end
            if debugprofilestop() >= deadline then return C_Timer.After(0, Step) end
        end
        chainParents, catalog.starts, building = parents, starts, nil
    end
    C_Timer.After(0, Step)
end

if db.RegisterCorrectionsChangedCallback then
    db.RegisterCorrectionsChangedCallback(name, function()
        catalog.starts, building, destinations = nil, nil, {}
        if catalog.RefreshTracker then catalog.RefreshTracker() end
    end)
end
