local _, addon = ...

-- Independent overlays share UIParent's alpha. A dropdown may also inherit
-- its window's fade, so use the dimmer value without multiplying it twice.
function addon.SyncOverlayAlpha(overlay, window, target, opacity)
    local parentAlpha = UIParent:GetEffectiveAlpha()
    if parentAlpha <= 0 then return end
    local alpha = math.min(window:GetEffectiveAlpha(), target:GetEffectiveAlpha(), parentAlpha)
    overlay:SetAlpha((opacity or 1) * alpha / parentAlpha)
end

do
    local previousSpeech, errorsRegistered, restoreTimer

    local function RestoreMacroErrors()
        if errorsRegistered then
            UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
        end
        SetCVar("Sound_EnableErrorSpeech", previousSpeech)
        previousSpeech = nil
        restoreTimer = nil
    end

    function FTmute(seconds)
        if type(seconds) ~= "number" or seconds < 0 then return end
        if restoreTimer then
            restoreTimer:Cancel()
            restoreTimer = nil
        end
        if previousSpeech == nil then
            previousSpeech = GetCVar("Sound_EnableErrorSpeech")
            errorsRegistered = UIErrorsFrame:IsEventRegistered("UI_ERROR_MESSAGE")
            UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
            SetCVar("Sound_EnableErrorSpeech", 0)
        end
        restoreTimer = C_Timer.NewTimer(seconds, RestoreMacroErrors)
    end
end

-- Hide decorative chat regions without writing settings or firing chat-config events.
local focusedChatFrames = setmetatable({}, { __mode = "k" })
local chatInputOwners = setmetatable({}, { __mode = "k" })
local function IsChatExpanded(chatFrame)
    if not chatFrame then
        return false
    end
    for frame, state in pairs(focusedChatFrames) do
        if state.alpha > 0 and (frame == chatFrame
            or (frame.isDocked and chatFrame.isDocked and frame.dock
                and frame.dock == chatFrame.dock)) then
            return true
        end
    end
    return false
end

local function RefreshChatTab(chatFrame)
    local tab = _G[chatFrame:GetName() .. "Tab"]
    if tab then
        UIFrameFadeRemoveFrame(tab)
        tab:SetAlpha((IsChatExpanded(chatFrame) or tab:IsMouseOver()) and 1 or 0)
    end
end

local chatInputTextureSuffixes = { "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }
local chatInputHeaderKeys = { "header", "headerSuffix", "languageHeader" }
local function RefreshChatInputBackground(editBox)
    local expanded = IsChatExpanded(chatInputOwners[editBox])
    local active = editBox:IsShown() and (editBox:HasFocus() or expanded)
    -- Native gamepad close can leave headers shown after releasing a nonempty draft.
    -- Alpha preserves native visibility decisions and header measurements.
    for _, key in ipairs(chatInputHeaderKeys) do
        local header = editBox[key]
        if header then
            header:SetAlpha(active and 1 or 0)
        end
    end
    for _, suffix in ipairs(chatInputTextureSuffixes) do
        local texture = _G[editBox:GetName() .. suffix]
        if texture then
            local isFocusBorder = suffix:sub(1, 5) == "Focus"
            texture:SetAlpha(active and (not isFocusBorder or expanded) and 1 or 0)
        end
    end
end

local function HideChatBackground(name)
    local state = focusedChatFrames[_G[name]]
    if state then
        state.refreshArtwork()
    end
    for _, suffix in ipairs(CHAT_FRAME_TEXTURES or {}) do
        local texture = _G[name .. suffix]
        if not state and texture and texture:IsShown() then
            texture:Hide()
        end
    end
    local editBox = _G[name .. "EditBox"]
    if editBox then
        RefreshChatInputBackground(editBox)
    end
end

-- Show native input artwork while focused, including colored borders in expanded chat.
local configuredChatInputs = setmetatable({}, { __mode = "k" })
local function ConfigureChatInputBackground(chatFrame)
    local editBox = chatFrame and chatFrame.editBox
    if not editBox or configuredChatInputs[editBox] then
        return
    end
    configuredChatInputs[editBox] = true
    chatInputOwners[editBox] = chatFrame
    for _, script in ipairs({ "OnEditFocusGained", "OnEditFocusLost", "OnShow", "OnHide" }) do
        editBox:HookScript(script, RefreshChatInputBackground)
    end
    RefreshChatInputBackground(editBox)
end

-- Clear canceled drafts only after native gamepad navigation releases chat focus.
local hookedChatBackFrames = setmetatable({}, { __mode = "k" })
local function HookChatGamepadBack(chatFrame)
    if not chatFrame or hookedChatBackFrames[chatFrame]
        or type(chatFrame.SmartNavigationCloseHandler) ~= "function" then
        return
    end

    local editBox = chatFrame.editBox
    if not editBox then
        return
    end

    -- Do not activate chat or write chat/sticky attributes from addon hooks.
    -- Native close handlers read that state before updating protected interact targets.
    hooksecurefunc(chatFrame, "SmartNavigationCloseHandler", function(self)
        if self.editBox then
            self.editBox:SetText("")
            RefreshChatInputBackground(self.editBox)
        end
    end)
    hookedChatBackFrames[chatFrame] = true
end

-- Temporarily enlarge the native dock owner and show its original artwork on gamepad focus.
local function ConfigureGamepadChatFocus(chatFrame)
    if not chatFrame or focusedChatFrames[chatFrame]
        or type(chatFrame.FocusGamepad) ~= "function"
        or type(chatFrame.UnfocusGamepad) ~= "function" then
        return
    end

    local driver = CreateFrame("Frame")
    local state = { driver = driver, alpha = 0 }
    focusedChatFrames[chatFrame] = state

    function state.refreshArtwork()
        local opacity = math.max(chatFrame.oldAlpha or DEFAULT_CHATFRAME_ALPHA, DEFAULT_CHATFRAME_ALPHA)
        for _, suffix in ipairs(CHAT_FRAME_TEXTURES or {}) do
            local texture = _G[chatFrame:GetName() .. suffix]
            if texture then
                -- Cancel native hover fades so they cannot delay or override focus visibility.
                UIFrameFadeRemoveFrame(texture)
                local expanded = IsChatExpanded(chatFrame)
                texture:SetAlpha(expanded and opacity or 0)
                texture:SetShown(expanded)
            end
        end
    end

    local function SetChatArtworkVisible(visible)
        state.alpha = visible and 1 or 0
        -- Docked tabs share the expanded window, including their native artwork.
        for frame, frameState in pairs(focusedChatFrames) do
            frameState.refreshArtwork()
            RefreshChatTab(frame)
            if frame.editBox then
                RefreshChatInputBackground(frame.editBox)
            end
        end
    end

    local function RestoreChat()
        if state.owner then
            local owner, height, width, points = state.owner, state.height, state.width, state.points
            state.owner, state.height, state.width, state.points = nil, nil, nil, nil
            owner:ClearAllPoints()
            owner:SetSize(width, height)
            for _, point in ipairs(points) do
                owner:SetPoint(unpack(point, 1, 5))
            end
        end
        SetChatArtworkVisible(false)
    end

    hooksecurefunc(chatFrame, "FocusGamepad", function(self)
        if not state.owner then
            -- Docked tabs inherit the primary frame's geometry through native anchors.
            local owner = self.isDocked and self.dock and self.dock.primary or self
            local left, bottom = owner:GetLeft(), owner:GetBottom()
            if not left or not bottom then
                return
            end
            state.owner, state.height, state.width = owner, owner:GetHeight(), owner:GetWidth()
            state.points = {}
            for index = 1, owner:GetNumPoints() do
                state.points[index] = { owner:GetPoint(index) }
            end
            -- Pin the existing bottom-left corner so all extra height extends upward.
            local scale = UIParent:GetEffectiveScale() / owner:GetEffectiveScale()
            local bottomOffset = bottom - UIParent:GetBottom() * scale
            -- Mirror the bottom screen margin above the expanded chat frame.
            local expandedHeight = UIParent:GetHeight() * scale - 2 * bottomOffset
            owner:ClearAllPoints()
            owner:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT",
                left - UIParent:GetLeft() * scale, bottomOffset)
            owner:SetSize(state.width, math.max(state.height, expandedHeight))
        end
        SetChatArtworkVisible(true)
    end)
    hooksecurefunc(chatFrame, "UnfocusGamepad", RestoreChat)
    chatFrame:HookScript("OnHide", RestoreChat)
    driver:RegisterEvent("PLAYER_LOGOUT")
    driver:SetScript("OnEvent", RestoreChat)
end

-- Native hover transitions must not restart artwork fades after a focus transition.
for _, functionName in ipairs({ "FCF_FadeInChatFrame", "FCF_FadeOutChatFrame" }) do
    hooksecurefunc(functionName, function(chatFrame)
        local state = focusedChatFrames[chatFrame]
        if state then
            state.refreshArtwork()
            RefreshChatTab(chatFrame)
        end
    end)
end

-- Set message lifetime once per window, preserving native focus and scroll behavior.
local configuredChatFadeFrames = setmetatable({}, { __mode = "k" })
local function ConfigureChatMessageFade(chatFrame)
    if chatFrame and not configuredChatFadeFrames[chatFrame] then
        chatFrame:SetTimeVisible(30)
        configuredChatFadeFrames[chatFrame] = true
    end
end

-- Extend the native right anchor without moving the input's left edge or chat window.
local growingChatInputs = setmetatable({}, { __mode = "k" })
local function UpdateChatInputWidth(editBox)
    local state = growingChatInputs[editBox]
    if not state or not editBox:IsShown() then
        return
    end

    local scale = editBox:GetEffectiveScale()
    local left = editBox:GetLeft()
    local nativeRight = state.scrollBar:GetRight()
    local screenRight = UIParent:GetRight()
    if not left or not nativeRight or not screenRight then
        return
    end
    nativeRight = nativeRight * state.scrollBar:GetEffectiveScale() / scale + 8
    screenRight = (screenRight - 16) * UIParent:GetEffectiveScale() / scale

    local font, size, flags = editBox:GetFont()
    if not font then
        return
    end
    state.measure:SetFont(font, size, flags)
    state.measure:SetText(editBox:GetText())
    local insetLeft, insetRight = editBox:GetTextInsets()
    local desiredRight = left + insetLeft + state.measure:GetUnboundedStringWidth() + insetRight + 8
    local right = math.min(math.max(nativeRight, desiredRight), screenRight)
    local offset = 8 + right - nativeRight
    for index = 1, editBox:GetNumPoints() do
        local point, relativeTo, relativePoint, currentOffset = editBox:GetPoint(index)
        if point == "RIGHT" and relativeTo == state.scrollBar
            and relativePoint == "RIGHT" and currentOffset == offset then
            return
        end
    end
    -- Forever anchors RIGHT to the scrollbar and TOPLEFT to the chat frame.
    editBox:SetPoint("RIGHT", state.scrollBar, "RIGHT", offset, 0)
end

local function ConfigureGrowingChatInput(chatFrame)
    local editBox = chatFrame and chatFrame.editBox
    if not editBox or not chatFrame.ScrollBar then
        return
    end
    if not growingChatInputs[editBox] then
        local measure = editBox:CreateFontString(nil, "ARTWORK")
        measure:Hide()
        growingChatInputs[editBox] = { measure = measure, scrollBar = chatFrame.ScrollBar }
        editBox:HookScript("OnTextChanged", UpdateChatInputWidth)
        editBox:HookScript("OnShow", UpdateChatInputWidth)
    end
    -- Also follows font, header, scale, and chat-window layout changes.
    UpdateChatInputWidth(editBox)
end

-- Reveal all tabs in an expanded dock; otherwise reveal each only while hovered.
local function UpdateChatTabVisibility()
    for _, name in ipairs(CHAT_FRAMES or {}) do
        HideChatBackground(name)
        ConfigureChatInputBackground(_G[name])
        HookChatGamepadBack(_G[name])
        ConfigureGamepadChatFocus(_G[name])
        ConfigureChatMessageFade(_G[name])
        ConfigureGrowingChatInput(_G[name])
        if _G[name] then
            RefreshChatTab(_G[name])
        end
    end
end

local chatTabEvents = CreateFrame("Frame")
chatTabEvents:RegisterEvent("PLAYER_LOGIN")
chatTabEvents:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    UpdateChatTabVisibility()
    -- Blizzard also fades tabs; refresh like UITweaks and discover new tabs each pass.
    self.hoverTicker = C_Timer.NewTicker(0.1, UpdateChatTabVisibility)
end)

-- Use Forever's native opt-out: aura IDs can be secret in addon callbacks.
-- This disables automatic aura popups without reading auras or changing UI queues.
local gamepadSettings = CreateFrame("Frame")
gamepadSettings:RegisterEvent("PLAYER_LOGIN")
gamepadSettings:SetScript("OnEvent", function(self)
    -- Forever's XP popup is world text, outside the Lua CombatText frame.
    -- Overscaling moves it out of view, also suppressing other world text.
    for _, name in ipairs({ "WorldTextScale", "WorldTextScale_v2" }) do
        if C_CVar.GetCVar(name) ~= nil then
            C_CVar.SetCVar(name, "1000")
        end
    end
    -- Request the extended Classic zoom limit; the client enforces its cap.
    C_CVar.SetCVar("cameraDistanceMaxZoomFactor", "4")
    -- Native nameplate range is shared by enemy and enabled friendly plates.
    C_CVar.SetCVar("nameplateMaxDistance", "60")
    C_CVar.SetCVar("nameplatePlayerMaxDistance", "60")
    -- Avoid dispatching native aura setting callbacks on every reload.
    if C_CVar.GetCVar("GamepadShowAutoAuraTooltip") == "1" then
        C_CVar.SetCVar("GamepadShowAutoAuraTooltip", "0")
    end
    -- GameTooltip_OnShow hides item tooltips in focused menus when this is enabled.
    C_CVar.SetCVar("GamepadDisableTooltips", "0")
    -- Leave touchpad cursor movement to an external native-mouse mapper.
    C_CVar.SetCVar("GamePadTouchCursorEnable", "0")
    C_CVar.SetCVar("GamePadFactionColor", "0")
    C_CVar.SetCVar("GamePadOverlapMouseMs", "0")
    self:UnregisterEvent("PLAYER_LOGIN")
end)

-- Keep the beta's floating Issue Reporter panel hidden when it loads or reopens.
local hiddenIssueReporter
local hookedQuestReporter
local hiddenQuestSurveys = setmetatable({}, { __mode = "k" })

-- Quest reward feedback is a separate survey parented to UIParent, not the reporter.
local function HideQuestFeedback()
    local reporter = PTR_IssueReporter
    local surveys = reporter and reporter.Data and reporter.Data.FrameAttachedSurveyFrames
    local survey = surveys and QuestFrame and surveys[QuestFrame]
    if not survey then
        return
    end
    if not hiddenQuestSurveys[survey] then
        survey:HookScript("OnShow", function(self)
            self:Hide()
        end)
        hiddenQuestSurveys[survey] = true
    end
    survey:Hide()
end

local function HideIssueReporter()
    local reporter = PTR_IssueReporter
    if not reporter then
        return
    end
    if hiddenIssueReporter ~= reporter then
        reporter:HookScript("OnShow", function(self)
            self:Hide()
        end)
        hiddenIssueReporter = reporter
    end
    reporter:Hide()
    if hookedQuestReporter ~= reporter and reporter.PopFrameAttachedSurvey then
        hooksecurefunc(reporter, "PopFrameAttachedSurvey", HideQuestFeedback)
        hookedQuestReporter = reporter
    end
    HideQuestFeedback()
end

local reporterEvents = CreateFrame("Frame")
reporterEvents:RegisterEvent("ADDON_LOADED")
reporterEvents:RegisterEvent("PLAYER_LOGIN")
reporterEvents:SetScript("OnEvent", HideIssueReporter)
HideIssueReporter()

--@alpha@
-- Check ownership without reading restricted aura values or hooking native updates.
local buffChecks = CreateFrame("Frame")
buffChecks:RegisterEvent("PLAYER_ENTERING_WORLD")
buffChecks:RegisterEvent("PLAYER_REGEN_DISABLED")
buffChecks:RegisterEvent("PLAYER_REGEN_ENABLED")
buffChecks:SetScript("OnEvent", function(_, event)
    if not BuffFrame or not BuffFrame.auraFrames then return end
    local owners = {}
    for _, button in ipairs(BuffFrame.auraFrames) do
        for _, field in ipairs({ "buttonInfo", "timeLeft", "timeMod" }) do
            local secure, owner = issecurevariable(button, field)
            if not secure then owners[field] = owner or "unknown" end
        end
    end
    if type(ForeverTweaksDiagnostics) ~= "table" then ForeverTweaksDiagnostics = {} end
    local checks = ForeverTweaksDiagnostics.buffChecks or {}
    checks[event] = owners
    ForeverTweaksDiagnostics.buffChecks = checks
end)

-- Persist a bounded record of protected-action failures for diagnosis after reload.
local diagnosticEvents = CreateFrame("Frame")
diagnosticEvents:RegisterEvent("ADDON_ACTION_BLOCKED")
diagnosticEvents:RegisterEvent("ADDON_ACTION_FORBIDDEN")
-- Record field ownership along the native Bind/interact path without hooking
-- it or enabling client taint logging. Names and owners contain no unit data.
local function CaptureNativeTaint()
    local fields = {}
    local function Inspect(label, object)
        if type(object) ~= "table" then return end
        for key in pairs(object) do
            if type(key) == "string" then
                local secure, owner = issecurevariable(object, key)
                if not secure and #fields < 100 then
                    fields[#fields + 1] = label .. "." .. key .. ":" .. tostring(owner)
                end
            end
        end
    end
    for _, key in ipairs({ "GamepadActionBarEditFrame", "GamepadActionBarEditFrameMixin",
        "GamepadMainActionBarFrame", "GamepadMainActionBarFrameMixin", "GamepadMode",
        "GamepadSharedUtility", "GameTooltip", "GetCVarBool", "C_Item", "C_Container",
        "InputUtil", "InputDeviceIconSetManager" }) do
        local secure, owner = issecurevariable(_G, key)
        if not secure then fields[#fields + 1] = "global." .. key .. ":" .. tostring(owner) end
    end
    local bags = ContainerFrameCombinedBags
    local footer = bags and bags.gamepadFooter
    Inspect("bags", bags)
    Inspect("bagFooter", footer)
    Inspect("bagLegend", footer and footer.inputLegend)
    Inspect("navigation", SmartNavigation)
    Inspect("selectedButton", SmartNavigation and SmartNavigation.currentButton)
    Inspect("itemSelection", ItemButtonUtil)
    Inspect("itemAPI", C_Item)
    Inspect("containerAPI", C_Container)
    Inspect("tooltip", GameTooltip)
    local main = GamepadMainActionBarFrame
    local page = main and main.PageUnit
    local edit = GamepadActionBarEditFrame
    Inspect("actionTooltip", edit and edit.ActionTooltip)
    Inspect("main", main)
    Inspect("page", page)
    Inspect("edit", edit)
    Inspect("focus", GamepadMode and GamepadMode.FrameControlsManager)
    Inspect("mode", GamepadMode)
    local manager = GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
    Inspect("bindings", manager)
    Inspect("bindingStack", manager and manager.bindingSetStack)
    Inspect("coreListeners", manager and manager.coreBindingListenerFunctions)
    if page then
        Inspect("bars", page.actionBars)
        Inspect("overrides", page.overrideBars)
        for name, bar in pairs(page.actionBars or {}) do
            Inspect("bar." .. name, bar)
            Inspect("bar." .. name .. ".Left", bar.Left)
            Inspect("bar." .. name .. ".Right", bar.Right)
            if bar.Right then Inspect("bar." .. name .. ".interact", bar.Right.ActionButton1) end
        end
    end
    if edit then
        Inspect("bindFooter", edit.bindingModeFooter)
        Inspect("editFooter", edit.editModeFooter)
    end
    table.sort(fields)
    return fields
end
local firstInteractFailure
diagnosticEvents:SetScript("OnEvent", function(_, event, addon, action)
    if type(ForeverTweaksDiagnostics) ~= "table" then
        ForeverTweaksDiagnostics = {}
    end
    local entries = ForeverTweaksDiagnostics
    -- A single failure can repeat on every controller input and evict the
    -- original call stack. Keep the first occurrence per UI session.
    local interact = addon == "ForeverTweaks" and action == "SetPreferredGamepadInteractTarget()"
    if interact and firstInteractFailure then
        firstInteractFailure.count = firstInteractFailure.count + 1
        return
    end
    entries[#entries + 1] = {
        event = event,
        addon = addon,
        action = action,
        elapsed = GetTime(),
        combat = InCombatLockdown(),
        questShown = QuestFrame and QuestFrame:IsShown() or false,
        nativeTaint = CaptureNativeTaint(),
        stack = debugstack(2, 16, 16),
    }
    if interact then
        firstInteractFailure = entries[#entries]
        firstInteractFailure.count = 1
    end
    if #entries > 20 then
        table.remove(entries, entries[1] == firstInteractFailure and 2 or 1)
    end
end)

--@end-alpha@

-- Keep the combat HUD frames on the same opacity curve.
local combatOpacityFrames = {
    "PlayerFrame",
    "TargetFrame",
    "GamepadMainActionBarFrame",
    "EssentialCooldownViewer",
    "UtilityCooldownViewer",
    "BuffIconCooldownViewer",
    "BuffBarCooldownViewer",
    "CooldownViewerSettings",
    "PlayerCastingBarFrame",
    "GamepadPlayerCastingBarFrame",
}
local hookedOpacityFrames = setmetatable({}, { __mode = "k" })
local outOfCombatAlpha = 0.4
local inCombatAlpha = 0.7
local currentCombatAlpha = outOfCombatAlpha
local combatBlend = InCombatLockdown() and 1 or 0
local targetCombatBlend = combatBlend
local fadeDuration = 0.45
local fadeDriver = CreateFrame("Frame")

-- Track native cast-bar alpha separately so repeated updates never compound it.
local castBarNativeAlpha = setmetatable({}, { __mode = "k" })
local settingCastBarAlpha = false

local function ApplyCombatOpacity(frame)
    settingCastBarAlpha = true
    frame:SetAlpha(currentCombatAlpha * (castBarNativeAlpha[frame] or 1))
    settingCastBarAlpha = false
end

-- Catch both ApplyAlpha and direct SetAlpha calls without replacing Blizzard methods.
local function ApplyCastBarOpacity(frame, alpha)
    if settingCastBarAlpha then
        return
    end
    castBarNativeAlpha[frame] = alpha
    ApplyCombatOpacity(frame)
end

-- Native animation alpha bypasses SetAlpha; cap the hold and fade endpoints too.
local function UpdateCastBarFadeOpacity(frame)
    for _, name in ipairs({ "FadeOutAnim", "HoldFadeOutAnim" }) do
        local group = frame[name]
        if group then
            local animations = { group:GetAnimations() }
            for index, animation in ipairs(animations) do
                animation:SetFromAlpha(currentCombatAlpha)
                animation:SetToAlpha(index == #animations and 0 or currentCombatAlpha)
            end
        end
    end
end

local function RefreshCombatOpacity()
    currentCombatAlpha = outOfCombatAlpha + (inCombatAlpha - outOfCombatAlpha) * combatBlend
    for _, name in ipairs(combatOpacityFrames) do
        local frame = _G[name]
        if frame then
            if not hookedOpacityFrames[frame] then
                frame:HookScript("OnShow", ApplyCombatOpacity)
                if name == "PlayerCastingBarFrame" or name == "GamepadPlayerCastingBarFrame" then
                    castBarNativeAlpha[frame] = 1
                    hooksecurefunc(frame, "SetAlpha", ApplyCastBarOpacity)
                end
                if frame.UpdateSystemSettingOpacity and name:match("CooldownViewer$") then
                    -- Edit Mode reapplies its saved opacity after layout changes.
                    hooksecurefunc(frame, "UpdateSystemSettingOpacity", function()
                        ApplyCombatOpacity(frame)
                    end)
                end
                hookedOpacityFrames[frame] = true
            end
            if castBarNativeAlpha[frame] then
                UpdateCastBarFadeOpacity(frame)
            end
            ApplyCombatOpacity(frame)
        end
    end
end

-- One shared cosine ease keeps all frames synchronized and reverses from current opacity.
local function UpdateCombatOpacity(_, event)
    local desired = InCombatLockdown() and 1 or 0
    if event == "PLAYER_REGEN_DISABLED" then
        desired = 1
    elseif event == "PLAYER_REGEN_ENABLED" then
        desired = 0
    end

    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        fadeDriver:SetScript("OnUpdate", nil)
        combatBlend = desired
        targetCombatBlend = desired
    elseif desired ~= targetCombatBlend then
        targetCombatBlend = desired
        local startingBlend = combatBlend
        local elapsedTime = 0
        fadeDriver:SetScript("OnUpdate", function(self, elapsed)
            elapsedTime = elapsedTime + elapsed
            local progress = math.min(elapsedTime / fadeDuration, 1)
            local eased = (1 - math.cos(math.pi * progress)) / 2
            combatBlend = startingBlend + (desired - startingBlend) * eased
            RefreshCombatOpacity()
            if progress == 1 then
                self:SetScript("OnUpdate", nil)
            end
        end)
    end
    RefreshCombatOpacity()
end

local opacityEvents = CreateFrame("Frame")
opacityEvents:RegisterEvent("PLAYER_LOGIN")
opacityEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
opacityEvents:RegisterEvent("ADDON_LOADED")
opacityEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
opacityEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
opacityEvents:SetScript("OnEvent", UpdateCombatOpacity)
