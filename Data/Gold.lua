local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local PREFIX = "|cFF33CCFFMiniMapRedux|r: "

local money, warbank = 0, 0
local ready = false

-- saved vars arrive at ADDON_LOADED, after this file runs
local function Characters()
    return MiniMapRedux_GoldTrackerDB.characters
end

local function RealmKey()
    local realm = GetNormalizedRealmName() or GetRealmName() or ""
    realm = realm:gsub("%s+", ""):gsub("'", "")
    return realm ~= "" and realm or "UnknownRealm"
end

local function CharacterKey()
    return UnitName("player") .. "-" .. RealmKey()
end

local function Save()
    local chars = Characters()
    local key, name, realm = CharacterKey(), UnitName("player"), RealmKey()
    local class = select(2, UnitClass("player"))
    local guid = UnitGUID("player")

    -- drop older entries for this same character left behind by transfers or realm-name changes.
    -- a guid match is certain; otherwise the name, class and a different realm must all agree
    for k, c in pairs(chars) do
        if k ~= key and type(c) == "table" then
            local sameGuid = guid and c.guid == guid
            local sameName = type(c.name) == "string" and (c.name == name or c.name:match("^" .. name .. "%-"))
            local sameClass = c.class == nil or c.class == class
            local otherRealm = c.realm ~= nil and c.realm ~= "" and c.realm ~= realm
            if sameGuid or (sameName and sameClass and otherRealm) then
                chars[k] = nil
            end
        end
    end

    chars[key] = {
        name = name,
        realm = realm,
        class = class,
        level = UnitLevel("player"),
        money = money,
        guid = guid,
        lastSeen = time(),
    }
    MiniMapRedux_GoldTrackerDB.lastUpdate = time()
end

local function Refresh()
    money = GetMoney() or 0
    warbank = 0
    if C_Bank and C_Bank.FetchDepositedMoney and Enum.BankType and Enum.BankType.Account then
        warbank = C_Bank.FetchDepositedMoney(Enum.BankType.Account) or 0
    end
    if ready then Save() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_MONEY")
events:RegisterEvent("SEND_MAIL_MONEY_CHANGED")
events:RegisterEvent("TRADE_MONEY_CHANGED")
events:RegisterEvent("BANKFRAME_OPENED")
events:RegisterEvent("BANKFRAME_CLOSED")
if C_EventUtils.IsEventValid("ACCOUNT_MONEY") then
    events:RegisterEvent("ACCOUNT_MONEY")
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" and not ready then
        -- money can read 0 for a moment after login; don't save that over the real balance
        C_Timer.After(3, function()
            ready = true
            Refresh()
        end)
    else
        Refresh()
    end
end)

local function FormatMoney(amount)
    amount = amount or 0
    local gold, silver, copper = math.floor(amount / 10000), math.floor(amount % 10000 / 100), amount % 100
    local s = ""
    if gold > 0 then s = string.format("%d|cffffd700g|r ", gold) end
    if silver > 0 or gold > 0 then s = s .. string.format("%d|cffc7c7cfs|r ", silver) end
    return s .. string.format("%d|cffeda55fc|r", copper)
end

local function ByMoney(a, b) return (a.money or 0) > (b.money or 0) end

local goldDataText = {
    name = "Gold",
    color = { 1, 0.8, 0.3 },
    icon = "Interface\\Icons\\INV_Misc_Coin_01",
    update = function(frame)
        frame.text:SetText("Gold: " .. FormatMoney(money))
        frame.text:SetTextColor(1, 0.8, 0.3)
    end,
    tooltip = function()
        local current, total, others = CharacterKey(), 0, {}
        for key, c in pairs(Characters()) do
            total = total + (c.money or 0)
            if key ~= current and c.name and c.money then others[#others + 1] = c end
        end
        table.sort(others, ByMoney)

        GameTooltip:SetText("Gold Information")
        GameTooltip:AddLine("Current Character: " .. FormatMoney(money), 1, 1, 1)
        if warbank > 0 then
            GameTooltip:AddLine("Warbound Bank: " .. FormatMoney(warbank), 0.9, 0.8, 1)
        end
        GameTooltip:AddLine("Total Tracked: " .. FormatMoney(total), 1, 1, 1)
        if warbank > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Grand Total: " .. FormatMoney(total + warbank), 1, 0.8, 0.3)
        end

        GameTooltip:AddLine(" ")
        if #others > 0 then
            GameTooltip:AddLine("Other Characters:", 0.8, 0.8, 0.8)
            for _, c in ipairs(others) do
                local realm = c.realm and c.realm ~= "" and " (" .. c.realm .. ")" or ""
                GameTooltip:AddLine(c.name .. realm .. " - " .. FormatMoney(c.money), 0.9, 0.9, 0.9)
            end
        else
            GameTooltip:AddLine("No other characters tracked yet", 0.7, 0.7, 0.7)
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Gold is recorded when you log into each character", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("and stored locally on this machine.", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Remove old or duplicate characters: /mmr gold", 0.6, 0.6, 0.6)

        GameTooltip:AddLine(" ")
        local gold = math.floor(money / 10000)
        if gold > 1000 then
            GameTooltip:AddLine("You're quite wealthy!", 0.3, 1, 0.3)
        elseif gold > 100 then
            GameTooltip:AddLine("You're doing well financially", 1, 1, 0.3)
        else
            GameTooltip:AddLine("Keep grinding for more gold!", 1, 0.8, 0.3)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open bags", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        OpenAllBags()
    end,
}

-- /mmr gold: transfers and renames leave entries that can't be matched safely, so these are manual
local GoldTracker = {}

local function SortedKeys()
    local keys = {}
    for key in pairs(Characters()) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

function GoldTracker.List()
    local keys = SortedKeys()
    if #keys == 0 then
        print(PREFIX .. "No characters tracked yet.")
        return
    end
    local current = CharacterKey()
    print(PREFIX .. "Tracked characters:")
    for i, key in ipairs(keys) do
        local mark = key == current and " |cFF00FF00(this character)|r" or ""
        print(string.format("  %d. %s - %s%s", i, key, FormatMoney(Characters()[key].money), mark))
    end
    print(PREFIX .. "Remove one with |cFFFFFF00/mmr gold remove <number>|r, stale copies of this character with |cFFFFFF00/mmr gold prune|r, or clear all with |cFFFFFF00/mmr gold reset|r.")
end

function GoldTracker.Remove(index)
    local key = SortedKeys()[tonumber(index) or 0]
    if not key then
        print(PREFIX .. "No character with that number. Use |cFFFFFF00/mmr gold|r to see the list.")
        return
    end
    Characters()[key] = nil
    print(PREFIX .. "Removed " .. key .. " from gold tracking.")
    if key == CharacterKey() then Refresh() end
end

-- removes every other "Name-Realm" entry that shares this character's name
function GoldTracker.Prune()
    local current, name = CharacterKey(), UnitName("player")
    local removed = 0
    for key in pairs(Characters()) do
        if key ~= current and type(key) == "string" and key:match("^" .. name .. "%-") then
            Characters()[key] = nil
            removed = removed + 1
        end
    end
    print(PREFIX .. string.format("Removed %d stale entr%s for %s.", removed, removed == 1 and "y" or "ies", current))
end

function GoldTracker.Reset()
    wipe(Characters())
    Refresh()
    print(PREFIX .. "Gold tracking cleared. Each character is re-added when you next log in on it.")
end

DataTexts:RegisterDataText("gold", goldDataText)
MiniMapRedux.export("GoldDataText", GoldTracker)
