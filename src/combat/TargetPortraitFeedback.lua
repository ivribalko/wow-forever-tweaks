-- Mirror the player portrait's hit text on the selected enemy.
local feedback = CreateFrame("Frame", nil, TargetFrame.TargetFrameContent.TargetFrameContentMain)
local text = feedback:CreateFontString(nil, "OVERLAY", "NumberFontNormalHuge")
text:SetPoint("CENTER", TargetFrame.TargetFrameContainer.Portrait)
text:Hide()
CombatFeedback_Initialize(feedback, text, 30)

feedback:RegisterEvent("PLAYER_TARGET_CHANGED")
feedback:RegisterUnitEvent("UNIT_COMBAT", "target")
feedback:SetScript("OnUpdate", CombatFeedback_OnUpdate)
feedback:SetScript("OnEvent", function(self, event, unit, action, flags, amount, school)
    if event == "PLAYER_TARGET_CHANGED" then
        text:Hide()
    elseif self:IsVisible() and UnitCanAttack("player", "target") then
        if issecretvalue and issecretvalue(amount) then
            -- The native renderer compares the amount. Let it style the event,
            -- then send numeric feedback straight to the display-only text API.
            CombatFeedback_OnCombatEvent(self, action, flags, 1, school)
            if action == "WOUND" or action == "HEAL" or action == "ENERGIZE" then
                if action == "WOUND" and (flags == "ABSORB" or flags == "BLOCK" or flags == "RESIST") then
                    text:SetText(CombatFeedbackText[flags])
                else
                    text:SetFormattedText("%d", amount)
                end
            end
        else
            CombatFeedback_OnCombatEvent(self, action, flags, amount, school)
        end
    end
end)

-- Show known protections beside the portrait without inferring a school from a miss.
local protections = {
    { "Physical and magic", 642, 1020, 498, 5573, 11958, 27619 },
    { "Physical", 1022, 5599, 10278 },
    { "Magic", 6356 },
    { "Stuns and movement impairment", 6615, 24364 },
    { "Fear", 6346 },
    { "Charm, fear and sleep", 7744 },
    { "Fear, incapacitate and sap", 18499 },
}
local tracker = CreateFrame("Frame", nil, feedback)
local icons, active, categories = {}, {}, {}
local recentUntil = 0

local function Readable(value)
    return not (issecretvalue and issecretvalue(value))
end

-- WorldTextScale suppresses every native popup. Replay only immune events
-- using the portrait renderer, independently of the current target.
local plateEvents = CreateFrame("Frame")
local plateFeedback = {}
local function FadeImmunity(self, elapsed)
    CombatFeedback_OnUpdate(self, elapsed)
    if not self.feedbackText:IsShown() then self:Hide() end
end

plateEvents:RegisterEvent("UNIT_COMBAT")
plateEvents:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
plateEvents:SetScript("OnEvent", function(_, event, unit, action)
    if not Readable(unit) or not unit then return end
    if event == "NAME_PLATE_UNIT_REMOVED" then
        -- Nameplate tokens are recycled as enemies move out of range.
        local frame = plateFeedback[unit]
        if frame then
            frame:Hide()
            frame:ClearAllPoints()
        end
        return
    end
    if not Readable(action) or action ~= "IMMUNE" or not UnitCanAttack("player", unit) then return end
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    if not plate or plate:IsForbidden() or not plate:IsVisible() then return end
    local token = plate:GetUnit()
    if not Readable(token) or not token then return end
    local frame = plateFeedback[token]
    if not frame then
        frame = CreateFrame("Frame", nil, UIParent)
        frame:SetFrameStrata("HIGH")
        frame:SetSize(1, 1)
        local label = frame:CreateFontString(nil, "OVERLAY", "NumberFontNormalHuge")
        label:SetPoint("BOTTOM", frame, "TOP", 0, 4)
        CombatFeedback_Initialize(frame, label, 36)
        frame:SetScript("OnUpdate", FadeImmunity)
        plateFeedback[token] = frame
    end
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOM", plate, "TOP")
    CombatFeedback_OnCombatEvent(frame, "IMMUNE")
    frame:Show()
end)

local function Describe(icon)
    GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
    GameTooltip:SetText(icon.title)
    GameTooltip:AddLine(icon.detail, 1, 1, 1, true)
    GameTooltip:Show()
end

local function ShowIcon(index, texture, title, detail)
    local icon = icons[index]
    if not icon then
        icon = CreateFrame("Frame", nil, tracker)
        icon:SetSize(18, 18)
        icon:SetPoint("LEFT", TargetFrame.TargetFrameContainer.Portrait, "RIGHT", 4 + (index - 1) * 20, 0)
        icon:SetMouseClickEnabled(false)
        icon:SetMouseMotionEnabled(true)
        icon.image = icon:CreateTexture(nil, "OVERLAY")
        icon.image:SetAllPoints()
        icon:SetScript("OnEnter", Describe)
        local function HideDescription(self)
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end
        icon:SetScript("OnLeave", HideDescription)
        icon:SetScript("OnHide", HideDescription)
        icons[index] = icon
    end
    icon.image:SetTexture(texture or 134400)
    icon.title, icon.detail = title, detail
    icon:Show()
    if GameTooltip:IsOwned(icon) then Describe(icon) end
end

local function RefreshProtections()
    wipe(active)
    if not C_UnitAuras or not C_UnitAuras.GetUnitAuraBySpellID then return end
    for index, group in ipairs(protections) do
        for i = 2, #group do
            -- Query only known spells. Never inspect the returned aura's spell ID.
            local aura = C_UnitAuras.GetUnitAuraBySpellID("target", group[i])
            if Readable(aura) and aura and Readable(aura.name) and Readable(aura.icon) then
                active[index] = aura
                break
            end
        end
    end
end

local function RenderIcons(self)
    local now, count = GetTime(), 0
    local expiry
    for index, group in ipairs(protections) do
        local aura = active[index]
        if aura then
            count = count + 1
            ShowIcon(count, aura.icon, aura.name, group[1])
        end
    end
    for category, entry in pairs(categories) do
        if entry.expires > now then
            count = count + 1
            ShowIcon(count, entry.icon, entry.name, IMMUNE)
            expiry = math.min(expiry or entry.expires, entry.expires)
        else
            categories[category] = nil
        end
    end
    if recentUntil > now then
        count = count + 1
        ShowIcon(count, 134400, IMMUNE, "An effect failed on this target. Its source and immunity type are unknown.")
        expiry = math.min(expiry or recentUntil, recentUntil)
    end
    for i = count + 1, #icons do icons[i]:Hide() end
    self.expiry = expiry
end

local function UpdateCategory(state)
    if not Readable(state) or not state or not Readable(state.category) then return end
    local key = state.category
    categories[key] = nil
    if not Readable(state.isImmune) or not state.isImmune
        or not Readable(state.startTime) or not Readable(state.duration) then return end
    local info = C_SpellDiminish.GetSpellDiminishCategoryInfo(key)
    if info then
        categories[key] = { name = info.name, icon = info.icon, expires = state.startTime + state.duration }
    end
end

tracker:RegisterEvent("PLAYER_TARGET_CHANGED")
tracker:RegisterEvent("PLAYER_REGEN_DISABLED")
tracker:RegisterEvent("PLAYER_REGEN_ENABLED")
tracker:RegisterEvent("PLAYER_ENTERING_WORLD")
tracker:RegisterUnitEvent("UNIT_AURA", "target")
tracker:RegisterUnitEvent("UNIT_FLAGS", "target")
tracker:RegisterUnitEvent("UNIT_COMBAT", "target")
if C_SpellDiminish and C_SpellDiminish.IsSystemSupported and C_SpellDiminish.IsSystemSupported() then
    tracker:RegisterEvent("UNIT_SPELL_DIMINISH_CATEGORY_STATE_UPDATED")
end
tracker:SetScript("OnEvent", function(self, event, unit, data)
    if event == "UNIT_COMBAT" and data ~= "IMMUNE" then return end
    if event == "UNIT_SPELL_DIMINISH_CATEGORY_STATE_UPDATED"
        and (not Readable(unit) or unit ~= "target") then return end
    local watching = event ~= "PLAYER_REGEN_ENABLED"
        and (event == "PLAYER_REGEN_DISABLED" or UnitAffectingCombat("player"))
        and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target")
    if not watching or event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        wipe(active)
        wipe(categories)
        recentUntil = 0
    end
    if watching then
        if event == "UNIT_COMBAT" then
            recentUntil = GetTime() + 2
        elseif event == "UNIT_SPELL_DIMINISH_CATEGORY_STATE_UPDATED" then
            UpdateCategory(data)
        else
            RefreshProtections()
        end
    end
    RenderIcons(self)
end)
tracker:SetScript("OnUpdate", function(self)
    if self.expiry and GetTime() >= self.expiry then RenderIcons(self) end
end)
