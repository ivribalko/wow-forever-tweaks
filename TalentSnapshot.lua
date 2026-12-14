local frame = CreateFrame("Frame")

local function readSpec(group)
    local configID = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(group)
    if not configID or configID <= 0 then return end
    local config = C_Traits.GetConfigInfo(configID)
    if not config or #config.treeIDs == 0 or C_Traits.ConfigHasStagedChanges(configID) then return end

    local talents = {}
    for _, treeID in ipairs(config.treeIDs) do
        local nodes = C_Traits.GetTreeNodes(treeID)
        if not nodes or #nodes == 0 then return end
        for _, nodeID in ipairs(nodes) do
            local node = C_Traits.GetNodeInfo(configID, nodeID)
            if not node or node.ID ~= nodeID then return end
            if node.activeRank > 0 then
                local active = node.activeEntry
                local entry = active and C_Traits.GetEntryInfo(configID, active.entryID)
                if not entry then return end
                local definition = entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
                if entry.definitionID and not definition then return end
                local spellID = definition and definition.spellID
                local name = definition and definition.overrideName
                if not name or name == "" then
                    name = spellID and C_Spell.GetSpellName(spellID)
                end
                if spellID and not name then return end
                talents[nodeID] = {
                    name = name,
                    spellID = spellID,
                    entryID = active.entryID,
                    rank = node.activeRank,
                    maxRank = node.maxRanks,
                }
            end
        end
    end
    return { updated = time(), talents = talents }
end

local function capture()
    frame:SetScript("OnUpdate", nil)
    local count = GetNumSpecGroups()
    local active = C_SpecializationInfo.GetActiveSpecGroup()
    if not active or active < 1 or active > count then return end
    local db = ForeverTweaksTalents or { specs = {}, stale = {} }
    db.activeGroup = active
    db.groupCount = count
    db.class = select(2, UnitClass("player"))
    db.level = UnitLevel("player")
    for group = 1, count do
        -- A temporarily unavailable config must not prevent reading the other spec.
        local ok, snapshot = pcall(readSpec, group)
        if ok and snapshot then
            db.specs[group] = snapshot
        end
        db.stale[group] = not (ok and snapshot)
    end
    ForeverTweaksTalents = db
end

frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_ENTERING_WORLD" then
        self:RegisterEvent("TRAIT_CONFIG_UPDATED")
        self:RegisterEvent("TRAIT_CONFIG_LIST_UPDATED")
        self:RegisterEvent("ACTIVE_COMBAT_CONFIG_CHANGED")
        self:RegisterEvent("PLAYER_LOGOUT")
        C_Timer.After(2, capture)
    elseif event == "PLAYER_LOGOUT" then
        capture()
        return
    end
    self:SetScript("OnUpdate", capture)
end)
