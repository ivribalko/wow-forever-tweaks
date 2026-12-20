-- Gear preferences follow individual copies across equipment, bags and bank tabs.
local _, addon = ...
local driver = CreateFrame("Frame")
addon.FavoriteAtlas = C_Texture.GetAtlasInfo("PetJournal-FavoritesIcon")
    and "PetJournal-FavoritesIcon" or "friendslist-favorite"
local markers = {}
local visible = {}

-- Gear uses a unique copy key. Stackable goods keep their item-wide preference.
function addon.IsFavorite(guid, id)
    local favorites = ForeverTweaksFavorites
    return favorites and (favorites[guid] == true or favorites[id] == true)
end

local function RememberSlot(slot)
    local location = ItemLocation:CreateFromEquipmentSlot(slot)
    if not C_Item.DoesItemExist(location) then return end
    local guid = C_Item.GetItemGUID(location)
    if guid and ForeverTweaksFavorites[guid] == nil then
        if ForeverTweaksAutoSell then ForeverTweaksAutoSell[guid] = nil end
        ForeverTweaksFavorites[guid] = true
    end
end

driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
driver:SetScript("OnEvent", function(_, event, slot)
    ForeverTweaksFavorites = ForeverTweaksFavorites or {}
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        if slot >= 1 and slot <= 19 then RememberSlot(slot) end
    else
        for index = 1, 19 do RememberSlot(index) end
    end
end)

local function Mark(button, location, id)
    if not location or not C_Item.DoesItemExist(location) then return end
    local guid = C_Item.GetItemGUID(location)
    local favorite = addon.IsFavorite(guid, id)
    if not favorite and not addon.IsAutoSellMarked(id, guid) then return end
    local icon = button.icon or button.Icon or button
    -- Share one slot overlay so a protected favorite always takes priority.
    local marker = markers[button]
    if not marker then
        marker = button:CreateTexture(nil, "OVERLAY", nil, 7)
        markers[button] = marker
        marker:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, 0)
    end
    local atlas = favorite and addon.FavoriteAtlas or "bags-junkcoin"
    if marker:GetAtlas() ~= atlas then
        marker:SetAtlas(atlas)
        marker:SetDesaturated(not favorite)
    end
    local size = math.min(18, icon:GetWidth() * 0.45)
    marker:SetSize(size, size)
    visible[marker] = true
    marker:Show()
end

local function ScanBag(frame)
    if not frame or not frame:IsVisible() or not frame.Items then return end
    for _, button in pairs(frame.Items) do
        if button:IsVisible() then
            local bag, slot = button:GetBagID(), button:GetID()
            if bag and bag >= 0 and bag <= (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS)
                and slot and slot > 0 then
                local id = C_Container.GetContainerItemID(bag, slot)
                if id then Mark(button, ItemLocation:CreateFromBagAndSlot(bag, slot), id) end
            end
        end
    end
end

local elapsed = 0
driver:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.1 then return end
    elapsed = 0
    wipe(visible)
    if UIParent:IsVisible() and ForeverTweaksFavorites then
        if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsVisible() then
            ScanBag(ContainerFrameCombinedBags)
        elseif ContainerFrameContainer and ContainerFrameContainer.ContainerFrames then
            for _, frame in ipairs(ContainerFrameContainer.ContainerFrames) do ScanBag(frame) end
        end
        local panel = BankFrame and BankFrame.BankPanel
        if panel and panel:IsVisible() and panel.EnumerateValidItems then
            for button in panel:EnumerateValidItems() do
                if button:IsVisible() and button.itemInfo then Mark(button, button:GetItemLocation(), button.itemInfo.itemID) end
            end
        end
    end
    for _, marker in pairs(markers) do
        if not visible[marker] then marker:Hide() end
    end
end)
