local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")


local CLIENT_NAMES = {
    App  = "Battle.net",
    BSAp = "Mobile",
    WoW  = "World of Warcraft",
    WTCG = "Hearthstone",
    Hero = "Heroes of the Storm",
    Pro  = "Overwatch 2",
    S1   = "StarCraft",
    S2   = "StarCraft II",
    D3   = "Diablo III",
    Fen  = "Diablo IV",
    ANBS = "Diablo Immortal",
    GRY  = "Warcraft Rumble",
    W3   = "Warcraft III",
    OSI  = "Diablo II",
    RTRO = "Arcade Collection",
    WLBY = "Crash Bandicoot 4",
    VIPR = "CoD: Black Ops 4",
    ODIN = "CoD: Modern Warfare",
    LAZR = "CoD: MW II",
    ZEUS = "CoD: Black Ops Cold War",
    FORE = "CoD: Vanguard",
    AUKS = "Call of Duty",
}

local function ClientName(client)
    return CLIENT_NAMES[client] or client or "?"
end

local function ClientIcon(client)
    local tex = client and BNet_GetClientEmbeddedTexture and BNet_GetClientEmbeddedTexture(client, 14, 14)
    return tex and tex .. " " or ""
end

-- friend info gives the localized class name; colours are keyed by class token
local classColorByName
local function ClassColorHex(localizedClass)
    if not localizedClass or not RAID_CLASS_COLORS then return "ffffffff" end
    if not classColorByName then
        classColorByName = {}
        for token, name in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do classColorByName[name] = token end
        for token, name in pairs(LOCALIZED_CLASS_NAMES_FEMALE or {}) do classColorByName[name] = token end
    end
    local token = classColorByName[localizedClass]
    local c = token and RAID_CLASS_COLORS[token]
    if c then
        return c.colorStr or string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
    end
    return "ffffffff"
end

-- our own realm adds nothing, and internal ids like "CAMWOWEU4Realm3PvE" mean nothing to the user
local function DisplayRealm(realm)
    if not realm or realm == "" then return nil end
    if realm:find("Realm%d") then return nil end
    if realm == GetRealmName() or realm == GetNormalizedRealmName() then return nil end
    return realm
end

local function StatusTag(afk, dnd)
    if dnd then return " |cffff3333<DND>|r" end
    if afk then return " |cffff9900<AFK>|r" end
    return ""
end

-- picks the most interesting online game account per friend
local function AccountScore(info)
    if not info or not info.isOnline then return 0 end
    if info.clientProgram == BNET_CLIENT_WOW then
        if info.wowProjectID == WOW_PROJECT_ID then return 4 end
        return 3
    end
    if info.clientProgram == "App" or info.clientProgram == "BSAp" then return 1 end
    return 2
end

local function HasBattleNet()
    return BNConnected() and C_BattleNet and C_BattleNet.GetFriendAccountInfo and C_BattleNet.GetFriendNumGameAccounts
end

-- tooltip only: walks every friend and game account
local function CollectFriends()
    local data = { inGame = {}, otherWoW = {}, otherGames = {}, app = {},
                   counts = { wow = 0, total = 0, bnet = 0 } }

    -- character friends are always in our game
    for i = 1, C_FriendList.GetNumFriends() or 0 do
        local f = C_FriendList.GetFriendInfoByIndex(i)
        if f and f.connected then
            data.counts.wow = data.counts.wow + 1
            data.counts.total = data.counts.total + 1
            table.insert(data.inGame, {
                sortKey = (f.name or ""):lower(),
                character = f.name, level = f.level, className = f.className,
                zone = f.area, afk = f.afk, dnd = f.dnd,
            })
        end
    end

    if HasBattleNet() then
        for i = 1, BNGetNumFriends() or 0 do
            local acc = C_BattleNet.GetFriendAccountInfo(i)
            if acc then
                local best, bestScore = nil, 0
                for j = 1, C_BattleNet.GetFriendNumGameAccounts(i) or 0 do
                    local g = C_BattleNet.GetFriendGameAccountInfo(i, j)
                    local s = AccountScore(g)
                    if s > bestScore then best, bestScore = g, s end
                end
                if not best and acc.gameAccountInfo and acc.gameAccountInfo.isOnline then
                    best, bestScore = acc.gameAccountInfo, AccountScore(acc.gameAccountInfo)
                end

                if best then
                    data.counts.total = data.counts.total + 1
                    data.counts.bnet = data.counts.bnet + 1
                    local name = acc.accountName or acc.battleTag or "Unknown"
                    local entry = {
                        sortKey = tostring(name):lower(),
                        bnetName = name,
                        client = best.clientProgram,
                        character = best.characterName,
                        level = best.characterLevel,
                        className = best.className,
                        realm = DisplayRealm(best.realmDisplayName or best.realmName),
                        zone = best.areaName,
                        presence = best.richPresence,
                        afk = acc.isAFK or best.isGameAFK,
                        dnd = acc.isDND or best.isGameBusy,
                    }
                    if bestScore == 4 then
                        data.counts.wow = data.counts.wow + 1
                        table.insert(data.inGame, entry)
                    elseif bestScore == 3 then
                        table.insert(data.otherWoW, entry)
                    elseif bestScore == 2 then
                        table.insert(data.otherGames, entry)
                    else
                        table.insert(data.app, entry)
                    end
                end
            end
        end
    end

    local function bySort(a, b) return a.sortKey < b.sortKey end
    table.sort(data.inGame, bySort)
    table.sort(data.otherWoW, bySort)
    table.sort(data.otherGames, bySort)
    table.sort(data.app, bySort)
    return data
end


local function CharacterText(e)
    local text = string.format("|c%s%s|r", ClassColorHex(e.className), e.character or "?")
    if e.level and e.level > 0 then
        text = string.format("|cffaaaaaa%d|r %s", e.level, text)
    end
    if e.realm then
        text = text .. "|cff888888-" .. e.realm .. "|r"
    end
    return text
end

local function AddSection(title, list, r, g, b, render)
    if #list == 0 then return end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(string.format("%s (%d)", title, #list), r, g, b)
    for _, e in ipairs(list) do
        local left, right = render(e)
        GameTooltip:AddDoubleLine(left .. StatusTag(e.afk, e.dnd), right or "",
            1, 1, 1, 0.75, 0.75, 0.75)
    end
end

-- the bar only needs two counts, redone after friend events instead of every tick
local wow, total, dirty = 0, 0, true

local function Recount()
    dirty = false
    wow, total = 0, 0
    for i = 1, C_FriendList.GetNumFriends() or 0 do
        local f = C_FriendList.GetFriendInfoByIndex(i)
        if f and f.connected then wow, total = wow + 1, total + 1 end
    end
    if not HasBattleNet() then return end
    for i = 1, BNGetNumFriends() or 0 do
        local best = 0
        for j = 1, C_BattleNet.GetFriendNumGameAccounts(i) or 0 do
            best = math.max(best, AccountScore(C_BattleNet.GetFriendGameAccountInfo(i, j)))
        end
        if best == 0 then
            local acc = C_BattleNet.GetFriendAccountInfo(i)
            if acc and acc.gameAccountInfo and acc.gameAccountInfo.isOnline then
                best = AccountScore(acc.gameAccountInfo)
            end
        end
        if best > 0 then total = total + 1 end
        if best == 4 then wow = wow + 1 end
    end
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_ACCOUNT_ONLINE",
    "BN_FRIEND_ACCOUNT_OFFLINE", "BN_CONNECTED", "BN_DISCONNECTED" }) do
    if C_EventUtils.IsEventValid(e) then events:RegisterEvent(e) end
end
events:SetScript("OnEvent", function() dirty = true end)

local friendsDataText = {
    name = "Friends",
    color = {0.5, 0.5, 1},
    icon = "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon",
    update = function(frame)
        if dirty then Recount() end
        if total > wow and wow > 0 then
            frame.text:SetFormattedText("Friends: %d WoW | %d BNet", wow, total)
        elseif total > 0 and wow == 0 then
            frame.text:SetFormattedText("Friends: %d BNet", total)
        else
            frame.text:SetFormattedText("Friends: %d", wow)
        end
        if total > 0 then
            frame.text:SetTextColor(0, 1, 1)
        else
            frame.text:SetTextColor(0.7, 0.7, 0.7)
        end
    end,
    tooltip = function()
        local data = CollectFriends()
        local c = data.counts

        GameTooltip:SetText("Friends")
        GameTooltip:AddDoubleLine("Online", string.format("%d", c.total), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("In this game", string.format("%d", c.wow), 0.8, 0.8, 0.8, 0.3, 1, 0.3)

        if c.total == 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("No friends online", 0.6, 0.6, 0.6)
        end

        AddSection("Playing World of Warcraft", data.inGame, 0.3, 1, 0.3, function(e)
            local left = CharacterText(e)
            if e.bnetName then
                left = "|cff82c5ff" .. e.bnetName .. "|r  " .. left
            end
            return left, e.zone
        end)

        AddSection("Other WoW Versions", data.otherWoW, 0.6, 0.85, 0.6, function(e)
            local left = "|cff82c5ff" .. e.bnetName .. "|r"
            if e.character and e.character ~= "" then
                left = left .. "  " .. CharacterText(e)
            end
            return left, ClientIcon(e.client) .. (e.presence or ClientName(e.client))
        end)

        AddSection("Other Games", data.otherGames, 1, 0.82, 0, function(e)
            local right = ClientIcon(e.client) .. ClientName(e.client)
            return "|cff82c5ff" .. e.bnetName .. "|r", right
        end)

        AddSection("Battle.net App", data.app, 0.6, 0.6, 0.6, function(e)
            return "|cffaaaaaa" .. e.bnetName .. "|r", ClientIcon(e.client) .. ClientName(e.client)
        end)

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open friends panel", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        ToggleFriendsFrame()
    end,
}

DataTexts:RegisterDataText("friends", friendsDataText)
