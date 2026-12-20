-- Cycles chat destinations through isolated D-pad controls while editing chat.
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
    GameTooltip:AddLine("D-pad Up/Down changes the destination without sending or clearing your draft.", 1, 1, 1, true)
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

local function Initialize()
    owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    owner:SetAttribute("_onstate-combat", [[
        if newstate == "combat" then self:ClearBindings() end
    ]])
    RegisterStateDriver(owner, "combat", "[combat] combat; peace")
    panel = CreateFrame("Frame", nil, UIParent)
    panel:SetFrameStrata("TOOLTIP")
    panel:SetHeight(20)
    panel:Hide()
    local background = panel:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0, 0, 0, 0.8)
    for i, direction in ipairs({ -1, 1 }) do
        local control = CreateFrame("Button", "ForeverTweaksChatChannel" .. i, panel)
        control.direction = direction
        control.key = direction < 0 and "PADDUP" or "PADDDOWN"
        local side = direction < 0 and "LEFT" or "RIGHT"
        control:SetPoint("TOP" .. side)
        control:SetPoint("BOTTOM" .. side)
        control:SetPoint(direction < 0 and "RIGHT" or "LEFT", panel, "CENTER", direction * 2, 0)
        control:RegisterForClicks("AnyDown")
        control.Icon = control:CreateTexture(nil, "ARTWORK")
        control.Icon:SetSize(20, 20)
        control.Icon:SetPoint("LEFT")
        control.Label = control:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        control.Label:SetPoint("LEFT", control.Icon, "RIGHT", 5, 0)
        control.Label:SetPoint("RIGHT")
        control.Label:SetJustifyH("LEFT")
        control:SetScript("OnClick", function() Switch(direction) end)
        control:SetScript("OnEnter", ShowTooltip)
        control:SetScript("OnLeave", HideTooltip)
        control:SetScript("OnHide", HideTooltip)
        controls[i] = control
    end
end

local function BindClick(key, name)
    if name and GetBindingAction(key, true) ~= "CLICK " .. name .. ":LeftButton" then
        owner:Execute(string.format("self:SetBindingClick(true, %q, %q, 'LeftButton')", key, name))
    end
end

local channelsBound, boundLeft, boundRight
local function Refresh()
    if not owner then
        if InCombatLockdown() then return end
        Initialize()
    end
    local edit = FocusedChat()
    local dock = FocusedDock(edit)
    if edit and edit.chatFrame.isTemporary then edit = nil end
    if dirty then RefreshChannels() end
    local left, top = edit and edit:GetLeft(), edit and edit:GetTop()
    local visible = edit and left and top
    local enabled = visible and not InCombatLockdown() and #channels > 1
    if visible then
        local scale = edit:GetEffectiveScale() / UIParent:GetEffectiveScale()
        panel:SetWidth(math.max(6, edit:GetWidth() * scale))
        panel:ClearAllPoints()
        panel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, top * scale + 2)
        panel:SetAlpha(enabled and 1 or 0.4)
    end
    panel:SetShown(not not visible)
    for _, control in ipairs(controls) do
        if visible then
            local destination = Destination(edit, control.direction)
            control.destination = destination and destination.label
            control.Label:SetText((control.direction < 0 and "Previous: " or "Next: ") .. (control.destination or "Say"))
            local atlas = InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(control.key)
            if atlas then control.Icon:SetAtlas(atlas) end
        end
        if GameTooltip:IsOwned(control) then ShowTooltip(control) end
    end
    if InCombatLockdown() then return end
    local leftTab, rightTab = NeighborTabs(dock)
    if (channelsBound and not enabled) or (boundLeft and not leftTab) or (boundRight and not rightTab) then
        owner:Execute("self:ClearBindings()")
    end
    if enabled then
        for _, control in ipairs(controls) do
            BindClick(control.key, control:GetName())
        end
    end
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
