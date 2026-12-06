local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE then return end

local pvpData = {
    brackets = {},
    highestRating = 0,
    highestBracket = "",
    honorLevel = 0,
}

-- GetPersonalRatedInfo indexes, in the order blizzard's pvp ui lists them
local BRACKETS = {
    { id = 7, name = "Solo Shuffle" },
    { id = 9, name = "Blitz" },
    { id = 1, name = "2v2" },
    { id = 2, name = "3v3" },
    { id = 4, name = "10v10" },
}

local function GetRatingColor(rating)
    -- gladiator, duelist, rival, challenger, combatant
    if rating >= 2400 then return 1, 0.5, 0 end
    if rating >= 2100 then return 0.6, 0.2, 1 end
    if rating >= 1800 then return 0, 0.4, 1 end
    if rating >= 1400 then return 0, 0.8, 0 end
    if rating > 0 then return 1, 1, 1 end
    return 0.5, 0.5, 0.5
end

local function RefreshPvPData()
    pvpData.brackets = {}
    pvpData.highestRating = 0
    pvpData.highestBracket = ""

    pvpData.honorLevel = UnitHonorLevel("player") or 0
    for i, b in ipairs(BRACKETS) do
        local rating, seasonBest, _, seasonPlayed, seasonWon = GetPersonalRatedInfo(b.id)
        if rating then
            pvpData.brackets[i] = {
                name = b.name,
                rating = rating,
                seasonBest = seasonBest or 0,
                seasonPlayed = seasonPlayed or 0,
                seasonWon = seasonWon or 0,
            }
            if rating > pvpData.highestRating then
                pvpData.highestRating = rating
                pvpData.highestBracket = b.name
            end
        end
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PVP_RATED_STATS_UPDATE")
eventFrame:RegisterEvent("HONOR_LEVEL_UPDATE")
eventFrame:SetScript("OnEvent", function(_, event)
    -- ratings stay empty until asked for; the answer comes back as PVP_RATED_STATS_UPDATE
    if event == "PLAYER_ENTERING_WORLD" and RequestRatedInfo then RequestRatedInfo() end
    RefreshPvPData()
end)

local pvpDataText = {
    name = "PvP Rating",
    color = {1, 0.3, 0.3},
    icon = "Interface\\Icons\\Achievement_PVP_A_01",
    update = function(frame)
        if pvpData.highestRating > 0 then
            local r, g, b = GetRatingColor(pvpData.highestRating)
            frame.text:SetFormattedText("PvP: %d %s", pvpData.highestRating, pvpData.highestBracket)
            frame.text:SetTextColor(r, g, b)
        else
            frame.text:SetFormattedText("Honor: %d", pvpData.honorLevel)
            frame.text:SetTextColor(0.8, 0.5, 0.5)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("PvP Information")
        GameTooltip:AddLine(string.format("Honor Level: %d", pvpData.honorLevel), 1, 0.8, 0.3)

        local hasBrackets = false
        for i = 1, #BRACKETS do
            local bracket = pvpData.brackets[i]
            if bracket and bracket.rating > 0 then
                if not hasBrackets then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine("Rated Brackets:", 0.8, 0.8, 0.8)
                    hasBrackets = true
                end

                local r, g, b = GetRatingColor(bracket.rating)
                GameTooltip:AddLine(string.format("  %s: %d", bracket.name, bracket.rating), r, g, b)

                if bracket.seasonBest > bracket.rating then
                    GameTooltip:AddLine(string.format("    Season Best: %d", bracket.seasonBest), 0.6, 0.6, 0.6)
                end

                local winRate = bracket.seasonPlayed > 0 and (bracket.seasonWon / bracket.seasonPlayed * 100) or 0
                GameTooltip:AddLine(string.format("    Season: %dW/%dL (%.0f%%)", bracket.seasonWon, bracket.seasonPlayed - bracket.seasonWon, winRate), 0.6, 0.6, 0.6)
            end
        end

        if not hasBrackets then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("No rated games played this season", 0.5, 0.5, 0.5)
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open PvP panel", 0.8, 0.8, 0.8)
    end,
    secureMacro = function() return MiniMapRedux.SecurePanelMacro("LFDMicroButton", "PVEFrame", "PVEFrameTab2", "PVPUIFrame") end,
    -- only used when the secure button could not be made
    onClick = function()
        TogglePVPUI()
    end,
}

DataTexts:RegisterDataText("pvprating", pvpDataText)
