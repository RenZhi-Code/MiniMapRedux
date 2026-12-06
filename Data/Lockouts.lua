local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE then return end

local lockoutData = {
    raids = {},
    dungeons = {},
    totalLockouts = 0,
}

local function RefreshLockoutData()
    lockoutData.raids = {}
    lockoutData.dungeons = {}
    lockoutData.totalLockouts = 0

    for i = 1, GetNumSavedInstances() or 0 do
        local name, _, reset, difficulty, locked, extended, _, isRaid, _, diffName, numBosses, numDefeated = GetSavedInstanceInfo(i)
        if locked or extended then
            local entry = {
                name = name or "Unknown",
                reset = reset or 0,
                difficulty = diffName or difficulty or "",
                numBosses = numBosses or 0,
                numDefeated = numDefeated or 0,
            }
            table.insert(isRaid and lockoutData.raids or lockoutData.dungeons, entry)
            lockoutData.totalLockouts = lockoutData.totalLockouts + 1
        end
    end
end

local function FormatResetTime(seconds)
    if not seconds or seconds <= 0 then return "Expired" end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    if days > 0 then
        return string.format("%dd %dh", days, hours)
    else
        local mins = math.floor((seconds % 3600) / 60)
        return string.format("%dh %dm", hours, mins)
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("UPDATE_INSTANCE_INFO")
eventFrame:RegisterEvent("INSTANCE_LOCK_START")
eventFrame:RegisterEvent("INSTANCE_LOCK_STOP")
eventFrame:RegisterEvent("INSTANCE_LOCK_WARNING")
-- RequestRaidInfo answers with UPDATE_INSTANCE_INFO, so it is only asked for once per loading screen
eventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then RequestRaidInfo() end
    RefreshLockoutData()
end)

local lockoutDataText = {
    name = "Lockouts",
    color = {1, 0.5, 0},
    icon = "Interface\\Icons\\INV_Misc_Key_10",
    update = function(frame)
        if lockoutData.totalLockouts > 0 then
            local raidCount = #lockoutData.raids
            local dungeonCount = #lockoutData.dungeons
            if raidCount > 0 and dungeonCount > 0 then
                frame.text:SetFormattedText("Lockouts: %dR %dD", raidCount, dungeonCount)
            elseif raidCount > 0 then
                frame.text:SetFormattedText("Lockouts: %d Raid", raidCount)
            else
                frame.text:SetFormattedText("Lockouts: %d Dng", dungeonCount)
            end
            frame.text:SetTextColor(1, 0.5, 0)
        else
            frame.text:SetText("Lockouts: 0")
            frame.text:SetTextColor(0.5, 0.5, 0.5)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Instance Lockouts")

        if lockoutData.totalLockouts == 0 then
            GameTooltip:AddLine("No active lockouts", 0.5, 0.5, 0.5)
        end

        if #lockoutData.raids > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Raids:", 0.8, 0.8, 0.8)
            for _, raid in ipairs(lockoutData.raids) do
                local progress = string.format("%d/%d", raid.numDefeated, raid.numBosses)
                local cleared = raid.numDefeated >= raid.numBosses
                GameTooltip:AddLine(string.format("  %s (%s)", raid.name, raid.difficulty), cleared and 0.3 or 1, 1, cleared and 0.3 or 1)
                GameTooltip:AddLine(string.format("    Progress: %s | Reset: %s", progress, FormatResetTime(raid.reset)), 0.6, 0.6, 0.6)
            end
        end

        if #lockoutData.dungeons > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Dungeons:", 0.8, 0.8, 0.8)
            for _, dungeon in ipairs(lockoutData.dungeons) do
                local progress = string.format("%d/%d", dungeon.numDefeated, dungeon.numBosses)
                GameTooltip:AddLine(string.format("  %s (%s)", dungeon.name, dungeon.difficulty), 1, 1, 1)
                GameTooltip:AddLine(string.format("    Progress: %s | Reset: %s", progress, FormatResetTime(dungeon.reset)), 0.6, 0.6, 0.6)
            end
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open social panel", 0.8, 0.8, 0.8)
    end,
    -- tab 4 of the social panel lists saved instances
    onClick = function()
        ToggleFriendsFrame(4)
    end,
}

DataTexts:RegisterDataText("lockouts", lockoutDataText)
