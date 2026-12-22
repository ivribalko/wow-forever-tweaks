-- Provides a character-specific item/spell wheel at the unused Share fallback.
local _, addon = ...
addon.wheelItems = {}
local driver = CreateFrame("Frame")
local owner, wheel, opener, cancel, remover, mover
local slots, selected, bindingPicker, initialized = {}, nil, false, false
local fallbackBound, listening = false, false
local pendingEntry, bindPrompt, pickerKey, moveSource
local ApplyWheelBindings, RefreshBindPrompt
local SHARE = "PADBACK"
local BOTTOM_SLOT = 7 -- Reserved on the left and center wheels.
local leaveEntry = { kind = "leave-group" }
local panel = 2
local panelNames = { "Quick Wheel L", "Quick Wheel", "Quick Wheel R" }
-- Preserve existing center and left assignments in the per-character table.
local offsets = { 8, 0, 16 }
local prefixes = { "left-", "quick-", "right-" }
-- Matching cities share a row, ordered from the upper to the lower sectors.
local mageTravel = {
    Alliance = { { 3561, 10059 }, { 3562, 11416 }, { 3565, 11419 } },
    Horde = { { 3567, 11417 }, { 3563, 11418 }, { 3566, 11420 } },
}
local function LoadMageEntries()
    if select(2, UnitClass("player")) ~= "MAGE" then return end
    local cities = mageTravel[UnitFactionGroup("player")]
    if not cities then return end
    local entries = {
        [3] = { kind = "spell", id = 23028, reagentID = 17020 }, -- Arcane Brilliance
        [7] = { kind = "spell", id = 1297659, reagentID = 17031 }, -- Teleport: Dalaran
    }
    local right, left = { 2, 1, 8 }, { 4, 5, 6 }
    for row, pair in ipairs(cities) do
        entries[right[row]] = { kind = "spell", id = pair[1], reagentID = 17031 }
        entries[left[row]] = { kind = "spell", id = pair[2], reagentID = 17032 }
    end
    return entries
end

-- All panels are prepared outside combat. Copy the active page into the
-- same secure buttons used for mouse clicks and Share release.
local SWITCH_PANEL = [[
    local direction = ...
    local page = direction == 0 and 2 or ((self:GetAttribute("panel") - 1 + direction) % 3 + 1)
    self:SetAttribute("panel", page)
    local prefix = page == 1 and "left-" or page == 3 and "right-" or "quick-"
    self:SetAttribute("selected-slot", nil)
    for i = 1, 8 do
        local slot = self:GetFrameRef("slot-" .. i)
        for key in string.gmatch("spell item oil-slot macro leave-group saved-type", "%S+") do
            slot:SetAttribute(key, slot:GetAttribute(prefix .. key))
        end
        slot:SetAttribute("type1", slot:GetAttribute("saved-type"))
    end
    self:CallMethod("PaintPanel", page)
]]
local questEntry
local DISABLED_ICON_ALPHA = 0.35
local itemNameLoads = {}
local OPEN_BINDING = "CLICK ForeverTweaksQuickMenuOpen:LeftButton"
local RefreshBindings, RefreshSlots, SelectSlot, OpenWheel

-- Secure paths own visibility, routing, and activation during combat. Lua only
-- paints the selection; secure release samples the physical stick itself.
-- Read native visibility without replacing OnShow or OnHide. During combat
-- restricted handles can only inspect protected frames.
local COMBAT_BLOCKED = [[
    if not IsGamePadEnabled() or not self:GetAttribute("gamepad-ui") then return true end
    if self:GetAttribute("ordinary-panel-visible") then return true end
    for i = 1, self:GetAttribute("blocker-count") do
        local panel = self:GetFrameRef("blocker-" .. i)
        if panel and panel:IsProtected() and panel:IsVisible() then return true end
    end
    return false
]]
local COMBAT_REFRESH = [[
    if self:GetAttribute("state-combat") ~= "combat" or self:GetAttribute("refreshing") then return end
    self:SetAttribute("refreshing", true)
    local menu = self:GetFrameRef("wheel")
    local blocked = self:RunAttribute("combat-blocked")
    self:SetAttribute("combat-available", not blocked)
    self:ClearBindings()
    if blocked then
        menu:Hide()
    elseif menu:IsShown() then
        menu:SetBindingClick(true, "PAD2", "ForeverTweaksQuickMenuClose", "LeftButton")
        menu:SetBindingClick(true, "PADBACK", "ForeverTweaksQuickMenuOpen", "LeftButton")
        menu:SetBindingClick(true, "ESCAPE", "ForeverTweaksQuickMenuClose", "LeftButton")
        for key in string.gmatch("PAD1 PAD3 PAD4 PADDUP PADDRIGHT PADDDOWN PADDLEFT PADLSHOULDER PADRSHOULDER PADLTRIGGER PADRTRIGGER PADRSTICK", "%S+") do
            menu:SetBindingClick(true, key, "ForeverTweaksQuickMenuBlock", "LeftButton")
        end
        menu:SetBindingClick(true, "PADLSHOULDER", "ForeverTweaksQuickMenuPage", "LeftButton")
        menu:SetBindingClick(true, "PADRSHOULDER", "ForeverTweaksQuickMenuPage", "RightButton")
    else
        self:SetBindingClick(true, "PADBACK", "ForeverTweaksQuickMenuOpen", "LeftButton")
    end
    self:SetAttribute("refreshing", nil)
]]
local COMBAT_STATE = [[
    local menu = self:GetFrameRef("wheel")
    self:ClearBindings()
    if newstate == "combat" then
        if menu:GetAttribute("bindingPicker") then menu:Hide() end
        menu:SetAttribute("bindingPicker", nil)
        for i = 1, 8 do
            local slot = self:GetFrameRef("slot-" .. i)
            slot:SetAttribute("type1", slot:GetAttribute("saved-type"))
        end
        self:RunAttribute("combat-refresh")
    else
        menu:Hide()
    end
]]
-- The native state-driver tick samples input securely each frame while open.
-- Keep the highlight and release action on this same retained selection.
local SAMPLE_SELECTION = [[
    local menu = self:GetFrameRef("wheel")
    if not menu:IsShown() or menu:GetAttribute("bindingPicker") then return end
    local state = GetGamePadState()
    local stick = state and state.sticks[self:GetAttribute("camera-stick")]
    if stick and stick.x * stick.x + stick.y * stick.y > 0.25 then
        local index = math.floor((math.deg(math.atan2(stick.y, stick.x)) + 22.5) / 45) % 8 + 1
        if index ~= self:GetAttribute("selected-slot") then
            self:SetAttribute("selected-slot", index)
            self:CallMethod("PaintSelection", index)
        end
    end
]]
local SELECTION_TICK = [[
    if newstate ~= "sample" then return end
    if self:GetAttribute("state-combat") == "combat" then
        local available = not self:RunAttribute("combat-blocked")
        if available ~= self:GetAttribute("combat-available") then
            self:RunAttribute("combat-refresh")
        end
    end
    self:RunAttribute("sample-selection")
    -- The native driver compares its result with the current attribute on
    -- each tick. Clearing it schedules another sample without recursion.
    self:SetAttribute("state-selection", nil)
]]
-- Both Share edges use the same secure action button. Only its real release
-- can activate; cancellation or opening the binding picker disarms it.
local SHARE_HOLD = [[
    local menu = control:GetFrameRef("wheel")
    self:SetAttribute("type1", nil)
    self:SetAttribute("leave-group", nil)
    if down then
        self:SetAttribute("hold-armed", nil)
        self:SetAttribute("bind-press", nil)
        if control:GetAttribute("state-combat") == "combat" then
            control:RunAttribute("combat-refresh")
            if control:GetAttribute("combat-available") then
                self:SetAttribute("hold-armed", true)
                menu:Show()
            end
            return nil, false
        elseif control:GetAttribute("bind-mode") then
            self:SetAttribute("bind-press", true)
            return nil, "open"
        else
            self:SetAttribute("hold-armed", true)
            return nil, "open"
        end
    end
    if self:GetAttribute("bind-press") then
        self:SetAttribute("bind-press", nil)
        return nil, "assign"
    end
    local armed = self:GetAttribute("hold-armed")
    self:SetAttribute("hold-armed", nil)
    if not menu:IsShown() or menu:GetAttribute("bindingPicker") then return nil, false end
    if not armed then return nil, "close" end
    control:RunAttribute("sample-selection")
    local index = control:GetAttribute("selected-slot")
    if index and index >= 1 and index <= 8 then
        local slot = control:GetFrameRef("slot-" .. index)
        self:SetAttribute("spell", slot:GetAttribute("spell"))
        -- Bag positions can change during lockdown while bindings are frozen.
        local oil = control:GetAttribute("state-combat") ~= "combat" and slot:GetAttribute("oil-slot")
        self:SetAttribute("item", oil or slot:GetAttribute("item"))
        self:SetAttribute("macro", slot:GetAttribute("macro"))
        if slot:GetAttribute("leave-group") then return nil, "leave-group" end
        self:SetAttribute("type1", slot:GetAttribute("saved-type"))
        if self:GetAttribute("type1") == "item" then
            control:CallMethod("BeginItemSelection")
        end
    end
    return nil, "close"
]]
local combatBlockers = {}
-- Protected children on native panels broke controller focus on the first Bind, before the wheel opened.
local function DiscoverCombatBlockers()
    if not initialized or InCombatLockdown() then return end
    owner:SetAttribute("gamepad-ui", InputUtil.IsGamepadUIEnabled())
    -- IM edit boxes remain shown while idle, and chat windows stay visible
    -- after leaving the focus manager. Only the native focus footer reflects
    -- whether chat currently owns the controller, in either chat style.
    local chatOwners = {}
    for _, name in ipairs(CHAT_FRAMES or {}) do
        local chat = _G[name]
        if chat then
            chatOwners[chat] = chat
            if chat.editBox then chatOwners[chat.editBox] = chat end
        end
    end
    local function Watch(panel)
        -- Bank and trade open bags on gamepad. Leave native close scripts
        -- untouched and observe the persistent bag count frame instead.
        if panel and (panel == BankFrame or panel == TradeFrame or panel == ContainerFrameCombinedBags) then
            panel = ContainerFrameCombinedBags and ContainerFrameCombinedBags.CountContainer
        end
        -- The manager's collapsed tab remains shown in a party/raid. Only
        -- its expanded controls should block the wheel during combat.
        if panel and panel == CompactRaidFrameManager then panel = panel.displayFrame end
        -- Aura frames stay visible outside inspection. Only their footers
        -- follow controller focus. Leave native aura scripts untouched.
        if panel and (panel == BuffFrame or panel == DebuffFrame) then panel = panel.footer end
        local chat = panel and chatOwners[panel]
        if chat then panel = chat.footer end
        if not panel or panel == wheel or panel == owner or combatBlockers[panel]
            or not panel.IsForbidden or panel:IsForbidden() or panel.isMenuProxy then return end
        combatBlockers[panel] = "ordinary"
    end
    local function RegisterProtectedPanel(panel)
        if combatBlockers[panel] == "ordinary" then
            combatBlockers[panel] = "protected"
            local count = owner:GetAttribute("blocker-count") + 1
            owner:SetFrameRef("blocker-" .. count, panel)
            owner:SetAttribute("blocker-count", count)
        end
    end
    for name in pairs(UIPanelWindows or {}) do Watch(_G[name]) end
    for _, name in ipairs(UISpecialFrames or {}) do Watch(_G[name]) end
    local manager = GamepadMode and GamepadMode.FrameControlsManager
    for _, panel in ipairs(manager and manager.shownFrames or {}) do Watch(panel) end
    -- Loot rolls can first become focusable during combat, when discovery
    -- cannot install wrappers. Watch the persistent native panel while hidden
    -- so Share returns to native focus as soon as a roll appears.
    Watch(GamepadGroupLootRollFrame)
    Watch(ContainerFrameCombinedBags)
    for _, name in ipairs({ "GamepadRadial", "GamepadHudMode", "GamepadActionBarEditFrame",
        "GameMenuFrame", "CompactRaidFrameManager", "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4",
        "CinematicFrame", "MovieFrame" }) do Watch(_G[name]) end
    for _, name in ipairs(CHAT_FRAMES or {}) do
        local chat = _G[name]
        if chat then Watch(chat.footer) end
    end
    -- Ordinary frames cannot signal a secure binding change in combat.
    -- Keep their last out-of-combat visibility as the fallback.
    local visible = false
    for panel in pairs(combatBlockers) do
        if not panel:IsForbidden() then
            if panel:IsProtected() then
                RegisterProtectedPanel(panel)
            elseif panel:IsVisible() then
                visible = true
            end
        end
    end
    if owner:GetAttribute("ordinary-panel-visible") ~= visible then
        owner:SetAttribute("ordinary-panel-visible", visible)
    end
    for i = 0, 7 do
        if C_GamePad.StickIndexToConfigName(i) == "Camera" then
            owner:SetAttribute("camera-stick", i + 1)
            break
        end
    end
end

local function ClearFallback()
    if fallbackBound then
        ClearOverrideBindings(owner)
        fallbackBound = false
    end
end

local function SetStickListening(enable)
    if not InCombatLockdown() and listening ~= enable then
        wheel:EnableGamePadStick(enable)
        listening = enable
    end
end

local function NativeUIAvailable()
    return GamepadMode and GamepadMode.FrameControlsManager
        and GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
        and InputUtil and InputUtil.IsGamepadUIEnabled()
end

-- Read native state without replacing focus handlers or joining binding tables.
local function WorldIsClear()
    return NativeUIAvailable()
        and GamepadMode.FrameControlsManager:GetShownFrameCount() == 0
        and not GamepadMode.FrameControlsManager.isUIFocused
        and GamepadSharedUtility.InputBindingManager:IsOnlyCoreBindingSetActive()
        and not (GamepadRadial and GamepadRadial:IsShown())
        and not (GamepadHudMode and GamepadHudMode:IsShown())
        and not (GameMenuFrame and GameMenuFrame:IsShown())
        and not (CompactRaidFrameManager and CompactRaidFrameManager.displayFrame
            and CompactRaidFrameManager.displayFrame:IsVisible())
        and not GetCurrentKeyBoardFocus()
        and not InCinematic() and not IsInCinematicScene()
end

-- Native raid controls claim Share even while collapsed and mark that group
-- as core. Identify the actual top Share owner, since native function bindings
-- share the same CLICK button name across different interfaces.
local function ShareFallbackAvailable(action)
    -- A mapped Share button can have no base action. WorldIsClear still
    -- gates this fallback so native focused interfaces retain priority.
    if action == "" or action == "TOGGLEUIFOCUS" or action == OPEN_BINDING then return true end
    local raid = CompactRaidFrameManager
    if not raid or not raid.expandFrame or not raid.collapsed then return false end
    local manager = GamepadSharedUtility.InputBindingManager
    local stack = manager.bindingSetStack
    for index = #stack, 1, -1 do
        local set = stack[index]
        local binding = set.bindings and set.bindings[SHARE]
        if binding then
            return set.name == raid.expandFrame.name
                and binding.boundFunction == CompactRaidFrameManager_Expand
        end
    end
    return false
end

-- Macro indices shift when other macros are removed. Preserve scope and
-- identity instead of silently executing whatever occupies a saved index.
local function MacroEntry(index)
    local name, _, body = GetMacroInfo(index)
    if not name then return end
    return { kind = "macro", id = index, name = name, body = body,
        character = index > Constants.MacroConsts.MAX_ACCOUNT_MACROS }
end

local function ResolveMacro(entry)
    local accountCount, characterCount = GetNumMacros()
    local base = entry.character and Constants.MacroConsts.MAX_ACCOUNT_MACROS or 0
    local count = entry.character and characterCount or accountCount
    local candidate, matches = nil, 0
    for index = base + 1, base + count do
        local name, _, body = GetMacroInfo(index)
        if name == entry.name then
            if body == entry.body then return index end
            candidate, matches = index, matches + 1
        end
    end
    -- A uniquely named macro can be edited without losing the wheel binding.
    if matches == 1 then return candidate end
end

-- Read the selection already prepared by Blizzard's item/spell/macro Bind action.
-- Moving an existing bar action is deliberately excluded: that mode owns an
-- emptied source slot and must finish through Blizzard's move/undo workflow.
local function GetNativeBindEntry()
    local source = GamepadActionBarEditFrame
    if not source or not source:IsShown() or source.activeMode ~= "BIND_ACTION"
        or not source.pickupParams or not NativeUIAvailable()
        or GamepadMode.FrameControlsManager:GetActiveFrame() ~= source
        or (GamepadRadial and GamepadRadial:IsShown()) then return end
    local params = source.pickupParams
    local kind, id
    if source.pickupFunc == PickupMacro and source.displayedActionType == "MACRO" then
        return MacroEntry(params[1])
    elseif source.pickupFunc == C_Item.PickupItem and source.displayedActionType == "ITEM" then
        kind, id = "item", params[1]
    elseif source.pickupFunc == C_Spell.PickupSpell and source.displayedActionType == "SPELL" then
        kind, id = "spell", params[1]
    elseif source.pickupFunc == C_SpellBook.PickupSpellBookItem
        and source.displayedActionType == "SPELL" then
        local info = C_SpellBook.GetSpellBookItemInfo(params[1], params[2])
        kind, id = "spell", info and info.spellID
    end
    if type(id) == "number" and id > 0 then return { kind = kind, id = id } end
end

local function GetQuickEntry(page, index)
    if index == BOTTOM_SLOT then
        if page == 1 then return leaveEntry end
        if page == 2 then return questEntry end
    end
    return ForeverTweaksQuickMenu[offsets[page] + index]
end

local function GetSlotEntry(index)
    return GetQuickEntry(panel, index)
end

local function RefreshQuestEntry()
    questEntry = nil
    local questID = C_SuperTrack.GetSuperTrackedQuestID()
    if not questID or questID == 0 or C_QuestLog.GetQuestWatchType(questID) == nil then return end
    local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
    if not logIndex or logIndex == 0 then return end
    local link, icon, _, showWhenComplete = GetQuestLogSpecialItemInfo(logIndex)
    if not link or not icon or (C_QuestLog.IsComplete(questID) and not showWhenComplete) then return end
    local itemID = tonumber(link:match("item:(%d+)"))
    if itemID then questEntry = { kind = "item", id = itemID, questID = questID, icon = icon } end
end

local function GetWheelItemName(id)
    local name = C_Item.GetItemNameByID(id)
    if name then return name end

    local load = itemNameLoads[id]
    if load == true then return "Loading item..." end
    if load and GetTime() < load then return "Item unavailable" end

    -- Mark it first: the client can report the result synchronously.
    itemNameLoads[id] = true
    C_Item.RequestLoadItemDataByID(id)
    return C_Item.GetItemNameByID(id)
        or (itemNameLoads[id] == true and "Loading item..." or "Item unavailable")
end

local function GetEntryInfo(entry)
    if not entry then return end
    if entry.kind == "leave-group" then
        return PARTY_LEAVE or "Leave Party", "Interface/Icons/Spell_Shadow_Teleport"
    elseif entry.kind == "spell" then
        local info = C_Spell.GetSpellInfo(entry.id)
        if info then return info.name, info.iconID end
    elseif entry.kind == "macro" then
        local index = ResolveMacro(entry)
        if index then return GetMacroInfo(index) end
        return (entry.name or "Macro") .. " (unavailable)", 134400
    elseif entry.kind == "item" then
        return GetWheelItemName(entry.id),
            entry.icon or C_Item.GetItemIconByID(entry.id)
    end
end

-- Reagent Economy covers different spells for each class. Match localized spell
-- names so every rank and spell-resolving macro uses the same exemption.
local economyByClass = {
    DRUID = { 20484, 21849 }, -- Rebirth, Gift of the Wild
    MAGE = { 23028, 1297659 },
    PALADIN = { 19752, 25782, 25894, 25898, 25895, 25899, 25890 },
    PRIEST = { 21562, 27681, 27683 }, -- Group prayers
    ROGUE = { 1856, 8681, 2835, 3420, 5763, 13220 }, -- Vanish and poisons
    SHAMAN = { 20608 }, -- Reincarnation
    WARLOCK = { 1122, 18540 }, -- Inferno, Ritual of Doom
}
local economy = economyByClass[select(2, UnitClass("player"))]
local economySpells = {}
local REAGENT_ECONOMY_NODE = 110309

local function AddEconomySpell(id)
    local name = C_Spell.GetSpellName(id)
    if name then economySpells[name] = true end
end

-- Native cooldown widgets render countdowns without addon timer arithmetic.
local function RefreshSlotStatus()
    if not wheel or not wheel:IsShown() then return end
    local config = economy and C_Traits.GetConfigIDByTreeID(Constants.LegacyConsts.LEGACY_TREE_PROGRESSION_ID)
    local node = config and C_Traits.GetNodeInfo(config, REAGENT_ECONOMY_NODE)
    local economyActive = node and node.activeRank > 0
    for index, button in ipairs(slots) do
        local entry = GetSlotEntry(index)
        local spell, item
        if entry then
            if entry.kind == "spell" then
                spell = GetEntryInfo(entry) -- Rankless name matches the wheel action.
            elseif entry.kind == "item" then
                item = entry.id
            elseif entry.kind == "macro" then
                local macro = ResolveMacro(entry)
                if macro then
                    spell = GetMacroSpell(macro)
                    if not spell then
                        local _, link = GetMacroItem(macro)
                        item = link
                    end
                end
            end
        end
        addon.wheelItems[button] = item
        local count
        local countedItem = item or (entry and entry.reagentID)
        local freeCast = economyActive and spell and (entry.reagentID or economySpells[
            type(spell) == "number" and C_Spell.GetSpellName(spell) or spell])
        if countedItem and not freeCast then
            -- Include remaining charges across carried copies, even partially used oils.
            count = C_Item.GetItemCount(countedItem, false, item ~= nil)
        elseif spell and not freeCast and C_Spell.IsConsumableSpell(spell) then
            count = C_Spell.GetSpellCastCount(spell)
        end
        -- Restricted cast counts can be displayed directly but not compared.
        local restricted = issecretvalue(count)
        local showCount = not item or C_Item.IsConsumableItem(item)
            or (C_Item.GetItemMaxStackSizeByID(item) or 0) > 1
            or (not restricted and count and count > 1)
        if showCount and (restricted or count ~= nil) then
            button.Count:SetText(count)
        else
            button.Count:SetText("")
        end
        local depleted = not restricted and count == 0
        local unavailable = depleted or not entry or (entry.kind == "leave-group" and not IsInGroup())
            or (entry and entry.reagentID and not button:GetAttribute("saved-type"))
        button.unavailable = unavailable
        button.art.SegmentIcon:SetDesaturated(unavailable)
        button.art.SegmentIcon:SetAlpha(unavailable and DISABLED_ICON_ALPHA or 1)
        button.art.SegmentDisabled:SetShown(unavailable)
        if selected == index then wheel.SegmentHighlight:SetDesaturated(unavailable) end
        local cooldown = button.cooldown
        if entry and entry.questID then
            local logIndex = C_QuestLog.GetLogIndexForQuestID(entry.questID)
            if logIndex and logIndex > 0 then
                local start, duration = GetQuestLogSpecialItemCooldown(logIndex)
                if start then cooldown:SetCooldown(start, duration) else cooldown:Clear() end
            else
                cooldown:Clear()
            end
        elseif spell then
            local duration = C_Spell.GetSpellCooldownDuration(spell)
            if duration then
                -- Keep restricted timing inside the native duration object;
                -- SetCooldown rejects raw secret numbers from addon code.
                cooldown:SetCooldownFromDurationObject(duration, true)
            else
                cooldown:Clear()
            end
        elseif item then
            local start, duration = C_Item.GetItemCooldown(item)
            cooldown:SetCooldown(start, duration)
        else
            cooldown:Clear()
        end
    end
end

-- Wizard and mana oils, including Blessed Wizard Oil and the alternate lesser oil.
local function IsOil(id)
    return (id >= 20744 and id <= 20750) or id == 23123 or id == 287979
end

-- A hyperlink shows the default charges. The bag tooltip describes this bottle.
local function OilCharges(bag, slot)
    local data = C_TooltipInfo.GetBagItem(bag, slot)
    if not data or not data.lines then return end
    for _, line in ipairs(data.lines) do
        local text = line.leftText
        if not issecretvalue(text) and text then
            local count = tonumber(text:match("%d+"))
            if count and count > 0 then
                for _, key in ipairs({ "ITEM_SPELL_CHARGES", "ITEM_SPELL_CHARGES_P1" }) do
                    local template = _G[key]
                    if template then
                        local label = template:format(count)
                        if text == label or text == label:gsub("|4([^;]+);", function(forms)
                            local singular, plural = strsplit(":", forms)
                            return count == 1 and singular or plural
                        end) then return count end
                    end
                end
            end
        end
    end
end

local function LowestOilSlot(id)
    if not C_TooltipInfo or not C_TooltipInfo.GetBagItem then return end
    local best, lowest
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            if C_Container.GetContainerItemID(bag, slot) == id then
                local charges = OilCharges(bag, slot)
                if charges and (not lowest or charges < lowest) then
                    best, lowest = bag .. " " .. slot, charges
                    if charges == 1 then return best end
                end
            end
        end
    end
    return best
end

local function SetAction(button, entry)
    button:SetAttribute("type1", nil)
    button:SetAttribute("spell", nil)
    button:SetAttribute("item", nil)
    button:SetAttribute("oil-slot", nil)
    button:SetAttribute("macro", nil)
    button:SetAttribute("leave-group", nil)
    button:SetAttribute("saved-type", nil)
    if not entry then return end
    if entry.kind == "leave-group" then
        if IsInGroup() then
            button:SetAttribute("leave-group", true)
        end
    elseif entry.kind == "spell" then
        -- Rankless spell names follow the highest learned rank.
        local name = GetEntryInfo(entry)
        if name and (not entry.reagentID or C_SpellBook.IsSpellKnown(entry.id)) then
            button:SetAttribute("spell", name)
            button:SetAttribute("type1", "spell")
        end
    elseif entry.kind == "macro" then
        local index = ResolveMacro(entry)
        if index then
            button:SetAttribute("macro", index)
            button:SetAttribute("type1", "macro")
        end
    elseif entry.kind == "item" then
        GetWheelItemName(entry.id) -- Warm the cache for all three pages.
        button:SetAttribute("item", "item:" .. entry.id)
        if IsOil(entry.id) then button:SetAttribute("oil-slot", LowestOilSlot(entry.id)) end
        button:SetAttribute("type1", "item")
    end
    button:SetAttribute("saved-type", button:GetAttribute("type1"))
    if bindingPicker then button:SetAttribute("type1", nil) end
end

local function SetFooter()
    local combat = InCombatLockdown()
    wheel.Header:SetText(panelNames[panel])
    local active = "gamepad-radialgamemenu-cursorbg-neutral"
    local inactive = "gamepad-radialgamemenu-cursorbg-inactive"
    local count = #panelNames
    wheel.PageHints:SetWidth(20 * count - 5)
    for i, dot in ipairs(wheel.PageHints.dots) do
        dot:SetShown(i <= count)
        dot:SetAtlas(i == panel and active or inactive)
    end
    local assigning = pendingEntry and not moveSource
    wheel.RemoveHint:SetAlpha(pendingEntry and 0 or (combat and 0.4 or 1))
    wheel.MoveHint:SetAlpha(assigning and 0 or (combat and 0.4 or 1))
    wheel.MoveHint:SetPromptText(moveSource and "Confirm Move" or "Move")
    if InCombatLockdown() then
        wheel.Footer:SetText("")
    elseif assigning then
        local name = GetEntryInfo(pendingEntry) or "Selected action"
        wheel.Footer:SetText(name .. "\nHold Share · Aim right stick · Release Share: assign · Circle: back")
    else
        wheel.Footer:SetText("")
    end
end

-- World hover can reclaim GameTooltip without changing the stick selection.
local slotTooltip = CreateFrame("GameTooltip", "ForeverTweaksQuickWheelTooltip", UIParent, "GameTooltipTemplate")
slotTooltip:SetFrameStrata("TOOLTIP")
slotTooltip:SetClampedToScreen(true)
slotTooltip:EnableMouse(false)
slotTooltip:Hide()

local function ShowTooltip(button)
    if not wheel:IsShown() then return end
    local entry = GetSlotEntry(button:GetID())
    slotTooltip:SetOwner(button, "ANCHOR_RIGHT")
    if entry and entry.kind == "leave-group" then
        slotTooltip:SetText(PARTY_LEAVE or "Leave Party")
        slotTooltip:AddLine(IsInGroup() and "Leaves your group immediately." or "Unavailable while solo.", 1, 1, 1, true)
    elseif entry and entry.kind == "spell" then
        slotTooltip:SetSpellByID(entry.id)
    elseif entry and entry.kind == "item" then
        slotTooltip:SetItemByID(entry.id)
    elseif entry and entry.kind == "macro" then
        local macro = ResolveMacro(entry)
        local spell = macro and GetMacroSpell(macro)
        local itemLink
        if macro and not spell then
            local _, link = GetMacroItem(macro)
            itemLink = link
        end
        if spell then
            slotTooltip:SetSpellByID(spell)
        elseif itemLink then
            slotTooltip:SetHyperlink(itemLink)
        else
            local name = GetEntryInfo(entry)
            slotTooltip:SetText(name)
        end
    else
        slotTooltip:SetText(panel == 2 and button:GetID() == BOTTOM_SLOT and "Quest item" or "Empty slot")
    end
    if panel == 2 and button:GetID() == BOTTOM_SLOT then
        slotTooltip:AddLine("Reserved for the active tracked quest item. Updates outside combat.", 1, 1, 1, true)
    end
    slotTooltip:Show()
end

SelectSlot = function(index)
    selected = index
    wheel.SegmentHighlight:SetShown(index ~= nil)
    if index then
        local angle, x, y = slots[index].art:GetSegmentRotationAndOffset()
        wheel.SegmentHighlight:ClearAllPoints()
        wheel.SegmentHighlight:SetPoint("CENTER", wheel.Background, "CENTER", x, y)
        wheel.SegmentHighlight:SetRotation(angle)
        wheel.SegmentHighlight:SetDesaturated(slots[index].unavailable)
    end
    if index and wheel:IsShown() then
        ShowTooltip(slots[index])
    else
        slotTooltip:Hide()
    end
end

local function PaintSlotLabels()
    for index, button in ipairs(slots) do
        local entry = GetSlotEntry(index)
        local name, icon = GetEntryInfo(entry)
        local art = button.art
        local questSlot = panel == 2 and index == BOTTOM_SLOT
        local placeholder = questSlot and not icon
        if art.QuestMark then art.QuestMark:SetShown(placeholder) end
        art.SegmentIcon:SetShown(not placeholder)
        art.SegmentIcon:SetTexture(icon or 134400)
        art.IconLabel:SetText(name or (questSlot and "Quest item" or "Empty"))
    end
end

local function PaintSlots()
    PaintSlotLabels()
    RefreshSlotStatus()
    SelectSlot(selected)
    SetFooter()
end

RefreshSlots = function()
    if not wheel or InCombatLockdown() then return end
    RefreshQuestEntry()
    for index, button in ipairs(slots) do
        button:SetAttribute("bindingPicker", bindingPicker)
        for page, prefix in ipairs(prefixes) do
            SetAction(button, GetQuickEntry(page, index))
            for _, key in ipairs({ "spell", "item", "oil-slot", "macro", "leave-group", "saved-type" }) do
                button:SetAttribute(prefix .. key, button:GetAttribute(key))
            end
        end
        if panel ~= #prefixes then SetAction(button, GetSlotEntry(index)) end
    end
    PaintSlots()
end

RefreshBindings = function()
    if not initialized or InCombatLockdown() then return end
    DiscoverCombatBlockers()
    if not wheel:IsShown() then
        SetStickListening(false)
        wheel:EnableGamePadButton(false)
    end
    local entry = GetNativeBindEntry()
    owner:SetAttribute("bind-mode", entry ~= nil)
    if wheel:IsShown() and moveSource and not WorldIsClear() then
        wheel:Hide()
    elseif wheel:IsShown() and pendingEntry and not moveSource
        and (not entry or entry.kind ~= pendingEntry.kind or entry.id ~= pendingEntry.id) then
        wheel:Hide()
    elseif wheel:IsShown() and not bindingPicker and not WorldIsClear() then
        wheel:Hide()
    end
    RefreshBindPrompt(entry)
    local action = GetBindingAction(SHARE, true)
    local shouldBind = not wheel:IsShown() and (entry or (WorldIsClear()
        and ShareFallbackAvailable(action)))
    if shouldBind then
        if action ~= OPEN_BINDING then
            SetOverrideBindingClick(owner, true, SHARE, opener:GetName(), "LeftButton")
            fallbackBound = true
        end
    else
        ClearFallback()
    end
end

ApplyWheelBindings = function()
    if InCombatLockdown() then return end
    wheel:SetAttribute("bindingPicker", bindingPicker)
    ClearOverrideBindings(wheel)
    SetOverrideBindingClick(wheel, true, "ESCAPE", cancel:GetName(), "LeftButton")
    -- The binding picker consumes gamepad input above Blizzard's raw binding
    -- listener. Its X/Square presses must never also rebind an action-bar slot.
    wheel:EnableGamePadButton(bindingPicker)
    -- Preserve the opener's release route during a native Bind-menu hold.
    -- Raw picker input was enabled after Share down and may miss its release.
    SetOverrideBindingClick(wheel, true, SHARE, opener:GetName(), "LeftButton")
    if not bindingPicker then
        for _, key in ipairs({ "PAD2" }) do
            SetOverrideBindingClick(wheel, true, key, cancel:GetName(), "LeftButton")
        end
        SetOverrideBindingClick(wheel, true, "PAD3", remover:GetName(), "LeftButton")
        SetOverrideBindingClick(wheel, true, "PAD4", mover:GetName(), "LeftButton")
        for _, key in ipairs({ "PAD1", "PADDUP", "PADDRIGHT", "PADDDOWN", "PADDLEFT",
            "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER", "PADRSTICK" }) do
            SetOverrideBindingClick(wheel, true, key, "ForeverTweaksQuickMenuBlock", "LeftButton")
        end
    end
    if not bindingPicker then
        SetOverrideBindingClick(wheel, true, "PADLSHOULDER", "ForeverTweaksQuickMenuPage", "LeftButton")
        SetOverrideBindingClick(wheel, true, "PADRSHOULDER", "ForeverTweaksQuickMenuPage", "RightButton")
    end
    SetStickListening(true)
end

local function EditableSlot(index)
    if not index or (index == BOTTOM_SLOT and panel ~= 3) then return end
    return offsets[panel] + index
end

local function AssignPending(index)
    if not index or not pendingEntry or InCombatLockdown() then return end
    local destination = EditableSlot(index)
    if not destination then return end
    if moveSource then
        -- Commit both slots together; cancellation leaves the saved layout intact.
        if ForeverTweaksQuickMenu[moveSource] == pendingEntry then
            ForeverTweaksQuickMenu[moveSource], ForeverTweaksQuickMenu[destination] =
                ForeverTweaksQuickMenu[destination], pendingEntry
        end
        moveSource, pendingEntry, pickerKey = nil, nil, nil
        bindingPicker = false
        opener:SetAttribute("bind-press", nil)
        opener:SetAttribute("hold-armed", nil)
        -- Retain the destination while returning to normal wheel controls.
        -- Share release closes without activating the entry just moved.
        owner:SetAttribute("selected-slot", index)
        SelectSlot(index)
        RefreshSlots()
        ApplyWheelBindings()
        return
    end
    local entry = GetNativeBindEntry()
    if not entry or entry.kind ~= pendingEntry.kind or entry.id ~= pendingEntry.id then
        wheel:Hide()
        return
    end
    ForeverTweaksQuickMenu[destination] = entry

    wheel:Hide()
end

-- A binding hold only assigns; it never activates the destination action.
local function FinishBinding()
    if InCombatLockdown() or not pendingEntry or not wheel:IsShown() then return end
    -- Releasing Share cancels a move; only a second Triangle confirms it.
    if not moveSource then AssignPending(selected) end
    if wheel:IsShown() then wheel:Hide() end
end

OpenWheel = function(entry)
    if not initialized then return end
    if InCombatLockdown() then

        return
    end
    if wheel:IsShown() then
        wheel:Hide()
        return
    end
    if not entry and not WorldIsClear() then return end
    bindingPicker = entry ~= nil
    pendingEntry = entry
    -- Stay above the native bind listener while choosing a destination.
    wheel:SetFrameStrata(bindingPicker and "FULLSCREEN_DIALOG" or "DIALOG")
    ClearFallback()
    SelectSlot(nil)
    RefreshSlots()
    wheel:Show()
    ApplyWheelBindings()
end

-- Append a visual-only child to the native panel. It has no secure template
-- and never joins native prompt/binding tables or hooks a legend method.
RefreshBindPrompt = function(entry)
    local source = GamepadActionBarEditFrame
    local footer = source and source.bindingModeFooter and source.bindingModeFooter.inputLegend
    local container = footer and footer.promptContainerFrame
    if not container then return end
    if not bindPrompt then
        bindPrompt = CreateFrame("Frame", nil, container)
        bindPrompt.ignoreInLayout = true
        bindPrompt:SetSize(150, 24)
        local icon = CreateFrame("Frame", nil, bindPrompt, "InputIconTextureFrameTemplate")
        icon:SetInputKey(GAMEPAD_MENU_LEFT)
        icon:SetPoint("LEFT")
        local label = bindPrompt:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetPoint("LEFT", icon, "RIGHT", 5, 0)
        label:SetText("Quick Wheel")
        bindPrompt:SetWidth(label:GetStringWidth() + 29)
        bindPrompt:Hide()
    end
    local visible = entry ~= nil and footer:IsVisible()
    -- Derive native bounds from its own prompts, rather than the dimensions
    -- extended on the previous tick. Native refreshes may relayout at any time.
    local last, right, bottom = nil, 10, 34
    for _, key in ipairs(footer.promptFramesAddOrder) do
        local prompt = footer.promptFrames[key]
        if prompt:IsShown() then
            local _, _, _, x, y = prompt:GetPoint(1)
            right = math.max(right, x + prompt:GetWidth() + 10)
            bottom = math.max(bottom, -y + 34)
            last = prompt
        end
    end
    local width = footer.wrapAroundRowWidth and container:GetWidth() or right
    local height = bottom
    if visible then
        local x, y = 10, -10
        if last then
            local _, _, _, lastX, lastY = last:GetPoint(1)
            x, y = lastX + last:GetWidth() + 15, lastY
        end
        if footer.wrapAroundRowWidth and x + bindPrompt:GetWidth() + 10 > width then
            x, y = 10, y - 35
        end
        if not footer.wrapAroundRowWidth then width = x + bindPrompt:GetWidth() + 10 end
        height = math.max(height, -y + 34)
        bindPrompt:ClearAllPoints()
        bindPrompt:SetPoint("TOPLEFT", container, "TOPLEFT", x, y)
    end
    container:SetSize(width, height)
    footer:SetHeight(height)
    if not footer.wrapAroundRowWidth then
        footer:SetWidth(width + (footer.modifierFrame and footer.modifierFrame:GetWidth() or 0))
    end
    if footer.modifierFrame then footer.modifierFrame:SetHeight(height) end
    bindPrompt:SetShown(visible)
end

local function Texture(parent, key, atlas, layer, sublevel)
    local texture = parent:CreateTexture(nil, layer or "OVERLAY", nil, sublevel or 0)
    texture:SetAtlas(atlas, true)
    parent[key] = texture
    return texture
end

local function ActionButton(name, parent)
    local button = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    button:RegisterForClicks("AnyUp")
    button:SetAttribute("useOnKeyDown", false)
    -- Close through a secure post-click even if activation starts combat.
    SecureHandlerWrapScript(button, "OnClick", owner, [[
        if button == "LeftButton" and self:GetAttribute("type1") == "item" then
            control:CallMethod("BeginItemSelection")
        end
        return nil, true
    ]], [[
        if button == "LeftButton" and self:GetAttribute("type1") == "item" then
            control:CallMethod("FinishItemSelection")
        end
        if button == "LeftButton" and self:GetAttribute("type1") then
            self:GetParent():Hide()
        end
    ]])
    return button
end

local function Initialize()
    if initialized or owner or InCombatLockdown() or not GamepadRadialSegmentMixin
        or not NativeUIAvailable() then return end
    if type(ForeverTweaksQuickMenu) ~= "table" then ForeverTweaksQuickMenu = {} end
    for index = 1, 24 do
        local entry = ForeverTweaksQuickMenu[index]
        if type(entry) ~= "table" or (entry.kind ~= "item" and entry.kind ~= "spell" and entry.kind ~= "macro")
            or type(entry.id) ~= "number" or entry.id <= 0 or entry.id % 1 ~= 0 then
            ForeverTweaksQuickMenu[index] = nil
        end
    end
    owner = CreateFrame("Frame", "ForeverTweaksQuickMenuOwner", UIParent, "SecureHandlerStateTemplate")
    -- Match native bag clicks through the client's source-tracking delegates.
    -- Its enchant-selection event opens and filters the character screen;
    -- do not open panels or change their controller focus from addon code.
    owner.BeginItemSelection = function()
        if ItemButtonUtil and ItemButtonUtil.MarkItemSelectionFromBag then
            ItemButtonUtil.MarkItemSelectionFromBag()
        end
    end
    owner.FinishItemSelection = function()
        if not ItemButtonUtil or not ItemButtonUtil.MarkItemSelectionFromBag
            or not ItemButtonUtil.ClearPendingItemSelectionSource then return end
        if C_Spell.TargetSpellIsEnchanting() then
            ItemButtonUtil.MarkItemSelectionFromBag()
        else
            ItemButtonUtil.ClearPendingItemSelectionSource()
        end
    end
    wheel = CreateFrame("Frame", "ForeverTweaksQuickMenuFrame", UIParent, "SecureHandlerShowHideTemplate")
    wheel:Hide()
    wheel:SetSize(400, 590)
    -- Mirror the native right-hand wheel across the screen center.
    wheel:SetPoint("CENTER", UIParent, "CENTER", -312, 0)
    wheel:SetFrameStrata("DIALOG")
    wheel:SetClampedToScreen(true)
    owner:SetFrameRef("wheel", wheel)
    wheel:SetFrameRef("state-driver", SecureStateDriverManager)
    owner:SetAttribute("blocker-count", 0)
    owner:SetAttribute("camera-stick", 2)
    local defaults = LoadMageEntries()
    for _, id in ipairs(economy or {}) do AddEconomySpell(id) end
    for index, entry in pairs(defaults or {}) do
        AddEconomySpell(entry.id)
        if not ForeverTweaksQuickMenu.rightInitialized then
            local slot = offsets[3] + index
            ForeverTweaksQuickMenu[slot] = ForeverTweaksQuickMenu[slot] or entry
        end
    end
    if defaults then ForeverTweaksQuickMenu.rightInitialized = true end
    owner:SetAttribute("switch-panel", SWITCH_PANEL)
    owner:SetAttribute("panel", panel)
    owner.PaintPanel = function(_, page)
        panel = page
        selected = nil
        PaintSlots()
    end
    owner.PaintSelection = function(_, index) SelectSlot(index) end
    owner:SetAttribute("sample-selection", SAMPLE_SELECTION)
    owner:SetAttribute("_onstate-selection", SELECTION_TICK)
    owner:SetAttribute("combat-blocked", COMBAT_BLOCKED)
    owner:SetAttribute("combat-refresh", COMBAT_REFRESH)
    owner:SetAttribute("_onstate-combat", COMBAT_STATE)
    wheel:SetFrameRef("owner", owner)
    wheel:SetAttribute("_onshow", [[
        local driver = self:GetFrameRef("state-driver")
        self:SetAttribute("previous-update-interval", driver:GetAttribute("updatetime") or 0.2)
        driver:SetAttribute("updatetime", 0)
        local owner = self:GetFrameRef("owner")
        owner:SetAttribute("selected-slot", nil)
        owner:CallMethod("PaintSelection")
        owner:RunAttribute("sample-selection")
        if self:GetFrameRef("owner"):GetAttribute("state-combat") == "combat" then
            self:EnableGamePadButton(false)
            self:EnableGamePadStick(true)
            self:GetFrameRef("owner"):RunAttribute("combat-refresh")
        end
    ]])
    wheel:SetAttribute("_onhide", [[
        local driver = self:GetFrameRef("state-driver")
        if driver:GetAttribute("updatetime") == 0 then
            driver:SetAttribute("updatetime", self:GetAttribute("previous-update-interval") or 0.2)
        end
        self:SetAttribute("previous-update-interval", nil)
        local opener = self:GetFrameRef("owner"):GetFrameRef("opener")
        if opener then
            opener:SetAttribute("hold-armed", nil)
            opener:SetAttribute("bind-press", nil)
        end
        self:GetFrameRef("owner"):SetAttribute("selected-slot", nil)
        local owner = self:GetFrameRef("owner")
        if owner:GetAttribute("panel") ~= 2 then owner:RunAttribute("switch-panel", 0) end
        self:ClearBindings()
        self:EnableGamePadButton(false)
        self:EnableGamePadStick(false)
        self:GetFrameRef("owner"):RunAttribute("combat-refresh")
    ]])
    -- Keep this transient wheel out of UISpecialFrames/UIPanelWindows.
    -- Fullscreen menu managers discover those registries and replace geometry;
    -- the wheel instead owns its temporary Escape binding, including the binding picker.

    -- Match GamepadRadial.xml's native wheel, header, footer, and eight anchors.
    Texture(wheel, "Background", "gamepad-radial-menu-wheelbg", "OVERLAY", -3):SetPoint("CENTER", 0, 10)
    Texture(wheel, "SegmentHighlight", "gamepad-radial-menu-selected", "OVERLAY", -2):Hide()
    wheel.Header = wheel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    wheel.Header:SetPoint("BOTTOM", wheel, "TOP", 0, 25)
    wheel.Header:SetTextColor(1, 1, 1)
    wheel.Header:SetText("Quick Wheel")
    Texture(wheel, "HeaderBackground", "gamepad-radial-menu-toptext", "OVERLAY", -2)
        :SetPoint("TOP", wheel.Header, "BOTTOM", 0, 4)
    local hints = CreateFrame("Frame", nil, wheel)
    hints:SetSize(35, 15)
    hints:SetPoint("TOP", wheel.Header, "BOTTOM", 0, -24)
    wheel.PageHints = hints
    hints.dots = {}
    for i = 1, 3 do
        local dot = hints:CreateTexture(nil, "OVERLAY")
        dot:SetSize(15, 15)
        dot:SetPoint("LEFT", hints, "LEFT", (i - 1) * 20, 0)
        hints.dots[i] = dot
    end
    for index, key in ipairs({ GAMEPAD_SHOULDER_LEFT, GAMEPAD_SHOULDER_RIGHT }) do
        local left = index == 1
        local edge = left and "LEFT" or "RIGHT"
        local prompt = CreateFrame("Frame", nil, hints, "InputIconTextureFrameTemplate")
        prompt:SetPoint(left and "RIGHT" or "LEFT", hints, edge, left and -3 or 3, -2)
        prompt:SetInputKey(key)
    end
    Texture(wheel, "FooterBackground", "gamepad-radial-menu-bottomtext", "OVERLAY", -1)
        :SetPoint("CENTER", wheel, "BOTTOM", 0, -5)
    wheel.Footer = wheel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    wheel.Footer:SetPoint("CENTER", wheel.FooterBackground, "CENTER")
    wheel.Footer:SetSize(450, 70)
    local removeHint = CreateFrame("Frame", nil, wheel, "InputPromptOneIconWithTextTemplate")
    removeHint:SetPoint("CENTER", wheel, "BOTTOM", -65, -5)
    removeHint:SetPromptInputIconKey(1, GAMEPAD_FACE_LEFT)
    removeHint:SetPromptText("Remove")
    removeHint:SetPromptFont("GameFontNormal")
    removeHint:SetInputIconSize(1, 24, 24)
    removeHint:SetAlpha(0)
    wheel.RemoveHint = removeHint
    local moveHint = CreateFrame("Frame", nil, wheel, "InputPromptOneIconWithTextTemplate")
    moveHint:SetPoint("CENTER", wheel, "BOTTOM", 65, -5)
    moveHint:SetPromptInputIconKey(1, GAMEPAD_FACE_TOP)
    moveHint:SetPromptText("Move")
    moveHint:SetPromptFont("GameFontNormal")
    moveHint:SetInputIconSize(1, 24, 24)
    moveHint:SetAlpha(0)
    wheel.MoveHint = moveHint

    local anchors = { {150, 0}, {112, 112}, {0, 150}, {-112, 112},
        {-150, 0}, {-112, -112}, {0, -150}, {112, -112} }
    for index, anchor in ipairs(anchors) do
        local art = CreateFrame("Frame", nil, wheel, "GamepadRadialSegmentTemplate")
        art:SetID(index)
        art:SetPoint("CENTER", wheel, "CENTER", anchor[1], anchor[2] + 10)
        local angle, x, y = art:GetSegmentRotationAndOffset()
        art.SegmentDisabled:ClearAllPoints()
        art.SegmentDisabled:SetPoint("CENTER", wheel.Background, "CENTER", x, y)
        art.SegmentDisabled:SetRotation(angle)
        art.SegmentIcon:SetSize(38, 38)
        local iconX, iconY = art:GetIconOffset("number")
        art.SegmentIcon:ClearAllPoints()
        art.SegmentIcon:SetPoint("CENTER", iconX, iconY)
        if index == BOTTOM_SLOT then
            local mark = CreateFrame("Frame", nil, art)
            mark:SetAllPoints(art.SegmentIcon)
            mark:SetAlpha(DISABLED_ICON_ALPHA)
            local rim = mark:CreateTexture(nil, "BACKGROUND")
            rim:SetAllPoints()
            rim:SetAtlas("UI-HUD-Minimap-Frame-Cycle", false)
            rim:SetDesaturated(true)
            local quest = mark:CreateTexture(nil, "ARTWORK")
            quest:SetSize(26, 26)
            quest:SetPoint("CENTER")
            quest:SetAtlas("QuestNormal", false)
            quest:SetDesaturated(true)
            mark:Hide()
            art.QuestMark = mark
        end
        local labelX, labelY = art:GetIconLabelAnchor()
        art.IconLabel:ClearAllPoints()
        art.IconLabel:SetPoint("CENTER", art.SegmentIcon, "CENTER", labelX, labelY)
        local button = ActionButton("ForeverTweaksQuickMenuSlot" .. index, wheel)
        button:SetID(index)
        button:SetSize(70, 70)
        -- Secure frames must anchor to frames, never texture regions.
        button:SetPoint("CENTER", wheel, "CENTER", anchor[1] + iconX, anchor[2] + iconY + 10)
        button.art = art
        local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
        cooldown:ClearAllPoints()
        cooldown:SetSize(38, 38)
        cooldown:SetPoint("CENTER", button, "CENTER")
        cooldown:EnableMouse(false)
        cooldown:SetDrawSwipe(true)
        cooldown:SetDrawEdge(false)
        cooldown:SetDrawBling(false)
        cooldown:SetHideCountdownNumbers(false)
        cooldown:SetCountdownAbbrevThreshold(0)
        button.cooldown = cooldown
        -- A cleared cooldown can hide itself. Keep the count on a sibling
        -- above the swipe so it stays visible with or without a running timer.
        local countOverlay = CreateFrame("Frame", nil, button)
        countOverlay:SetFrameLevel(cooldown:GetFrameLevel() + 1)
        countOverlay:SetAllPoints(cooldown)
        countOverlay:EnableMouse(false)
        button.Count = countOverlay:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        button.Count:SetPoint("BOTTOMRIGHT", countOverlay, "BOTTOMRIGHT", -1, 1)
        button:SetScript("OnEnter", function(self)
            if bindingPicker then SelectSlot(self:GetID()) end
            ShowTooltip(self)
        end)
        button:SetScript("OnLeave", function(self)
            if slotTooltip:IsOwned(self) then
                if selected and wheel:IsShown() then
                    ShowTooltip(slots[selected])
                else
                    slotTooltip:Hide()
                end
            end
        end)
        button:SetScript("PreClick", function(self, mouseButton)
            if InCombatLockdown() then return end
            if bindingPicker or mouseButton ~= "LeftButton" then
                self:SetAttribute("type1", nil)
            elseif self:GetAttribute("oil-slot") then
                self:SetAttribute("item", self:GetAttribute("oil-slot"))
            end
        end)
        button:SetScript("PostClick", function(self, mouseButton)
            if InCombatLockdown() then return end
            if mouseButton == "LeftButton" and pendingEntry and not moveSource then
                AssignPending(self:GetID())
            end
            RefreshSlots()
        end)
        slots[index] = button
        owner:SetFrameRef("slot-" .. index, button)
    end
    opener = CreateFrame("Button", "ForeverTweaksQuickMenuOpen", UIParent, "SecureActionButtonTemplate")
    opener:RegisterForClicks("AnyDown", "AnyUp")
    opener:SetAttribute("useOnKeyDown", false)
    owner:SetFrameRef("opener", opener)
    owner:SetFrameRef("leave-request", ForeverTweaksLeaveGroupRequest)
    owner.FinishBinding = FinishBinding
    owner.OpenFromShare = function()
        if InCombatLockdown() then return end
        local entry = GetNativeBindEntry()
        OpenWheel(entry)
    end
    SecureHandlerWrapScript(opener, "OnClick", owner, SHARE_HOLD, [[
        if message == "open" then
            control:CallMethod("OpenFromShare")
        elseif message == "assign" then
            control:CallMethod("FinishBinding")
        elseif message == "close" or message == "leave-group" then
            if self:GetAttribute("type1") == "item" then
                control:CallMethod("FinishItemSelection")
            end
            control:GetFrameRef("wheel"):Hide()
            self:SetAttribute("type1", nil)
            -- Close before leaving so roster changes refresh a closed wheel.
            if message == "leave-group" then
                control:GetFrameRef("leave-request"):CallMethod("LeaveParty")
            end
        end
    ]])
    cancel = CreateFrame("Button", "ForeverTweaksQuickMenuClose", wheel, "SecureHandlerClickTemplate")
    cancel:RegisterForClicks("AnyUp")
    cancel:SetScript("OnClick", function() if not InCombatLockdown() then wheel:Hide() end end)
    SecureHandlerWrapScript(cancel, "OnClick", owner, [[
        if control:GetAttribute("state-combat") == "combat" then
            control:GetFrameRef("wheel"):Hide()
            return false
        end
    ]])
    local pageButton = CreateFrame("Button", "ForeverTweaksQuickMenuPage", wheel, "SecureHandlerClickTemplate")
    pageButton:RegisterForClicks("AnyUp")
    pageButton:SetFrameRef("owner", owner)
    pageButton:SetAttribute("_onclick", [[
        self:GetFrameRef("owner"):RunAttribute("switch-panel", button == "LeftButton" and -1 or 1)
    ]])
    remover = CreateFrame("Button", "ForeverTweaksQuickMenuRemove", wheel)
    remover:RegisterForClicks("AnyUp")
    remover:SetScript("OnClick", function()
        if InCombatLockdown() or pendingEntry or not wheel:IsShown() then return end
        local index = EditableSlot(owner:GetAttribute("selected-slot"))
        if not index then return end
        opener:SetAttribute("hold-armed", nil)
        ForeverTweaksQuickMenu[index] = nil
        RefreshSlots()
    end)
    mover = CreateFrame("Button", "ForeverTweaksQuickMenuMove", wheel)
    mover:RegisterForClicks("AnyUp")
    mover:SetScript("OnClick", function()
        if InCombatLockdown() or pendingEntry or not wheel:IsShown() then return end
        local index = EditableSlot(owner:GetAttribute("selected-slot"))
        if not index then return end
        local entry = ForeverTweaksQuickMenu[index]
        if not entry then return end
        moveSource, pendingEntry, bindingPicker = index, entry, true
        opener:SetAttribute("hold-armed", nil)
        opener:SetAttribute("bind-press", true)
        RefreshSlots()
        ApplyWheelBindings()
    end)
    local blocker = CreateFrame("Button", "ForeverTweaksQuickMenuBlock", wheel)
    blocker:RegisterForClicks("AnyDown", "AnyUp")
    wheel:SetScript("OnGamepadStick", function(_, stick, x, y)
        if stick ~= "Camera" or not wheel:IsShown() then return true end
        if bindingPicker and x * x + y * y > 0.25 then
            local angle = math.deg(math.atan2(y, x))
            SelectSlot(math.floor((angle + 22.5) / 45) % 8 + 1)
        end
        -- Normal selection is painted by the secure sampler in both modes.
        -- Raw stick callbacks only select picker slots and consume camera input.
        return false
    end)
    wheel:SetScript("OnGamePadButtonDown", function(_, key)
        if not bindingPicker or not wheel:IsShown() then return true end
        if key == SHARE and pendingEntry then return true end
        pickerKey = key
        return false
    end)
    wheel:SetScript("OnGamePadButtonUp", function(_, key)
        if not bindingPicker or not wheel:IsShown() then return true end
        if InCombatLockdown() then return false end
        -- Let the preserved click binding complete the original Share hold.
        if key == SHARE and pendingEntry then return true end
        if pickerKey ~= key then return false end
        pickerKey = nil
        -- Finish on release so returning to native bindings cannot replay the
        -- release into a newly restored action or reopen the wheel.
        if key == "PADLSHOULDER" or key == "PADRSHOULDER" then
            local direction = key == "PADLSHOULDER" and -1 or 1
            panel = (panel - 1 + direction) % #panelNames + 1
            owner:SetAttribute("panel", panel)
            SelectSlot(nil)
            RefreshSlots()
        elseif key == "PAD4" and moveSource then
            AssignPending(selected)
        elseif key == "PAD2" then
            wheel:Hide()
        end
        return false
    end)
    wheel:HookScript("OnShow", function()
        if InCombatLockdown() then bindingPicker = false; listening = true end
        PaintSlotLabels()
        SetFooter()
        RefreshSlotStatus()
    end)
    wheel:HookScript("OnHide", function()
        SetStickListening(false)
        slotTooltip:Hide()
        pendingEntry, pickerKey, moveSource = nil, nil, nil
        listening = false
        if InCombatLockdown() then bindingPicker = false end
        if not InCombatLockdown() then
            ClearOverrideBindings(wheel)
            wheel:EnableGamePadButton(false)
        end
    end)
    -- The refresh loop observes native focus/radial transitions. Do not hook
    -- native manager methods: Bind entry must keep its secure call chain.
    initialized = true
    RefreshSlots()
    DiscoverCombatBlockers()
    RegisterStateDriver(owner, "combat", "[combat] combat; peace")
    RegisterStateDriver(owner, "selection", "sample")
    RefreshBindings()
end

SLASH_FOREVERTWEAKSQUICKMENU1 = "/ftquick"
SlashCmdList.FOREVERTWEAKSQUICKMENU = function(message)
    Initialize()
    if not initialized then return end
    local command = strtrim(message):lower()
    if command == "" then OpenWheel()
    end
end

driver:RegisterEvent("BAG_UPDATE_DELAYED")
driver:RegisterEvent("PLAYER_LOGIN")
driver:RegisterEvent("ADDON_LOADED")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:RegisterEvent("PLAYER_REGEN_DISABLED")
driver:RegisterEvent("GET_ITEM_INFO_RECEIVED")
driver:RegisterEvent("ITEM_DATA_LOAD_RESULT")
driver:RegisterEvent("SPELLS_CHANGED")
driver:RegisterEvent("UPDATE_MACROS")
driver:RegisterEvent("GROUP_ROSTER_UPDATE")
driver:RegisterEvent("SUPER_TRACKING_CHANGED")
driver:RegisterEvent("QUEST_LOG_UPDATE")
driver:RegisterEvent("QUEST_WATCH_LIST_CHANGED")
local itemLabelRefreshQueued
driver:SetScript("OnEvent", function(_, event, itemID, success)
    if event == "BAG_UPDATE_DELAYED" then
        if initialized and wheel:IsShown() then RefreshSlots() end
        return
    end
    if event == "ITEM_DATA_LOAD_RESULT" then
        if itemNameLoads[itemID] ~= true then return end
        -- Back off on failure (or a result without a name) to prevent a retry loop.
        if success and C_Item.GetItemNameByID(itemID) then
            itemNameLoads[itemID] = nil
        else
            itemNameLoads[itemID] = GetTime() + 5
        end
        if not itemLabelRefreshQueued then
            itemLabelRefreshQueued = true
            C_Timer.After(0, function()
                itemLabelRefreshQueued = nil
                if initialized and wheel:IsShown() then
                    PaintSlotLabels()
                    SetFooter()
                end
            end)
        end
        return
    end
    if event == "PLAYER_LOGIN" or event == "PLAYER_REGEN_ENABLED" or IsLoggedIn() then Initialize() end
    if initialized then RefreshSlots(); RefreshBindings(); SetFooter() end
end)
--@alpha@
-- Keep only state changes so a persisted capture explains silent Share failures.
local lastRoutingState
local function CaptureShareRouting()
    local focus = GamepadMode and GamepadMode.FrameControlsManager
    local manager = GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
    local state = {
        "initialized=" .. tostring(initialized),
        "owner=" .. tostring(owner ~= nil),
        "gamepad=" .. tostring(C_GamePad.IsEnabled()),
        "ui=" .. tostring(InputUtil and InputUtil.IsGamepadUIEnabled()),
        "combat=" .. tostring(InCombatLockdown()),
        "action=" .. tostring(GetBindingAction(SHARE, true)),
        "fallback=" .. tostring(fallbackBound),
        "wheel=" .. tostring(wheel and wheel:IsShown()),
        "focused=" .. tostring(focus and focus.isUIFocused),
        "keyboard=" .. tostring(GetCurrentKeyBoardFocus() ~= nil),
        "core=" .. tostring(manager and manager:IsOnlyCoreBindingSetActive()),
        "cinematic=" .. tostring(InCinematic() or IsInCinematicScene()),
    }
    for _, panel in ipairs(focus and focus.shownFrames or {}) do
        state[#state + 1] = "focus-frame=" .. (panel:GetName() or "anonymous")
    end
    for _, set in ipairs(manager and manager.bindingSetStack or {}) do
        state[#state + 1] = "binding-set=" .. tostring(set.name)
    end
    if owner then
        state[#state + 1] = "armed=" .. tostring(opener and opener:GetAttribute("hold-armed"))
        for panel in pairs(combatBlockers) do
            if panel:IsVisible() then
                state[#state + 1] = "visible-blocker=" .. (panel:GetName() or "anonymous")
            end
        end
        state[#state + 1] = "combat-available=" .. tostring(owner:GetAttribute("combat-available"))
    end
    local mapped = C_GamePad.GetDeviceMappedState()
    for index, pressed in ipairs(mapped and mapped.buttons or {}) do
        if pressed then
            state[#state + 1] = "pressed=" .. tostring(C_GamePad.ButtonIndexToBinding(index - 1))
        end
    end
    table.sort(state)
    local routing = table.concat(state, "; ")
    if routing == lastRoutingState then return end
    lastRoutingState = routing
    if type(ForeverTweaksDiagnostics) ~= "table" then ForeverTweaksDiagnostics = {} end
    local entries = ForeverTweaksDiagnostics.quickMenuRouting or {}
    ForeverTweaksDiagnostics.quickMenuRouting = entries
    entries[#entries + 1] = { elapsed = GetTime(), state = routing }
    if #entries > 20 then table.remove(entries, 1) end
end
--@end-alpha@
local elapsed = 0
driver:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.1 then return end
    elapsed = 0
    if not initialized and IsLoggedIn() then Initialize() end
    RefreshBindings()
    RefreshSlotStatus()
    --@alpha@
    -- Diagnostics must never prevent the normal binding refresh from running.
    pcall(CaptureShareRouting)
    --@end-alpha@
end)
