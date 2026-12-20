-- Route auction shortcuts only while the auction house owns input.
local _, addon = ...
local owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
owner:SetAttribute("_onstate-combat", [[
    if newstate == "combat" then self:ClearBindings() end
]])
RegisterStateDriver(owner, "combat", "[combat] combat; peace")

local function AuctionActive()
    if not AuctionHouseFrame or not AuctionHouseFrame:IsVisible()
        or InCombatLockdown() or not C_GamePad.IsEnabled()
        or GetCursorInfo() then return false end

    if StaticPopup_IsAnyDialogShown() then
        local names = Auctionator and Auctionator.Constants and Auctionator.Constants.DialogNames
        if names and AuctionatorSellingFrame and AuctionatorSellingFrame:IsVisible() and not GetCurrentKeyBoardFocus() then
            local dialog = StaticPopup_FindVisible(names.SellingConfirmPost)
            if dialog then return false, dialog:GetButton1(), dialog:GetButton2() end
            -- The three-button warning puts Skip between Accept and Cancel.
            dialog = StaticPopup_FindVisible(names.SellingConfirmPostSkip)
            if dialog then return false, dialog:GetButton1(), dialog:GetButton(3) end
        end
        return false
    end
    if GamepadSharedUtility and GamepadSharedUtility.IsSuspendFooterShown() then return false end

    -- Shopping can focus its search box automatically. Keep shoulders available there.
    local focus = GetCurrentKeyBoardFocus()
    while focus and focus ~= AuctionHouseFrame do
        focus = focus:GetParent()
        if not focus then return false end
    end
    local i = 1
    while _G["AuctionatorDialog" .. i] do
        if _G["AuctionatorDialog" .. i]:IsVisible() then return false end
        i = i + 1
    end
    return true
end

local function ChangeTab(step)
    local tabs, current = {}
    local function Append(buttons, selected)
        for index, tab in ipairs(buttons) do
            if tab:IsVisible() then
                tabs[#tabs + 1] = tab
                if index == selected or (tab.frameRef and tab.frameRef:IsVisible()) then
                    current = #tabs
                end
            end
        end
    end
    -- Auctionator leaves the last Blizzard tab index in place when its own tab opens.
    Append(AuctionHouseFrame.Tabs, PanelTemplates_GetSelectedTab(AuctionHouseFrame))
    if AuctionatorAHTabsContainer then Append(AuctionatorAHTabsContainer.Tabs) end
    if not current then return end
    for offset = 1, #tabs - 1 do
        local tab = tabs[(current - 1 + step * offset) % #tabs + 1]
        if tab:IsEnabled() then
            tab:Click()
            return
        end
    end
end

local function Selling()
    return not GetCurrentKeyBoardFocus() and AuctionatorSellingFrame and AuctionatorSellingFrame:IsVisible()
end

local function BagView()
    local listing = AuctionatorSellingFrame and AuctionatorSellingFrame.BagListing
    return listing and listing.View
end

local function FindItem(view, key)
    local group = key and view.itemMap and view.itemMap[key.keyName]
    return group and group[key.sortKey]
end

-- Use the native Smart Navigation artwork without registering pooled auction buttons.
local cursor, tooltipsHidden

local function UpdateItemTooltip(item)
    local link = item and item.itemInfo and item.itemInfo.itemLink
    local owned = GameTooltip:IsOwned(cursor)
    if tooltipsHidden or not link then
        if owned then GameTooltip:Hide() end
        cursor.tooltipLink = nil
        return
    end

    -- Leave mouse tooltips alone and resume when the shared tooltip is free.
    if GameTooltip:IsShown() and (not owned or cursor.tooltipLink == link) then return end
    GameTooltip:SetOwner(cursor, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink(link)
    GameTooltip:Show()
    cursor.tooltipLink = link
end

local searchDelay = 0.25
local preview, pending

local function UpdateCursor(view)
    local item = view and FindItem(view, preview and preview.key or view.selected)
    local box = view and view.ScrollBox
    local y = item and item:IsVisible() and select(2, item:GetCenter())
    if not y or not box or not box:GetTop() or y > box:GetTop() or y < box:GetBottom() then
        if cursor then
            UpdateItemTooltip(nil)
            cursor:Hide()
        end
        return
    end
    if not cursor then
        cursor = CreateFrame("Frame", nil, UIParent)
        cursor:SetFrameStrata("TOOLTIP")
        cursor:EnableMouse(false)
        local icon = cursor:CreateTexture(nil, "ARTWORK")
        icon:SetAtlas("gamepad-largecursor-white", true)
        icon:SetScale(0.8)
        icon:SetVertexColor(GAMEPAD_SMARTNAV_CURSOR_COLOR:GetRGBA())
        icon:SetPoint("RIGHT", cursor, "LEFT", 3, 0)
    end
    if cursor.item ~= item then
        cursor:ClearAllPoints()
        cursor:SetAllPoints(item)
        cursor.tooltipLink = nil
        cursor.item = item
    end
    addon.SyncOverlayAlpha(cursor, AuctionHouseFrame, item)
    cursor:Show()
    UpdateItemTooltip(item)
end

local function MoveItem(key)
    local view = BagView()
    if not view or not view.groups then return end

    -- Rebuild rows on each press because Auctionator recycles buttons after a sale.
    local current = FindItem(view, preview and preview.key or view.selected)
    local rows, row, column = {}
    local offsets = {}
    for _, group in ipairs(view.groups) do
        if not group.collapsed then
            local lastOffset
            for _, button in ipairs(group.buttons) do
                if button:IsShown() and button.itemInfo then
                    if not lastOffset or lastOffset ~= button.yOffset then
                        rows[#rows + 1] = {}
                        lastOffset = button.yOffset
                        offsets[#rows] = math.abs(group.yOffset + lastOffset)
                    end
                    local items = rows[#rows]
                    items[#items + 1] = button
                    if button == current then row, column = #rows, #items end
                end
            end
        end
    end
    if #rows == 0 then return end
    if not row then
        row, column = 1, 1
    elseif key == "PADDUP" or key == "PADDDOWN" then
        row = row + (key == "PADDUP" and -1 or 1)
        if not rows[row] then return end
        column = math.min(column, #rows[row])
    elseif key == "PADDLEFT" then
        column = column - 1
        if column == 0 and row > 1 then
            row = row - 1
            column = #rows[row]
        end
    else
        column = column + 1
        if column > #rows[row] then row, column = row + 1, 1 end
    end
    local item = rows[row] and rows[row][column]
    if not item then return end

    -- Preview by stable key while the grid recycles buttons. Only a click starts a search.
    pending = nil
    preview = { key = item.key, due = GetTime() + searchDelay }
    local box = view.ScrollBox
    local top = box:GetDerivedScrollOffset()
    local bottom = offsets[row] + item:GetHeight()
    if offsets[row] < top then
        box:ScrollToOffset(offsets[row], 0, 0)
    elseif bottom > top + box:GetHeight() then
        box:ScrollToOffset(bottom - box:GetHeight(), 0, 0)
    end
    UpdateCursor(view)
end

local function Activate(key)
    local active, accept, cancel = AuctionActive()
    if accept then
        local button = key == "PAD1" and accept or key == "PAD2" and cancel
        if button and button:IsVisible() and button:IsEnabled() then button:Click("LeftButton") end
        return
    end
    if not active or key == "PAD1" or key == "PAD2" then return end
    if key == "PADLSHOULDER" or key == "PADRSHOULDER" then
        ChangeTab(key == "PADLSHOULDER" and -1 or 1)
    elseif Selling() then
        if key == "PADRSTICK" then
            tooltipsHidden = not tooltipsHidden
        elseif key == "PAD3" then
            local post = AuctionatorPostButton
            if not preview and post and post:IsVisible() and post:IsEnabled() then post:Click("LeftButton") end
        else
            MoveItem(key)
        end
    end
end

local tabs = { "PADLSHOULDER", "PADRSHOULDER" }
local sellingKeys = { tabs[1], tabs[2], "PADDLEFT", "PADDRIGHT", "PADDUP", "PADDDOWN", "PAD3", "PADRSTICK" }
local confirmKeys = { "PAD1", "PAD2" }
local noKeys = {}
local function CreateShortcut(key)
    local button = CreateFrame("Button", "ForeverTweaksAuction" .. key, UIParent)
    button:RegisterForClicks("AnyDown")
    button:SetScript("OnClick", function() Activate(key) end)
end

for _, key in ipairs(sellingKeys) do CreateShortcut(key) end
for _, key in ipairs(confirmKeys) do CreateShortcut(key) end

local tooltipPanel
local function UpdateTooltipPanel(selling)
    if selling and not tooltipPanel then
        local host = CreateFrame("Frame", nil, UIParent)
        host:SetFrameStrata("DIALOG")
        host:SetAllPoints()
        tooltipPanel = InputPromptLegends.CreateInputLegend(host, "tooltipLegend")
        tooltipPanel:SetPoint("BOTTOMRIGHT", host, -24, 24)
        local container = tooltipPanel.promptContainerFrame
        local prompt = CreateFrame("Frame", nil, container, "InputPromptOneIconWithTextTemplate")
        local padding, iconSize = 10, 24
        prompt:SetPoint("TOPLEFT", container, "TOPLEFT", padding, -padding)
        prompt:SetPromptInputIconKey(1, GAMEPAD_STICK_RIGHT_PRESS)
        prompt:SetPromptText("Tooltips")
        tooltipPanel:SetSize(prompt:GetWidth() + 2 * padding, iconSize + 2 * padding)
        container:SetSize(tooltipPanel:GetSize())
    end
    if tooltipPanel then tooltipPanel:SetShown(selling) end
end

local hints = {}
local bound

local function UpdateHint(key, target, point, relativePoint, x, size, alpha)
    local hint = hints[key]
    if not target then
        if hint then hint:Hide() end
        return
    end
    if not hint then
        hint = CreateFrame("Frame", nil, UIParent)
        hint:SetFrameStrata("TOOLTIP")
        hint:SetSize(size, size)
        hint.icon = hint:CreateTexture(nil, "ARTWORK")
        hint.icon:SetAllPoints()
        hints[key] = hint
    end
    if hint.target ~= target then
        hint:ClearAllPoints()
        hint:SetPoint(point, target, relativePoint, x, 0)
        hint.target = target
    end
    local atlas = InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(key)
    if atlas and atlas ~= hint.atlas then
        hint.icon:SetAtlas(atlas)
        hint.atlas = atlas
    end
    addon.SyncOverlayAlpha(hint, AuctionHouseFrame, target, alpha)
    hint:SetShown(atlas ~= nil)
end

local function TabEdges(active)
    if not active then return end
    local first, last
    for _, tab in ipairs(AuctionHouseFrame.Tabs) do
        if tab:IsVisible() then
            first = first or tab
            last = tab
        end
    end
    if AuctionatorAHTabsContainer then
        for _, tab in ipairs(AuctionatorAHTabsContainer.Tabs) do
            if tab:IsVisible() then
                first = first or tab
                last = tab
            end
        end
    end
    if first ~= last then return first, last end
end

-- Auctionator announces submission before the server confirms creation. Save a
-- grid key, since the sold item can disappear and its button can be reused.
local listener = {}
function listener:ReceiveEvent(event)
    preview, pending = nil, nil
    if event ~= Auctionator.Selling.Events.AuctionCreated or not Selling()
        or not C_GamePad.IsEnabled() then return end
    local view = BagView()
    local selected = view and FindItem(view, view.selected)
    if not selected then return end
    local found
    for _, group in ipairs(view.groups) do
        if not group.collapsed then
            for _, button in ipairs(group.buttons) do
                if found and button:IsShown() and button.itemInfo then
                    pending = { key = button.key, expires = GetTime() + 15 }
                    return
                end
                if button == selected then found = true end
            end
        end
    end
end

local function UpdateSelection(selling)
    local view = selling and BagView()
    if view and not listener.registered and Auctionator and Auctionator.EventBus then
        local events = Auctionator.Selling.Events
        -- A manual selection or Auctionator's own auto-advance cancels our move.
        Auctionator.EventBus:Register(listener, { events.AuctionCreated, events.BagItemClicked })
        listener.registered = true
    end
    if preview then
        local item = view and FindItem(view, preview.key)
        if not item or not item:IsVisible() or not item.itemInfo then
            preview = nil
        elseif GetTime() >= preview.due then
            preview = nil
            if not item.itemInfo.selected then item:Click("LeftButton") end
        end
    end
    if pending then
        if not view or GetTime() > pending.expires then
            pending = nil
        elseif pending.confirmed and not AuctionatorSellingFrame.BagListing.awaitingCompletion then
            local item = FindItem(view, pending.key)
            if item and item:IsVisible() and item.itemInfo then
                pending = nil
                item:Click("LeftButton")
            end
        end
    end
    UpdateCursor(view)
end

local saleHint, nextSaleCheck

local function UpdateSaleHint()
    local sale = AuctionatorSellingFrame and AuctionatorSellingFrame.SaleItemFrame
    if not sale or not sale:IsVisible() or not sale.itemInfo or not sale.GetDuration
        or not GetAuctionDeposit or preview or pending or InCombatLockdown() then
        if saleHint then saleHint:Hide() end
        nextSaleCheck = nil
        return
    end

    local now = GetTime()
    if nextSaleCheck and now < nextSaleCheck then return end
    nextSaleCheck = now + 0.2
    if saleHint then saleHint:Hide() end

    -- Forever labels duration slots 2 and 3 as 8 and 24 hours.
    if sale:GetDuration() ~= 2 then return end
    local price = sale.StackPrice:GetAmount()
    local size, stacks = sale:GetStackSize(), sale:GetNumStacks()
    if price <= 0 or price > MAXIMUM_BID_PRICE or size < 1 or stacks < 1 then return end
    local deposit = GetAuctionDeposit(3, math.min(sale:GetBidAmount(), MAXIMUM_BID_PRICE),
        price, size, stacks)
    if not deposit or deposit > stacks * math.min(100, price / 100) then return end

    if not saleHint then
        saleHint = sale:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        saleHint:SetPoint("BOTTOM", sale, "TOP", 0, 4)
        saleHint:SetText("Low deposit - try 24 hours and a higher unit price")
    end
    saleHint:Show()
end

local function Refresh()
    UpdateSaleHint()
    local active, accept, cancel = AuctionActive()
    local selling = active and Selling()
    local keys = accept and confirmKeys or selling and sellingKeys or active and tabs or noKeys
    if InCombatLockdown() then
        bound = nil
    elseif bound ~= keys then
        owner:Execute("self:ClearBindings()")
        for i = 1, #keys do
            owner:Execute(string.format("self:SetBindingClick(true, %q, %q, 'LeftButton')",
                keys[i], "ForeverTweaksAuction" .. keys[i]))
        end
        bound = keys
    end

    UpdateSelection(selling)
    UpdateTooltipPanel(selling)
    UpdateHint("PAD1", accept, "RIGHT", "LEFT", -4, 20)
    UpdateHint("PAD2", cancel, "LEFT", "RIGHT", 4, 20)
    local first, last = TabEdges(active)
    UpdateHint("PADLSHOULDER", first, "RIGHT", "LEFT", 2, 24)
    UpdateHint("PADRSHOULDER", last, "LEFT", "RIGHT", -2, 24)
    local post = selling and AuctionatorPostButton
    UpdateHint("PAD3", post and post:IsVisible() and post, "LEFT", "LEFT", 6, 18,
        not preview and post and post:IsEnabled() and 1 or 0.4)
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("AUCTION_HOUSE_SHOW")
driver:RegisterEvent("AUCTION_HOUSE_CLOSED")
driver:RegisterEvent("AUCTION_HOUSE_AUCTION_CREATED")
driver:RegisterEvent("AUCTION_HOUSE_POST_ERROR")
driver:RegisterEvent("AUCTION_MULTISELL_FAILURE")
driver:SetScript("OnEvent", function(self, event)
    if event == "AUCTION_HOUSE_SHOW" then
        self:SetScript("OnUpdate", Refresh)
    elseif event == "AUCTION_HOUSE_AUCTION_CREATED" then
        if pending then pending.confirmed = true end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        preview, pending = nil, nil
        if saleHint then saleHint:Hide() end
        nextSaleCheck = nil
        UpdateCursor(nil)
        UpdateTooltipPanel(false)
        self:SetScript("OnUpdate", nil)
        for _, hint in pairs(hints) do hint:Hide() end
        if not InCombatLockdown() then owner:Execute("self:ClearBindings()") end
        bound = nil
    else
        pending = nil
    end
end)
