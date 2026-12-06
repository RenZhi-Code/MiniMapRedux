local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local Num, Swatch = BreakUpLargeNumbers, DataTexts.Swatch

local STANDING_COLOURS = {
    { 0.86, 0.16, 0.16 },
    { 0.93, 0.30, 0.18 },
    { 0.95, 0.55, 0.12 },
    { 0.98, 0.82, 0.16 },
    { 0.30, 0.85, 0.30 },
    { 0.10, 0.80, 0.62 },
    { 0.20, 0.62, 1.00 },
    { 0.70, 0.42, 1.00 },
}
local RENOWN = { 0.20, 0.62, 1.00 }
local PARAGON = { 0.70, 0.42, 1.00 }
local NONE = { 0.6, 0.6, 0.6 }

-- C_MajorFactions is missing on the classic clients, where IsMajorFaction is always false
local hasRenown = C_MajorFactions and C_MajorFactions.GetMajorFactionData

local rep = { factionID = 0, name = "", label = "", value = 0, max = 1, capped = false, colour = NONE, kind = "", reward = false, accountWide = false, nextLabel = nil }
local session = { factionID = 0, gained = 0, lastValue = 0, lastMax = 0, lastLabel = "" }

local function Standing(reaction)
    return _G["FACTION_STANDING_LABEL" .. reaction] or ""
end

local function Refresh()
    local data = C_Reputation.GetWatchedFactionData()
    if not data or data.factionID == 0 then
        rep.factionID, rep.name = 0, ""
        return
    end
    local id = data.factionID
    local minBar, maxBar, value = data.currentReactionThreshold, data.nextReactionThreshold, data.currentStanding
    local friend = C_GossipInfo.GetFriendshipReputation(id)
    rep.factionID, rep.name = id, data.name
    rep.reward, rep.capped, rep.nextLabel = false, false, nil
    rep.accountWide = C_Reputation.IsAccountWideReputation(id)

    if C_Reputation.IsFactionParagonForCurrentPlayer(id) then
        local current, threshold, _, pending = C_Reputation.GetFactionParagonInfo(id)
        minBar, maxBar, value = 0, threshold or 1, current and threshold and current % threshold or 0
        rep.kind, rep.label, rep.colour, rep.reward = "Paragon", "Paragon", PARAGON, pending
        rep.nextLabel = "Paragon reward"
    elseif hasRenown and C_Reputation.IsMajorFaction(id) then
        local major = C_MajorFactions.GetMajorFactionData(id)
        minBar, maxBar, value = 0, major.renownLevelThreshold, major.renownReputationEarned
        rep.kind, rep.label, rep.colour = "Renown", "Renown " .. major.renownLevel, RENOWN
        rep.capped = major.renownLevel >= major.maxLevel
        rep.nextLabel = not rep.capped and "Renown " .. (major.renownLevel + 1) or nil
    elseif friend and friend.friendshipFactionID > 0 then
        rep.kind, rep.label, rep.colour = "Friendship", friend.reaction, STANDING_COLOURS[5]
        if friend.nextThreshold then
            minBar, maxBar, value = friend.reactionThreshold, friend.nextThreshold, friend.standing
            local ranks = C_GossipInfo.GetFriendshipReputationRanks(id)
            if ranks and ranks.maxLevel > 0 then
                rep.label = string.format("%s (%d/%d)", friend.reaction, ranks.currentLevel, ranks.maxLevel)
            end
        else
            rep.capped = true
        end
    else
        rep.kind, rep.label = "", Standing(data.reaction)
        rep.colour = STANDING_COLOURS[data.reaction] or NONE
        rep.capped = data.reaction >= MAX_REPUTATION_REACTION or maxBar <= minBar
        rep.nextLabel = not rep.capped and Standing(data.reaction + 1) or nil
    end

    rep.max = math.max(maxBar - minBar, 1)
    rep.value = rep.capped and rep.max or math.max(value - minBar, 0)

    -- session gain for the watched faction; a level change means the bar wrapped
    if session.factionID ~= id then
        session.factionID, session.gained = id, 0
    elseif rep.label ~= session.lastLabel then
        session.gained = session.gained + math.max(session.lastMax - session.lastValue, 0) + rep.value
    elseif rep.value > session.lastValue then
        session.gained = session.gained + rep.value - session.lastValue
    end
    session.lastValue, session.lastMax, session.lastLabel = rep.value, rep.max, rep.label
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UPDATE_FACTION")
events:SetScript("OnEvent", Refresh)

local function Hex(c)
    return string.format("|cff%02x%02x%02x", (c[1] + (1 - c[1]) * 0.25) * 255, (c[2] + (1 - c[2]) * 0.25) * 255, (c[3] + (1 - c[3]) * 0.25) * 255)
end

local function Line(left, right)
    GameTooltip:AddDoubleLine(left, right, 0.72, 0.72, 0.76, 1, 1, 1)
end

local reputationDataText = {
    name = "Reputation",
    color = STANDING_COLOURS[8],
    icon = "Interface\\Icons\\Achievement_Reputation_01",
    update = function(frame)
        local c = rep.colour
        if rep.factionID == 0 then
            frame.text:SetText("Reputation: None")
        elseif rep.capped then
            frame.text:SetText(rep.label)
        elseif rep.reward then
            frame.text:SetFormattedText("%s |cff66dd77Reward!|r", rep.label)
        else
            frame.text:SetFormattedText("%s %d%%", rep.label, rep.value / rep.max * 100)
        end
        frame.text:SetTextColor(c[1], c[2], c[3])
    end,
    tooltip = function()
        if rep.factionID == 0 then
            GameTooltip:AddLine("Reputation", 1, 0.82, 0)
            GameTooltip:AddLine("No watched faction", 0.7, 0.7, 0.7)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Pick one in the reputation panel to track it here", 0.5, 0.5, 0.5)
            return
        end
        local c = rep.colour
        local hex = Hex(c)
        GameTooltip:AddDoubleLine(rep.name, rep.accountWide and "|cff888888Warband|r" or "", 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddLine(" ")
        Line(Swatch(c[1], c[2], c[3]) .. (rep.kind ~= "" and rep.kind or "Standing"), hex .. rep.label .. "|r")
        if rep.capped then
            Line("Progress", hex .. "Maxed|r")
        else
            Line("Progress", hex .. Num(rep.value) .. "|r |cff888888/ " .. Num(rep.max) .. string.format(" (%.1f%%)", rep.value / rep.max * 100) .. "|r")
            Line("Remaining", Num(rep.max - rep.value))
            if rep.nextLabel then Line("Next", rep.nextLabel) end
        end
        if rep.reward then
            Line("Reward", "|cff66dd77Ready to collect|r")
        end
        if session.gained > 0 then
            GameTooltip:AddLine(" ")
            Line("Gained this session", "|cff66dd77+" .. Num(session.gained) .. "|r")
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open the reputation panel", 0.5, 0.5, 0.5)
        GameTooltip:AddLine(" ")
        DataTexts.ShowTooltipBar(rep.value, rep.max, c[1], c[2], c[3])
    end,
    secureMacro = function() return MiniMapRedux.SecurePanelMacro("CharacterMicroButton", "CharacterFrame", "CharacterFrameTab2", "ReputationFrame") end,
    -- only used when the secure button could not be made
    onClick = function()
        if ToggleReputationFrame then
            ToggleReputationFrame()
        else
            ToggleCharacter("ReputationFrame")
        end
    end,
}

DataTexts:RegisterDataText("reputation", reputationDataText)
