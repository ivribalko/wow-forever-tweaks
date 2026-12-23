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
local icons = { armor, intellect }
local supplies = {
    { label = "Conjured Water", spells = { 5504 }, items = { 5350, 2288, 2136, 3772, 8077, 8078, 8079, 22018, 231778 } },
    { label = "Conjured Food", spells = { 587 }, items = { 5349, 1113, 1114, 1487, 8075, 8076, 22895 } },
    -- Gems have distinct spell names. Prefer the strongest learned gem.
    { label = "Mana Gem", spells = { 10054, 10053, 3552, 759 }, items = { 8008, 8007, 5513, 5514 } },
}

local function SupplyTooltip(button)
    if not button.conjure then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText("Missing " .. button.label)
    GameTooltip:AddLine("Click to cast " .. button.conjure, 0.2, 1, 0.2)
    GameTooltip:Show()
end

for _, supply in ipairs(supplies) do
    local button = CreateFrame("Button", nil, panel, "AuraButtonArtTemplate, SecureActionButtonTemplate")
    button.label = supply.label
    button:SetScript("OnEnter", SupplyTooltip)
    supply.button = button
    icons[#icons + 1] = button
end

local function UpdateSupplies()
    for _, supply in ipairs(supplies) do
        local button = supply.button
        button.conjure = nil
        for _, id in ipairs(supply.spells) do
            local name = C_Spell.GetSpellName(id)
            if name and C_SpellBook.FindSpellBookSlotForSpell(name) then
                button.conjure = name
                break
            end
        end
        button.Icon:SetTexture((C_Spell.GetSpellTexture(button.conjure or supply.spells[1])))
    end
end

local function HasSupply(items)
    for _, id in ipairs(items) do
        if C_Item.GetItemCount(id, false, false) > 0 then return true end
    end
    return false
end

intellect.Icon:SetTexture((C_Spell.GetSpellTexture(1459)))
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
for _, icon in ipairs(icons) do
    icon.Icon:SetVertexColor(1, 0.45, 0.45)
    icon.TempEnchantBorder:SetVertexColor(1, 0.15, 0.1)
    icon.DebuffBorder:Hide()
    icon:SetHitRectInsets(0, 0, 0, 10)
    if icon ~= armor then
        icon:RegisterForClicks("LeftButtonUp")
        icon:SetAttribute("useOnKeyDown", false)
    end
    icon:SetScript("OnLeave", HideTooltip)
    icon:SetScript("OnHide", HideTooltip)
end

local bagsDirty = true
local function Display(showArmor, showIntellect)
    -- Scale the buttons like BuffFrame while keeping drag offsets in UIParent units.
    local container = BuffFrame and BuffFrame.AuraContainer
    local scale = container and container.iconScale or 1
    local padding = container and container.iconPadding or 5
    if container then
        scale = scale * container:GetEffectiveScale() / panel:GetEffectiveScale()
    end
    armor:SetShown(showArmor)
    intellect:SetShown(showIntellect)
    for _, supply in ipairs(supplies) do
        local button = supply.button
        if bagsDirty then supply.owned = HasSupply(supply.items) end
        local needed = not editing and button.conjure ~= nil and not supply.owned
        button:SetAttribute("type1", needed and "spell" or nil)
        button:SetAttribute("spell", button.conjure)
        button:SetShown(editing or needed)
    end

    bagsDirty = false
    local width = 0
    for _, icon in ipairs(icons) do
        if icon:IsShown() then
            if width > 0 then width = width + padding end
            icon:SetScale(scale)
            icon:ClearAllPoints()
            icon:SetPoint("TOPLEFT", panel, "TOPLEFT", width, 0)
            width = width + icon:GetWidth()
        end
    end
    if width > 0 then panel:SetSize(width * scale, armor:GetHeight() * scale) end
    intellect.Count:SetText(not editing and #missing > 0 and #missing or "")
    panel:SetShown(width > 0)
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
    if C_Secrets.ShouldAurasBeSecret() or IsResting() or IsMounted() or UnitIsDeadOrGhost("player") then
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
    for _, icon in ipairs(icons) do
        if icon ~= armor then icon:EnableMouse(not active) end
        HideTooltip(icon)
    end
    if active then intellect:SetAttribute("type1", nil) end
    title:SetShown(active)
    Refresh()
end
EventRegistry:RegisterCallback("EditMode.Enter", function() Edit(true) end, panel)
EventRegistry:RegisterCallback("EditMode.Exit", function() Edit(false) end, panel)

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_LOGIN")
driver:SetScript("OnEvent", function(_, event, unit)
    if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_ENTERING_WORLD" then bagsDirty = true end
    if event == "UNIT_AURA" and (issecretvalue(unit) or not unit
        or (unit ~= "player" and not unit:match("^party%d+$") and not unit:match("^raid%d+$"))) then return end
    if event == "PLAYER_LOGIN" then
        local pos = ForeverTweaksMageBuffPosition
        if pos then
            panel:SetPoint("CENTER", UIParent, "CENTER", pos.x, pos.y)
        else
            panel:SetPoint("TOP", UIParent, "TOP", 0, -32)
        end
        driver:RegisterEvent("PLAYER_ENTERING_WORLD")
        driver:RegisterEvent("PLAYER_UPDATE_RESTING")
        driver:RegisterEvent("BAG_UPDATE_DELAYED")
        driver:RegisterEvent("SPELLS_CHANGED")
        driver:RegisterEvent("GROUP_ROSTER_UPDATE")
        driver:RegisterEvent("UNIT_AURA")
        driver:RegisterEvent("PLAYER_REGEN_ENABLED")
        -- Also catch party members entering visibility without a roster change.
        C_Timer.NewTicker(1, Refresh)
    end
    if event == "PLAYER_LOGIN" or event == "SPELLS_CHANGED" then
        UpdateSupplies()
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
