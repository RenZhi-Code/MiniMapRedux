local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local Num, Swatch = BreakUpLargeNumbers, DataTexts.Swatch

-- bar colours, also used for the matching tooltip keys
local PROGRESS = { 0.62, 0.42, 1 }
local QUEST = { 1, 0.59, 0 }
local RESTED = { 0.31, 0.56, 1 }

local xp = { level = 0, maxLevel = 60, current = 0, max = 1, rested = 0, renown = 0, covenant = 0 }
local quests = { total = 0, ready = 0, readyCount = 0, dirty = true }

local hasCovenants = C_Covenants and C_Covenants.GetActiveCovenantID and C_CovenantSanctumUI and C_CovenantSanctumUI.GetRenownLevel

-- last WINDOW seconds of gains, so a break doesn't drag the hourly rate down
local WINDOW, SLOTS = 900, 120
local gainTime, gainAmount, head = {}, {}, 0
local lastXP, lastMax

local function RecordGain()
    local cur, max = UnitXP("player") or 0, UnitXPMax("player") or 0
    if lastXP then
        local gained = cur >= lastXP and cur - lastXP or (lastMax - lastXP) + cur
        if gained > 0 then
            head = head % SLOTS + 1
            gainTime[head], gainAmount[head] = GetTime(), gained
        end
    end
    lastXP, lastMax = cur, max
end

local function HourlyRate()
    local now, sum, oldest = GetTime(), 0, nil
    for i = 1, #gainTime do
        if now - gainTime[i] <= WINDOW then
            sum = sum + gainAmount[i]
            if not oldest or gainTime[i] < oldest then oldest = gainTime[i] end
        end
    end
    if not oldest then return 0 end
    -- at least a minute, so one quest reward isn't an absurd rate
    return sum / math.max(60, now - oldest) * 3600
end

local modernLog = C_QuestLog and C_QuestLog.GetQuestIDForLogIndex

local function ScanQuests()
    quests.total, quests.ready, quests.readyCount = 0, 0, 0
    local entries = modernLog and C_QuestLog.GetNumQuestLogEntries() or GetNumQuestLogEntries()
    for i = 1, entries do
        local questID, complete
        if modernLog then
            questID = C_QuestLog.GetQuestIDForLogIndex(i)
            complete = questID and questID > 0 and (C_QuestLog.ReadyForTurnIn(questID) or C_QuestLog.IsComplete(questID))
        else
            local _, _, _, isHeader, _, isComplete, _, id = GetQuestLogTitle(i)
            if not isHeader then questID, complete = id, isComplete == 1 end
        end
        local reward = questID and questID > 0 and GetQuestLogRewardXP(questID) or 0
        if reward > 0 then
            quests.total = quests.total + reward
            if complete then
                quests.ready = quests.ready + reward
                quests.readyCount = quests.readyCount + 1
            end
        end
    end
    quests.dirty = false
end

local function Refresh()
    xp.level = UnitLevel("player")
    xp.maxLevel = GetMaxPlayerLevel()
    xp.current = UnitXP("player") or 0
    xp.max = math.max(UnitXPMax("player") or 1, 1)
    xp.rested = GetXPExhaustion() or 0
    xp.covenant, xp.renown = 0, 0
    if hasCovenants then
        xp.covenant = C_Covenants.GetActiveCovenantID() or 0
        if xp.covenant > 0 then
            xp.renown = C_CovenantSanctumUI.GetRenownLevel() or 0
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_XP_UPDATE")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("UPDATE_EXHAUSTION")
events:RegisterEvent("QUEST_LOG_UPDATE")
if hasCovenants then
    events:RegisterEvent("COVENANT_SANCTUM_RENOWN_LEVEL_CHANGED")
end
events:SetScript("OnEvent", function(_, event)
    -- quest log updates come in bursts; the scan waits until the text next draws
    if event == "QUEST_LOG_UPDATE" then
        quests.dirty = true
        return
    end
    if event == "PLAYER_XP_UPDATE" then RecordGain() end
    if event == "PLAYER_ENTERING_WORLD" and not lastXP then RecordGain() end
    Refresh()
end)

local function AtCap()
    return xp.level >= xp.maxLevel or (IsXPUserDisabled and IsXPUserDisabled())
end

local function Pct(n) return n / xp.max * 100 end

-- tinted towards white so the numbers stay readable on the dark tooltip
local function Hex(c)
    return string.format("|cff%02x%02x%02x", (c[1] + (1 - c[1]) * 0.35) * 255, (c[2] + (1 - c[2]) * 0.35) * 255, (c[3] + (1 - c[3]) * 0.35) * 255)
end
local PROGRESS_HEX, QUEST_HEX, RESTED_HEX = Hex(PROGRESS), Hex(QUEST), Hex(RESTED)

local function Duration(seconds)
    if seconds >= 3600 then
        return string.format("%dh %dm", seconds / 3600, seconds % 3600 / 60)
    end
    return string.format("%dm", math.max(1, seconds / 60))
end

local function Line(left, right)
    GameTooltip:AddDoubleLine(left, right, 0.72, 0.72, 0.76, 1, 1, 1)
end

local function Header(text)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(text, 0.82, 0.72, 1)
end

local experienceDataText = {
    name = "Experience",
    color = PROGRESS,
    icon = "Interface\\Icons\\Spell_Nature_AbolishMagic",
    update = function(frame)
        if AtCap() then
            if xp.renown > 0 then
                frame.text:SetFormattedText("Lv%d | Renown %d", xp.level, xp.renown)
            else
                frame.text:SetFormattedText("Lv%d Max", xp.level)
            end
            frame.text:SetTextColor(0.62, 0.42, 1)
            return
        end
        if quests.dirty then ScanQuests() end
        local text = frame.text
        if quests.ready > 0 and xp.rested > 0 then
            text:SetFormattedText("Lv%d %.1f%% %s+%.0f%%|r %sR%.0f%%|r", xp.level, Pct(xp.current), QUEST_HEX, Pct(quests.ready), RESTED_HEX, Pct(xp.rested))
        elseif quests.ready > 0 then
            text:SetFormattedText("Lv%d %.1f%% %s+%.0f%%|r", xp.level, Pct(xp.current), QUEST_HEX, Pct(quests.ready))
        elseif xp.rested > 0 then
            text:SetFormattedText("Lv%d %.1f%% %sR%.0f%%|r", xp.level, Pct(xp.current), RESTED_HEX, Pct(xp.rested))
        else
            text:SetFormattedText("Lv%d %.1f%%", xp.level, Pct(xp.current))
        end
        text:SetTextColor(0.85, 0.78, 1)
    end,
    tooltip = function()
        if AtCap() then
            GameTooltip:AddDoubleLine("Level " .. xp.level, "Max Level", 1, 0.82, 0, 1, 1, 1)
            if xp.renown > 0 then
                Line("Covenant renown", xp.renown)
            elseif hasCovenants then
                Line("Covenant", xp.covenant > 0 and "No renown yet" or "None chosen")
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Click to toggle the character panel", 0.5, 0.5, 0.5)
            return
        end

        if quests.dirty then ScanQuests() end
        local remaining = xp.max - xp.current
        GameTooltip:AddDoubleLine("Level " .. xp.level, PROGRESS_HEX .. string.format("%.1f%%", Pct(xp.current)) .. "|r", 1, 0.82, 0, 1, 1, 1)

        Header("Experience")
        Line(Swatch(PROGRESS[1], PROGRESS[2], PROGRESS[3]) .. "Current", PROGRESS_HEX .. Num(xp.current) .. "|r |cff888888/ " .. Num(xp.max) .. "|r")
        if quests.total > 0 then
            Line(Swatch(QUEST[1], QUEST[2], QUEST[3]) .. "Ready to hand in",
                QUEST_HEX .. Num(quests.ready) .. "|r |cff888888(" .. string.format("%.1f%%", Pct(quests.ready)) .. ")|r")
            Line("In the quest log", Num(quests.total) .. " |cff888888(" .. string.format("%.1f%%", Pct(quests.total)) .. ")|r")
        end
        if xp.rested > 0 then
            Line(Swatch(RESTED[1], RESTED[2], RESTED[3]) .. "Rested", RESTED_HEX .. Num(xp.rested) .. "|r |cff888888(" .. string.format("%.1f%%", Pct(xp.rested)) .. ")|r")
        end
        Line("Remaining", Num(remaining))
        if quests.ready >= remaining then
            Line("After hand-ins", QUEST_HEX .. "Level up|r")
        elseif quests.ready > 0 then
            Line("After hand-ins", QUEST_HEX .. string.format("%.1f%%", Pct(xp.current + quests.ready)) .. "|r")
        end

        local rate = HourlyRate()
        local _, _, gained = DataTexts.GetSessionTotals()
        if rate > 0 or gained > 0 then
            Header("Session")
            Line("XP gained", Num(gained))
            if rate > 0 then
                Line("XP / hour", Num(math.floor(rate + 0.5)) .. " |cff888888(last 15m)|r")
                Line("Time to level", Duration(remaining / rate * 3600))
            end
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to toggle the character panel", 0.5, 0.5, 0.5)
        GameTooltip:AddLine(" ")
        DataTexts.ShowTooltipBar(xp.current, xp.max, PROGRESS[1], PROGRESS[2], PROGRESS[3], quests.ready, xp.rested)
    end,
    secureClick = "CharacterMicroButton",
    -- only used when the secure button could not be made
    onClick = function()
        ToggleCharacter("PaperDollFrame")
    end,
}

DataTexts:RegisterDataText("experience", experienceDataText)
