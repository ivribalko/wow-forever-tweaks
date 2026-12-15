local iconSize = 20 / 1.5 -- Match the visible flight-point artwork.
local markers = {}
local lastMapID, lastWidth, lastHeight, lastScale
local dirty = true
local retryAt = 0

local function CollectTurnIns(mapID)
    local positions, seen = {}, {}
    local function Collect(sourceID)
        local left, right, top, bottom = 0, 1, 0, 1
        if sourceID ~= mapID then
            left, right, top, bottom = C_Map.GetMapRectOnMap(sourceID, mapID)
            if not bottom or left == right or top == bottom then return end
        end
        for _, quest in ipairs(C_QuestLog.GetQuestsOnMap(sourceID) or {}) do
            local id = quest.questID
            if id and not seen[id] and not quest.isMapIndicatorQuest
                and quest.x and quest.y and C_QuestLog.IsOnQuest(id) and C_QuestLog.IsComplete(id) then
                local x = left + quest.x * (right - left)
                local y = top + quest.y * (bottom - top)
                if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                    positions[#positions + 1] = { questID = id, x = x, y = y }
                    seen[id] = true
                end
            end
        end
    end
    Collect(mapID)
    for _, child in ipairs(C_Map.GetMapChildrenInfo(mapID, Enum.UIMapType.Zone, true) or {}) do
        Collect(child.mapID)
    end
    return positions
end

local positions = {}
local function Refresh()
    local map = WorldMapFrame
    local mapID = map and map:IsShown() and map:GetMapID()
    local info = mapID and C_Map.GetMapInfo(mapID)
    if not info or (info.mapType ~= Enum.UIMapType.World and info.mapType ~= Enum.UIMapType.Continent) then
        if lastMapID then
            for _, marker in ipairs(markers) do marker:Hide() end
            lastMapID = nil
        end
        return
    end
    local canvas = map:GetCanvas()
    local width, height = canvas:GetSize()
    local scale = map:GetEffectiveScale() / canvas:GetEffectiveScale()
    if dirty or lastMapID ~= mapID or GetTime() >= retryAt then
        positions = CollectTurnIns(mapID)
        dirty = false
        retryAt = GetTime() + 5
    elseif width == lastWidth and height == lastHeight and scale == lastScale then
        return
    end
    lastMapID, lastWidth, lastHeight, lastScale = mapID, width, height, scale
    local level = map:GetPinFrameLevelsManager():GetValidFrameLevel("PIN_FRAME_LEVEL_DUNGEON_ENTRANCE") + 1
    for index, point in ipairs(positions) do
        local marker = markers[index]
        if not marker then
            marker = CreateFrame("Button", nil, canvas, "POIButtonTemplate")
            marker:EnableMouse(false)
            marker.shouldShowGlow = false
            marker.Display:ClearAllPoints()
            marker.Display:SetPoint("CENTER")
            markers[index] = marker
        end
        marker:SetQuestID(point.questID)
        marker:SetSelected(point.questID == C_SuperTrack.GetSuperTrackedQuestID())
        marker:SetStyle(POIButtonUtil.GetStyle(point.questID))
        marker:UpdateButtonStyle()
        marker:SetFrameLevel(level)
        local texture = marker.NormalTexture
        local extent = math.max(texture:GetWidth(), texture:GetHeight())
        local markerScale = scale * iconSize / (extent > 0 and extent or iconSize)
        marker:SetScale(markerScale)
        marker:ClearAllPoints()
        marker:SetPoint("CENTER", canvas, "TOPLEFT", point.x * width / markerScale, -point.y * height / markerScale)
        marker:Show()
    end
    for index = #positions + 1, #markers do markers[index]:Hide() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:RegisterEvent("QUEST_TURNED_IN")
events:RegisterEvent("SUPER_TRACKING_CHANGED")
events:SetScript("OnEvent", function() dirty = true end)
local elapsed = 0
events:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed >= 0.1 then
        elapsed = 0
        Refresh()
    end
end)
