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

-- Adding rows through the native More menu left controller focus in the bags and broke menu activation.
-- Keep the secure controls under one addon-owned backdrop, outside the native menu.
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

local rowHeight = 20
local verticalPadding = 5

function addon.LayoutInventoryActions(menu, spellRow, autoSell)
    if not menu or not (spellRow or autoSell) then
        panel:Hide()
        return
    end
    local left, bottom, width, height = menu:GetRect()
    if not height then panel:Hide(); return end
    local scale = menu:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local panelHeight = 2 * verticalPadding + rowHeight * (spellRow and autoSell and 2 or 1)
    local panelWidth = math.max(width, spellRow and spellRow.minWidth or 0,
        autoSell and autoSell.minWidth or 0)
    local right = left + width + 4
    local y = bottom + height + 4
    local below = false
    if (right + panelWidth) * scale <= UIParent:GetWidth() then
        left = right
        y = bottom + height - panelHeight
    elseif (y + panelHeight) * scale > UIParent:GetHeight() then
        below = true
        y = bottom - panelHeight - 4
    end
    panel:SetScale(scale)
    panel:SetSize(panelWidth, panelHeight)
    panel:ClearAllPoints()
    panel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, y)
    panel:SetFrameLevel(math.max(10000, menu:GetFrameLevel() + 30))

    local function Place(row, offset)
        row:SetHeight(rowHeight)
        offset = verticalPadding + offset
        row:ClearAllPoints()
        row:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 4, offset)
        row:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -4, offset)
    end
    if spellRow then Place(spellRow, below and autoSell and rowHeight or 0) end
    if autoSell then Place(autoSell, not below and spellRow and rowHeight or 0) end
    panel:Show()
end
