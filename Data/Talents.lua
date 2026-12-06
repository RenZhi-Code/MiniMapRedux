local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE then return end

local ROLE_LABELS = { TANK = "Tank", HEALER = "Healer", DAMAGER = "DPS" }

local current = { index = 0, name = "", role = "" }
local specs = {}

local function Refresh()
    current.index = C_SpecializationInfo.GetSpecialization() or 0
    current.name, current.role = "", ""
    wipe(specs)
    -- the count was never moved under C_SpecializationInfo
    for i = 1, GetNumSpecializations() do
        local id, name, _, _, _, role = C_SpecializationInfo.GetSpecializationInfo(i)
        if id then
            specs[#specs + 1] = { index = i, name = name or "?", role = role or "" }
            if i == current.index then
                current.name, current.role = name or "Unknown", role or ""
            end
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
events:RegisterEvent("PLAYER_TALENT_UPDATE")
events:RegisterEvent("SPEC_INVOLUNTARILY_CHANGED")
events:SetScript("OnEvent", Refresh)

local talentsDataText = {
    name = "Talents",
    color = { 0.5, 0.5, 1 },
    icon = "Interface\\Icons\\Ability_Marksmanship",
    update = function(frame)
        if current.name ~= "" then
            frame.text:SetText("Talents: " .. current.name)
            frame.text:SetTextColor(0.5, 0.5, 1)
        else
            frame.text:SetText("Talents: None")
            frame.text:SetTextColor(0.7, 0.7, 0.7)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Specialization", 1, 1, 1)
        if current.name ~= "" then
            local role = ROLE_LABELS[current.role]
            GameTooltip:AddLine(role and current.name .. " - " .. role or current.name, 0.5, 0.5, 1)
            local _, _, desc = C_SpecializationInfo.GetSpecializationInfo(current.index)
            if desc and desc ~= "" then
                GameTooltip:AddLine(desc, 0.8, 0.8, 0.8, true)
            end
            if #specs > 1 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Available Specializations:", 0.8, 0.8, 0.8)
                for _, spec in ipairs(specs) do
                    local r = ROLE_LABELS[spec.role]
                    local label = r and string.format("%s (%s)", spec.name, r) or spec.name
                    if spec.index == current.index then
                        GameTooltip:AddLine("  " .. label, 0.3, 1, 0.3)
                    else
                        GameTooltip:AddLine("  " .. label, 0.7, 0.7, 0.7)
                    end
                end
            end
        else
            GameTooltip:AddLine("No specialization selected", 0.7, 0.7, 0.7)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Left-click: open talent panel", 0.8, 0.8, 0.8)
        if #specs > 1 then
            GameTooltip:AddLine("Right-click: swap specialization", 0.8, 0.8, 0.8)
        end
    end,
    onClick = function(_, button)
        if button == "RightButton" then
            if InCombatLockdown() then
                print("|cFFFF4444Cannot switch specialization in combat.|r")
                return
            end
            -- cycle to the spec after the current one
            for i, spec in ipairs(specs) do
                if #specs > 1 and spec.index == current.index then
                    local set = C_SpecializationInfo.SetSpecialization or SetSpecialization
                    set(specs[i % #specs + 1].index)
                    return
                end
            end
            return
        end
        if PlayerSpellsUtil and PlayerSpellsUtil.ToggleClassTalentFrame then
            PlayerSpellsUtil.ToggleClassTalentFrame()
        elseif ToggleTalentFrame then
            ToggleTalentFrame()
        end
    end,
}

DataTexts:RegisterDataText("talents", talentsDataText)
