-- Mirror the player portrait's hit text on the selected enemy.
local feedback = CreateFrame("Frame", nil, TargetFrame.TargetFrameContent.TargetFrameContentMain)
local text = feedback:CreateFontString(nil, "OVERLAY", "NumberFontNormalHuge")
text:SetPoint("CENTER", TargetFrame.TargetFrameContainer.Portrait)
text:Hide()
CombatFeedback_Initialize(feedback, text, 30)

feedback:RegisterEvent("PLAYER_TARGET_CHANGED")
feedback:RegisterUnitEvent("UNIT_COMBAT", "target")
feedback:SetScript("OnUpdate", CombatFeedback_OnUpdate)
feedback:SetScript("OnEvent", function(self, event, unit, action, flags, amount, school)
    if event == "PLAYER_TARGET_CHANGED" then
        text:Hide()
    elseif self:IsVisible() and UnitCanAttack("player", "target") then
        if issecretvalue and issecretvalue(amount) then
            -- The native renderer compares the amount. Let it style the event,
            -- then send numeric feedback straight to the display-only text API.
            CombatFeedback_OnCombatEvent(self, action, flags, 1, school)
            if action == "WOUND" or action == "HEAL" or action == "ENERGIZE" then
                if action == "WOUND" and (flags == "ABSORB" or flags == "BLOCK" or flags == "RESIST") then
                    text:SetText(CombatFeedbackText[flags])
                else
                    text:SetFormattedText("%d", amount)
                end
            end
        else
            CombatFeedback_OnCombatEvent(self, action, flags, amount, school)
        end
    end
end)
