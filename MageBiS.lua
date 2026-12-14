-- Independent mage labels for native item icons and tooltips.
if select(2, UnitClass("player")) ~= "MAGE" then return end

-- Cross-spec PvE shortlist. See AGENTS.md for the guides and inclusion criteria.
-- Match base item IDs so enchants and localized names don't affect the label.
local picks = {
    [22267] = true, -- Spellweaver's Turban
    [22403] = true, -- Nacreous Shell Necklace
    [19426] = true, -- Orb of the Darkmoon
    [19050] = true, -- Mantle of the Timbermaw
    [15421] = true, -- Shroud of the Exile
    [14152] = true, -- Robe of the Archmage
    [21183] = true, -- Earthpower Vest
    [254069] = true, -- Nethershine Cuffs
    [254065] = true, -- Netherflame Cuffs
    [254063] = true, -- Netherfroth Cuffs
    [18497] = true, -- Sublime Wristguards
    [273905] = true, -- Manaflare Gloves
    [14146] = true, -- Gloves of Spell Mastery
    [22066] = true, -- Sorcerer's Gloves
    [18408] = true, -- Inferno Gloves
    [18405] = true, -- Belt of the Archmage
    [23126] = true, -- Waistband of Balzaphon
    [22062] = true, -- Sorcerer's Belt
    [13170] = true, -- Skyshroud Leggings
    [226933] = true, -- Sorcerer's Leggings
    [273907] = true, -- Manaflare Boots
    [22064] = true, -- Sorcerer's Boots
    [22339] = true, -- Rune Band of Wizardry
    [22433] = true, -- Don Mauricio's Band of Domination
    [21182] = true, -- Band of Earthen Might
    [18314] = true, -- Ring of Demonic Guile
    [272406] = true, -- Channeler's Ring (WoW Forever Progress, Endgame Tools)
    [18468] = true, -- Royal Seal of Eldre'Thalas
    [270276] = true, -- Cleansed Vilebranch Icon
    [20036] = true, -- Fire Ruby
    [13213] = true, -- Smolderweb's Eye
    [12930] = true, -- Briarwood Reed
    [22268] = true, -- Draconic Infused Emblem (Wowhead Arcane)
    [22383] = true, -- Sageblade
    [23124] = true, -- Staff of Balzaphon
    [22266] = true, -- Flarethorn
    [18316] = true, -- Obsidian Bauble
    [22253] = true, -- Tome of the Lost
    [279246] = true, -- Torch of Light
    [22408] = true, -- Ritssyn's Wand of Bad Mojo

    -- Wowhead Forever mage gear tables and situational recommendations.
    [13964] = true, -- Witchblade
    [16689] = true, -- Magister's Mantle
    [17045] = true, -- Blood of the Martyr
    [17067] = true, -- Ancient Cornerstone Grimoire
    [17732] = true, -- Rotgrip Mantle
    [18307] = true, -- Riptide Shoes
    [18353] = true, -- Stoneflower Staff
    [19101] = true, -- Whiteout Staff
    [19812] = true, -- Rune of the Dawn
    [219345] = true, -- Infernal Lasso
    [269741] = true, -- Scented Runewood Brooch
    [270127] = true, -- Incanter's Pantaloons
    [271928] = true, -- Clever Expeditionary's Spellblade
    [274615] = true, -- Heart of the Primeval
    [276632] = true, -- Wit's Edge
    [278210] = true, -- Moonwake Bands
    [278226] = true, -- Wand of Forgotten Wails
    [278304] = true, -- Prism of Duality
    [278389] = true, -- Wildweave Pants
    [278395] = true, -- Band of the Bound Wyrm
    [278495] = true, -- King's Covenant
    [278539] = true, -- Astral Veil
    [279047] = true, -- Black Court Bindings
    [279833] = true, -- Courier's Clasp
    [280023] = true, -- Nanaya's Control Spire
    [280025] = true, -- Leggings of Curation
    [280057] = true, -- Robes of Dark Summons
    [280072] = true, -- Cowl of Dark Ambition
    [280082] = true, -- Staff of Sorrow
    [280450] = true, -- Manaflare Robes
    [280451] = true, -- Manaflare Gloves
    [280452] = true, -- Manaflare Boots
    [280454] = true, -- Manaflare Mantle
    [280455] = true, -- Manaflare Crown
    [287018] = true, -- Compound Gloves
    [287034] = true, -- Grove Subjugator's Blade
    [287036] = true, -- Satyr's Touch

    -- WoW Forever Progress pre-raid sets and alternatives.
    [944] = true, -- Elemental Mage Staff
    [3075] = true, -- Eye of Flame
    [11623] = true, -- Spritecaster Cape
    [11662] = true, -- Ban'thok Sash
    [11748] = true, -- Pyric Caduceus
    [11822] = true, -- Omnicast Boots
    [11904] = true, -- Spirit of Aquementas
    [11924] = true, -- Robes of the Royal Crown
    [11962] = true, -- Manacle Cuffs
    [12103] = true, -- Star of Mystaria
    [12543] = true, -- Songstone of Ironforge
    [12929] = true, -- Emberfury Talisman
    [13001] = true, -- Maiden's Circle
    [13185] = true, -- Sunderseer Mantle
    [13253] = true, -- Hands of Power
    [13314] = true, -- Alanna's Embrace
    [13345] = true, -- Seal of Rivendare
    [13374] = true, -- Soulstealer Mantle
    [13937] = true, -- Headmaster's Charge
    [13938] = true, -- Bonecreeper Stylus
    [13968] = true, -- Eye of the Beast
    [14340] = true, -- Freezing Lich Robes
    [16682] = true, -- Magister's Boots
    [16683] = true, -- Magister's Bindings
    [16684] = true, -- Magister's Gloves
    [16685] = true, -- Magister's Belt
    [16686] = true, -- Magister's Crown
    [16687] = true, -- Magister's Leggings
    [16688] = true, -- Magister's Robes
    [18102] = true, -- Dragonrider Boots
    [18385] = true, -- Robe of Everlasting Night
    [18534] = true, -- Rod of the Ogre Magi
    [18681] = true, -- Burial Shawl
    [18720] = true, -- Shroud of the Nathrezim
    [18727] = true, -- Crimson Felt Hat
    [18761] = true, -- Oblivion's Touch
    [19059] = true, -- Argent Shoulders
    [19094] = true, -- Stormpike Cloth Girdle
    [19108] = true, -- Wand of Biting Cold
    [19310] = true, -- Tome of the Ice Lord
    [19311] = true, -- Tome of Fiery Arcana
    [19315] = true, -- Therazane's Touch
    [19595] = true, -- Dryad's Wrist Bindings
    [20037] = true, -- Arcane Crystal Pendant
    [20070] = true, -- Sageclaw
    [20220] = true, -- Ironbark Staff
    [22069] = true, -- Sorcerer's Robes
    [22149] = true, -- Beads of Ogre Mojo
    [22231] = true, -- Kayser's Boots of Precision
    [22311] = true, -- Ironweave Boots
    [22329] = true, -- Scepter of Interminable Focus
    [22335] = true, -- Lord Valthalak's Staff of Command
    [22412] = true, -- Thuzadin Mantle
    [22752] = true, -- Sentinel's Silk Leggings
    [221344] = true, -- Personal Spellbook
    [226929] = true, -- Sorcerer's Bindings
    [226930] = true, -- Sorcerer's Gauntlets
    [226931] = true, -- Sorcerer's Sandals
    [226934] = true, -- Sorcerer's Belt
    [226935] = true, -- Sorcerer's Crown
    [226936] = true, -- Sorcerer's Mantle
    [249385] = true, -- Brilliant Wand
    [254123] = true, -- Runecloth Cuffs
    [254129] = true, -- Ghostweave Boots
    [260205] = true, -- Highborne Research Tablet
    [270099] = true, -- Magister Cowl
    [270225] = true, -- Jewel of the Guard Captain
    [272393] = true, -- Magician's Cord
    [272407] = true, -- Blessed Band of Light
    [272411] = true, -- Arcanoweave Cloak
    [272438] = true, -- Weakness Analyzer
    [275738] = true, -- Jereman's Bauble
    [275837] = true, -- Felflick's Fire Flicker

    -- The Forever Era additional alternatives.
    [11782] = true, -- Boreal Mantle
    [11832] = true, -- Burst of Knowledge
    [12113] = true, -- Sunborne Cape
    [12604] = true, -- Starfire Tiara
    [12968] = true, -- Frostweaver Cape
    [13369] = true, -- Fire Striders
    [13956] = true, -- Clutch of Andros
    [18327] = true, -- Whipvine Cord
    [18350] = true, -- Amplifying Cloak
    [18386] = true, -- Padre's Trousers
    [18536] = true, -- Milli's Lexicon
    [18743] = true, -- Gracious Cape
    [249469] = true, -- Frozen Heart of the Mountain
}

local slots = {
    "Head", "Neck", "Shoulder", "Shirt", "Chest", "Waist", "Legs", "Feet",
    "Wrist", "Hands", "Finger0", "Finger1", "Trinket0", "Trinket1",
    "Back", "MainHand", "SecondaryHand", "Ranged",
}

local markers = {}
local used = 0

-- Independent labels need to respect the scroll viewport of recycled rows.
local function InViewport(button, icon, scale)
    local parent = button:GetParent()
    while parent and parent ~= UIParent do
        if parent:DoesClipChildren() or parent:IsObjectType("ScrollFrame") then
            local top, bottom = parent:GetTop(), parent:GetBottom()
            local parentScale = parent:GetEffectiveScale()
            if not top or not bottom or icon:GetBottom() * scale < bottom * parentScale
                or icon:GetTop() * scale > top * parentScale then return false end
        end
        parent = parent:GetParent()
    end
    return true
end

local function Mark(button, icon, tooltip)
    local region = icon or button
    if not region:IsVisible() then return end
    local left, bottom = region:GetLeft(), region:GetBottom()
    if not left or not bottom then return end
    local scale = region:GetEffectiveScale()
    if icon and not InViewport(button, icon, scale) then return end
    used = used + 1
    local marker = markers[used]
    if not marker then
        marker = CreateFrame("Frame")
        marker:EnableMouse(false)
        marker:SetSize(24, 12)
        local text = marker:CreateFontString(nil, "OVERLAY")
        text:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
        text:SetShadowOffset(2, 2)
        text:SetShadowColor(0, 0, 0, 1)
        text:SetPoint("BOTTOMLEFT")
        text:SetText("BiS")
        markers[used] = marker
    end

    -- Copy geometry without attaching children or callbacks to pooled buttons.
    local bound = button.ItemBoundType
    local y = bound and bound:IsVisible() and 13 or 2
    -- Place a tooltip's own badge outside its text, even at the screen edge.
    if tooltip then
        local top = region:GetTop()
        y = top * scale + 14 * scale <= UIParent:GetTop() * UIParent:GetEffectiveScale()
            and top - bottom + 1 or -13
    end
    marker:SetFrameStrata(tooltip and "TOOLTIP" or "FULLSCREEN_DIALOG")
    marker:SetFrameLevel(button:GetFrameLevel() + 10)
    marker:SetScale(scale)
    marker:ClearAllPoints()
    marker:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left + 2, bottom + y)
    marker:SetAlpha(button:GetEffectiveAlpha())
    marker:Show()
end

local function ScanBag(frame)
    -- The native iterator can populate the protected bag frame's size cache.
    if not frame or not frame:IsVisible() or not frame.Items then return end
    for _, button in pairs(frame.Items) do
        local bag, slot = button and button:GetBagID(), button and button:GetID()
        if bag and bag >= 0 and bag <= (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS)
            and slot and slot > 0 and button:IsVisible() then
            local id = C_Container.GetContainerItemID(bag, slot)
            if picks[id] then Mark(button) end
        end
    end
end

local function Visible(frame)
    return frame and frame:IsVisible()
end

local function MarkLink(button, link, icon)
    if (issecretvalue and issecretvalue(link)) or type(link) ~= "string" then return end
    local id = tonumber(link:match("item:(%d+)"))
    if picks[id] then Mark(button, icon) end
end

local function ScanRewards()
    local rewards = QuestInfoFrame and QuestInfoFrame.rewardsFrame
    if not Visible(rewards) or not rewards.RewardButtons then return end
    local getLink = QuestInfoFrame.questLog and GetQuestLogItemLink or GetQuestItemLink
    for _, button in ipairs(rewards.RewardButtons) do
        if Visible(button) and button.objectType == "item" and button.Icon
            and (button.type == "choice" or button.type == "reward") then
            MarkLink(button, getLink(button.type, button:GetID()), button.Icon)
        end
    end
end

local function ScanRoll(frame)
    if Visible(frame) and frame.rollID and frame.IconFrame then
        MarkLink(frame.IconFrame, GetLootRollItemLink(frame.rollID), frame.IconFrame.Icon)
    end
end

local function ScanLootRow(row)
    if not row.Item or not row.GetSlotIndex then return end
    local slot = row:GetSlotIndex()
    if slot and GetLootSlotType(slot) == Enum.LootSlotType.Item then
        MarkLink(row.Item, GetLootSlotLink(slot), row.Item.icon)
    end
end

local function ScanLoot()
    for i = 1, 4 do ScanRoll(_G["GroupLootFrame" .. i]) end
    if Visible(GamepadGroupLootRollFrame) and GamepadGroupLootRollFrame.ScrollBox then
        GamepadGroupLootRollFrame.ScrollBox:ForEachFrame(ScanRoll)
    end
    if Visible(LootFrame) and LootFrame.ScrollBox then
        LootFrame.ScrollBox:ForEachFrame(ScanLootRow)
    end
end

local function ScanBank()
    local panel = BankFrame and BankFrame.BankPanel
    if not Visible(panel) or not panel.EnumerateValidItems then return end
    for button in panel:EnumerateValidItems() do
        if Visible(button) and button.itemInfo and picks[button.itemInfo.itemID] then
            Mark(button, button.icon)
        end
    end
end

local function ScanMerchant()
    if not Visible(MerchantFrame) then return end
    local buying = MerchantFrame.selectedTab == 1
    local getLink = buying and GetMerchantItemLink or GetBuybackItemLink
    for i = 1, buying and MERCHANT_ITEMS_PER_PAGE or BUYBACK_ITEMS_PER_PAGE do
        local button = _G["MerchantItem" .. i .. "ItemButton"]
        if Visible(button) then MarkLink(button, getLink(button:GetID())) end
    end
    local last = MerchantBuyBackItem and MerchantBuyBackItem.ItemButton
    if buying and Visible(last) and GetNumBuybackItems() > 0 then
        MarkLink(last, GetBuybackItemLink(GetNumBuybackItems()))
    end
end

local function ScanTransfers()
    if Visible(TradeFrame) then
        for i = 1, MAX_TRADE_ITEMS do
            local player = _G["TradePlayerItem" .. i .. "ItemButton"]
            local other = _G["TradeRecipientItem" .. i .. "ItemButton"]
            if Visible(player) then MarkLink(player, GetTradePlayerItemLink(i)) end
            if Visible(other) then MarkLink(other, GetTradeTargetItemLink(i)) end
        end
    end
    if Visible(OpenMailFrame) and InboxFrame.openMailID then
        for i, button in ipairs(OpenMailFrame.OpenMailAttachments) do
            if Visible(button) then
                local _, id, _, _, _, _, currency = GetInboxItem(InboxFrame.openMailID, i)
                if not currency and picks[id] then Mark(button) end
            end
        end
    end
    if Visible(SendMailFrame) then
        for i, button in ipairs(SendMailFrame.SendMailAttachments) do
            if Visible(button) and picks[select(2, GetSendMailItem(i))] then Mark(button) end
        end
    end
end

-- Catch item links, comparisons and other panels without editing tooltip lines.
local tooltips = setmetatable({}, { __mode = "k" })
TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
    if tooltip:IsForbidden() or not tooltip.GetPrimaryTooltipData then return end
    if tooltip:GetPrimaryTooltipData() ~= data or (issecretvalue and issecretvalue(data.id)) then return end
    if picks[data.id] then tooltips[tooltip] = data end
end)

local function ScanTooltips()
    for tooltip, data in pairs(tooltips) do
        if tooltip:IsForbidden() or not Visible(tooltip) or tooltip:GetPrimaryTooltipData() ~= data then
            tooltips[tooltip] = nil
        else
            Mark(tooltip, nil, true)
        end
    end
end

local observer = CreateFrame("Frame")
local elapsed = 0
observer:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.05 then return end
    elapsed = 0
    local previous = used
    used = 0
    if UIParent:IsVisible() then
        ScanRewards()
        ScanLoot()
        ScanBank()
        ScanMerchant()
        ScanTransfers()
        ScanTooltips()
        if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsVisible() then
            ScanBag(ContainerFrameCombinedBags)
        elseif ContainerFrameContainer and ContainerFrameContainer.ContainerFrames then
            for _, frame in ipairs(ContainerFrameContainer.ContainerFrames) do
                ScanBag(frame)
            end
        end
        if CharacterFrame and CharacterFrame:IsVisible() then
            for _, name in ipairs(slots) do
                local button = _G["Character" .. name .. "Slot"]
                if button and button:IsVisible() then
                    local id = GetInventoryItemID("player", button:GetID())
                    if picks[id] then Mark(button) end
                end
            end
        end
    end
    for i = used + 1, previous do markers[i]:Hide() end
end)
