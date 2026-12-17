-- Upgraded stations retain the base camp effect.
-- Camp object table: https://elitegrindlab.com/warcraft-forever/camping/objects/
-- Camping guide: https://foreverwow.com/professions/camping/
local effects = {}
local function register(profession, description, conflict, ...)
    local effect = { profession = profession, description = description, conflict = conflict }
    for i = 1, select("#", ...) do
        effects[select(i, ...)] = effect
    end
end

register("Fishing", "+8% to all attributes", "Blessing of Kings", "Fish Bowl", "Fishing Rack", "Fishing Hut")
register("Skinning", "+2% critical strike chance for attacks and spells", "Moonkin Aura",
    "Camp Chair", "Field Guide", "Trapper's Workbench")
register("First Aid", "Increases Stamina", "Power Word: Fortitude",
    "First Aid Kit", "Toxin Study", "Plague Doctor's Laboratory")
register("Enchanting", "Increases armor, all attributes and resistances", "Mark of the Wild",
    "Enchanted Lute", "Arcane Forge", "Arcane Salvager")
register("Mining", "Increases melee attack power", "Blessing of Might", "Lodestone", "Rock Garden", "Molten Foundry")
register("Blacksmithing", "Increases Strength", "Strength of Earth Totem", "Sharpening Wheel", "Anvil", "Master Forge")
register("Alchemy", "Restores mana every 5 seconds", "Blessing of Wisdom", "Mana Well", "Alchemy Laboratory", "Fermenter")
register("Herbalism", "Increases Intellect", "Arcane Intellect", "Incense Candle", "Greenhouse", "Seed Hybridizer")
register("Tailoring", "Increases Spirit for the banner's faction", "Divine Spirit",
    "Faction Banner", "Loom", "Spinning Wheel")
register("Leatherworking", "Restores rested XP up to 5% of a level.", nil, "Camp Tent", "Sewing Machine", "Tanning Rack")
register("Cooking", "Provides food that increases Stamina.", nil, "Cookie's Feast")

local function readable(value)
    return not (issecretvalue and issecretvalue(value))
end

local function currentEffect()
    if GameTooltip:IsForbidden() or not GameTooltip:IsVisible() then return end
    local data = GameTooltip:GetPrimaryTooltipData()
    if not readable(data) or not data or not readable(data.type) then return end
    local types = Enum.TooltipDataType
    if data.type ~= types.Object and data.type ~= types.Item and data.type ~= types.Spell then return end
    local title = GameTooltipTextLeft1:GetText()
    if not readable(title) or not title then return end
    return effects[title] or effects[title:gsub("’", "'")]
end

-- Follow the primary tooltip independently, including when its owner changes.
local tip = CreateFrame("GameTooltip", "ForeverTweaksCampBuffTooltip", UIParent, "GameTooltipTemplate")
tip:EnableMouse(false)
local active
local function update(effect)
    if not effect then return end
    local left, bottom, top = GameTooltip:GetLeft(), GameTooltip:GetBottom(), GameTooltip:GetTop()
    if not readable(left) or not readable(bottom) or not readable(top)
        or not left or not bottom or not top then return end
    local scale = GameTooltip:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if effect ~= active or not tip:IsShown() then
        active = effect
        tip:SetOwner(UIParent, "ANCHOR_NONE")
        tip:ClearLines()
        tip:SetText("Camp Buff (" .. effect.profession .. ")", 1, 0.82, 0)
        if effect.conflict then
            tip:AddLine(effect.description .. " for 1 hour.", 1, 1, 1, true)
            tip:AddLine("Does not stack with " .. effect.conflict .. ".", 0.8, 0.8, 0.8, true)
        else
            tip:AddLine(effect.description, 1, 1, 1, true)
        end
        tip:Show()
    end
    tip:SetScale(scale)
    local x = math.max(0, math.min(left, UIParent:GetWidth() / scale - tip:GetWidth()))
    local y = bottom - tip:GetHeight() - 2
    tip:ClearAllPoints()
    tip:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y >= 0 and y or top + 2)
    tip:SetAlpha(GameTooltip:GetEffectiveAlpha())
    return true
end

local watcher = CreateFrame("Frame")
watcher:SetScript("OnUpdate", function()
    if not update(currentEffect()) then
        active = nil
        tip:Hide()
    end
end)
