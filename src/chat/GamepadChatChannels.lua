-- Chat channel controls and shared mouse and controller item inspection.
local driver = CreateFrame("Frame")
local owner, panel
local controls = {}
local channels = {}
local dirty = true

local function FocusedChat()
    local edit = GetCurrentKeyBoardFocus()
    local chat = edit and edit.chatFrame
    local utility = GamepadSharedUtility
    if not chat or chat.editBox ~= edit or edit.isGM
        or not edit:IsVisible() or not C_GamePad.IsEnabled()
        or (utility and utility.IsSuspendFooterShown()) then return end
    -- Input focus is the scope of this shortcut. Footer ordering and visibility
    -- describe native navigation, not whether the user is editing this draft.
    return edit
end

local function RefreshChannels()
    channels = {}
    local function Add(kind, label, id)
        channels[#channels + 1] = { kind = kind, label = label, id = id }
    end
    Add("SAY", SAY or "Say")
    if IsInGroup(LE_PARTY_CATEGORY_HOME) then Add("PARTY", PARTY or "Party") end
    if IsInRaid(LE_PARTY_CATEGORY_HOME) then Add("RAID", RAID or "Raid") end
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then Add("INSTANCE_CHAT", INSTANCE_CHAT or "Instance") end
    if IsInGuild() then Add("GUILD", GUILD or "Guild") end
    local joined = { GetChannelList() }
    local numbered = {}
    for i = 1, #joined, 3 do
        local id, name, disabled = joined[i], joined[i + 1], joined[i + 2]
        if type(id) == "number" and id > 0 and type(name) == "string" and not disabled then
            numbered[#numbered + 1] = { id = id, name = name }
        end
    end
    table.sort(numbered, function(a, b) return a.id < b.id end)
    for _, channel in ipairs(numbered) do
        Add("CHANNEL", "/" .. channel.id .. " " .. channel.name, channel.id)
    end
    dirty = false
end

local function Destination(edit, direction)
    local kind = edit:GetAttribute("chatType")
    local id = kind == "CHANNEL" and edit:GetChannelTarget()
    for i, channel in ipairs(channels) do
        if channel.kind == kind and (kind ~= "CHANNEL" or channel.id == id) then
            return channels[(i - 1 + direction) % #channels + 1]
        end
    end
    return channels[1]
end

local function Switch(direction)
    if InCombatLockdown() then return end
    local edit = FocusedChat()
    if not edit or edit.chatFrame.isTemporary then return end
    -- Recheck membership at the actual press, including channel renumbering.
    RefreshChannels()
    local destination = Destination(edit, direction)
    if not destination then return end
    owner:SetFrameRef("edit", edit)
    local snippet = string.format([[
        local edit = self:GetFrameRef("edit")
        edit:SetAttribute("chatType", %q)
        edit:SetAttribute("stickyType", %q)
        edit:SetAttribute("channelTarget", %d)
    ]], destination.kind, destination.kind, destination.id or 0)
    -- Write routing attributes in the restricted environment. Header refresh is
    -- visual, but its CHANNEL branch rewrites channelTarget; restore that value
    -- securely afterward. Never invoke native focus or binding-stack methods.
    owner:Execute(snippet)
    edit:UpdateHeader()
    owner:Execute(snippet)
end

local function HideTooltip(control)
    if GameTooltip:IsOwned(control) then GameTooltip:Hide() end
end

local function ShowTooltip(control)
    if not control.destination then return end
    GameTooltip:SetOwner(control, "ANCHOR_TOP")
    GameTooltip:SetText(control.direction < 0 and "Previous Chat Channel" or "Next Chat Channel")
    GameTooltip:AddLine(control.destination, 1, 1, 1, true)
    GameTooltip:AddLine("D-pad Left/Right changes the destination without sending or clearing your draft.", 1, 1, 1, true)
    if InCombatLockdown() then GameTooltip:AddLine("Unavailable in combat.", 1, 0.3, 0.3) end
    GameTooltip:Show()
end

local function FocusedDock(edit)
    local chat = edit and edit.chatFrame
    local dock = chat and chat.isDocked and chat.dock
    if dock and chat:HasGamepadFocus() and not chat:IsGamepadMenuOpen()
        and FCFDock_GetSelectedWindow(dock) == chat then
        return dock
    end
end

-- Bind directly to Blizzard's tab buttons. Calling the dock selection
-- methods from addon Lua taints the protected gamepad focus handoff.
local function NeighborTabs(dock)
    if not dock then return end
    local frames = FCFDock_GetChatFrames(dock)
    local selected = FCFDock_GetSelectedWindow(dock)
    for i, frame in ipairs(frames) do
        if frame == selected then
            local left, right = frames[i - 1], frames[i + 1]
            return left and left:GetName() .. "Tab", right and right:GetName() .. "Tab"
        end
    end
end

local itemControls, highlights = {}, {}
-- Mouse inspection also works when the controller helper panel is hidden.
local overlay = CreateFrame("Frame", nil, UIParent)
overlay:SetFrameStrata("TOOLTIP")
overlay:EnableMouse(false)
overlay:Hide()
local selection
local function ClearItem()
    selection = nil
    for _, texture in ipairs(highlights) do texture:Hide() end
    HideTooltip(overlay)
    overlay:Hide()
end

local function ReadableNumber(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "number"
end

local function ItemAreas(item)
    local areas = item.line:CalculateScreenAreaFromCharacterSpan(item.first, item.last)
    if (issecretvalue and issecretvalue(areas)) or not areas then return end
    for _, area in ipairs(areas) do
        if (issecretvalue and issecretvalue(area))
            or not ReadableNumber(area.left) or not ReadableNumber(area.bottom)
            or not ReadableNumber(area.width) or not ReadableNumber(area.height) then return end
    end
    return areas
end

local function HighlightItem(line)
    for _, texture in ipairs(highlights) do texture:Hide() end
    selection.line = line
    local areas = ItemAreas(selection)
    if not areas or not areas[1] then return false end
    local chatScale, overlayScale = selection.chat:GetEffectiveScale(), overlay:GetEffectiveScale()
    if not ReadableNumber(chatScale) or not ReadableNumber(overlayScale) then return false end
    local scale = chatScale / overlayScale
    local top = 1
    for i, area in ipairs(areas) do
        local texture = highlights[i]
        if not texture then
            texture = overlay:CreateTexture(nil, "OVERLAY")
            texture:SetColorTexture(1, 0.82, 0, 0.35)
            highlights[i] = texture
        end
        texture:ClearAllPoints()
        texture:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", area.left * scale, area.bottom * scale)
        texture:SetSize(area.width * scale, area.height * scale)
        texture:Show()
        if area.bottom > areas[top].bottom then top = i end
    end
    -- Anchor above the top segment even when the link wraps to another line.
    local anchor = areas[top]
    overlay:ClearAllPoints()
    overlay:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", anchor.left * scale, anchor.bottom * scale)
    overlay:SetSize(anchor.width * scale, anchor.height * scale)
    overlay:Show()
    return true
end

local function SelectItem(item, mouse)
    ClearItem()
    if not item then return end
    selection = item
    selection.mouse = mouse
    if not HighlightItem(item.line) then
        ClearItem()
        return
    end
    GameTooltip:SetOwner(overlay, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("BOTTOM", overlay, "TOP", 0, 4)
    GameTooltip:SetHyperlink(item.link)
    GameTooltip:Show()
end

local function VisibleItems(chat, filter)
    local links, current = {}
    -- Native chat stores the newest line first. Walk in reading order.
    local lines = chat.visibleLines or {}
    for i = #lines, 1, -1 do
        local line = lines[i]
        local text = line:IsVisible() and line:GetText()
        if not (issecretvalue and issecretvalue(text)) and type(text) == "string" then
            for link, first, last in text:gmatch("|H(item:%d+[^|]*)|h()[^|]-()|h") do
                if not filter or link == filter then
                    links[#links + 1] = { chat = chat, message = line.messageInfo, line = line,
                        first = first, last = last, link = link }
                    if selection and selection.chat == chat and selection.message == line.messageInfo
                        and selection.first == first then current = #links end
                end
            end
        end
    end
    return links, current
end

local function JumpItem(direction)
    local edit = FocusedChat()
    if not edit or InCombatLockdown() then return end
    local links, current = VisibleItems(edit.chatFrame)
    if #links == 0 then ClearItem(); return end
    current = current or (direction < 0 and 1 or 0)
    SelectItem(links[(current - 1 + direction) % #links + 1], false)
end

EventRegistry:RegisterCallback("ChatFrame.OnHyperlinkEnter", function(_, chat, link, _, region)
    if (issecretvalue and issecretvalue(link)) or type(link) ~= "string" or not link:match("^item:%d+") then return end
    local links = VisibleItems(chat, link)
    if #links == 1 then return SelectItem(links[1], true) end
    -- The hovered line can be known even when its screen position is secret.
    local matches = {}
    for _, item in ipairs(links) do
        if item.line == region then matches[#matches + 1] = item end
    end
    if #matches == 1 then return SelectItem(matches[1], true) end
    if #matches > 1 then links = matches end

    local x, y = GetCursorPosition()
    local scale = chat:GetEffectiveScale()
    if not ReadableNumber(x) or not ReadableNumber(y) or not ReadableNumber(scale) then return ClearItem() end
    for _, item in ipairs(links) do
        local left, bottom = item.line:GetLeft(), item.line:GetBottom()
        if ReadableNumber(left) and ReadableNumber(bottom) then
            local dx, dy = x / scale - left, y / scale - bottom
            for _, area in ipairs(ItemAreas(item) or {}) do
                if dx >= area.left and dx <= area.left + area.width
                    and dy >= area.bottom and dy <= area.bottom + area.height then
                    return SelectItem(item, true)
                end
            end
        end
    end
    ClearItem()
end, overlay)

EventRegistry:RegisterCallback("ChatFrame.OnHyperlinkLeave", function(_, chat)
    if selection and selection.mouse and selection.chat == chat then ClearItem() end
end, overlay)

local function RefreshItem(chat)
    if not selection then return end
    if selection.mouse then chat = selection.chat end
    if selection.chat == chat and chat:IsVisible() and GameTooltip:IsOwned(overlay) then
        for _, line in ipairs(chat.visibleLines) do
            if line.messageInfo == selection.message and line:IsVisible() then
                if line ~= selection.line and not HighlightItem(line) then ClearItem() end
                return
            end
        end
    end
    ClearItem()
end

local function CreateControl(name, direction, key, offset, action)
    local control = CreateFrame("Button", "ForeverTweaksChat" .. name, panel)
    control.direction = direction
    control.key = key
    local side = direction < 0 and "LEFT" or "RIGHT"
    control:SetHeight(24)
    control:SetPoint("TOP" .. side, 0, -offset)
    control:SetPoint(direction < 0 and "RIGHT" or "LEFT", panel, "TOP", direction * 2, -offset - 12)
    control:RegisterForClicks("AnyDown")
    control.Icon = CreateFrame("Frame", nil, control, "InputIconTextureFrameTemplate")
    control.Icon:SetInputKey(control.key)
    control.Icon:SetPoint("LEFT")
    control.Label = control:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    control.Label:SetPoint("LEFT", control.Icon, "RIGHT", 5, 0)
    control.Label:SetPoint("RIGHT")
    control.Label:SetJustifyH("LEFT")
    control:SetScript("OnClick", function() action(direction) end)
    return control
end

local function Initialize()
    owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    owner:SetAttribute("_onstate-combat", [[
        if newstate == "combat" then self:ClearBindings() end
    ]])
    RegisterStateDriver(owner, "combat", "[combat] combat; peace")
    panel = CreateFrame("Frame", nil, UIParent)
    panel:SetFrameStrata("TOOLTIP")
    panel:Hide()
    local background = panel:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0, 0, 0, 0.8)
    for i, direction in ipairs({ -1, 1 }) do
        local control = CreateControl("Channel" .. i, direction, direction < 0 and "PADDLEFT" or "PADDRIGHT", 24, Switch)
        control:SetScript("OnEnter", ShowTooltip)
        control:SetScript("OnLeave", HideTooltip)
        control:SetScript("OnHide", HideTooltip)
        controls[i] = control

        local item = CreateControl("Item" .. i, direction, direction < 0 and "PADDUP" or "PADDDOWN", 0, JumpItem)
        item.Label:SetText(direction < 0 and "Previous Item" or "Next Item")
        itemControls[i] = item
    end
end

local function BindClick(key, name)
    if name and GetBindingAction(key, true) ~= "CLICK " .. name .. ":LeftButton" then
        owner:Execute(string.format("self:SetBindingClick(true, %q, %q, 'LeftButton')", key, name))
    end
end

local function PositionPanel(edit, left, top)
    local chat = edit.chatFrame
    local footer = chat.footer
    local legend = footer and (footer.inputLegend or footer)
    local prompts = legend and (legend.promptContainerFrame or legend)
    local screen = UIParent:GetWidth()
    local scale = edit:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local width = math.min(screen, math.max(320, math.min(480, edit:GetWidth() * scale)))
    local height = chat.isTemporary and 24 or 48
    local x, y = left * scale, top * scale + 2
    -- Read native bounds without anchoring the shortcut buttons to a protected frame.
    if prompts and prompts.IsVisible and prompts:IsVisible() and prompts:GetRight() then
        local ratio = prompts:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local right = prompts:GetRight() * ratio + 6
        if screen - right >= 320 then
            width = math.min(width, screen - right)
            x = right
            y = prompts:GetBottom() * ratio
        else
            x = prompts:GetLeft() * ratio
            y = prompts:GetTop() * ratio + 4
            if y + height > UIParent:GetHeight() then
                y = prompts:GetBottom() * ratio - height - 4
            end
        end
    end
    panel:SetSize(width, height)
    panel:ClearAllPoints()
    panel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT",
        math.max(0, math.min(x, screen - width)), math.max(0, math.min(y, UIParent:GetHeight() - height)))
end

local channelsBound, itemsBound, boundLeft, boundRight
local function Refresh()
    if not owner then
        if InCombatLockdown() then return end
        Initialize()
    end
    local edit = FocusedChat()
    local dock = FocusedDock(edit)
    if dirty then RefreshChannels() end
    local left, top = edit and edit:GetLeft(), edit and edit:GetTop()
    local visible = edit and left and top
    local itemsEnabled = visible and not InCombatLockdown()
    local enabled = itemsEnabled and not edit.chatFrame.isTemporary and #channels > 1
    RefreshItem(itemsEnabled and edit.chatFrame)
    if visible then
        PositionPanel(edit, left, top)
        for _, item in ipairs(itemControls) do item:SetAlpha(itemsEnabled and 1 or 0.4) end
    end
    panel:SetShown(not not visible)
    for _, control in ipairs(controls) do
        control:SetShown(not edit or not edit.chatFrame.isTemporary)
        control:SetAlpha(enabled and 1 or 0.4)
        if visible then
            local destination = Destination(edit, control.direction)
            control.destination = destination and destination.label
            control.Label:SetText((control.direction < 0 and "Previous: " or "Next: ") .. (control.destination or "Say"))
        end
        if GameTooltip:IsOwned(control) then ShowTooltip(control) end
    end
    if InCombatLockdown() then return end
    local leftTab, rightTab = NeighborTabs(dock)
    if (channelsBound and not enabled) or (itemsBound and not itemsEnabled)
        or (boundLeft and not leftTab) or (boundRight and not rightTab) then
        owner:Execute("self:ClearBindings()")
    end
    if enabled then
        for _, control in ipairs(controls) do
            BindClick(control.key, control:GetName())
        end
    end
    if itemsEnabled then
        for _, item in ipairs(itemControls) do BindClick(item.key, item:GetName()) end
    end
    itemsBound = itemsEnabled
    BindClick("PADLSHOULDER", leftTab)
    BindClick("PADRSHOULDER", rightTab)
    channelsBound, boundLeft, boundRight = enabled, leftTab, rightTab
end

for _, event in ipairs({ "PLAYER_LOGIN", "GROUP_ROSTER_UPDATE", "CHANNEL_UI_UPDATE", "PLAYER_GUILD_UPDATE", "PLAYER_ENTERING_WORLD" }) do
    driver:RegisterEvent(event)
end
driver:SetScript("OnEvent", function() dirty = true end)
driver:SetScript("OnUpdate", function()
    if IsLoggedIn() then Refresh() end
end)
