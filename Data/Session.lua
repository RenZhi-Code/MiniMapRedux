local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local hasCurrencyList = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListSize and C_CurrencyInfo.GetCurrencyListInfo
local startCurrencies = {}

local function ScanCurrencies(into)
    for i = 1, C_CurrencyInfo.GetCurrencyListSize() do
        local info = C_CurrencyInfo.GetCurrencyListInfo(i)
        if info and not info.isHeader and (info.currencyTypesID or 0) > 0 then
            into[info.currencyTypesID] = info
        end
    end
end

local function ResetCurrencies()
    wipe(startCurrencies)
    if not hasCurrencyList then return end
    local now = {}
    ScanCurrencies(now)
    for id, info in pairs(now) do startCurrencies[id] = info.quantity or 0 end
end

-- tooltip only, so the full list scan happens when someone looks
local function CurrencyGains()
    local gains = {}
    if not hasCurrencyList then return gains end
    local now = {}
    ScanCurrencies(now)
    for id, info in pairs(now) do
        local gained = (info.quantity or 0) - (startCurrencies[id] or 0)
        if gained ~= 0 then
            gains[#gains + 1] = { name = info.name, gained = gained }
        end
    end
    table.sort(gains, function(a, b) return math.abs(a.gained) > math.abs(b.gained) end)
    return gains
end

local function FormatMoney(amount)
    if not amount or amount == 0 then return "0|cffeda55fc|r" end
    amount = math.floor(math.abs(amount))
    local gold, silver, copper = math.floor(amount / 10000), math.floor(amount % 10000 / 100), amount % 100
    local s = ""
    if gold > 0 then s = string.format("%d|cffffd700g|r ", gold) end
    if silver > 0 or gold > 0 then s = s .. string.format("%d|cffc7c7cfs|r ", silver) end
    return s .. string.format("%d|cffeda55fc|r", copper)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(self)
    -- only the first loading screen starts the session
    self:UnregisterAllEvents()
    C_Timer.After(1, ResetCurrencies)
end)

local function RGB(good, ok)
    if good then return 0.3, 1, 0.3 end
    if ok then return 1, 1, 0.3 end
    return 1, 0.3, 0.3
end

local sessionDataText = {
    name = "Session",
    color = { 0.3, 0.8, 1 },
    icon = "Interface\\Icons\\Achievement_BG_winWSG",
    update = function(frame)
        local duration, money = DataTexts.GetSessionTotals()
        local hours, minutes = math.floor(duration / 3600), math.floor(duration % 3600 / 60)
        local amount = math.abs(money)
        local gold, silver = math.floor(amount / 10000), math.floor(amount % 10000 / 100)
        local color, sign = money > 0 and "|cff00ff00" or "|cffff4444", money < 0 and "-" or "+"
        local time = hours > 0 and string.format("%dh %dm", hours, minutes) or string.format("%dm", minutes)
        if gold > 0 then
            frame.text:SetFormattedText("%s  %s%s%d|cffffd700g|r", time, color, sign, gold)
        elseif silver > 0 then
            frame.text:SetFormattedText("%s  %s%s%d|cffc7c7cfs|r", time, color, sign, silver)
        else
            frame.text:SetText(time)
        end
        frame.text:SetTextColor(0.3, 0.8, 1)
    end,
    tooltip = function()
        local s = DataTexts.GetSessionStats()
        GameTooltip:SetText("Session Statistics")
        GameTooltip:AddLine(string.format("Session Time: %02d:%02d:%02d", math.floor(s.duration / 3600), math.floor(s.duration % 3600 / 60), math.floor(s.duration % 60)), 1, 1, 1)

        if s.xpGained > 0 and not (IsXPUserDisabled and IsXPUserDisabled()) then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Experience Gained:", 0.8, 0.8, 0.8)
            GameTooltip:AddLine(string.format("  Total: %d", s.xpGained), 1, 1, 1)
            if s.xpPerHour > 0 then
                GameTooltip:AddLine(string.format("  Rate: %.0f/hour", s.xpPerHour), 1, 1, 1)
            end
            if s.levelsGained > 0 then
                GameTooltip:AddLine(string.format("  Levels: +%d", s.levelsGained), 0.3, 1, 0.3)
            end
        end

        if s.goldGained ~= 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Gold:", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("  Total: " .. (s.goldGained > 0 and "+" or "-") .. FormatMoney(s.goldGained), RGB(s.goldGained > 0))
            if s.goldPerHour ~= 0 then
                GameTooltip:AddLine("  Rate: " .. (s.goldPerHour > 0 and "+" or "-") .. FormatMoney(s.goldPerHour) .. "/hour", 1, 1, 1)
            end
        end

        local gains = CurrencyGains()
        if #gains > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Currencies Gained:", 0.8, 0.8, 0.8)
            for _, c in ipairs(gains) do
                GameTooltip:AddLine(string.format("  %s: %s%d", c.name, c.gained > 0 and "+" or "", c.gained), RGB(c.gained > 0))
            end
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Performance:", 0.8, 0.8, 0.8)
        if s.avgFPS > 0 then
            GameTooltip:AddLine(string.format("  FPS: Avg %.1f, Min %d, Max %d", s.avgFPS, s.minFPS, s.maxFPS), RGB(s.avgFPS > 30, s.avgFPS > 15))
        end
        if s.avgLatency > 0 then
            GameTooltip:AddLine(string.format("  Latency: Avg %.0fms, Min %dms, Max %dms", s.avgLatency, s.minLatency, s.maxLatency), RGB(s.avgLatency < 100, s.avgLatency < 300))
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to reset session stats", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        DataTexts.InitializeSessionStats()
        ResetCurrencies()
        DataTexts:UpdateAllDataTexts()
    end,
}

DataTexts:RegisterDataText("session", sessionDataText)
