-- Save quest evidence for offline item reviews without changing selection or watches.
local frame = CreateFrame("Frame")

local function capture()
    local entries, total = C_QuestLog.GetNumQuestLogEntries()
    local active, count = {}, 0
    local partial = total == nil
    for index = 1, entries do
        local info = C_QuestLog.GetInfo(index)
        if not info then
            partial = true
        elseif not info.isHeader then
            local id = info.questID
            if id and id > 0 and not active[id] then
                local objectives = C_QuestLog.GetQuestObjectives(id)
                local link = GetQuestLogSpecialItemInfo(index)
                active[id] = {
                    title = info.title,
                    objectives = objectives,
                    complete = C_QuestLog.IsComplete(id),
                    readyForTurnIn = C_QuestLog.ReadyForTurnIn(id),
                    specialItemLink = link,
                }
                if not objectives or not info.title or info.title == "" then partial = true end
                count = count + 1
            else
                partial = true
            end
        end
    end

    -- Collapsed sections or loading data can omit rows. Retain earlier evidence
    -- only for quests the client still reports as active.
    local previous = ForeverTweaksQuests
    if total and count < total then partial = true end
    if partial and previous then
        for id, quest in pairs(previous.active or {}) do
            if not active[id] and C_QuestLog.IsOnQuest(id) then active[id] = quest end
        end
    end
    ForeverTweaksQuests = {
        updated = time(),
        partial = partial,
        total = total,
        active = active,
        completed = previous and previous.completed,
    }
end

local function refresh()
    frame:SetScript("OnUpdate", nil)
    capture()
end

frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_ENTERING_WORLD" then
        self:RegisterEvent("QUEST_LOG_UPDATE")
        self:RegisterEvent("QUEST_ACCEPTED")
        self:RegisterEvent("QUEST_REMOVED")
        self:RegisterEvent("PLAYER_LOGOUT")
    elseif event == "PLAYER_LOGOUT" then
        refresh()
        -- Completion history can be large. Read it once when writing the save.
        ForeverTweaksQuests.completed = C_QuestLog.GetAllCompletedQuestIDs()
        return
    end
    self:SetScript("OnUpdate", refresh)
end)
