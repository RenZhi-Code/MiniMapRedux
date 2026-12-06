local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE then return end

-- reads queue timers from the separate QueueMaster addon

local function FormatTime(seconds)
    if not seconds or seconds < 0 then return "0:00" end
    seconds = math.floor(seconds)
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = seconds % 60
    if h > 0 then
        return string.format("%d:%02d:%02d", h, m, s)
    else
        return string.format("%d:%02d", m, s)
    end
end

local function GetQueuePrefix(queue)
    local qc = queue.queueCategory
    local cat = queue.category
    if qc == "LFR" then
        return "QM:LFR"
    elseif qc == "PvP" then
        if queue.isBrawl then
            return "QM:Brawl"
        elseif queue.isArena then
            return "QM:Arena"
        else
            return "QM:BG"
        end
    elseif qc == "Group Finder" or queue.isLFGList then
        return "QM:GF"
    elseif cat == 1 or qc == "Dungeon Finder" then
        return "QM:LFG"
    elseif cat == 4 then
        return "QM:Scen"
    else
        return "QM"
    end
end

local function GetElapsed(queue)
    if queue.timerPaused and queue.pausedElapsed then
        return queue.pausedElapsed
    end
    if not queue.startTime then return 0 end
    return GetTime() - queue.startTime
end

local active = {}
local function ByStart(a, b) return (a.startTime or 0) < (b.startTime or 0) end

-- reuses one list since the bar asks every second
local function GetActiveQueues()
    local QM = _G.QueueMaster
    if not QM or not QM.queues then return nil end
    wipe(active)
    for _, queue in pairs(QM.queues) do
        if queue and queue.instanceName then
            active[#active + 1] = queue
        end
    end
    if #active == 0 then return nil end
    table.sort(active, ByStart)
    return active
end

local flashState = false
local flashTimer = 0
local FLASH_INTERVAL = 0.5

local queueDataText = {
    name = "QueueMaster",
    color = {1, 0.2, 0.2},
    icon = "Interface\\LFGFrame\\LFG-Eye",
    update = function(frame)
        local queues = GetActiveQueues()

        local now = GetTime()
        if now - flashTimer >= FLASH_INTERVAL then
            flashState = not flashState
            flashTimer = now
        end

        if not queues then
            frame.text:SetText("|cff888888No Queue|r")
            frame.text:SetTextColor(0.53, 0.53, 0.53)
            return
        end

        local hasProposal = false
        for _, q in ipairs(queues) do
            if q.isProposal then hasProposal = true; break end
        end

        if hasProposal then
            if flashState then
                frame.text:SetText("|cffFFFF00!! QUEUE READY !!|r")
                frame.text:SetTextColor(1, 1, 0)
            else
                frame.text:SetText("|cffFF4400!! QUEUE READY !!|r")
                frame.text:SetTextColor(1, 0.27, 0)
            end
            return
        end

        if #queues == 1 then
            local q = queues[1]
            local prefix = GetQueuePrefix(q)
            local elapsed = GetElapsed(q)
            frame.text:SetFormattedText("%s %s", prefix, FormatTime(elapsed))
            local c = q.color
            if c then
                frame.text:SetTextColor(c.r or 1, c.g or 0.3, c.b or 0.3)
            else
                frame.text:SetTextColor(1, 0.3, 0.3)
            end
        else
            local longest = 0
            for _, q in ipairs(queues) do
                local e = GetElapsed(q)
                if e > longest then longest = e end
            end
            frame.text:SetFormattedText("QM:%dQ %s", #queues, FormatTime(longest))
            frame.text:SetTextColor(1, 0.8, 0.2)
        end
    end,
    tooltip = function()
        local QM = _G.QueueMaster
        local queues = GetActiveQueues()

        GameTooltip:SetText("|cffff004dQueue|r|cff0080ffMaster|r")

        if not QM then
            GameTooltip:AddLine("QueueMaster is not loaded.", 1, 0.3, 0.3)
            return
        end

        if not queues then
            GameTooltip:AddLine("No active queues.", 0.7, 0.7, 0.7)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Use the LFG or PvP tools to join a queue.", 0.5, 0.5, 0.5)
            return
        end

        for i, q in ipairs(queues) do
            local elapsed = GetElapsed(q)
            local c = q.color
            local r = (c and c.r) or 1
            local g = (c and c.g) or 0.3
            local b = (c and c.b) or 0.3
            local prefix = GetQueuePrefix(q)

            local headerText = string.format("[%s] %s", prefix, q.instanceName or q.categoryName or "Unknown")
            if q.isProposal then
                headerText = "|cffFFFF00!! READY TO JOIN !!|r  " .. headerText
            end
            GameTooltip:AddLine(headerText, r, g, b)

            GameTooltip:AddDoubleLine("  Time in Queue:", FormatTime(elapsed), 0.7, 0.7, 0.7, 1, 1, 0.3)

            if q.averageWait and q.averageWait > 0 then
                GameTooltip:AddDoubleLine("  Est. Wait:", FormatTime(q.averageWait), 0.7, 0.7, 0.7, 0.8, 0.8, 0.8)
            end

            -- only pve queues have roles
            if q.totalTanks and q.totalTanks > 0 then
                local filled_t = (q.totalTanks or 0) - (q.tankNeeds or 0)
                local filled_h = (q.totalHealers or 0) - (q.healerNeeds or 0)
                local filled_d = (q.totalDPS or 0) - (q.dpsNeeds or 0)
                GameTooltip:AddLine("  Roles:", 0.7, 0.7, 0.7)
                GameTooltip:AddDoubleLine("    Tank",
                    string.format("%d/%d", filled_t, q.totalTanks), 0.3, 0.7, 1, 1, 1, 1)
                GameTooltip:AddDoubleLine("    Healer",
                    string.format("%d/%d", filled_h, q.totalHealers), 0.3, 1, 0.3, 1, 1, 1)
                GameTooltip:AddDoubleLine("    DPS",
                    string.format("%d/%d", filled_d, q.totalDPS), 1, 0.6, 0.2, 1, 1, 1)
            end

            if q.isProposal then
                GameTooltip:AddLine("  |cffFFFF00Click to open Group Finder and accept!|r", 1, 1, 0)
            end

            if i < #queues then
                GameTooltip:AddLine(" ")
            end
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open Group Finder", 0.5, 0.5, 0.5)
    end,
    onClick = function()
        PVEFrame_ToggleFrame()
    end,
}

DataTexts:RegisterDataText("queuemaster", queueDataText)
