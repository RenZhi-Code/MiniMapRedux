local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE or not C_WeeklyRewards then return end

local Type = Enum.WeeklyRewardChestThresholdType

-- the vault frame's rows; World replaces PvP in seasons that have it
local rows = {
    { type = Type.Raid, label = "Raid", short = "R", unlocked = 0, total = 0 },
    { type = Type.Activities, label = "Dungeons", short = "D", unlocked = 0, total = 0 },
    { type = Type.World, label = "World", short = "W", unlocked = 0, total = 0 },
    { type = Type.RankedPvP, label = "PvP", short = "P", unlocked = 0, total = 0 },
}
local byType = {}
for _, row in ipairs(rows) do byType[row.type] = row end

local vaultData = {
    totalUnlocked = 0,
    hasRewards = false,
    showWorld = false,
}

local function RefreshVaultData()
    for _, row in ipairs(rows) do row.unlocked, row.total = 0, 0 end
    vaultData.totalUnlocked = 0
    vaultData.showWorld = false

    for _, activity in ipairs(C_WeeklyRewards.GetActivities()) do
        local row = byType[activity.type]
        if row then
            row.total = row.total + 1
            if activity.progress >= activity.threshold then
                row.unlocked = row.unlocked + 1
                vaultData.totalUnlocked = vaultData.totalUnlocked + 1
            end
            if activity.type == Type.World then vaultData.showWorld = true end
        end
    end

    vaultData.hasRewards = C_WeeklyRewards.HasAvailableRewards()
end

local function Shown(row)
    if row.type == Type.World then return vaultData.showWorld end
    if row.type == Type.RankedPvP then return not vaultData.showWorld end
    return true
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("WEEKLY_REWARDS_UPDATE")
eventFrame:SetScript("OnEvent", RefreshVaultData)

local function GetVaultColor()
    if vaultData.hasRewards then return 1, 0.8, 0 end
    if vaultData.totalUnlocked >= 9 then return 0, 1, 0 end
    if vaultData.totalUnlocked >= 3 then return 1, 1, 0 end
    if vaultData.totalUnlocked > 0 then return 1, 0.5, 0 end
    return 0.5, 0.5, 0.5
end

local vaultDataText = {
    name = "Great Vault",
    color = {1, 0.8, 0},
    icon = "Interface\\Icons\\Achievement_Dungeon_GloryoftheRaider",
    update = function(frame)
        local r, g, b = GetVaultColor()
        if vaultData.hasRewards then
            frame.text:SetText("Vault: READY!")
        else
            local third = vaultData.showWorld and rows[3] or rows[4]
            frame.text:SetFormattedText("Vault: R%d D%d %s%d", rows[1].unlocked, rows[2].unlocked, third.short, third.unlocked)
        end
        frame.text:SetTextColor(r, g, b)
    end,
    tooltip = function()
        GameTooltip:SetText("Great Vault Progress")

        if vaultData.hasRewards then
            GameTooltip:AddLine("Rewards available to claim!", 1, 0.8, 0)
        end

        GameTooltip:AddLine(" ")

        for _, row in ipairs(rows) do
            if Shown(row) then
                local done = row.unlocked > 0
                GameTooltip:AddLine(string.format("%s: %d/%d", row.label, row.unlocked, row.total), done and 0.3 or 0.5, done and 1 or 0.5, done and 0.3 or 0.5)
            end
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open Great Vault", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        if WeeklyRewardsFrame and WeeklyRewardsFrame:IsShown() then
            WeeklyRewardsFrame:Hide()
        elseif WeeklyRewards_ShowUI then
            WeeklyRewards_ShowUI()
        end
    end,
}

DataTexts:RegisterDataText("vault", vaultDataText)
