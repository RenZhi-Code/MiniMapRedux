local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE then return end

local keystoneData = {
    hasKeystone = false,
    level = 0,
    mapID = 0,
    mapName = "",
    affixes = {},
    weeklyBest = 0,
    rating = 0,
}

local function GetKeystoneColor(level)
    if level >= 12 then return 1, 0.5, 0 end
    if level >= 10 then return 0.6, 0.2, 1 end
    if level >= 7 then return 0, 0.4, 1 end
    if level >= 4 then return 0, 0.8, 0 end
    return 0.8, 0.8, 0.8
end

local function RefreshKeystoneData()
    -- the challenge-mode id, not the world map id GetOwnedKeystoneMapID gives
    local mapID = C_MythicPlus.GetOwnedKeystoneChallengeMapID()
    local name = mapID and C_ChallengeMode.GetMapUIInfo(mapID)
    if name then
        keystoneData.hasKeystone = true
        keystoneData.mapID = mapID
        keystoneData.level = C_MythicPlus.GetOwnedKeystoneLevel() or 0
        keystoneData.mapName = name
    else
        keystoneData.hasKeystone = false
        keystoneData.level = 0
        keystoneData.mapID = 0
        keystoneData.mapName = ""
    end

    local weeklyBest = 0
    for _, id in ipairs(C_ChallengeMode.GetMapTable()) do
        local _, weekLevel = C_MythicPlus.GetWeeklyBestForMap(id)
        if weekLevel and weekLevel > weeklyBest then
            weeklyBest = weekLevel
        end
    end
    keystoneData.weeklyBest = weeklyBest
    keystoneData.rating = C_ChallengeMode.GetOverallDungeonScore()

    wipe(keystoneData.affixes)
    for _, affix in ipairs(C_MythicPlus.GetCurrentAffixes() or {}) do
        local affixName, desc = C_ChallengeMode.GetAffixInfo(affix.id)
        if affixName then
            table.insert(keystoneData.affixes, { name = affixName, desc = desc })
        end
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("CHALLENGE_MODE_MAPS_UPDATE")
eventFrame:RegisterEvent("CHALLENGE_MODE_MEMBER_INFO_UPDATED")
eventFrame:RegisterEvent("MYTHIC_PLUS_NEW_WEEKLY_RECORD")
-- a new key shows up as a bag change; the delayed event comes once per batch
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:SetScript("OnEvent", RefreshKeystoneData)

C_Timer.After(2, function()
    C_MythicPlus.RequestMapInfo()
    C_MythicPlus.RequestCurrentAffixes()
    RefreshKeystoneData()
end)

local keystoneDataText = {
    name = "Keystone",
    color = {0.6, 0.2, 1},
    icon = "Interface\\Icons\\INV_Relics_Hourglass",
    update = function(frame)
        if keystoneData.hasKeystone then
            local r, g, b = GetKeystoneColor(keystoneData.level)
            if keystoneData.rating > 0 then
                frame.text:SetFormattedText("+%d %s |cffffd700(%d)|r", keystoneData.level, keystoneData.mapName, keystoneData.rating)
            else
                frame.text:SetFormattedText("+%d %s", keystoneData.level, keystoneData.mapName)
            end
            frame.text:SetTextColor(r, g, b)
        elseif keystoneData.rating > 0 then
            frame.text:SetFormattedText("No Key |cffffd700(%d)|r", keystoneData.rating)
            frame.text:SetTextColor(0.5, 0.5, 0.5)
        else
            frame.text:SetText("No Key")
            frame.text:SetTextColor(0.5, 0.5, 0.5)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Mythic+ Keystone")

        if keystoneData.hasKeystone then
            local r, g, b = GetKeystoneColor(keystoneData.level)
            GameTooltip:AddLine(string.format("+%d %s", keystoneData.level, keystoneData.mapName), r, g, b)
        else
            GameTooltip:AddLine("No keystone in bags", 0.5, 0.5, 0.5)
        end

        if keystoneData.weeklyBest > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(string.format("Weekly Best: +%d", keystoneData.weeklyBest), 0.3, 1, 0.3)
        end

        if keystoneData.rating and keystoneData.rating > 0 then
            GameTooltip:AddLine(string.format("M+ Rating: %d", keystoneData.rating), 1, 0.8, 0.3)
        end

        if #keystoneData.affixes > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("This Week's Affixes:", 0.8, 0.8, 0.8)
            for _, affix in ipairs(keystoneData.affixes) do
                GameTooltip:AddLine("  " .. affix.name, 1, 1, 1)
            end
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open Group Finder", 0.8, 0.8, 0.8)
    end,
    secureMacro = function() return MiniMapRedux.SecurePanelMacro("LFDMicroButton", "PVEFrame", "PVEFrameTab1", "GroupFinderFrame") end,
    onClick = function()
        PVEFrame_ToggleFrame("GroupFinderFrame", LFDParentFrame)
    end,
}

DataTexts:RegisterDataText("keystone", keystoneDataText)
