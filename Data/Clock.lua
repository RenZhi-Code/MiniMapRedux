local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
local Options = MiniMapRedux.import("Options")

local pendingInvites = 0

-- clockFormat: "auto" follows blizzard's clock setting, or "24hr" / "12hr"
local function Use24Hour()
    local fmt = Options:get("clockFormat") or "auto"
    if fmt == "24hr" then return true end
    if fmt == "12hr" then return false end
    return GetCVarBool("timeMgrUseMilitaryTime")
end

-- clockSource: "auto" follows blizzard's clock setting, or "local" / "realm"
local function UseLocalTime()
    local src = Options:get("clockSource") or "auto"
    if src == "local" then return true end
    if src == "realm" then return false end
    return GetCVarBool("timeMgrUseLocalTime")
end

local function FormatTime(hour, minute, use24)
    if use24 then
        return string.format("%02d:%02d", hour, minute)
    end
    local h12 = hour % 12
    return string.format("%d:%02d %s", h12 == 0 and 12 or h12, minute, hour >= 12 and "PM" or "AM")
end

local function LocalTime()
    return tonumber(date("%H")) or 0, tonumber(date("%M")) or 0
end

local function DayPart(hour)
    if hour >= 6 and hour < 12 then return "Morning", 1, 0.8, 0.3 end
    if hour >= 12 and hour < 18 then return "Afternoon", 0.3, 1, 0.3 end
    if hour >= 18 and hour < 22 then return "Evening", 1, 0.5, 0.3 end
    return "Night", 0.5, 0.5, 1
end

if C_Calendar and C_Calendar.GetNumPendingInvites then
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("CALENDAR_UPDATE_PENDING_INVITES")
    events:SetScript("OnEvent", function()
        pendingInvites = C_Calendar.GetNumPendingInvites() or 0
    end)
end

local clockDataText = {
    name = "Clock",
    color = { 1, 1, 0.8 },
    icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    update = function(frame)
        local isLocal = UseLocalTime()
        local hour, minute
        if isLocal then
            hour, minute = LocalTime()
        else
            hour, minute = GetGameTime()
        end
        local time = FormatTime(hour, minute, Use24Hour())
        local prefix = isLocal and "Local: " or "Realm: "
        if pendingInvites > 0 then
            frame.text:SetFormattedText("%s%s |cFFFF4040(%d invite%s)|r", prefix, time, pendingInvites, pendingInvites > 1 and "s" or "")
        else
            frame.text:SetText(prefix .. time)
        end
        frame.text:SetTextColor(select(2, DayPart(hour)))
    end,
    tooltip = function()
        local use24 = Use24Hour()
        local localH, localM = LocalTime()
        GameTooltip:SetText("Clock")
        GameTooltip:AddDoubleLine("Local Time:", FormatTime(localH, localM, use24), 1, 1, 1, 1, 1, 1)
        if pendingInvites > 0 then
            GameTooltip:AddLine(pendingInvites .. " pending calendar invite(s)", 1, 0.25, 0.25)
        end
        GameTooltip:AddLine("Date: " .. date("%A, %B %d, %Y"), 0.8, 0.8, 0.8)

        local utc, now = date("!*t"), date("*t")
        local offset = now.hour - utc.hour
        -- the two can sit either side of midnight
        if offset > 12 then offset = offset - 24 elseif offset < -12 then offset = offset + 24 end
        GameTooltip:AddLine("UTC Offset: " .. (offset >= 0 and "+" or "") .. offset .. " hours", 0.7, 0.7, 0.7)

        local hour, minute = GetGameTime()
        GameTooltip:AddLine("Time of Day: " .. DayPart(UseLocalTime() and localH or hour), 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Server Time: " .. FormatTime(hour, minute, use24), 1, 1, 1)

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to toggle time manager", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Use /mmr config to change clock format", 0.6, 0.6, 0.6)
    end,
    onClick = function()
        if TimeManagerFrame then
            TimeManagerFrame:SetShown(not TimeManagerFrame:IsShown())
        elseif CalendarFrame then
            CalendarFrame:SetShown(not CalendarFrame:IsShown())
        end
    end,
}

DataTexts:RegisterDataText("clock", clockDataText)
