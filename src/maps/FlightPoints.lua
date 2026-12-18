-- Using the native provider and pin pool for extra flight points broke controller focus on map close.
local pinTemplate = "FlightPointPinTemplate"
local markers = {}
local _, addon = ...
local cachedMapID
local cachedNodes
local refreshPending = true

local function FlightPointsEnabled()
    return ForeverTweaksFlightPointsEnabled ~= false
end

local function ToggleFlightPoints()
    ForeverTweaksFlightPointsEnabled = not FlightPointsEnabled()
    refreshPending = true
end

addon.RegisterMapFilter(2, "Flight Points", FlightPointsEnabled, ToggleFlightPoints,
    "Show flight points available to your faction. Dim icons mark flight points you haven't discovered yet.")

local function IsFriendlyNode(node)
    local faction = UnitFactionGroup("player")
    return node.faction == Enum.FlightPathFaction.Neutral
        or (node.faction == Enum.FlightPathFaction.Horde and faction == "Horde")
        or (node.faction == Enum.FlightPathFaction.Alliance and faction == "Alliance")
end

local function HideTooltip(marker)
    if GameTooltip:IsOwned(marker) then
        GameTooltip:Hide()
    end
end

local function ShowTooltip(marker)
    local node = marker.node
    if not node then
        return
    end
    GameTooltip:SetOwner(marker, "ANCHOR_RIGHT")
    GameTooltip:SetText(node.name)
    if node.isUndiscovered then
        local description = UNDISCOVERED_NEUTRAL_FLIGHTPOINT
        if node.faction == Enum.FlightPathFaction.Horde then
            description = UNDISCOVERED_FACTION_FLIGHTPOINT:format(FACTION_HORDE)
        elseif node.faction == Enum.FlightPathFaction.Alliance then
            description = UNDISCOVERED_FACTION_FLIGHTPOINT:format(FACTION_ALLIANCE)
        end
        GameTooltip:AddLine(description, 1, 0.82, 0, true)
    end
    GameTooltip:Show()
end

local function GetMarker(index, canvas)
    local marker = markers[index]
    if not marker then
        -- Plain visual frames never join native navigation, tag, or pin pools.
        marker = CreateFrame("Frame", nil, canvas)
        marker:SetSize(20, 20)
        marker:SetFrameLevel(canvas:GetFrameLevel() + 20)
        marker:SetMouseClickEnabled(false)
        marker:SetMouseMotionEnabled(true)
        marker.icon = marker:CreateTexture(nil, "ARTWORK")
        marker.icon:SetSize(20 / 1.5, 20 / 1.5)
        marker.icon:SetPoint("CENTER")
        marker:SetScript("OnEnter", ShowTooltip)
        marker:SetScript("OnLeave", HideTooltip)
        marker:SetScript("OnHide", HideTooltip)
        markers[index] = marker
    end
    return marker
end

local function RefreshFlightPoints()
    local map = WorldMapFrame
    if not map or not map:IsShown() or not C_TaxiMap then
        cachedMapID = nil
        return
    end
    local mapID = map:GetMapID()
    if not mapID then
        return
    end
    if mapID ~= cachedMapID or refreshPending then
        cachedNodes = C_TaxiMap.GetTaxiNodesForMap(mapID) or {}
        cachedMapID = mapID
        refreshPending = false
    end

    local enabled = FlightPointsEnabled()
    for pin in map:EnumeratePinsByTemplate(pinTemplate) do
        if pin.poiInfo then
            -- Visual-only writes: never release native pins or invoke providers.
            if pin.Texture then
                pin.Texture:SetAlpha(0)
            end
        end
    end

    local canvas = map:GetCanvas()
    local width, height = canvas:GetSize()
    local scale = map:GetEffectiveScale() / canvas:GetEffectiveScale()
    local markerLevel = math.max(canvas:GetFrameLevel() + 20,
        map:GetPinFrameLevelsManager():GetValidFrameLevel("PIN_FRAME_LEVEL_FLIGHT_POINT"))
    local count = 0
    if enabled then
        for _, node in ipairs(cachedNodes or {}) do
            if IsFriendlyNode(node) then
                local x, y = node.position:GetXY()
                if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                    count = count + 1
                    local marker = GetMarker(count, canvas)
                    if marker.node and marker.node.nodeID ~= node.nodeID then
                        HideTooltip(marker)
                    end
                    marker.node = node
                    marker:SetFrameLevel(markerLevel)
                    marker:SetScale(scale)
                    marker:ClearAllPoints()
                    marker:SetPoint("CENTER", canvas, "TOPLEFT", x * width / scale, -y * height / scale)
                    marker.icon:SetAtlas(node.atlasName)
                    marker.icon:SetAlpha(node.isUndiscovered and 0.55 or 1)
                    marker:Show()
                end
            end
        end
    end
    for index = count + 1, #markers do
        markers[index]:Hide()
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("TAXI_NODE_STATUS_CHANGED")
events:SetScript("OnEvent", function()
    refreshPending = true
end)
local elapsed = 0
events:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed >= 0.1 then
        elapsed = 0
        RefreshFlightPoints()
    end
end)
