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
