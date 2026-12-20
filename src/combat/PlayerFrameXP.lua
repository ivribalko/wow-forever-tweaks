-- Trace watched reputation or earned and rested XP around the inside of the level badge rim.
local xpFill
local restedFill
local levelCircle
local xpSweep
local restedSweep
local xpMouseover
local hookedContainers = setmetatable({}, { __mode = "k" })

local function HideXPTooltip()
    if xpMouseover and GameTooltip:IsOwned(xpMouseover) then
        GameTooltip:Hide()
    end
end

local function GetWatchedProgress()
    local faction = C_Reputation.GetWatchedFactionData()
    if not faction or faction.factionID == 0 or faction.name == "" then
        return
    end

    -- Standing is cumulative and can be negative below Neutral.
    local minimum = faction.currentReactionThreshold
    local maximum = faction.nextReactionThreshold - minimum
    if faction.reaction == MAX_REPUTATION_REACTION or maximum <= 0 then
        return faction, 0, 0
    end
    return faction, faction.currentStanding - minimum, maximum
end

local function ShowXPTooltip()
    if not xpMouseover:IsVisible() then
        return
    end
    local faction, value, range = GetWatchedProgress()
    if faction then
        GameTooltip:SetOwner(xpMouseover, "ANCHOR_RIGHT")
        GameTooltip_SetTitle(GameTooltip, faction.name)
        GameTooltip_AddHighlightLine(GameTooltip, GetText("FACTION_STANDING_LABEL" .. faction.reaction, UnitSex("player")))
        if range > 0 then
            GameTooltip_AddHighlightLine(GameTooltip, REPUTATION_PROGRESS_FORMAT:format(
                BreakUpLargeNumbers(value), BreakUpLargeNumbers(range)))
        end
        GameTooltip:Show()
        return
    end
    local maximum = UnitXPMax("player")
    if maximum <= 0 then
        return
    end
    local current = UnitXP("player")
    -- Reuse the native XP tooltip's localized values and rested-state explanation.
    GameTooltip:SetOwner(xpMouseover, "ANCHOR_RIGHT")
    GameTooltip_SetTitle(GameTooltip, XP_TEXT:format(BreakUpLargeNumbers(current),
        BreakUpLargeNumbers(maximum), math.ceil(current / maximum * 100)))
    local state, name, multiplier = GetRestState()
    if state then
        GameTooltip_AddHighlightLine(GameTooltip, EXHAUST_TOOLTIP1:format(name, multiplier * 100))
        if not IsResting() and (state == 4 or state == 5) then
            GameTooltip_AddHighlightLine(GameTooltip, EXHAUST_TOOLTIP2)
        end
    end
    GameTooltip:Show()
end

local function UpdatePlayerXP()
    if not xpFill then
        return
    end
    local faction, value, range = GetWatchedProgress()
    local maximum = UnitXPMax("player")
    if PlayerFrame.unit ~= "player" or not levelCircle:IsShown() or not PlayerLevelText:IsShown()
        or (not faction and (not GameRulesUtil.CanShowExperienceBar() or maximum <= 0)) then
        xpFill:Hide()
        restedFill:Hide()
        xpMouseover:Hide()
        return
    end

    local progress, rested
    if faction then
        progress = range > 0 and math.max(0, math.min(value / range, 1)) or 1
        rested = 0
        xpFill:SetVertexColor(FACTION_BAR_COLORS[faction.reaction]:GetRGB())
    else
        progress = math.max(0, math.min(UnitXP("player") / maximum, 1))
        rested = math.max(0, math.min((GetXPExhaustion() or 0) / maximum, 1 - progress))
        xpFill:SetVertexColor(0.85, 0.58, 0.08)
    end
    -- The foreground sweep covers the earned portion of the blue rested sweep.
    xpSweep:SetFromPercent(progress)
    xpSweep:SetToPercent(progress)
    restedSweep:SetFromPercent(progress + rested)
    restedSweep:SetToPercent(progress + rested)
    xpFill:SetShown(progress > 0)
    restedFill:SetShown(rested > 0)
    xpMouseover:Show()
    if GameTooltip:IsOwned(xpMouseover) then
        ShowXPTooltip()
    end
end

-- Mask artwork without hooking Blizzard's bar-assignment or animation methods.
local function HideBar(container, index)
    local bar = container.bars and container.bars[index]
    if bar then
        bar:SetAlpha(0)
        bar:EnableMouse(false)
    end
end

local function HideOriginalBars(container)
    local bars = StatusTrackingBarInfo.BarsEnum
    HideBar(container, bars.Experience)
    HideBar(container, bars.Reputation)
    local shown = container.shownBarIndex
    local alpha = (shown == bars.Experience or shown == bars.Reputation) and 0 or 1
    if container.BarFrameTexture then
        container.BarFrameTexture:SetAlpha(alpha)
    end
    if container.HorizontalDividersPool then
        for divider in container.HorizontalDividersPool:EnumerateActive() do
            divider:SetAlpha(alpha)
        end
    end
end

local function InitializePlayerXP()
    if not xpFill and PlayerFrame and PlayerLevelText then
        local content = PlayerFrame.PlayerFrameContent
        local main = content and content.PlayerFrameContentMain
        levelCircle = main and main.LevelBackgroundCircle
        if levelCircle then
            -- Static radial animations clip the hollow ring into arcs without a ticking cooldown.
            local function CreateSweep(red, green, blue, sublevel)
                local fill = main:CreateTexture(nil, "OVERLAY", nil, sublevel)
                fill:SetTexture("Interface\\AddOns\\ForeverTweaks\\assets\\XPRing")
                fill:SetVertexColor(red, green, blue, 1)
                -- Native radial progress starts at the bottom; rotate both sweeps to twelve o'clock.
                fill:SetRotation(math.pi)
                -- Keep native angular bounds and avoid a zero-width shader feather.
                if fill.SetRadialProgressBarFeather then
                    fill:SetRadialProgressBarFeather(0.001)
                end
                fill:SetPoint("TOPLEFT", levelCircle, "TOPLEFT", 6, -6)
                fill:SetPoint("BOTTOMRIGHT", levelCircle, "BOTTOMRIGHT", -6, 6)
                local group = fill:CreateAnimationGroup()
                local sweep = group:CreateAnimation("RadialProgress")
                sweep:SetDuration(1)
                sweep:SetFromPercent(0)
                sweep:SetToPercent(0)
                group:SetLooping("REPEAT")
                group:Play()
                return fill, sweep
            end
            restedFill, restedSweep = CreateSweep(0.15, 0.5, 0.95, 5)
            xpFill, xpSweep = CreateSweep(0.85, 0.58, 0.08, 6)
            PlayerLevelText:SetDrawLayer("OVERLAY", 7)

            -- An unprotected hover-only region leaves player-frame clicks with Blizzard.
            xpMouseover = CreateFrame("Frame", nil, main)
            xpMouseover:SetAllPoints(levelCircle)
            xpMouseover:EnableMouseMotion(true)
            xpMouseover:SetMouseClickEnabled(false)
            xpMouseover:SetScript("OnEnter", ShowXPTooltip)
            xpMouseover:SetScript("OnLeave", HideXPTooltip)
            xpMouseover:SetScript("OnHide", HideXPTooltip)

            for _, name in ipairs({ "PlayerFrame_UpdateRolesAssigned", "PlayerFrame_ToPlayerArt", "PlayerFrame_ToVehicleArt" }) do
                hooksecurefunc(name, UpdatePlayerXP)
            end
        end
    end
    local manager = StatusTrackingBarManager
    if xpFill and manager and manager.barContainers then
        for _, container in ipairs(manager.barContainers) do
            if not hookedContainers[container] then
                -- Native fades can switch bars and rebuild dividers while already shown.
                container:HookScript("OnUpdate", HideOriginalBars)
                hookedContainers[container] = true
            end
            HideOriginalBars(container)
        end
    end
    UpdatePlayerXP()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_XP_UPDATE")
events:RegisterEvent("UPDATE_FACTION")
events:RegisterEvent("UPDATE_EXHAUSTION")
events:RegisterEvent("PLAYER_UPDATE_RESTING")
events:RegisterEvent("PLAYER_LEVEL_CHANGED")
events:RegisterEvent("PLAYER_MAX_LEVEL_UPDATE")
events:RegisterEvent("ENABLE_XP_GAIN")
events:RegisterEvent("DISABLE_XP_GAIN")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" or event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" then
        InitializePlayerXP()
    else
        UpdatePlayerXP()
    end
end)
