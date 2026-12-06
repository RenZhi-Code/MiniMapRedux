local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE or not C_MajorFactions then return end

local renownData = {
    factions = {},
    totalMaxed = 0,
    lowestFaction = nil,
}

local function RefreshRenownData()
    wipe(renownData.factions)
    renownData.totalMaxed = 0
    renownData.lowestFaction = nil

    -- same list the expansion landing page shows
    for _, factionID in ipairs(C_MajorFactions.GetMajorFactionIDs(LE_EXPANSION_LEVEL_CURRENT)) do
        local data = C_MajorFactions.GetMajorFactionData(factionID)
        if data and data.isUnlocked then
            local entry = {
                name = data.name,
                level = data.renownLevel,
                maxLevel = data.maxLevel,
                -- reputation within the current level, not the level cap
                earned = data.renownReputationEarned,
                needed = data.renownLevelThreshold,
                isMaxed = C_MajorFactions.HasMaximumRenown(factionID),
            }
            table.insert(renownData.factions, entry)
            if entry.isMaxed then
                renownData.totalMaxed = renownData.totalMaxed + 1
            end
            if not renownData.lowestFaction or entry.level < renownData.lowestFaction.level then
                renownData.lowestFaction = entry
            end
        end
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("MAJOR_FACTION_RENOWN_LEVEL_CHANGED")
eventFrame:RegisterEvent("MAJOR_FACTION_UNLOCKED")
eventFrame:RegisterEvent("UPDATE_FACTION")
eventFrame:SetScript("OnEvent", RefreshRenownData)

local renownDataText = {
    name = "Renown",
    color = {0.3, 0.8, 1},
    icon = "Interface\\Icons\\Achievement_Reputation_01",
    update = function(frame)
        if #renownData.factions == 0 then
            frame.text:SetText("Renown: --")
            frame.text:SetTextColor(0.5, 0.5, 0.5)
        elseif renownData.totalMaxed == #renownData.factions then
            frame.text:SetText("Renown: All Maxed")
            frame.text:SetTextColor(0.3, 1, 0.3)
        else
            -- the one furthest behind
            local faction = renownData.lowestFaction
            frame.text:SetFormattedText("%s: %d", faction.name, faction.level)
            frame.text:SetTextColor(0.3, 0.8, 1)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Renown")

        if #renownData.factions == 0 then
            GameTooltip:AddLine("No renown factions found", 0.5, 0.5, 0.5)
            return
        end

        GameTooltip:AddLine(string.format("Maxed: %d/%d", renownData.totalMaxed, #renownData.factions), 0.8, 0.8, 0.8)

        for _, faction in ipairs(renownData.factions) do
            local g = faction.isMaxed and 0.3 or 1
            GameTooltip:AddLine(string.format("  %s: %d/%d%s", faction.name, faction.level, faction.maxLevel, faction.isMaxed and " (Max)" or ""), g, 1, g)
        end

        local focus = renownData.lowestFaction
        if focus and focus.isMaxed then
            GameTooltip:AddLine(" ")
            DataTexts.ShowTooltipBar(1, 1, 0.3, 1, 0.3)
        elseif focus and focus.needed > 0 then
            GameTooltip:AddLine(string.format("%s: %d / %d to level %d", focus.name, focus.earned, focus.needed, focus.level + 1), 0.6, 0.6, 0.6)
            GameTooltip:AddLine(" ")
            DataTexts.ShowTooltipBar(focus.earned, focus.needed, 0.3, 0.8, 1)
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open Reputation panel", 0.8, 0.8, 0.8)
        GameTooltip:AddLine(" ")
    end,
    secureMacro = function() return MiniMapRedux.SecurePanelMacro("CharacterMicroButton", "CharacterFrame", "CharacterFrameTab2", "ReputationFrame") end,
    onClick = function()
        ToggleCharacter("ReputationFrame")
    end,
}

DataTexts:RegisterDataText("renown", renownDataText)
