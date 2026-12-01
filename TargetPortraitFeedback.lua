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
    elseif self:IsVisible() and UnitCanAttack("player", "target")
        and not (issecretvalue and (issecretvalue(action) or issecretvalue(flags)
            or issecretvalue(amount) or issecretvalue(school))) then
        CombatFeedback_OnCombatEvent(self, action, flags, amount, school)
    end
end)
