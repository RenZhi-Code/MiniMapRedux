local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")


local questData = { numQuests = 0, maxQuests = 25, numTracked = 0 }

local modern = C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetQuestIDForQuestWatchIndex and C_QuestLog.GetTitleForQuestID

local function RefreshQuestData()
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        local shown, quests = C_QuestLog.GetNumQuestLogEntries()
        questData.numQuests = quests or shown or 0
    else
        -- first return counts headers too
        local entries, quests = GetNumQuestLogEntries()
        questData.numQuests = quests or entries or 0
    end
    if C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept then
        questData.maxQuests = C_QuestLog.GetMaxNumQuestsCanAccept() or questData.maxQuests
    else
        questData.maxQuests = MAX_QUESTLOG_QUESTS or questData.maxQuests
    end
    questData.numTracked = (modern and C_QuestLog.GetNumQuestWatches() or GetNumQuestWatches()) or 0
end

local function AddTrackedLine(title, isComplete)
    if isComplete then
        GameTooltip:AddLine("  " .. title .. " (Complete)", 0.3, 1, 0.3)
    else
        GameTooltip:AddLine("  " .. title, 1, 1, 1)
    end
end

local function AddTrackedQuests()
    if modern then
        for i = 1, C_QuestLog.GetNumQuestWatches() do
            local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
            local title = questID and C_QuestLog.GetTitleForQuestID(questID)
            if title then
                AddTrackedLine(title, C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID))
            end
        end
        return
    end
    for i = 1, GetNumQuestWatches() do
        local index = GetQuestIndexForWatch(i)
        if index then
            local title, _, _, isHeader, _, isComplete = GetQuestLogTitle(index)
            if title and not isHeader then
                AddTrackedLine(title, isComplete == 1)
            end
        end
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
eventFrame:RegisterEvent("QUEST_ACCEPTED")
eventFrame:RegisterEvent("QUEST_REMOVED")
eventFrame:RegisterEvent("QUEST_WATCH_LIST_CHANGED")
eventFrame:SetScript("OnEvent", RefreshQuestData)

local questDataText = {
    name = "Quests",
    color = {1, 0.8, 0.3},
    icon = "Interface\\Icons\\INV_Misc_Book_09",
    update = function(frame)
        frame.text:SetFormattedText("Quests: %d/%d", questData.numQuests, questData.maxQuests)

        local pct = questData.maxQuests > 0 and (questData.numQuests / questData.maxQuests) or 0
        if pct > 0.9 then
            frame.text:SetTextColor(1, 0.2, 0.2)
        elseif pct > 0.7 then
            frame.text:SetTextColor(1, 0.8, 0.3)
        else
            frame.text:SetTextColor(0.3, 1, 0.3)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Quest Log")
        GameTooltip:AddLine(string.format("Quests: %d / %d", questData.numQuests, questData.maxQuests), 1, 1, 1)
        GameTooltip:AddLine(string.format("Tracked: %d", questData.numTracked), 0.8, 0.8, 0.8)

        if questData.numTracked > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Tracked Quests:", 0.8, 0.8, 0.8)
            AddTrackedQuests()
        end

        local remaining = questData.maxQuests - questData.numQuests
        if remaining <= 5 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(string.format("Warning: only %d quest slots remaining", remaining), 1, 0.3, 0.3)
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open Quest Log", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        ToggleQuestLog()
    end,
}

DataTexts:RegisterDataText("quests", questDataText)
