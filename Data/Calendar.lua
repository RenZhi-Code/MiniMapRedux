local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if not (C_Calendar and C_Calendar.GetNumDayEvents and C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime) then return end

local todayEvents = {}
local numPending = 0

local typeColors = {
    HOLIDAY = { 0.3, 0.8, 1 },
    PLAYER = { 0.3, 1, 0.3 },
    GUILD_EVENT = { 0.3, 1, 0.3 },
}
local white = { 1, 1, 1 }

-- reads today relative to whatever month blizzard's calendar is showing.
-- SetAbsMonth would move the user's calendar view and fire the update event we listen to
local function Refresh()
    wipe(todayEvents)
    numPending = 0
    local now = C_DateAndTime.GetCurrentCalendarTime()
    local shown = C_Calendar.GetMonthInfo(0)
    if not (now and shown) then return end
    local offset = (now.year - shown.year) * 12 + now.month - shown.month
    for i = 1, C_Calendar.GetNumDayEvents(offset, now.monthDay) do
        local event = C_Calendar.GetDayEvent(offset, now.monthDay, i)
        if event then
            todayEvents[#todayEvents + 1] = { title = event.title or "Unknown Event", calendarType = event.calendarType }
            if event.calendarType == "PLAYER" or event.calendarType == "GUILD_EVENT" then
                numPending = numPending + 1
            end
        end
    end
    numPending = numPending + (C_Calendar.GetNumPendingInvites() or 0)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("CALENDAR_UPDATE_EVENT_LIST")
events:RegisterEvent("CALENDAR_UPDATE_PENDING_INVITES")
events:RegisterEvent("CALENDAR_NEW_EVENT")
events:SetScript("OnEvent", Refresh)

local blinks = {}

local function SetBlinking(frame, on)
    local anim = blinks[frame]
    if on and not anim then
        anim = frame.text:CreateAnimationGroup()
        anim:SetLooping("BOUNCE")
        local alpha = anim:CreateAnimation("Alpha")
        alpha:SetFromAlpha(1)
        alpha:SetToAlpha(0.2)
        alpha:SetDuration(0.6)
        blinks[frame] = anim
    end
    if not anim then return end
    if on and not anim:IsPlaying() then
        anim:Play()
    elseif not on and anim:IsPlaying() then
        anim:Stop()
    end
end

local calendarDataText = {
    name = "Calendar",
    color = { 1, 0.8, 0.3 },
    icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    update = function(frame)
        if numPending > 0 then
            frame.text:SetFormattedText("Events: %d", numPending)
            frame.text:SetTextColor(1, 1, 0)
        elseif #todayEvents > 0 then
            frame.text:SetFormattedText("Today: %d events", #todayEvents)
            frame.text:SetTextColor(0.8, 0.8, 0.8)
        else
            frame.text:SetText(date("%b %d"))
            frame.text:SetTextColor(0.6, 0.6, 0.6)
        end
        SetBlinking(frame, numPending > 0)
    end,
    tooltip = function()
        GameTooltip:SetText("Calendar")
        GameTooltip:AddLine(date("%A, %B %d, %Y"), 1, 1, 1)
        if numPending > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(string.format("%d pending invitation(s)", numPending), 1, 0.8, 0)
        end
        GameTooltip:AddLine(" ")
        if #todayEvents > 0 then
            GameTooltip:AddLine("Today's Events:", 0.8, 0.8, 0.8)
            for _, event in ipairs(todayEvents) do
                local c = typeColors[event.calendarType] or white
                GameTooltip:AddLine("  " .. event.title, c[1], c[2], c[3])
            end
        else
            GameTooltip:AddLine("No events today", 0.5, 0.5, 0.5)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open Calendar", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        if ToggleCalendar then
            ToggleCalendar()
        elseif GameTimeFrame then
            GameTimeFrame:Click()
        end
    end,
}

DataTexts:RegisterDataText("calendar", calendarDataText)
