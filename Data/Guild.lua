local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local members = {}
local online, total = 0, 0

local function ByStatusRankLevel(a, b)
    if a.status ~= b.status then return a.status < b.status end
    if a.rankIndex ~= b.rankIndex then return a.rankIndex < b.rankIndex end
    if a.level ~= b.level then return a.level > b.level end
    return a.shortName < b.shortName
end

local function Refresh()
    wipe(members)
    online, total = 0, 0
    if not IsInGuild() then return end
    total = GetNumGuildMembers() or 0
    for i = 1, total do
        local name, _, rankIndex, level, _, zone, _, _, isOnline, status, class = GetGuildRosterInfo(i)
        if isOnline and name then
            online = online + 1
            members[#members + 1] = {
                shortName = strsplit("-", name),
                level = level or 0,
                class = class,
                zone = zone,
                rankIndex = rankIndex or 0,
                status = status or 0,
            }
        end
    end
    table.sort(members, ByStatusRankLevel)
end

-- asking for the roster fires GUILD_ROSTER_UPDATE, so it can't be asked from that event
local function RequestRoster()
    if IsInGuild() then C_GuildInfo.GuildRoster() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_GUILD_UPDATE")
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:SetScript("OnEvent", function(_, event)
    if event ~= "GUILD_ROSTER_UPDATE" then RequestRoster() end
    Refresh()
end)

local white = { r = 1, g = 1, b = 1 }

local function AddMembers(label, r, g, b, status, icon)
    local first = true
    for _, m in ipairs(members) do
        if m.status == status then
            if first then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(label, r, g, b)
                first = false
            end
            local c = RAID_CLASS_COLORS[m.class] or white
            local zone = m.zone and (" in " .. m.zone) or ""
            GameTooltip:AddLine(string.format("  %s (Lvl %d)%s%s", m.shortName, m.level, zone, icon and " |T" .. icon .. ":0|t" or ""), c.r, c.g, c.b)
        end
    end
end

local guildDataText = {
    name = "Guild",
    color = { 0.3, 1, 0.3 },
    icon = "Interface\\Icons\\Achievement_Guild_Perks_LordOfTheHoard",
    update = function(frame)
        local guildName = GetGuildInfo("player")
        if not guildName then
            frame.text:SetText("Guild: None")
            frame.text:SetTextColor(0.7, 0.7, 0.7)
            return
        end
        if online > 0 and total > 0 then
            frame.text:SetFormattedText("Guild: %d/%d", online, total)
        else
            frame.text:SetText("Guild: " .. guildName)
        end
        frame.text:SetTextColor(0.3, 1, 0.3)
    end,
    tooltip = function()
        RequestRoster()
        GameTooltip:SetText("Guild Information")
        local guildName, guildRank = GetGuildInfo("player")
        if guildName then
            GameTooltip:AddLine("Guild: " .. guildName, 0.3, 1, 0.3)
            GameTooltip:AddLine("Rank: " .. (guildRank or "Unknown"), 1, 1, 1)
            if online > 0 and total > 0 then
                GameTooltip:AddLine(string.format("Members: %d/%d online", online, total), 1, 1, 1)
            end
            AddMembers("Online:", 0, 1, 0, 0)
            AddMembers("Away:", 1, 1, 0, 1, FRIENDS_TEXTURE_AFK)
            AddMembers("Do Not Disturb:", 1, 0.5, 0, 2, FRIENDS_TEXTURE_DND)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Click to open guild panel", 0.8, 0.8, 0.8)
        else
            GameTooltip:AddLine("Not in a guild", 0.7, 0.7, 0.7)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Click to open guild finder", 0.8, 0.8, 0.8)
        end
    end,
    onClick = function()
        if not IsInGuild() and ToggleGuildFinder then
            ToggleGuildFinder()
        else
            ToggleGuildFrame()
        end
    end,
}

DataTexts:RegisterDataText("guild", guildDataText)
