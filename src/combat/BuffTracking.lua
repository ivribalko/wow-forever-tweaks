-- Match controller spells and item uses to readable, timed player buffs.
-- Forever spell effects: https://wago.tools/db2/SpellEffect?build=1.60.1.71346
local _, addon = ...
local expires, markers = {}, {}
local used = 0

-- Forever 1.60.1.71346 ItemXItemEffect -> ItemEffect -> SpellEffect.
-- Food triggers a separate Well Fed aura. Temporary enchants use their own IDs.
local foodAura = {
    [724] = 1248422, [733] = 1248688, [787] = 1249519, [1017] = 1248420,
    [1082] = 1248421, [2680] = 1248420, [2681] = 1248422, [2682] = 1248421,
    [2683] = 1248421, [2684] = 1248420, [2685] = 1248422, [2687] = 1248422,
    [2888] = 1248422, [3220] = 1248422, [3662] = 1248420, [3663] = 1248406,
    [3664] = 1248420, [3665] = 1248406, [3666] = 1248406, [3726] = 1248422,
    [3727] = 1248420, [3728] = 1248420, [3729] = 1248406, [4457] = 1248421,
    [4592] = 1249519, [4593] = 1249521, [4594] = 1249521, [5095] = 1249520,
    [5472] = 1248406, [5474] = 1248406, [5476] = 1249521, [5477] = 1248421,
    [5479] = 1248406, [5480] = 1248422, [5525] = 1248406, [5526] = 1248406,
    [5527] = 1248406, [6038] = 1248406, [6290] = 1249519, [6316] = 1249521,
    [6887] = 1249520, [6888] = 1248406, [6890] = 1248422, [7806] = 19705,
    [7807] = 19705, [7808] = 19705, [8364] = 1249519, [8957] = 1249521,
    [10841] = 1249907, [11584] = 19705, [12209] = 1248420, [12210] = 1248421,
    [12211] = 19709, [12212] = 1248420, [12213] = 1248406, [12214] = 1248406,
    [12215] = 1248406, [12216] = 1248421, [12218] = 1248406, [12224] = 1248421,
    [13851] = 1248420, [13927] = 1249519, [13928] = 1249523, [13929] = 1249523,
    [13930] = 1249521, [13931] = 1249520, [13932] = 1249519, [13933] = 1249520,
    [13934] = 1249519, [13935] = 1249520, [16766] = 1248406, [16971] = 19710,
    [17197] = 19705, [17198] = 19705, [17199] = 19705, [17222] = 1248406,
    [18045] = 1248420, [18254] = 1248421, [20074] = 1248420, [20452] = 1248422,
    [21072] = 1249520, [21217] = 1249520, [206177] = 19705, [238637] = 1225778,
    [238638] = 1225779, [238639] = 1225780, [246916] = 1249519, [249865] = 1249927,
    [249866] = 1249927, [249867] = 1249927, [249868] = 1249927, [249869] = 1249927,
    [249870] = 1249927, [249871] = 1249926, [249872] = 1249926, [249873] = 1249926,
    [249874] = 1249926, [249875] = 1249926, [249876] = 1249926, [250065] = 1248422,
    [250066] = 1248421, [250067] = 1248421, [250068] = 1248406, [250069] = 1248420,
    [250070] = 1248422, [250071] = 1248422, [250072] = 1248420, [250073] = 1248421,
    [250074] = 1248422, [250075] = 1248421, [250076] = 1248421, [250077] = 1248421,
    [250078] = 1248406, [250079] = 1248421, [250080] = 1248406, [250081] = 1248406,
    [252024] = 19705, [263509] = 1248406, [263512] = 1248421, [267341] = 1294007,
    [268912] = 1248406, [268913] = 1248406, [274971] = 1249520, [274976] = 1248422,
    [277313] = 1302064, [286152] = 1319310, [287973] = 1248420, [287974] = 1249523,
}
local weaponEnchant = {
    [1254] = 1803, [2862] = 40, [2863] = 13, [2871] = 14,
    [2892] = 7, [2893] = 8, [2896] = 10, [2927] = 11,
    [3239] = 19, [3240] = 20, [3241] = 21, [3775] = 22,
    [3776] = 603, [3824] = 25, [3829] = 26, [5237] = 35,
    [5522] = 8059, [5654] = 42, [6213] = 1, [6529] = 263,
    [6530] = 264, [6532] = 265, [6533] = 266, [6811] = 264,
    [6947] = 323, [6949] = 324, [6950] = 325, [6951] = 23,
    [7307] = 265, [7964] = 483, [7965] = 484, [8926] = 623,
    [8927] = 624, [8928] = 625, [8984] = 626, [8985] = 627,
    [9186] = 643, [10918] = 703, [10920] = 704, [10921] = 705,
    [10922] = 706, [12404] = 1643, [12643] = 1703, [13602] = 8060,
    [13603] = 8061, [13699] = 1823, [13700] = 1824, [13701] = 1825,
    [18262] = 2506, [20744] = 2623, [20745] = 2624, [20746] = 2626,
    [20747] = 2625, [20748] = 2629, [20749] = 2628, [20750] = 2627,
    [20844] = 2630, [23122] = 2684, [23123] = 2685, [202316] = 22,
    [211845] = 7098, [211848] = 7099, [215128] = 2506, [217345] = 7254,
    [217346] = 7255, [217347] = 7256, [221362] = 7327, [226374] = 7542,
    [228980] = 7602, [232611] = 7644, [233996] = 7650, [234444] = 7651,
    [237810] = 7896, [238234] = 2685, [238241] = 2684, [268880] = 263,
    [274947] = 8700, [275067] = 8698, [277485] = 8709, [277486] = 8708,
    [277487] = 8706, [277488] = 8710, [277489] = 8707, [277494] = 8711,
    [277495] = 8712, [277496] = 8714, [277497] = 8713, [277498] = 8715,
    [277500] = 8716, [277501] = 8717, [277502] = 8718, [277503] = 8700,
    [287978] = 40, [287979] = 2626, [287980] = 2506, [291005] = 8773,
}

local flaskAura = {
    [13506] = 17624, -- Petrification
    [13510] = 17626, -- Flask of the Titans
    [13511] = 17627, -- Distilled Wisdom
    [13512] = 17628, -- Supreme Power
    [13513] = 17629, -- Chromatic Resistance
}

-- Direct aura spells for elixirs.
local elixirAura = {
    [2454] = 2367, [2457] = 2374, [2458] = 2378, [2460] = 2336,
    [3382] = 3219, [3383] = 3166, [3388] = 3222, [3389] = 3220,
    [3390] = 3160, [3391] = 3164, [3825] = 3593, [3826] = 3223,
    [3828] = 6512, [5996] = 7178, [5997] = 673, [6373] = 7844,
    [6662] = 8212, [8827] = 11319, [8949] = 11328, [8951] = 11349,
    [9088] = 11371, [9154] = 11389, [9155] = 11390, [9179] = 11396,
    [9187] = 11334, [9197] = 11403, [9206] = 11405, [9224] = 11406,
    [9233] = 11407, [9264] = 11474, [10592] = 12608, [12820] = 17038,
    [13445] = 11348, [13447] = 17535, [13452] = 17538, [13453] = 17537,
    [13454] = 17539, [17708] = 21920, [18294] = 22807, [20004] = 24361,
    [20007] = 24363, [21546] = 1310077, [217398] = 439959, [246948] = 17038,
    [247754] = 1245244, [247755] = 1245249, [250326] = 1250887, [250327] = 1250889,
    [250328] = 1250918, [250329] = 1250920, [250330] = 1250922, [250331] = 1250924,
    [250332] = 1250925, [250333] = 1250926, [250334] = 1250928, [250335] = 1250931,
    [250336] = 1250932, [250337] = 1250940, [250338] = 1250941, [250339] = 1250942,
    [250340] = 1250944, [250341] = 1250948, [250342] = 1250971, [250343] = 1250972,
    [250344] = 1250974, [250345] = 1250976, [250346] = 1250978, [250347] = 1250979,
    [250348] = 1250981, [250349] = 1250984, [250350] = 1250985, [250351] = 1250986,
    [250353] = 1250988, [250354] = 1250989, [289082] = 1327736, [289083] = 1327737,
    [289084] = 1327738, [289086] = 1327751, [289087] = 1327753, [289321] = 1328032,
    [289329] = 1328118, [289334] = 1328127,
}

local enchantExpires, enchantDurations = {}, {}
local function RefreshEnchants()
    wipe(enchantExpires)
    local now = GetTime()
    for _, slot in pairs(Enum.WeaponSlot) do
        for _, info in pairs(C_Item.GetWeaponEnchantInfo(slot)) do
            local id, ms = info.enchantID, info.timeLeft
            if not issecretvalue(id) and not issecretvalue(ms) and info.hasEnchant and ms > 0 then
                -- Weapon enchants expose only time left. Keep a stable baseline
                -- across wheel openings until a longer application is observed.
                enchantDurations[id] = math.max(enchantDurations[id] or 0, ms / 1000)
                enchantExpires[id] = math.max(enchantExpires[id] or 0, now + ms / 1000)
            end
        end
    end
end

local ICE_BARRIER = 11426
local barrierRanks = { [ICE_BARRIER] = true, [13031] = true, [13032] = true, [13033] = true }
local finishes, durations, queried = {}, {}, {}
local lastTiming, viewerActive = {}, {}
local knownDuration, activeSince = {}, {}

-- Estimated sweeps are dim and never count as confirmation of a live aura.
local function EstimateTiming(name, start, duration)
    if duration then
        lastTiming[name] = { finish = start + duration, duration = duration, estimated = true }
    end
end

-- Match localized buff names too when the server uses a different aura ID.
local auraByName, flaskSpells, itemDurations = {}, {}, {}
for _, id in pairs(flaskAura) do flaskSpells[id] = true end
local function IndexAuraName(id)
    local name = C_Spell.GetSpellName(id)
    if name then auraByName[name] = id end
end

local function SaveTiming(key, finish, duration)
    if not issecretvalue(key) and key and finish >= (finishes[key] or 0) then
        finishes[key], durations[key] = finish, duration
    end
end

local function RecordItemTiming(id, finish, duration)
    if finish < (expires[id] or 0) then return end
    expires[id] = finish
    itemDurations[id] = not issecretvalue(duration) and duration and duration > 0 and duration or nil
end

local function RecordBuff(aura)
    if issecretvalue(aura) or not aura then return end
    local id, finish, duration = aura.spellId, aura.expirationTime, aura.duration
    if issecretvalue(finish) or not finish or finish <= 0 then return end
    if not issecretvalue(duration) and duration and duration > 0 then
        SaveTiming(id, finish, duration)
        SaveTiming(aura.name, finish, duration)
        if not issecretvalue(aura.name) and aura.name then knownDuration[aura.name] = duration end
    end
    if issecretvalue(id) or not id then return end
    local alias = not issecretvalue(aura.name) and auraByName[aura.name]
    if alias == ICE_BARRIER then barrierRanks[id] = true end
    if alias then RecordItemTiming(alias, finish, duration) end
    RecordItemTiming(id, finish, duration)
end

-- Essential and Utility reuse their swipe for recasts. Only copy a swipe
-- when the viewer explicitly marks it as displaying aura time.
local function ReadViewerItem(item, buffViewer)
    if not item.GetAuraDataUnit or not item.GetCooldownInfo then return end
    local unit = item:GetAuraDataUnit()
    if issecretvalue(unit) then return end
    local info = item:GetCooldownInfo()
    if issecretvalue(info) or not info then return end
    -- Only buff viewers use active state for an aura rather than a recast.
    local spell = info.spellID
    if buffViewer and item.IsActive and not issecretvalue(spell) and spell then
        local active = item:IsActive()
        if not issecretvalue(active) and (active == false or (active and unit == "player")) then
            local name = C_Spell.GetSpellName(spell)
            if not issecretvalue(name) and name then
                viewerActive[name] = viewerActive[name] or active
            end
        end
    end
    if unit ~= "player" then return end
    local finish, duration
    if item.GetCooldownFrame then
        local cooldown = item:GetCooldownFrame()
        local auraTime = cooldown and cooldown.GetUseAuraDisplayTime and cooldown:GetUseAuraDisplayTime()
        if not issecretvalue(auraTime) and auraTime and cooldown:IsShown() then
            local start, length = cooldown:GetCooldownTimes()
            if not issecretvalue(start) and not issecretvalue(length) and length > 0 then
                finish, duration = (start + length) / 1000, length / 1000
            end
        end
    end
    if not finish and item.GetAuraDataCached then
        local aura = item:GetAuraDataCached()
        if issecretvalue(aura) or not aura then return end
        finish, duration = aura.expirationTime, aura.duration
    end
    if issecretvalue(finish) or issecretvalue(duration) or not finish or not duration
        or duration <= 0 or finish <= GetTime() then return end
    SaveTiming(info.spellID, finish, duration)
    SaveTiming(info.overrideSpellID, finish, duration)
    if not issecretvalue(info.spellID) and info.spellID then
        SaveTiming(C_Spell.GetSpellName(info.spellID), finish, duration)
    end
end

local function ReadViewer(viewer)
    if not viewer or not viewer.GetItemFrames or not viewer:IsVisible() then return end
    for _, item in ipairs(viewer:GetItemFrames()) do
        -- A viewer may expose a protected cache during combat.
        pcall(ReadViewerItem, item, viewer == BuffIconCooldownViewer or viewer == BuffBarCooldownViewer)
    end
end

local function QueryBuff(id)
    if queried[id] then return end
    queried[id] = true
    if C_Secrets.ShouldSpellAuraBeSecret and C_UnitAuras.GetPlayerAuraBySpellID
        and not C_Secrets.ShouldSpellAuraBeSecret(id) then
        RecordBuff(C_UnitAuras.GetPlayerAuraBySpellID(id))
    end
end

local function NewMarker()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:EnableMouse(false)
    frame:SetSize(38, 38)
    local border = frame:CreateTexture(nil, "ARTWORK")
    frame.border = border
    border:SetDesaturated(true)
    border:SetVertexColor(0.15, 1, 0.3)
    border:SetBlendMode("ADD")
    -- Share the tint across wheel and controller button shapes.
    local glow = frame:CreateTexture(nil, "ARTWORK", nil, 1)
    glow:SetAllPoints(border)
    glow:SetDesaturated(true)
    glow:SetVertexColor(0.05, 1, 0.15)
    glow:SetBlendMode("ADD")
    frame.glow = glow
    local timer = frame:CreateFontString(nil, "OVERLAY")
    timer:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    timer:SetTextColor(0.3, 1, 0.35)
    timer:SetShadowOffset(1, -1)
    timer:SetPoint("TOP", 0, -2)
    frame.timer = timer
    return frame
end

local function ItemTiming(item)
    if issecretvalue(item) or not item then return end
    local id = type(item) == "number" and item or C_Item.GetItemInfoInstant(item)
    if not id then return end
    local enchant = weaponEnchant[id]
    if enchant then return enchantExpires[enchant], enchantDurations[enchant] end
    local spell = foodAura[id] or flaskAura[id] or elixirAura[id]
    if not spell then
        -- Reusable items can grant their use spell directly as a timed buff.
        local _, useSpell = C_Item.GetItemSpell(id)
        if issecretvalue(useSpell) or not useSpell then return end
        spell = useSpell
    end
    return expires[spell], itemDurations[spell]
end

local function SpellTiming(kind, id, subtype)
    if issecretvalue(id) or not id then return end
    if kind == "macro" then
        -- A spell macro already reports the spell selected by its conditions.
        -- Only unresolved macros still need a lookup by macro index.
        if issecretvalue(subtype) or subtype == "item" then return end
        if subtype ~= "spell" then id = GetMacroSpell(id) end
    elseif kind ~= "spell" then
        return
    end
    if issecretvalue(id) or type(id) ~= "number" or id <= 0 then return end
    local name = C_Spell.GetSpellName(id)
    if issecretvalue(name) or not name then return end
    if not finishes[id] and not finishes[name] and C_Secrets.ShouldAurasBeSecret() then
        QueryBuff(id)
        if barrierRanks[id] then
            for rank in pairs(barrierRanks) do QueryBuff(rank) end
        end
    end
    local key = finishes[id] and id or name
    local finish, duration = finishes[key], durations[key]
    if finish and finish > GetTime() then
        local timing = lastTiming[name] or {}
        knownDuration[name] = duration
        timing.finish, timing.duration, timing.estimated = finish, duration, nil
        lastTiming[name] = timing
        return finish, duration
    end

    local active = viewerActive[name]
    if active == false then
        lastTiming[name] = nil
        return
    end
    local timing = lastTiming[name]
    if active and not timing and activeSince[name] then
        EstimateTiming(name, activeSince[name], knownDuration[name] or (barrierRanks[id] and 60))
        timing = lastTiming[name]
    end
    if timing and timing.finish > GetTime() then
        return timing.finish, timing.duration, timing.estimated or not active, active
    end
    -- A viewer can confirm the effect while withholding both timing fields.
    return nil, nil, nil, active
end

-- Keep the aura sweep separate from the button's own recast cooldown.
local function ShowAuraSweep(marker, finish, duration, round)
    local sweep = marker.sweep
    if not sweep then
        sweep = CreateFrame("Cooldown", nil, marker, "CooldownFrameTemplate")
        sweep:EnableMouse(false)
        sweep:SetPoint("TOPLEFT", marker, "TOPLEFT", 3, -3)
        sweep:SetPoint("BOTTOMRIGHT", marker, "BOTTOMRIGHT", -3, 3)
        sweep:SetHideCountdownNumbers(true)
        sweep:SetDrawEdge(false)
        sweep:SetDrawBling(false)
        sweep:SetDrawSwipe(true)
        sweep:SetReverse(false)
        marker.sweep = sweep
    end
    if sweep.round ~= round then
        sweep:SetSwipeTexture(round and "Interface\\CharacterFrame\\TempPortraitAlphaMask" or "Interface\\Buttons\\WHITE8X8")
        local tint = RAID_CLASS_COLORS.HUNTER
        sweep:SetSwipeColor(tint.r, tint.g, tint.b, 0.58)
        sweep.round = round
    end
    if sweep.finish ~= finish or sweep.duration ~= duration then
        sweep:SetCooldown(finish - duration, duration)
        sweep.finish, sweep.duration = finish, duration
    end
    sweep:Show()
end

local function Mark(button, finish, region, duration, uncertain, active)
    local seconds = finish and math.ceil(finish - GetTime())
    if not active and (not seconds or seconds <= 0) then return end
    local showTimer = not duration and not active

    -- Copy screen geometry without attaching to native or secure buttons.
    local wheelIcon = region
    local normal = not wheelIcon and button.GetNormalTexture and button:GetNormalTexture()
    region = wheelIcon or normal or button
    local left, bottom, width, height = region:GetRect()
    if not left or not bottom or not width or not height then return end
    used = used + 1
    local marker = markers[used] or NewMarker()
    markers[used] = marker
    local atlas = normal and normal:GetAtlas() or "UI-HUD-ActionBar-IconFrame"
    if marker.atlas ~= atlas then
        marker.border:SetAtlas(atlas)
        marker.atlas = atlas
    end
    local glowAtlas
    if wheelIcon then
        glowAtlas = "UI-HUD-ActionBar-IconFrame-Mouseover"
    elseif not showTimer then
        glowAtlas = atlas == "gamepad-actionbar-circleslot-border-normal"
            and "gamepad-actionbar-circleslot-border-hover" or "gamepad-actionbar-squareslot-border-hover"
    end
    if glowAtlas and marker.glowAtlas ~= glowAtlas then
        marker.glow:SetAtlas(glowAtlas)
        marker.glowAtlas = glowAtlas
    end
    marker.glow:SetShown(glowAtlas ~= nil and (active or not uncertain))
    marker.border:SetAlpha(uncertain and not active and 0.45 or 1)
    -- Wheel icons include their bevel. Offset only the atlas's transparent rim.
    local inset = wheelIcon and 1 or 0
    marker.border:SetPoint("TOPLEFT", marker, "TOPLEFT", -inset, inset)
    marker.border:SetPoint("BOTTOMRIGHT", marker, "BOTTOMRIGHT", inset, -inset)
    marker:SetFrameStrata(button:GetFrameStrata())
    marker:SetFrameLevel(button:GetFrameLevel() + 10)
    marker:SetScale(region:GetEffectiveScale() / UIParent:GetEffectiveScale())
    marker:SetSize(width, height)
    marker:ClearAllPoints()
    marker:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
    marker.sourceButton = button
    marker:SetAlpha(button:GetEffectiveAlpha())
    marker.timer:SetShown(showTimer)
    if duration then
        ShowAuraSweep(marker, finish, duration, atlas == "gamepad-actionbar-circleslot-border-normal")
        marker.sweep:SetAlpha(uncertain and 0.55 or 1)
    elseif marker.sweep then
        marker.sweep:Hide()
    end
    if showTimer then
        marker.timer:SetText(seconds >= 60 and math.ceil(seconds / 60) .. "m" or seconds .. "s")
    end
    marker:Show()
end

local function Refresh()
    used = 0
    for button, item in pairs(addon.wheelItems) do
        if button:IsVisible() then
            local finish, duration = ItemTiming(item)
            Mark(button, finish, button.art.SegmentIcon, duration)
        end
    end
    for _, button in pairs(ActionBarButtonEventsFrame.frames) do
        local slot = button.action
        if not issecretvalue(slot) and type(slot) == "number" and slot > 0 and button:IsVisible() then
            local kind, id, subtype = GetActionInfo(slot)
            if not issecretvalue(kind) then
                if kind == "item" then
                    local finish = ItemTiming(id)
                    Mark(button, finish)
                elseif button.SetShapeToCircle then
                    local finish, duration, uncertain, active = SpellTiming(kind, id, subtype)
                    Mark(button, finish, nil, duration, uncertain, active)
                end
            end
        end
    end
    for i = used + 1, #markers do
        markers[i].sourceButton = nil
        markers[i]:Hide()
    end
end

local wheelVisible = false
local driver = CreateFrame("Frame")
driver:RegisterUnitEvent("UNIT_AURA", "player")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:RegisterEvent("PLAYER_REGEN_DISABLED")
driver:RegisterEvent("WEAPON_ENCHANT_CHANGED")
driver:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
local dirty, elapsed, updateElapsed = true, 0, 1
driver:RegisterEvent("PLAYER_DEAD")
driver:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
driver:SetScript("OnEvent", function(_, event, _, _, spellID)
    if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_DEAD" then
        wipe(lastTiming)
        wipe(activeSince)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        -- Only Ice Barrier guarantees a self-cast. Other spells may target allies.
        if issecretvalue(spellID) or not barrierRanks[spellID] or not C_Secrets.ShouldAurasBeSecret() then return end
        local name = C_Spell.GetSpellName(spellID)
        if not issecretvalue(name) and name then
            EstimateTiming(name, GetTime(), knownDuration[name] or 60)
        end
    end
    dirty = true
end)
driver:SetScript("OnUpdate", function(_, delta)
    updateElapsed = updateElapsed + delta
    elapsed = elapsed + delta
    -- Reuse cached buff expirations on the first visible wheel frame.
    local visible = ForeverTweaksQuickMenuFrame and ForeverTweaksQuickMenuFrame:IsVisible()
    local opened = visible and not wheelVisible
    wheelVisible = visible
    if not opened and elapsed < 0.1 then
        -- Detached markers must follow fades and closure between item scans.
        for i = 1, used do
            local marker = markers[i]
            local button = marker.sourceButton
            if button and not button:IsVisible() then
                marker:Hide()
                marker.sourceButton = nil
            elseif button then
                marker:SetAlpha(button:GetEffectiveAlpha())
            end
        end
        return
    end
    elapsed = 0
    if dirty or updateElapsed >= 1 then
        updateElapsed = 0
        RefreshEnchants()
        dirty = false
        wipe(finishes)
        wipe(durations)
        wipe(queried)
        wipe(viewerActive)
        -- GetAuraSlots rejects restricted scans before RecordBuff can filter them.
        if not C_Secrets.ShouldAurasBeSecret() then
            wipe(lastTiming)
            IndexAuraName(ICE_BARRIER)
            IndexAuraName(673) -- Minor Defense
            for id in pairs(flaskSpells) do IndexAuraName(id) end
            wipe(expires)
            wipe(itemDurations)
            AuraUtil.ForEachAura("player", "HELPFUL", nil, RecordBuff, true)
        else
            -- Only flask timers can safely outlive a missed scan.
            local now = GetTime()
            for id, finish in pairs(expires) do
                if not flaskSpells[id] or finish <= now then
                    expires[id], itemDurations[id] = nil, nil
                end
            end
        end
        ReadViewer(BuffIconCooldownViewer)
        ReadViewer(BuffBarCooldownViewer)
        ReadViewer(EssentialCooldownViewer)
        ReadViewer(UtilityCooldownViewer)
        for name, active in pairs(viewerActive) do
            if active == false then
                activeSince[name], lastTiming[name] = nil, nil
            elseif not activeSince[name] then
                activeSince[name] = GetTime()
            end
        end
    end
    Refresh()
end)
