local MAX_MESSAGES = 120

local function IsPlain(value, expectedType)
    return not (issecretvalue and issecretvalue(value)) and type(value) == expectedType
end

-- Use the native link dispatcher so web addresses never reach the item tooltip.
local linkType = "forevertweaksurl"
local copyWindow
local function ShowAddress(link)
    if not IsPlain(link, "string") then return end
    local address = link:sub(#linkType + 2)
    if address == "" or address:find("[%s|%c]") then return end
    if not copyWindow then
        local window = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        window:SetSize(440, 86)
        window:SetPoint("CENTER")
        window:SetFrameStrata("DIALOG")
        window:EnableMouse(true)
        window:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8" })
        window:SetBackdropColor(0.05, 0.05, 0.05, 0.97)
        local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOP", 0, -14)
        title:SetText("Copy web address")
        local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT")
        close:SetScript("OnClick", function() window:Hide() end)
        local input = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
        input:SetPoint("LEFT", 24, -12)
        input:SetPoint("RIGHT", -20, -12)
        input:SetHeight(28)
        input:SetAutoFocus(false)
        input:SetScript("OnEscapePressed", function() window:Hide() end)
        input:SetScript("OnEnterPressed", function() window:Hide() end)
        window:SetScript("OnHide", function() input:ClearFocus() end)
        window.input = input
        copyWindow = window
    end
    copyWindow:Show()
    copyWindow.input:SetText(address)
    copyWindow.input:SetFocus()
    copyWindow.input:HighlightText()
end

local function LinkWord(word)
    local prefix, address, suffix = word:match("^([%(%[<\"']*)(.-)([.,!?;:%)%]>\"']*)$")
    if not address:find(".", 1, true) then return word end
    while suffix:sub(1, 1) == ")" and select(2, address:gsub("%(", "")) > select(2, address:gsub("%)", "")) do
        address, suffix = address .. ")", suffix:sub(2)
    end
    local host = address:lower():gsub("^https?://", ""):match("^([^/:?#]+)")
    if not host or not host:match("^%w[%w%.%-]*%.[a-z][a-z]+$") then return word end
    if prefix:sub(-1) == "[" and suffix:sub(1, 1) == "]" then
        prefix, suffix = prefix:sub(1, -2), suffix:sub(2)
    end
    return prefix .. "|cff66ccff|H" .. linkType .. ":" .. address .. "|h[" .. address .. "]|h|r" .. suffix
end

local function LinkAddresses(text)
    -- Leave native link targets and labels intact, including links restored from history.
    local parts, start = {}, 1
    while true do
        local first, last = text:find("|H[^|]*|h.-|h", start)
        local plain = text:sub(start, first and first - 1 or -1)
        parts[#parts + 1] = plain:gsub("%S+", function(word)
            if word:find("|", 1, true) then return word end
            return LinkWord(word)
        end)
        if not first then break end
        local link = text:sub(first, last)
        -- Update unbracketed web links saved by earlier versions.
        local address = link:match("^|H" .. linkType .. ":([^|]+)|h[^|]*|h$")
        if address then
            link = "|H" .. linkType .. ":" .. address .. "|h[" .. address .. "]|h"
        end
        parts[#parts + 1] = link
        start = last + 1
    end
    return table.concat(parts)
end

local function FilterAddresses(_, _, message, ...)
    if not IsPlain(message, "string") or not message:find(".", 1, true) then return false end
    return false, LinkAddresses(message), ...
end

LinkUtil.RegisterLinkHandler(linkType, ShowAddress)
for _, channel in ipairs({
    "SAY", "YELL", "CHANNEL", "GUILD", "OFFICER", "PARTY", "PARTY_LEADER",
    "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER",
    "WHISPER", "WHISPER_INFORM", "BN_WHISPER", "BN_WHISPER_INFORM", "COMMUNITIES_CHANNEL",
}) do
    ChatFrameUtil.AddMessageEventFilter("CHAT_MSG_" .. channel, FilterAddresses)
end

local function IsPersistentChat(frame)
    return frame and frame ~= ChatFrame2 and not frame.isTemporary
        and frame.GetMessageInfo and frame.BackFillMessage
end

local pendingWhispers = {}

local function IsWhisper(frame)
    return frame and frame.isTemporary and frame.inUse
        and IsPlain(frame.chatType, "string")
        and (frame.chatType == "WHISPER" or frame.chatType == "BN_WHISPER")
        and IsPlain(frame.chatTarget, "string")
end

local function FindFriend(field, value)
    if not C_BattleNet or not BNGetNumFriends then return end
    for index = 1, BNGetNumFriends() do
        local info = C_BattleNet.GetFriendAccountInfo(index)
        if info and IsPlain(info[field], "string") and info[field] == value then
            return info
        end
    end
end

local function RestoreMessages(frame, messages, oldTarget, newTarget)
    if type(messages) ~= "table" then return end
    local available = math.max(0, frame:GetMaxLines() - frame:GetNumMessages())
    for index = #messages, math.max(1, #messages - math.min(MAX_MESSAGES, available) + 1), -1 do
        local message = messages[index]
        if type(message) == "table" and IsPlain(message[1], "string")
            and IsPlain(message[2], "number") and IsPlain(message[3], "number")
            and IsPlain(message[4], "number") then
            local text = message[1]
            -- Battle.net links and opaque name tokens belong to the old UI session.
            text = text:gsub("|HBNplayer:[^|]*|h(.-)|h", "%1")
            text = text:gsub("|K.-|k", function(token)
                if token == oldTarget then return newTarget end
                return "[Battle.net]"
            end)
            frame:BackFillMessage(LinkAddresses(text), message[2], message[3], message[4])
        end
    end
end

local function RestoreWhispers()
    if InCombatLockdown() then return end
    for index = #pendingWhispers, 1, -1 do
        local saved = pendingWhispers[index]
        local target = saved.target
        if saved.chatType == "BN_WHISPER" then
            local info = FindFriend("battleTag", saved.battleTag)
            target = info and info.accountName
        end
        if IsPlain(target, "string") and target ~= "" then
            local frame
            for _, name in ipairs(CHAT_FRAMES or {}) do
                local candidate = _G[name]
                if IsWhisper(candidate) and candidate.chatType == saved.chatType
                    and candidate.chatTarget == target then
                    frame = candidate
                    break
                end
            end
            frame = frame or FCF_OpenTemporaryWindow(saved.chatType, target, nil, false)
            if frame then
                RestoreMessages(frame, saved.messages, saved.target, target)
                table.remove(pendingWhispers, index)
            end
        end
    end
end

local function SaveHistory()
    local history = { whispers = {} }
    for _, saved in ipairs(pendingWhispers) do
        history.whispers[#history.whispers + 1] = saved
    end
    for _, frameName in ipairs(CHAT_FRAMES or {}) do
        local frame = _G[frameName]
        if IsPersistentChat(frame) or IsWhisper(frame) then
            local messages = {}
            local count = frame:GetNumMessages()
            for index = math.max(1, count - MAX_MESSAGES + 1), count do
                local text, r, g, b = frame:GetMessageInfo(index)
                -- Restricted values cannot be serialized. Session-specific access IDs
                -- and line IDs are deliberately omitted from restored messages.
                if IsPlain(text, "string") and IsPlain(r, "number")
                    and IsPlain(g, "number") and IsPlain(b, "number") then
                    messages[#messages + 1] = {text, r, g, b}
                end
            end
            if IsWhisper(frame) then
                local info = frame.chatType == "BN_WHISPER"
                    and FindFriend("accountName", frame.chatTarget)
                if frame.chatType == "WHISPER" or (info and IsPlain(info.battleTag, "string") and info.battleTag ~= "") then
                    history.whispers[#history.whispers + 1] = {
                        chatType = frame.chatType, target = frame.chatTarget,
                        battleTag = info and info.battleTag, messages = messages,
                    }
                end
            else
                history[frameName] = {
                    name = GetChatWindowInfo(frame:GetID()), messages = messages,
                }
            end
        end
    end
    ForeverTweaksChatHistory = history
end

local function RestoreHistory()
    local history = ForeverTweaksChatHistory
    ForeverTweaksChatHistory = nil
    if type(history) ~= "table" then return end

    if type(history.whispers) == "table" then
        for _, saved in ipairs(history.whispers) do
            if type(saved) == "table" and IsPlain(saved.target, "string")
                and (saved.chatType == "WHISPER" or
                    (saved.chatType == "BN_WHISPER" and IsPlain(saved.battleTag, "string"))) then
                pendingWhispers[#pendingWhispers + 1] = saved
            end
        end
    end
    RestoreWhispers()
    for _, frameName in ipairs(CHAT_FRAMES or {}) do
        local frame = _G[frameName]
        local saved = history[frameName]
        if IsPersistentChat(frame) and type(saved) == "table"
            and saved.name == GetChatWindowInfo(frame:GetID())
            and type(saved.messages) == "table" then
            RestoreMessages(frame, saved.messages)
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("BN_FRIEND_INFO_CHANGED")
events:RegisterEvent("BN_FRIEND_LIST_SIZE_CHANGED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(self, event, _, isReloadingUI)
    if event == "PLAYER_LOGOUT" then
        SaveHistory()
    elseif event ~= "PLAYER_ENTERING_WORLD" then
        RestoreWhispers()
    else
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        if isReloadingUI then
            RestoreHistory()
        else
            ForeverTweaksChatHistory = nil
        end
    end
end)
