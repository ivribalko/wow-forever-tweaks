-- Mark the most valuable selectable quest rewards with coin textures on the reward buttons.
local observer = CreateFrame("Frame")
local markers = {}

local function HideMarkers()
    for _, marker in pairs(markers) do
        marker:Hide()
    end
end

local function ShowMarker(button)
    local icon = button.Icon
    if not icon or not icon:IsVisible() then return end

    -- Inherit the reward's clipping and draw order beneath item tooltips.
    local marker = markers[button]
    if not marker then
        marker = button:CreateTexture(nil, "OVERLAY", nil, 7)
        marker:SetAtlas("coin-gold")
        marker:SetSize(14, 14)
        marker:SetPoint("TOPLEFT", icon, "TOPLEFT", 3, -3)
        markers[button] = marker
    end
    marker:Show()
end

local function Refresh()
    HideMarkers()
    if not UIParent:IsVisible() or not QuestFrameRewardPanel or not QuestFrameRewardPanel:IsVisible()
        or not QuestInfoFrame or QuestInfoFrame.questLog then return end

    local count = GetNumQuestChoices()
    if not count or count < 2 then return end
    local values, highest = {}, 0
    for index = 1, count do
        local link = GetQuestItemLink("choice", index)
        local _, _, quantity = GetQuestItemInfo("choice", index)
        if not link or not quantity then return end
        local price = select(11, C_Item.GetItemInfo(link))
        -- Retry while item data loads; a partial list could mark the wrong reward.
        if not price then return end
        values[index] = price * quantity
        highest = math.max(highest, values[index])
    end
    if highest <= 0 then return end

    local rewards = QuestInfoFrame.rewardsFrame
    if not rewards or not rewards.RewardButtons then return end
    for _, button in ipairs(rewards.RewardButtons) do
        if button:IsVisible() and button.type == "choice" and values[button:GetID()] == highest then
            ShowMarker(button)
        end
    end
end

-- Read native state every frame so ready rewards appear on the first visual
-- update, without a timer delay, hooks, or native controller registrations.
observer:SetScript("OnUpdate", Refresh)
