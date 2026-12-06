local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE then return end
if not C_Housing then return end

local house = { level = 0, favor = 0, floor = 0, needed = 0, maxLevel = 0, inside = false }

local function RefreshNeeded()
    house.maxLevel = C_Housing.GetMaxHouseLevel()
    house.floor, house.needed = 0, 0
    if house.level > 0 and house.level < house.maxLevel then
        -- favor is a running total; the bar spans this level's threshold to the next one
        house.floor = C_Housing.GetHouseLevelFavorForLevel(house.level)
        house.needed = C_Housing.GetHouseLevelFavorForLevel(house.level + 1)
    end
end

local function SetHouse(info)
    house.guid = info.houseGUID or house.guid
    house.name = info.houseName or house.name
    house.neighborhood = info.neighborhoodName or house.neighborhood
    house.owner = info.ownerName or house.owner
    house.has = house.guid ~= nil
end

-- owned houses and favor are requests; the answers come back as events
local function Refresh()
    local info = C_Housing.GetCurrentHouseInfo()
    if info then SetHouse(info) end
    house.guid = C_Housing.GetTrackedHouseGuid() or house.guid
    if house.guid then
        house.has = true
        C_Housing.GetCurrentHouseLevelFavor(house.guid)
    else
        C_Housing.GetPlayerOwnedHouses()
    end
    house.inside = C_Housing.IsInsideHouse()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("HOUSE_LEVEL_FAVOR_UPDATED")
events:RegisterEvent("HOUSE_LEVEL_CHANGED")
events:RegisterEvent("CURRENT_HOUSE_INFO_UPDATED")
events:RegisterEvent("PLAYER_HOUSE_LIST_UPDATED")
events:RegisterEvent("HOUSE_PLOT_ENTERED")
events:RegisterEvent("HOUSE_PLOT_EXITED")
events:SetScript("OnEvent", function(_, event, payload)
    if event == "HOUSE_LEVEL_FAVOR_UPDATED" then
        if not house.guid or payload.houseGUID == house.guid then
            house.guid = payload.houseGUID or house.guid
            house.level = payload.houseLevel
            house.favor = payload.houseFavor
            house.has = true
            RefreshNeeded()
        end
    elseif event == "PLAYER_HOUSE_LIST_UPDATED" then
        if payload[1] then
            SetHouse(payload[1])
            C_Housing.GetCurrentHouseLevelFavor(house.guid)
        end
    else
        Refresh()
    end
end)

local function Progress()
    return (house.favor - house.floor) / (house.needed - house.floor) * 100
end

local function ProgressColor(pct)
    if pct < 30 then return 1, 0.3, 0.3 end
    if pct < 70 then return 1, 1, 0.3 end
    return 0.3, 1, 0.3
end

local housingDataText = {
    name = "Housing",
    color = { 0.4, 0.7, 1 },
    icon = "Interface\\Icons\\INV_Misc_Key_14",
    update = function(frame)
        local text = frame.text
        if house.level > 0 and house.level >= house.maxLevel then
            text:SetFormattedText("|cff66bbffHouse Lvl %d|r |cff00ff00MAX|r", house.level)
        elseif house.level > 0 and house.needed > house.floor then
            local pct = Progress()
            local hex = pct < 30 and "ff4444" or pct < 70 and "ffff44" or "00ff00"
            text:SetFormattedText("|cff66bbffLvl %d|r |cff%s%.0f%%|r", house.level, hex, pct)
        elseif house.level > 0 then
            text:SetFormattedText("|cff66bbffHouse Lvl %d|r", house.level)
        elseif house.has then
            text:SetFormattedText("|cff66bbff%s|r", house.name or house.neighborhood or "House")
        else
            text:SetText("|cff888888No House|r")
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Housing")
        GameTooltip:AddLine(" ")
        if not house.has then
            GameTooltip:AddLine("No house found", 0.6, 0.6, 0.6)
        else
            if house.name then GameTooltip:AddLine(house.name, 0.3, 0.8, 1) end
            if house.neighborhood then GameTooltip:AddLine("Neighborhood: " .. house.neighborhood, 0.7, 0.7, 0.7) end
            if house.owner then GameTooltip:AddLine("Owner: " .. house.owner, 0.7, 0.7, 0.7) end
            GameTooltip:AddLine(" ")
            if house.level > 0 then
                GameTooltip:AddLine(string.format("House Level: %d / %d", house.level, house.maxLevel), 0.3, 0.8, 1)
                if house.level >= house.maxLevel then
                    GameTooltip:AddLine("Max level reached", 1, 0.84, 0)
                elseif house.needed > house.floor then
                    local pct = Progress()
                    GameTooltip:AddLine(string.format("Favor: %d / %d (%.1f%%)", house.favor - house.floor, house.needed - house.floor, pct), ProgressColor(pct))
                    GameTooltip:AddLine(string.format("Remaining: %d favor to level %d", house.needed - house.favor, house.level + 1), 0.6, 0.6, 0.6)
                    GameTooltip:AddLine(" ")
                    DataTexts.ShowTooltipBar(house.favor - house.floor, house.needed - house.floor, ProgressColor(pct))
                end
            end
            if house.inside then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Currently inside house", 0.3, 1, 0.3)
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Left-Click: Open Housing UI", 0.3, 1, 0.3)
        GameTooltip:AddLine(" ")
    end,
    secureClick = "HousingMicroButton",
    -- only used when the secure button could not be made
    onClick = function(_, button)
        if button == "LeftButton" then HousingFramesUtil.ToggleHousingDashboard() end
    end,
}

DataTexts:RegisterDataText("housing", housingDataText)
