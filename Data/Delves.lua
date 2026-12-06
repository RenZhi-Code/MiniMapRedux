local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE or not C_DelvesUI then return end

-- midnight season 1 end-of-run and vault item levels per tier
local MIDNIGHT_DELVE_TIERS = {
    { tier = 1, endIlvl = 220, vaultIlvl = 233, label = "220 end / 233 vault" },
    { tier = 2, endIlvl = 224, vaultIlvl = 237, label = "224 end / 237 vault" },
    { tier = 3, endIlvl = 227, vaultIlvl = 240, label = "227 end / 240 vault" },
    { tier = 4, endIlvl = 230, vaultIlvl = 243, label = "230 end / 243 vault" },
    { tier = 5, endIlvl = 233, vaultIlvl = 246, label = "233 end / 246 vault" },
    { tier = 6, endIlvl = 240, vaultIlvl = 253, label = "240 end / 253 vault" },
    { tier = 7, endIlvl = 246, vaultIlvl = 256, label = "246 end / 256 vault" },
    { tier = 8, endIlvl = 250, vaultIlvl = 259, label = "250 end / 259 vault" },
}

local DELVE_CURRENCIES = {
    { id = 3316, name = "Voidlight Mark" },
    { id = 3028, name = "Restored Coffer Key" },
    -- the war within season, still held by most players
    { id = 2815, name = "Resonance Crystals" },
}

-- a delve's poi switches to the bountiful atlas on the days it is bountiful
local DELVE_POIS = {
    -- Isle of Dorn
    [7787] = 2248, -- Earthcrawl Mines
    [7779] = 2248, -- Fungal Folly
    [7781] = 2248, -- Kriegval's Rest
    -- The Ringing Deeps
    [7782] = 2214, -- The Waterworks
    [7788] = 2214, -- The Dread Pit
    [8181] = 2214, -- Excavation Site 9
    -- Hallowfall
    [7780] = 2215, -- Mycomancer Cavern
    [7785] = 2215, -- Nightfall Sanctum
    [7783] = 2215, -- The Sinkhole
    [7789] = 2215, -- Skittering Breach
    -- Azj-Kahet
    [7790] = 2255, -- The Spiral Weave
    [7784] = 2255, -- Tak-Rethan Abyss
    [7786] = 2255, -- The Underkeep
    -- Undermine
    [8246] = 2346, -- Sidestreet Sluice and Demolition Dome share one poi
    -- K'aresh
    [8273] = 2371, -- Archival Assault
}

local function GetTodayBountifulDelves()
    local results = {}

    for poiID, mapID in pairs(DELVE_POIS) do
        local poiInfo = C_AreaPoiInfo.GetAreaPOIInfo(mapID, poiID)
        if poiInfo and poiInfo.atlasName == "delves-bountiful" then
            local zoneName
            local mapInfo = C_Map.GetMapInfo(mapID)
            if mapInfo and mapInfo.name then
                zoneName = mapInfo.name
            end

            local isOvercharged = false
            if poiInfo.iconWidgetSet and C_UIWidgetManager and C_UIWidgetManager.GetAllWidgetsBySetID then
                local widgets = C_UIWidgetManager.GetAllWidgetsBySetID(poiInfo.iconWidgetSet)
                if widgets and #widgets == 2 then
                    isOvercharged = true
                end
            end

            table.insert(results, {
                name = poiInfo.name or "Unknown Delve",
                zone = zoneName,
                overcharged = isOvercharged,
            })
        end
    end

    table.sort(results, function(a, b)
        return ((a.zone or "") .. (a.name or "")) < ((b.zone or "") .. (b.name or ""))
    end)

    return results
end

local delveDataText = {
    name = "Delves",
    color = {0.4, 0.8, 1},
    icon = "Interface\\Icons\\INV_Misc_Lantern_01",
    update = function(frame)
        frame.text:SetText("Delves: S1")
        frame.text:SetTextColor(0.4, 0.8, 1)
    end,
    tooltip = function()
        GameTooltip:SetText("Delves")

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Currencies:", 0.8, 0.8, 0.8)
        local hasCurrency = false
        for _, currency in ipairs(DELVE_CURRENCIES) do
            local info = C_CurrencyInfo.GetCurrencyInfo(currency.id)
            if info and info.name and info.name ~= "" then
                GameTooltip:AddLine(string.format("  %s: %d", info.name, info.quantity or 0), 1, 1, 1)
                hasCurrency = true
            end
        end
        if not hasCurrency then
            GameTooltip:AddLine("  No delve currencies found", 0.5, 0.5, 0.5)
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Midnight Delve Rewards (Season 1):", 0.9, 0.9, 0.3)
        for _, info in ipairs(MIDNIGHT_DELVE_TIERS) do
            GameTooltip:AddLine(string.format("  Tier %d: %s", info.tier, info.label), 0.9, 0.9, 0.9)
        end

        local todaysBountiful = GetTodayBountifulDelves()
        GameTooltip:AddLine(" ")
        if #todaysBountiful > 0 then
            GameTooltip:AddLine("Today's Bountiful Delves:", 0.8, 0.8, 0.8)
            for _, info in ipairs(todaysBountiful) do
                local nameText = info.name or "Unknown Delve"
                if info.overcharged then
                    nameText = "(OC) " .. nameText
                end
                if info.zone and info.zone ~= "" then
                    GameTooltip:AddLine(string.format("  %s - %s", nameText, info.zone), 1, 1, 1)
                else
                    GameTooltip:AddLine("  " .. nameText, 1, 1, 1)
                end
            end
        else
            GameTooltip:AddLine("Today's Bountiful Delves: none detected", 0.5, 0.5, 0.5)
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open Group Finder", 0.8, 0.8, 0.8)
    end,
    secureMacro = function() return MiniMapRedux.SecurePanelMacro("LFDMicroButton", "PVEFrame", "PVEFrameTab1", "GroupFinderFrame") end,
    onClick = function()
        PVEFrame_ToggleFrame("GroupFinderFrame", LFDParentFrame)
    end,
}

DataTexts:RegisterDataText("delves", delveDataText)
