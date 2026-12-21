-- Gear preferences follow individual copies across equipment, bags and bank tabs.
local _, addon = ...
local driver = CreateFrame("Frame")
addon.FavoriteAtlas = C_Texture.GetAtlasInfo("PetJournal-FavoritesIcon")
    and "PetJournal-FavoritesIcon" or "friendslist-favorite"
local markers = {}
local vendorShades = {}
local visible = {}
local blocked = {}

local function RejectSale(button, mouseButton)
    if mouseButton ~= "RightButton" or not blocked[button] or not MerchantFrame:IsVisible() then return end
    local bag, slot = button:GetBagID(), button:GetID()
    local id = C_Container.GetContainerItemID(bag, slot)
    if id and addon.IsFavorite(addon.InventoryItemGUID(bag, slot), id) then
        UIErrorsFrame:AddMessage("Cannot sell a favorite item.", 1, 0.1, 0.1)
    end
end

-- Controller Sell simulates right-click. Suppress the native click before it
-- can open a refund dialog, retaining the bag template's left-click handling.
local function SetSaleBlocked(button, block)
    if block == (blocked[button] == true) then return end
    if InCombatLockdown() and button:IsProtected() then return end
    if block then
        button:RegisterForClicks("LeftButtonUp")
        blocked[button] = true
    else
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        blocked[button] = nil
    end
end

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

driver:RegisterEvent("MERCHANT_CLOSED")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
driver:SetScript("OnEvent", function(_, event, slot)
    if event == "MERCHANT_CLOSED" then
        for button in pairs(blocked) do SetSaleBlocked(button, false) end
        return
    end
    ForeverTweaksFavorites = ForeverTweaksFavorites or {}
    if event == "PLAYER_EQUIPMENT_CHANGED" then
        if slot >= 1 and slot <= 19 then RememberSlot(slot) end
    else
        for index = 1, 19 do RememberSlot(index) end
    end
end)

local function Mark(button, location, id, atVendor)
    if not location or not C_Item.DoesItemExist(location) then return end
    local guid = C_Item.GetItemGUID(location)
    local favorite = addon.IsFavorite(guid, id)
    if not favorite and not addon.IsAutoSellMarked(id, guid) then return end
    local icon = button.icon or button.Icon or button
    -- Native locks desaturate the icon. Shade it separately so the star stays
    -- bright and clearing the shade preserves native search and lock effects.
    if favorite and atVendor then
        local shade = vendorShades[button]
        if not shade then
            shade = button:CreateTexture(nil, "ARTWORK", nil, 7)
            shade:SetAllPoints(icon)
            shade:SetColorTexture(0, 0, 0, 0.6)
            vendorShades[button] = shade
            button:HookScript("OnMouseDown", RejectSale)
        end
        SetSaleBlocked(button, true)
        visible[shade] = true
        shade:Show()
    end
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

local function MarkAuctionItem(button, info, location)
    if not button or not button:IsVisible() or not info or not info.itemID or not location then return end
    -- Auctionator can reuse a button while its bag cache is catching up.
    if C_Item.DoesItemExist(location) and C_Item.GetItemID(location) == info.itemID then
        Mark(button, location, info.itemID)
    end
end

local function ScanSelling()
    local selling = AuctionatorSellingFrame
    if not selling or not selling:IsVisible() then return end
    local view = selling.BagListing and selling.BagListing.View
    if view and view.itemMap then
        for _, group in pairs(view.itemMap) do
            for _, button in pairs(group) do
                local info = button.itemInfo
                -- Match the first copy Auctionator chooses for a grouped listing.
                MarkAuctionItem(button, info, info and info.locations and info.locations[1])
            end
        end
    end
    local sale = selling.SaleItemFrame
    if sale and sale.itemInfo then
        MarkAuctionItem(sale.Icon, sale.itemInfo, sale.itemInfo.location)
    end
end

local function ScanBag(frame)
    if not frame or not frame:IsVisible() or not frame.Items then return end
    local atVendor = MerchantFrame and MerchantFrame:IsVisible()
    for _, button in pairs(frame.Items) do
        if button:IsVisible() then
            local bag, slot = button:GetBagID(), button:GetID()
            if bag and bag >= 0 and bag <= (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS)
                and slot and slot > 0 then
                local id = C_Container.GetContainerItemID(bag, slot)
                if id then Mark(button, ItemLocation:CreateFromBagAndSlot(bag, slot), id, atVendor) end
            end
        end
    end
end

function addon.RefreshInventoryMarks()
    wipe(visible)
    if UIParent:IsVisible() and ForeverTweaksFavorites then
        ScanSelling()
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
    for button, shade in pairs(vendorShades) do
        if not visible[shade] then
            SetSaleBlocked(button, false)
            shade:Hide()
        end
    end
    for _, marker in pairs(markers) do
        if not visible[marker] then marker:Hide() end
    end
end

local elapsed = 0
driver:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.1 then return end
    elapsed = 0
    addon.RefreshInventoryMarks()
end)
