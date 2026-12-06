local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE then return end

local professions = {}
local barText = ""

local function Refresh()
    wipe(professions)
    -- returns have holes for unlearned slots, so ipairs would stop early
    for i = 1, 5 do
        local index = select(i, GetProfessions())
        if index then
            local name, _, skill, max = GetProfessionInfo(index)
            if name then
                professions[#professions + 1] = { name = name, skill = skill or 0, max = max or 0, primary = i <= 2 }
            end
        end
    end

    local parts = {}
    for _, p in ipairs(professions) do
        if p.primary then parts[#parts + 1] = string.format("%s %d/%d", p.name, p.skill, p.max) end
    end
    barText = table.concat(parts, " | ")
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "SKILL_LINES_CHANGED", "TRADE_SKILL_LIST_UPDATE" }) do
    if C_EventUtils.IsEventValid(e) then events:RegisterEvent(e) end
end
events:SetScript("OnEvent", Refresh)

local function AddSection(label, primary)
    local first = true
    for _, p in ipairs(professions) do
        if p.primary == primary then
            if first then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(label, 0.8, 0.8, 0.8)
                first = false
            end
            local pct = p.max > 0 and p.skill / p.max * 100 or 0
            if pct >= 100 then
                GameTooltip:AddLine(string.format("  %s: %d / %d (%.0f%%)", p.name, p.skill, p.max, pct), 0.3, 1, 0.3)
            else
                GameTooltip:AddLine(string.format("  %s: %d / %d (%.0f%%)", p.name, p.skill, p.max, pct), 1, 1, 1)
            end
        end
    end
end

local profDataText = {
    name = "Professions",
    color = { 1, 0.6, 0 },
    icon = "Interface\\Icons\\Trade_Engineering",
    update = function(frame)
        if barText ~= "" then
            frame.text:SetText(barText)
            frame.text:SetTextColor(1, 0.6, 0)
        elseif professions[1] then
            local p = professions[1]
            frame.text:SetFormattedText("%s %d/%d", p.name, p.skill, p.max)
            frame.text:SetTextColor(0.8, 0.8, 0.8)
        else
            frame.text:SetText("No Professions")
            frame.text:SetTextColor(0.5, 0.5, 0.5)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Professions")
        if #professions == 0 then
            GameTooltip:AddLine("No professions learned", 0.5, 0.5, 0.5)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Visit a profession trainer to learn one", 0.8, 0.8, 0.8)
        else
            AddSection("Primary:", true)
            AddSection("Secondary:", false)
            -- bar follows the first primary, or whatever comes first
            local focus
            for _, p in ipairs(professions) do
                if p.primary then focus = p break end
            end
            focus = focus or professions[1]
            if focus.max > 0 then
                GameTooltip:AddLine(" ")
                if focus.skill >= focus.max then
                    DataTexts.ShowTooltipBar(focus.skill, focus.max, 0.3, 1, 0.3)
                else
                    DataTexts.ShowTooltipBar(focus.skill, focus.max, 1, 0.6, 0)
                end
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open Professions", 0.8, 0.8, 0.8)
        GameTooltip:AddLine(" ")
    end,
    onClick = function()
        if ProfessionsFrame and ProfessionsFrame:IsShown() then
            HideUIPanel(ProfessionsFrame)
        elseif ToggleProfessionsBook then
            ToggleProfessionsBook()
        end
    end,
}

DataTexts:RegisterDataText("professions", profDataText)
