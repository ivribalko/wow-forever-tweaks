-- Maintain the General Target macro and retire the generated refreshment macro.
local driver = CreateFrame("Frame")
local water = { 231778, 22018, 8079, 8078, 8077, 3772, 2136, 2288, 5350 }
local food = { 22895, 8076, 8075, 1487, 1114, 1113, 5349 }

local function ItemBody(items)
    local lines = {}
    for _, itemID in ipairs(items) do
        lines[#lines + 1] = "/use item:" .. itemID
    end
    return table.concat(lines, "\n")
end

local macroName = "Use Conjured All"
local body = ItemBody(water) .. "\n" .. ItemBody(food)
local chainedBody = "/click ForeverTweaksUseConjuredWater\n/click ForeverTweaksUseConjuredFood"
local function Normalize(body)
    return body and body:gsub("\r\n", "\n"):gsub("\n+$", "")
end

local function RemoveConjuredMacro()
    local _, count = GetNumMacros()
    local base = Constants.MacroConsts.MAX_ACCOUNT_MACROS
    for index = base + 1, base + count do
        local name, _, saved = GetMacroInfo(index)
        if name == macroName then
            local text = Normalize(saved)
            if text ~= body and text ~= chainedBody then return end
            for other = index + 1, base + count do
                if GetMacroInfo(other) == macroName then return end
            end
            DeleteMacro(index)
            if select(2, GetNumMacros()) ~= count - 1 then return end
            for slot, entry in pairs(ForeverTweaksQuickMenu or {}) do
                if type(entry) == "table" and entry.kind == "macro" and entry.character
                    and entry.name == macroName and Normalize(entry.body) == text then
                    ForeverTweaksQuickMenu[slot] = nil
                end
            end
            return
        end
    end
end

-- Only create a missing General macro. Never rewrite the user's search text.
local function EnsureTarget()
    local count = GetNumMacros()
    for index = 1, count do
        if GetMacroInfo(index) == "Target" then return end
    end
    if count < Constants.MacroConsts.MAX_ACCOUNT_MACROS then
        CreateMacro("Target", "Ability_Hunter_SniperShot", [[/cleartarget
/target Target Name
/tm !8]], false)
    end
end

driver:RegisterEvent("PLAYER_LOGIN")
driver:SetScript("OnEvent", function(self)
    if InCombatLockdown() or GetCursorInfo() then
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        self:RegisterEvent("CURSOR_CHANGED")
        return
    end
    self:UnregisterAllEvents()
    RemoveConjuredMacro()
    EnsureTarget()
end)
