-- Gear preferences follow individual copies across equipment, bags and bank tabs.
local _, addon = ...
local driver = CreateFrame("Frame")
addon.FavoriteAtlas = C_Texture.GetAtlasInfo("PetJournal-FavoritesIcon")
    and "PetJournal-FavoritesIcon" or "friendslist-favorite"
local stars = {}
local visible = {}

function addon.IsFavorite(guid)
    return guid and ForeverTweaksFavorites and ForeverTweaksFavorites[guid] == true
end

function addon.ToggleFavorite(guid)
    ForeverTweaksFavorites = ForeverTweaksFavorites or {}
    ForeverTweaksFavorites[guid] = not addon.IsFavorite(guid)
end

local function RememberSlot(slot)
    local location = ItemLocation:CreateFromEquipmentSlot(slot)
    if not C_Item.DoesItemExist(location) then return end
    local guid = C_Item.GetItemGUID(location)
    if guid and ForeverTweaksFavorites[guid] == nil then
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

local function Mark(button, location)
    if not location or not C_Item.DoesItemExist(location)
        or not addon.IsFavorite(C_Item.GetItemGUID(location)) then return end
    local icon = button.icon or button.Icon or button
    -- Use the slot's own draw order, clipping and opacity, including under menus.
    local star = stars[button]
    if not star then
        star = button:CreateTexture(nil, "OVERLAY")
        stars[button] = star
        star:SetAtlas(addon.FavoriteAtlas)
        star:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, 0)
    end
    local size = math.min(18, icon:GetWidth() * 0.45)
    star:SetSize(size, size)
    visible[star] = true
    star:Show()
end

local function ScanBag(frame)
    if not frame or not frame:IsVisible() or not frame.Items then return end
    for _, button in pairs(frame.Items) do
        if button:IsVisible() then
            local bag, slot = button:GetBagID(), button:GetID()
            if bag and bag >= 0 and bag <= (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS)
                and slot and slot > 0 and C_Container.GetContainerItemID(bag, slot) then
                Mark(button, ItemLocation:CreateFromBagAndSlot(bag, slot))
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
                if button:IsVisible() and button.itemInfo then Mark(button, button:GetItemLocation()) end
            end
        end
    end
    for _, star in pairs(stars) do
        if not visible[star] then star:Hide() end
    end
end)
