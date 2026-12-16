-- Read-only helpers for independent inventory More controls.
local _, addon = ...

local function IsInventoryButton(button)
    if not button or not button.GetBagID or not button.GetID then return false end
    local parent = button:GetParent()
    while parent do
        if parent == ContainerFrameCombinedBags then return true end
        parent = parent:GetParent()
    end
    return false
end

local function GetInventoryMenu()
    if not Menu or not ContainerFrameCombinedBags or not ContainerFrameCombinedBags:IsShown() then return end
    local menu = Menu.GetManager():GetOpenMenu()
    if not menu or not menu:IsShown() or not IsInventoryButton(menu:GetOwnerRegion()) then return end
    for _, tag in ipairs(Menu.GetOpenMenuTags()) do
        if tag == "MORE_CONTEXT_ACTIONS" then return menu end
    end
end

local function ItemGUID(bag, slot)
    return C_Item.GetItemGUID(ItemLocation:CreateFromBagAndSlot(bag, slot))
end

local function MenuHasFocus(menu)
    if not menu or GetCurrentKeyBoardFocus() then return false end
    -- Menu footer bindings are not guaranteed to be the top binding set.
    -- The native focus manager identifies which panel actually owns input.
    local manager = GamepadMode and GamepadMode.FrameControlsManager
    return manager and manager.isUIFocused and manager.focusedFrame == menu
        and GetInventoryMenu() == menu
end

addon.GetInventoryMenu = GetInventoryMenu
addon.InventoryMenuHasFocus = MenuHasFocus
addon.InventoryItemGUID = ItemGUID
addon.IsInventoryButton = IsInventoryButton

-- Keep both secure controls under one addon-owned backdrop, outside the native menu.
local panel = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate,BackdropTemplate")
panel:Hide()
panel:SetClampedToScreen(true)
panel:SetFrameStrata("TOOLTIP")
panel:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
panel:SetBackdropColor(0, 0, 0, 0.95)
panel:SetBackdropBorderColor(1, 0.82, 0)
panel:SetAttribute("_onstate-combat", [[if newstate == "combat" then self:Hide() end]])
RegisterStateDriver(panel, "combat", "[combat] combat; peace")
addon.InventoryActionPanel = panel

function addon.LayoutInventoryActions(menu, disenchant, autoSell)
    if not menu or not (disenchant or autoSell) then
        panel:Hide()
        return
    end
    local left, bottom, width, height = menu:GetRect()
    if not height then panel:Hide(); return end
    local scale = menu:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local panelHeight = disenchant and autoSell and 64 or 36
    local extra = ForeverTweaksComprehend and ForeverTweaksComprehend:IsShown() and 36 or 0
    local y = (bottom + height) * scale + 4 + extra
    local below = y + panelHeight > UIParent:GetHeight()
    if below then y = bottom * scale - panelHeight - 4 end
    panel:SetSize(math.max(width * scale, disenchant and disenchant.minWidth or 0,
        autoSell and autoSell.minWidth or 0), panelHeight)
    panel:ClearAllPoints()
    panel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, y)
    panel:SetFrameLevel(math.max(10000, menu:GetFrameLevel() + 30))

    local function Place(row, offset)
        row:ClearAllPoints()
        row:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 4, offset)
        row:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -4, offset)
    end
    if disenchant then Place(disenchant, below and autoSell and 32 or 4) end
    if autoSell then Place(autoSell, not below and disenchant and 32 or 4) end
    panel:Show()
end
