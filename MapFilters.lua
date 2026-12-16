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
local rowHeight = 28
function addon.RegisterMapFilter(index, text, enabled, toggle)
    local row = CreateFrame("CheckButton", nil, panel)
    -- The dropdown dismisses on outside mouse-down, before release.
    row:RegisterForClicks("LeftButtonDown")
    row:SetHeight(rowHeight)
    local y = -4 - (index - 1) * rowHeight
    row:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, y)
    row:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -4, y)
    local box = row:CreateTexture(nil, "ARTWORK")
    box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    box:SetSize(26, 26)
    box:SetPoint("LEFT", 2, 0)
    local check = row:CreateTexture(nil, "OVERLAY")
    check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check:SetAllPoints(box)
    row:SetCheckedTexture(check)
    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", box, "RIGHT", 2, 0)
    label:SetText(text)
    row:SetScript("OnClick", function(self)
        toggle()
        self:SetChecked(enabled())
    end)
    rows[index] = { button = row, label = label, enabled = enabled }
end

local driver = CreateFrame("Frame")
local elapsed = 0
driver:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 0.1 then return end
    elapsed = 0
    local map = WorldMapFrame
    local dropdown = map and map.WorldMapTrackingOptionsButton
    local menu = dropdown and dropdown.menu
    if not menu or not map:IsShown() or not menu:IsShown() then
        panel:Hide()
        return
    end
    local left, bottom, width, height = menu:GetRect()
    if not left or not bottom or not width or not height then
        panel:Hide()
        return
    end
    for _, row in ipairs(rows) do
        width = math.max(width, row.label:GetStringWidth() + 44)
        row.button:SetChecked(row.enabled())
    end
    local scale = menu:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local panelHeight = #rows * rowHeight + 8
    local y = bottom + height + 4
    if (y + panelHeight) * scale > UIParent:GetHeight() then
        y = bottom - panelHeight - 4
    end
    panel:SetScale(scale)
    panel:SetSize(width, panelHeight)
    panel:SetFrameStrata(menu:GetFrameStrata())
    panel:SetFrameLevel(menu:GetFrameLevel() + 30)
    panel:ClearAllPoints()
    panel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, y)
    panel:Show()
end)
