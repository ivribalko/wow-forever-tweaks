-- Adding a native checkbox triggered a protected call on map close only after the dropdown had opened.
-- Share a single backdrop while keeping all controls outside the native menu.
local _, addon = ...
local panel = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
panel:Hide()
panel:SetClampedToScreen(true)
panel:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
panel:SetBackdropColor(0, 0, 0, 0.95)
panel:SetBackdropBorderColor(1, 0.82, 0)

local rows = {}
local rowHeight = 20
local verticalPadding = 5
local inset = MenuVariants.GetDefaultMenuMixin():GetInset()

-- Supply the native checkbox renderer with addon-owned regions only.
local function CreateState(row, text, checked)
    local state = CreateFrame("Frame", nil, row)
    state:SetAllPoints()
    function state:AttachTexture()
        return self:CreateTexture(nil, "ARTWORK")
    end
    function state:AttachFontString()
        return self:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    end
    MenuVariants.CreateCheckbox(text, state, function() return checked end)
    return state
end

function addon.RegisterMapFilter(index, text, enabled, toggle, tooltipText)
    local row = CreateFrame("Button", nil, panel)
    -- The dropdown dismisses on outside mouse-down, before release.
    row:RegisterForClicks("LeftButtonDown")
    row:SetHeight(rowHeight)
    local checked = CreateState(row, text, true)
    local unchecked = CreateState(row, text, false)
    local function Refresh()
        local selected = enabled()
        checked:SetShown(selected)
        unchecked:SetShown(not selected)
    end
    row:SetScript("OnClick", function()
        toggle()
        Refresh()
    end)
    if tooltipText then
        row:SetScript("OnEnter", function(self)
            GameTooltip:ClearAllPoints()
            GameTooltip:SetPoint("RIGHT", self, "LEFT", -3, 0)
            GameTooltip:SetOwner(self, "ANCHOR_PRESERVE")
            GameTooltip_SetTitle(GameTooltip, text)
            GameTooltip_AddNormalLine(GameTooltip, tooltipText)
            GameTooltip:Show()
        end)
        local function HideTooltip(self)
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end
        row:SetScript("OnLeave", HideTooltip)
        row:SetScript("OnHide", HideTooltip)
    end
    -- The quest filter is absent without QuestieDB. Keep visible rows contiguous.
    table.insert(rows, { order = index, button = row, label = checked.fontString, refresh = Refresh })
    table.sort(rows, function(a, b) return a.order < b.order end)
    for position, entry in ipairs(rows) do
        local y = -verticalPadding - (position - 1) * rowHeight
        entry.button:ClearAllPoints()
        entry.button:SetPoint("TOPLEFT", panel, "TOPLEFT", inset.left, y)
        entry.button:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -inset.right, y)
    end
end

local driver = CreateFrame("Frame")
local elapsed = 0
driver:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    local map = WorldMapFrame
    local dropdown = map and map.WorldMapTrackingOptionsButton
    local menu = dropdown and dropdown.menu
    if not menu or not map:IsVisible() or not menu:IsVisible() then
        if panel:IsShown() then panel:Hide() end
        return
    end
    addon.SyncOverlayAlpha(panel, map, menu)
    if elapsed < 0.1 then return end
    elapsed = 0
    local left, bottom, width, height = menu:GetRect()
    if not left or not bottom or not width or not height then
        panel:Hide()
        return
    end
    local menuWidth = width
    for _, row in ipairs(rows) do
        width = math.max(width, row.label:GetStringWidth() + 30 + inset.left + inset.right)
        row.refresh()
    end
    local scale = menu:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local panelHeight = #rows * rowHeight + 2 * verticalPadding
    local x, y = left, bottom + height + 4
    if (y + panelHeight) * scale > UIParent:GetHeight() then
        -- Grow upward beside the menu when its top is against the screen edge.
        x, y = left + menuWidth + 4, bottom
        if (x + width) * scale > UIParent:GetWidth() then
            x = left - width - 4
        end
    end
    panel:SetScale(scale)
    panel:SetSize(width, panelHeight)
    panel:SetFrameStrata(menu:GetFrameStrata())
    panel:SetFrameLevel(menu:GetFrameLevel() + 30)
    panel:ClearAllPoints()
    panel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    panel:Show()
end)
