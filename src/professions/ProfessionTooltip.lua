-- Preview the selected crafting result with native equipped-item comparisons.
local _, addon = ...
local events = CreateFrame("Frame")
local installed = false

local rankLabels = {}
local originalWidths = {}

local function ShowRecipeRanks(row, node)
    local thresholds = rankLabels[row]
    if thresholds then
        thresholds:Hide()
    end
    local data = node:GetData()
    if not data.recipeInfo or not ForeverTweaksRecipeThresholdsEnabled then
        return
    end

    local recipe = Professions.GetHighestLearnedRecipe(data.recipeInfo) or data.recipeInfo
    local ranks = addon.recipeSkillRanks[recipe.skillLineAbilityID]
    if not ranks then
        return
    end

    local yellow, grey = ranks[1], ranks[2]
    local green = math.floor((yellow + grey) / 2)
    if not thresholds then
        thresholds = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight_NoShadow")
        thresholds:SetJustifyH("RIGHT")
        rankLabels[row] = thresholds
    end

    local rightInset = 4
    if row.LockedIcon:IsShown() then
        rightInset = rightInset + row.LockedIcon:GetWidth()
    end
    thresholds:SetPoint("RIGHT", row, "RIGHT", -rightInset, 0)
    thresholds:SetFormattedText("|cffffff00%d|r/|cff40ff40%d|r/|cffaaaaaa%d|r", yellow, green, grey)
    thresholds:Show()

    local label = row.Label
    originalWidths[row] = label:GetWidth()
    local available = row:GetWidth() - row.SkillUps:GetWidth() - rightInset
        - thresholds:GetStringWidth() - 8
    if row.Count:IsShown() then
        available = available - row.Count:GetStringWidth()
    end
    label:SetWidth(math.max(1, math.min(available, label:GetUnboundedStringWidth())))
end

local function InstallThresholdFilter(list)
    local checkbox = CreateFrame("CheckButton", nil, UIParent, "BackdropTemplate")
    -- The native menu dismisses on an outside mouse-down. Handle the press
    -- before polling hides this independent row; mouse-up can arrive later.
    checkbox:RegisterForClicks("LeftButtonDown")
    checkbox:SetHeight(32)
    checkbox:SetClampedToScreen(true)
    checkbox:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    checkbox:SetBackdropColor(0, 0, 0, 0.95)
    checkbox:SetBackdropBorderColor(1, 0.82, 0)
    local box = checkbox:CreateTexture(nil, "ARTWORK")
    box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    box:SetSize(26, 26)
    box:SetPoint("LEFT", 6, 0)
    local check = checkbox:CreateTexture(nil, "OVERLAY")
    check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check:SetAllPoints(box)
    checkbox:SetCheckedTexture(check)
    local label = checkbox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", box, "RIGHT", 2, 0)
    label:SetText("Recipe Skill Thresholds")
    checkbox:SetScript("OnClick", function(self)
        ForeverTweaksRecipeThresholdsEnabled = not ForeverTweaksRecipeThresholdsEnabled
        self:SetChecked(ForeverTweaksRecipeThresholdsEnabled)
        list.ScrollBox:ForEachFrame(function(row, node)
            if not ForeverTweaksRecipeThresholdsEnabled and rankLabels[row] and rankLabels[row]:IsShown() then
                row.Label:SetWidth(originalWidths[row])
            end
            ShowRecipeRanks(row, node)
        end)
    end)
    checkbox:Hide()

    local driver = CreateFrame("Frame", nil, list)
    driver:SetScript("OnHide", function() checkbox:Hide() end)
    driver:SetScript("OnUpdate", function()
        local menu = list.FilterDropdown.menu
        if not menu or not menu:IsVisible() then
            checkbox:Hide()
            return
        end
        local left, bottom, width, height = menu:GetRect()
        if not left or not bottom then
            checkbox:Hide()
            return
        end
        checkbox:SetScale(menu:GetEffectiveScale() / UIParent:GetEffectiveScale())
        checkbox:SetWidth(math.max(width, 180))
        checkbox:SetFrameStrata(menu:GetFrameStrata())
        checkbox:SetFrameLevel(menu:GetFrameLevel() + 30)
        checkbox:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom + height)
        checkbox:SetChecked(ForeverTweaksRecipeThresholdsEnabled == true)
        addon.SyncOverlayAlpha(checkbox, list, menu)
        checkbox:Show()
    end)
end

local function InstallProfessionTooltip()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local form = page and page.SchematicForm
    if installed or not form then
        return
    end
    installed = true

    InstallThresholdFilter(page.RecipeList)
    local scrollBox = page.RecipeList.ScrollBox
    scrollBox:ForEachFrame(ShowRecipeRanks)
    ScrollUtil.AddInitializedFrameCallback(scrollBox, function(_, row, node)
        ShowRecipeRanks(row, node)
    end, events)

    local tooltip = CreateFrame("GameTooltip", "ForeverTweaksRecipeTooltip", UIParent, "GameTooltipTemplate")
    tooltip:SetFrameStrata("TOOLTIP")
    tooltip:SetClampedToScreen(true)
    tooltip:EnableMouse(false)
    tooltip.shoppingTooltips = {}
    for index = 1, 2 do
        local comparison = CreateFrame("GameTooltip", "ForeverTweaksRecipeComparison" .. index,
            UIParent, "ShoppingTooltipTemplate")
        comparison:SetFrameStrata("TOOLTIP")
        comparison:SetClampedToScreen(true)
        comparison:EnableMouse(false)
        comparison:Hide()
        tooltip.shoppingTooltips[index] = comparison
    end
    tooltip:Hide()

    local function HidePreview()
        tooltip:Hide()
        -- Clear only this preview's comparison state, preserving other item tooltips.
        TooltipComparisonManager:Clear(tooltip)
        for _, comparison in ipairs(tooltip.shoppingTooltips) do
            comparison:Hide()
        end
    end

    local function UpdatePreview()
        local recipe = form:GetRecipeInfo()
        if not form:IsVisible() or not recipe or not form.recipeSchematic or not form.transaction
            or not form.OutputIcon:IsShown() or form.isRecraft or form.isInspection
            or GameTooltip:IsShown() then
            HidePreview()
            return
        end

        -- Match the output icon's native OnEnter data, including reagent allocations.
        local reagents = form.transaction:CreateCraftingReagentInfoTbl()
        tooltip:SetOwner(form.OutputIcon, "ANCHOR_NONE")
        tooltip:ClearAllPoints()
        tooltip:SetPoint("TOPLEFT", ProfessionsFrame, "TOPRIGHT", 8, -40)
        tooltip:SetRecipeResultItem(form.recipeSchematic.recipeID, reagents,
            form.transaction:GetAllocationItemGUID(), form:GetCurrentRecipeLevel(),
            form:GetOutputOverrideQualityID())

        local data = tooltip:GetPrimaryTooltipData()
        if not data then
            HidePreview()
            return
        end
        tooltip:Show()
        TooltipComparisonManager:Clear(tooltip)
        GameTooltip_ShowCompareItem(tooltip)
    end

    -- A child driver stops with the crafting form; native hover tooltips take priority.
    -- Rebuilding also handles delayed item data, changed reagents, and equipped gear.
    local driver = CreateFrame("Frame", nil, form)
    local elapsedTime = 0
    driver:SetScript("OnUpdate", function(_, elapsed)
        elapsedTime = elapsedTime + elapsed
        if elapsedTime >= 0.2 then
            elapsedTime = 0
            UpdatePreview()
        end
    end)
    driver:SetScript("OnHide", HidePreview)
    hooksecurefunc(form, "Init", function()
        HidePreview()
        elapsedTime = 0.2
    end)

    events:UnregisterAllEvents()
end

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", InstallProfessionTooltip)
InstallProfessionTooltip()
