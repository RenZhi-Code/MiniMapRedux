local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
local Options = MiniMapRedux.import("Options")

local BAR_FORMAT = { [0] = "Coords: %.0f, %.0f", "Coords: %.1f, %.1f", "Coords: %.2f, %.2f" }

local function Precision()
    local p = tonumber(Options:get("coordPrecision")) or 0
    return math.max(0, math.min(2, math.floor(p)))
end

local function Position()
    local mapID = C_Map.GetBestMapForUnit("player")
    local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    if pos then
        local x, y = pos:GetXY()
        if x and y and x > 0 and y > 0 then return x * 100, y * 100 end
    end
end

local coordinatesDataText = {
    name = "Coordinates",
    color = { 0.3, 0.8, 1 },
    icon = "Interface\\Icons\\INV_Misc_Map_01",
    update = function(frame)
        local x, y = Position()
        if x then
            -- truncated, the way the world map shows them
            local p = Precision()
            local mult = 10 ^ p
            frame.text:SetFormattedText(BAR_FORMAT[p], math.floor(x * mult) / mult, math.floor(y * mult) / mult)
            frame.text:SetTextColor(0.3, 0.8, 1)
        else
            frame.text:SetText("Coords: N/A")
            frame.text:SetTextColor(0.7, 0.7, 0.7)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Player Coordinates")
        local x, y = Position()
        if x then
            local fmt = "%." .. math.max(1, Precision()) .. "f%%"
            GameTooltip:AddLine(string.format("X: " .. fmt, x), 1, 1, 1)
            GameTooltip:AddLine(string.format("Y: " .. fmt, y), 1, 1, 1)
            local zone, sub = GetZoneText(), GetSubZoneText()
            if zone and zone ~= "" then
                GameTooltip:AddLine("Zone: " .. zone, 0.8, 0.8, 0.8)
            end
            if sub and sub ~= "" and sub ~= zone then
                GameTooltip:AddLine("Area: " .. sub, 0.8, 0.8, 0.8)
            end
        else
            GameTooltip:AddLine("Coordinates not available", 0.7, 0.7, 0.7)
            GameTooltip:AddLine("Try opening the world map", 0.8, 0.8, 0.8)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open world map", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        ToggleWorldMap()
    end,
}

DataTexts:RegisterDataText("coordinates", coordinatesDataText)
