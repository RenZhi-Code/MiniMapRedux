local MiniMapRedux = _G.MiniMapRedux
local Settings = MiniMapRedux.import("Settings")
local Options = MiniMapRedux.import("Options")
local DataTexts = MiniMapRedux.import("DataTexts")

local function Get(key) return Options:get(key) end
local function On(key) return function() return Get(key) and true or false end end

local function TextFor(list, value)
    for _, item in ipairs(list) do
        if item.value == value then return item.text end
    end
end

local function DataBarsOn() return not Get("disableDataBarsModule") end

-- each row: label, page, state() returning on and an optional detail. info rows aren't counted
local GROUPS = {
    { title = "Minimap", rows = {
        { "Shape", "Shape", function()
            return true, Get("minimapMask") == "circle" and "Circle" or "Square"
        end, info = true },
        { "Scale", "Shape", function()
            return true, string.format("%d%%", (Get("minimapScale") or 1) * 100 + 0.5)
        end, info = true },
        { "Draggable", "Shape", On("enableMinimapMovement") },
        { "Class colour border", "Border", On("borderClassColor") },
        { "Hide in combat", "Combat", On("hideInCombat") },
        { "Combat fade", "Combat", function()
            local on = Get("enableCombatFade") and true or false
            return on, on and TextFor(Settings.FADE_MODES, Get("combatFadeMode") or "inCombat") or nil
        end },
        { "Zoom buttons", "Icons", function()
            local mode = Get("zoomButtonsMode") or "hidden"
            return mode ~= "hidden", TextFor(Settings.ZOOM_MODES, mode)
        end },
    } },
    { title = "Minimap Icons", icons = true, rows = {} },
    { title = "Button Bar", rows = {
        { "Collect buttons", "ButtonBar", On("hideButtons") },
        { "Include Blizzard buttons", "ButtonBar", On("showBlizzardButtons") },
        { "Auto-hide", "ButtonBar", On("hideButtonBar") },
        { "Position", "ButtonBar", function()
            return true, TextFor(Settings.BAR_POSITIONS, Get("barPosition") or "LEFT")
        end, info = true },
    } },
    { title = "Data Bars", rows = {
        { "Data bars", "DataBars", DataBarsOn },
        { "Minimap bar", "DataBars", function() return DataBarsOn() and Get("showMinimapDataBar") and true or false end },
        { "Extra bars", "DataBars", function()
            local n = 0
            for i = 1, 10 do
                if Get("showDataBar" .. i) then n = n + 1 end
            end
            return DataBarsOn() and n > 0, n .. " of 10"
        end },
        { "Locked", "DataBars", On("lockDataBars") },
        { "Icons", "DataBars", On("showDataTextIcons") },
        { "Hide in combat", "DataBars", On("hideDataBarsInCombat") },
    } },
    { title = "Data Texts", rows = {
        { "Shown", "Assign", function()
            local shown, total = 0, 0
            for key in pairs(DataTexts:GetAvailableDataTexts()) do
                total = total + 1
                if Get("dataText_" .. key .. "_position") ~= "hide" then shown = shown + 1 end
            end
            return true, shown .. " of " .. total
        end, info = true },
        { "Clock", "TextOptions", function()
            return true, TextFor(Settings.CLOCK_FORMATS, Get("clockFormat") or "auto")
        end, info = true },
        { "Coordinates", "TextOptions", function()
            local n = tonumber(Get("coordPrecision")) or 0
            return true, n == 0 and "whole numbers" or (n .. " decimal" .. (n > 1 and "s" or ""))
        end, info = true },
    } },
}

local ROW_H, HEADER_H, GROUP_GAP, COL_GAP = 18, 22, 10, 16

local function MakeRow(parent, def, width)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, ROW_H)
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)

    btn.dot = btn:CreateTexture(nil, "ARTWORK")
    btn.dot:SetSize(8, 8)
    btn.dot:SetPoint("LEFT", 4, 0)
    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("LEFT", btn.dot, "RIGHT", 8, 0)
    btn.label:SetText(def[1])
    btn.state = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    btn.state:SetPoint("RIGHT", -4, 0)

    btn:SetScript("OnClick", function() Settings:ShowPage(def[2]) end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(def[1], 1, 0.82, 0)
        GameTooltip:AddLine("Click to open its settings.", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    btn.def = def
    return btn
end

local function PaintRow(btn)
    local on, detail = btn.def[3]()
    if on then
        btn.dot:SetColorTexture(0.25, 0.85, 0.35, 1)
        btn.label:SetTextColor(0.95, 0.95, 0.95)
        btn.state:SetText("|cff66dd77" .. (detail or "On") .. "|r")
    else
        btn.dot:SetColorTexture(0.35, 0.35, 0.35, 1)
        btn.label:SetTextColor(0.55, 0.55, 0.55)
        btn.state:SetText("|cff777777" .. (detail or "Off") .. "|r")
    end
    return on
end

Settings:AddPage("Overview", function(lay)
    local sc = lay.child
    local title = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 10, -10)
    title:SetText("Overview")
    local summary = sc:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    summary:SetPoint("LEFT", title, "RIGHT", 12, 0)
    local hint = sc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    hint:SetTextColor(0.7, 0.7, 0.7)
    hint:SetText("|cff66dd77Green|r is on, |cff888888grey|r is off. Click any line to go to its settings.")

    for _, icon in ipairs(Settings.ICONS) do
        if icon[3]() then
            GROUPS[2].rows[#GROUPS[2].rows + 1] = { icon[1], "Icons", On(icon[2]) }
        end
    end

    -- two columns; each group goes in whichever is shorter so far
    local colW = math.floor((sc:GetWidth() - 20 - COL_GAP) / 2)
    local colY = { -58, -58 }
    local rows = {}
    for _, group in ipairs(GROUPS) do
        if #group.rows > 0 then
            local col = colY[1] >= colY[2] and 1 or 2
            local x, y = 10 + (col - 1) * (colW + COL_GAP), colY[col]

            local header = sc:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            header:SetPoint("TOPLEFT", x, y)
            header:SetText(group.title)
            local line = sc:CreateTexture(nil, "ARTWORK")
            line:SetColorTexture(1, 0.82, 0, 0.25)
            line:SetSize(colW, 1)
            line:SetPoint("TOPLEFT", x, y - 16)
            y = y - HEADER_H

            for _, def in ipairs(group.rows) do
                local row = MakeRow(sc, def, colW)
                row:SetPoint("TOPLEFT", x, y)
                rows[#rows + 1] = row
                y = y - ROW_H
            end
            colY[col] = y - GROUP_GAP
        end
    end
    lay.y = math.min(colY[1], colY[2])

    local function Refresh()
        local onCount, total = 0, 0
        for _, row in ipairs(rows) do
            local on = PaintRow(row)
            if not row.def.info then
                total = total + 1
                if on then onCount = onCount + 1 end
            end
        end
        summary:SetText(string.format("|cff66dd77%d|r of %d features on", onCount, total))
    end
    lay:Refresh(Refresh)
end)
