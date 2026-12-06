local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local zoneData = {
    zone    = "",
    subzone = "",
    pvpType = "unknown",
}

-- GetZonePVPInfo types
local PVP_INFO = {
    friendly  = { label = "Sanctuary",  r = 0.4, g = 1.0, b = 0.4 },
    contested = { label = "Contested",  r = 1.0, g = 1.0, b = 0.3 },
    hostile   = { label = "PvP Zone",   r = 1.0, g = 0.3, b = 0.3 },
    sanctuary = { label = "Sanctuary",  r = 0.4, g = 0.9, b = 1.0 },
    arena     = { label = "Arena",      r = 1.0, g = 0.5, b = 0.0 },
    combat    = { label = "Combat",     r = 1.0, g = 0.3, b = 0.3 },
}

local GetZonePVPInfo = C_PvP.GetZonePVPInfo

local function RefreshZoneData()
    zoneData.zone    = GetZoneText()    or ""
    zoneData.subzone = GetSubZoneText() or ""
    zoneData.pvpType = GetZonePVPInfo() or "unknown"
end

local zoneEventFrame = CreateFrame("Frame")
zoneEventFrame:RegisterEvent("ZONE_CHANGED")
zoneEventFrame:RegisterEvent("ZONE_CHANGED_INDOORS")
zoneEventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
zoneEventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
zoneEventFrame:SetScript("OnEvent", RefreshZoneData)

local zoneDataText = {
    name  = "Zone",
    color = {0.3, 0.8, 1},
    icon  = "Interface\\Icons\\INV_Misc_Map_01",

    update = function(frame)
        local zone, sub = zoneData.zone, zoneData.subzone
        if sub ~= "" and sub ~= zone then
            frame.text:SetText(zone .. ": " .. sub)
        elseif zone ~= "" then
            frame.text:SetText(zone)
        else
            frame.text:SetText("Unknown Zone")
        end

        if zoneData.pvpType == "hostile" or zoneData.pvpType == "combat" then
            frame.text:SetTextColor(1.0, 0.4, 0.4)
        elseif zoneData.pvpType == "contested" then
            frame.text:SetTextColor(1.0, 1.0, 0.3)
        else
            frame.text:SetTextColor(0.3, 0.8, 1.0)
        end
    end,

    tooltip = function()
        local zone = zoneData.zone ~= "" and zoneData.zone or "Unknown"
        local sub  = zoneData.subzone
        GameTooltip:SetText(zone, 0.3, 0.8, 1)
        if sub ~= "" and sub ~= zone then
            GameTooltip:AddLine(sub, 1, 1, 1)
        end
        local pvp = PVP_INFO[zoneData.pvpType]
        if pvp then
            GameTooltip:AddLine(pvp.label, pvp.r, pvp.g, pvp.b)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open World Map", 0.8, 0.8, 0.8)
    end,

    onClick = function()
        ToggleWorldMap()
    end,
}

DataTexts:RegisterDataText("zone", zoneDataText)
