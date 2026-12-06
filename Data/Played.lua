local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local playedData = {
    totalPlayed = 0,
    levelPlayed = 0,
    received = false,
}

-- chat frames print /played from their TIME_PLAYED_MSG handler, before any message filter
-- runs, so our own request mutes the event on them until the answer is in
local muted = {}

local function Mute(frame)
    if frame:IsEventRegistered("TIME_PLAYED_MSG") then
        frame:UnregisterEvent("TIME_PLAYED_MSG")
        muted[#muted + 1] = frame
    end
end

local function Unmute()
    for i = #muted, 1, -1 do
        muted[i]:RegisterEvent("TIME_PLAYED_MSG")
        muted[i] = nil
    end
end

local function RequestPlayedTime()
    if #muted == 0 then
        ChatFrameUtil.ForEachChatFrame(Mute)
        -- no answer (throttled): give chat its event back anyway
        C_Timer.After(5, Unmute)
    end
    RequestTimePlayed()
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("TIME_PLAYED_MSG")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "TIME_PLAYED_MSG" then
        local totalTime, levelTime = ...
        playedData.totalPlayed = totalTime or 0
        playedData.levelPlayed = levelTime or 0
        playedData.received = true
        -- next frame, so the chat frames can't still be handed this same event
        C_Timer.After(0, Unmute)
    else
        -- once per session; the first loading screen is enough
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        if not playedData.received then C_Timer.After(5, RequestPlayedTime) end
    end
end)

local function FormatPlayedTime(seconds)
    if not seconds or seconds == 0 then return "0m" end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local mins = math.floor((seconds % 3600) / 60)

    if days > 0 then
        return string.format("%dd %dh", days, hours)
    elseif hours > 0 then
        return string.format("%dh %dm", hours, mins)
    else
        return string.format("%dm", mins)
    end
end

local playedDataText = {
    name = "Played",
    color = {0.8, 0.6, 1},
    icon = "Interface\\Icons\\Spell_Holy_BorrowedTime",
    update = function(frame)
        if playedData.received then
            frame.text:SetText("Played: " .. FormatPlayedTime(playedData.totalPlayed))
            frame.text:SetTextColor(0.8, 0.6, 1)
        else
            frame.text:SetText("Played: --")
            frame.text:SetTextColor(0.5, 0.5, 0.5)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Time Played")

        if not playedData.received then
            GameTooltip:AddLine("Waiting for data...", 0.5, 0.5, 0.5)
            RequestPlayedTime()
            return
        end

        local totalDays = math.floor(playedData.totalPlayed / 86400)
        local totalHours = math.floor((playedData.totalPlayed % 86400) / 3600)
        local totalMins = math.floor((playedData.totalPlayed % 3600) / 60)
        GameTooltip:AddLine(string.format("Total: %d days, %d hours, %d minutes", totalDays, totalHours, totalMins), 1, 1, 1)

        local levelDays = math.floor(playedData.levelPlayed / 86400)
        local levelHours = math.floor((playedData.levelPlayed % 86400) / 3600)
        local levelMins = math.floor((playedData.levelPlayed % 3600) / 60)
        GameTooltip:AddLine(string.format("This Level: %d days, %d hours, %d minutes", levelDays, levelHours, levelMins), 0.8, 0.8, 0.8)

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to refresh", 0.8, 0.8, 0.8)
    end,
    onClick = RequestPlayedTime,
}

DataTexts:RegisterDataText("played", playedDataText)
