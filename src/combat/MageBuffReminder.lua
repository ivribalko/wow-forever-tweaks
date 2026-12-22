if select(2, UnitClass("player")) ~= "MAGE" then return end

-- Combat visibility belongs to a secure parent. The reminder controls its
-- own visibility independently, so leaving combat cannot show an empty panel.
local visibility = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
visibility:SetAllPoints(UIParent)
RegisterStateDriver(visibility, "visibility", "[combat] hide; show")
local panel = CreateFrame("Frame", nil, visibility)
panel:SetMovable(true)
panel:SetClampedToScreen(true)
panel:RegisterForDrag("LeftButton")
panel:Hide()

local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("BOTTOM", panel, "TOP", 0, 4)
title:SetText("Mage Buffs")

-- Inherit only the buff artwork. Native aura scripts expect a live aura index.
local armor = CreateFrame("Frame", nil, panel, "AuraButtonArtTemplate")
local intellect = CreateFrame("Button", nil, panel, "AuraButtonArtTemplate, SecureActionButtonTemplate")
for _, icon in ipairs({ armor, intellect }) do
    icon.Icon:SetVertexColor(1, 0.45, 0.45)
    icon.TempEnchantBorder:SetVertexColor(1, 0.15, 0.1)
    icon.DebuffBorder:Hide()
end
intellect.Icon:SetTexture((C_Spell.GetSpellTexture(1459)))
armor:SetHitRectInsets(0, 0, 0, 10)
intellect:SetHitRectInsets(0, 0, 0, 10)
intellect:RegisterForClicks("LeftButtonUp")
intellect:SetAttribute("useOnKeyDown", false)
local missing = {}
local castSpell, castUnit, castName
local editing, dragging
local armors, intellects = {}, {}
armor:SetScript("OnEnter", function()
    GameTooltip:SetOwner(armor, "ANCHOR_RIGHT")
    GameTooltip:SetText("Missing Armor")
    GameTooltip:AddLine("Cast one of these on yourself", 1, 1, 1)
    for _, name in ipairs(armors) do
        if C_SpellBook.FindSpellBookSlotForSpell(name) then
            GameTooltip:AddLine(name, 0.2, 1, 0.2)
        end
    end
    GameTooltip:Show()
end)

local function Tooltip()
    GameTooltip:SetOwner(intellect, "ANCHOR_RIGHT")
    GameTooltip:SetText("Missing Intellect")
    for _, name in ipairs(missing) do GameTooltip:AddLine(name, 1, 1, 1) end
    if castName then
        GameTooltip:AddLine("Click to cast " .. castSpell .. " on " .. castName, 0.2, 1, 0.2)
    elseif castSpell then
        GameTooltip:AddLine("No one in range", 1, 0.5, 0.2)
    end
    GameTooltip:Show()
end
local function HideTooltip(icon)
    if GameTooltip:IsOwned(icon) then GameTooltip:Hide() end
end
intellect:SetScript("OnEnter", Tooltip)
for _, icon in ipairs({ armor, intellect }) do
    icon:SetScript("OnLeave", HideTooltip)
    icon:SetScript("OnHide", HideTooltip)
end

local function Display(showArmor, showIntellect)
    -- Scale the buttons like BuffFrame while keeping drag offsets in UIParent units.
    local container = BuffFrame and BuffFrame.AuraContainer
    local scale = container and container.iconScale or 1
    local padding = container and container.iconPadding or 5
    if container then
        scale = scale * container:GetEffectiveScale() / panel:GetEffectiveScale()
    end
    armor:SetScale(scale)
    intellect:SetScale(scale)
    panel:SetSize((armor:GetWidth() + intellect:GetWidth() + padding) * scale, armor:GetHeight() * scale)
    armor:ClearAllPoints()
    intellect:ClearAllPoints()
    if showArmor and showIntellect then
        armor:SetPoint("TOPLEFT")
        intellect:SetPoint("TOPRIGHT")
    else
        armor:SetPoint("TOP")
        intellect:SetPoint("TOP")
    end
    armor:SetShown(showArmor)
    intellect:SetShown(showIntellect)
    intellect.Count:SetText(not editing and #missing > 0 and #missing or "")
    panel:SetShown(showArmor or showIntellect)
    if GameTooltip:IsOwned(intellect) then Tooltip() end
end

-- Localized names cover every rank, including buffs from other mages.
local function LoadSpells(names, ...)
    wipe(names)
    local learned
    for i = 1, select("#", ...) do
        local id = select(i, ...)
        local name = C_Spell.GetSpellName(id)
        if name then
            names[#names + 1] = name
            if not learned and C_SpellBook.FindSpellBookSlotForSpell(name) then learned = id end
        end
    end
    return learned
end

local function Missing(unit, names)
    for _, name in ipairs(names) do
        local aura = C_UnitAuras.GetAuraDataBySpellName(unit, name, "HELPFUL")
        if issecretvalue(aura) or aura then return false end
    end
    return #names > 0
end

local function AddMissing(unit, name)
    missing[#missing + 1] = name
    if castUnit or not castSpell then return end
    local inRange = unit == "player" or C_Spell.IsSpellInRange(castSpell, unit)
    if not issecretvalue(inRange) and inRange then
        castUnit, castName = unit, name
    end
end

local function CheckMember(unit)
    -- Distant units may have an empty aura list even while buffed.
    if not UnitIsConnected(unit) or not UnitIsVisible(unit) or UnitIsDeadOrGhost(unit) then return end
    local name = UnitName(unit)
    if not issecretvalue(name) and name and Missing(unit, intellects) then
        AddMissing(unit, name)
    end
end

local armorSpell, intellectSpell
local function Refresh()
    if InCombatLockdown() then return end
    if editing then return Display(true, true) end
    if C_Secrets.ShouldAurasBeSecret() or IsMounted() or UnitIsDeadOrGhost("player") then
        panel:Hide()
        return
    end
    wipe(missing)
    castUnit, castName = nil, nil
    if intellectSpell then
        if Missing("player", intellects) then AddMissing("player", YOU or "You") end
        if IsInRaid() then
            local index = UnitInRaid("player")
            if not issecretvalue(index) and index then
                local group = select(3, GetRaidRosterInfo(index))
                if not issecretvalue(group) and group then
                    for i = 1, GetNumGroupMembers() do
                        local other = select(3, GetRaidRosterInfo(i))
                        if i ~= index and not issecretvalue(other) and other == group then
                            CheckMember("raid" .. i)
                        end
                    end
                end
            end
        else
            for i = 1, GetNumSubgroupMembers() do CheckMember("party" .. i) end
        end
    end
    -- Never fall back to the current target when no missing member is in range.
    intellect:SetAttribute("type1", castUnit and "spell" or nil)
    intellect:SetAttribute("unit", castUnit)
    intellect:SetAttribute("spell", castSpell)
    Display(armorSpell ~= nil and Missing("player", armors), #missing > 0)
end

local function StopMoving()
    if not dragging or InCombatLockdown() then return end
    panel:StopMovingOrSizing()
    dragging = false
    local x, y = panel:GetCenter()
    local cx, cy = UIParent:GetCenter()
    ForeverTweaksMageBuffPosition = { x = x - cx, y = y - cy }
    panel:ClearAllPoints()
    panel:SetPoint("CENTER", UIParent, "CENTER", x - cx, y - cy)
end
panel:SetScript("OnDragStart", function()
    if editing and not InCombatLockdown() then
        dragging = true
        panel:StartMoving()
    end
end)
panel:SetScript("OnDragStop", StopMoving)

local function Edit(active)
    editing = active
    if InCombatLockdown() then return end
    StopMoving()
    panel:EnableMouse(active)
    armor:EnableMouseMotion(not active)
    intellect:EnableMouse(not active)
    if active then intellect:SetAttribute("type1", nil) end
    title:SetShown(active)
    HideTooltip(armor)
    HideTooltip(intellect)
    Refresh()
end
EventRegistry:RegisterCallback("EditMode.Enter", function() Edit(true) end, panel)
EventRegistry:RegisterCallback("EditMode.Exit", function() Edit(false) end, panel)

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_LOGIN")
driver:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_AURA" and (issecretvalue(unit) or not unit
        or (unit ~= "player" and not unit:match("^party%d+$") and not unit:match("^raid%d+$"))) then return end
    if event == "PLAYER_LOGIN" then
        local pos = ForeverTweaksMageBuffPosition
        if pos then
            panel:SetPoint("CENTER", UIParent, "CENTER", pos.x, pos.y)
        else
            panel:SetPoint("TOP", UIParent, "TOP", 0, -32)
        end
        driver:RegisterEvent("SPELLS_CHANGED")
        driver:RegisterEvent("GROUP_ROSTER_UPDATE")
        driver:RegisterEvent("UNIT_AURA")
        driver:RegisterEvent("PLAYER_REGEN_ENABLED")
        -- Also catch party members entering visibility without a roster change.
        C_Timer.NewTicker(1, Refresh)
    end
    if event == "PLAYER_LOGIN" or event == "SPELLS_CHANGED" then
        armorSpell = LoadSpells(armors, 6117, 7302, 168)
        intellectSpell = LoadSpells(intellects, 1459, 23028)
        castSpell = intellectSpell == 1459 and C_Spell.GetSpellName(1459) or nil
        armor.Icon:SetTexture((C_Spell.GetSpellTexture(armorSpell or 6117)))
    end
    if event == "PLAYER_LOGIN" or event == "PLAYER_REGEN_ENABLED" then
        Edit(editing or false)
    else
        Refresh()
    end
end)
