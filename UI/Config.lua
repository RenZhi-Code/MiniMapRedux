local addonName = ...
local MiniMapRedux = _G.MiniMapRedux

-- blizzard options entry; it only points at the real window
local function CreateConfigPanel()
    local panel = CreateFrame("Frame")
    panel.name = "MiniMapRedux"

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("MiniMapRedux")

    local version = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    version:SetPoint("BOTTOMRIGHT", -16, 16)
    version:SetText("Version: " .. (C_AddOns.GetAddOnMetadata(addonName, "Version") or MiniMapRedux.version))

    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -16)
    open:SetSize(220, 26)
    open:SetText("Open MiniMapRedux Settings")
    open:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        MiniMapRedux.import("Settings"):Open()
    end)

    local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -8)
    hint:SetText("You can also type /mmr (or /minimapredux, /mmap).")

    local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reset:SetPoint("BOTTOMLEFT", 16, 16)
    reset:SetSize(100, 22)
    reset:SetText("Reset Settings")
    reset:SetScript("OnClick", function() MiniMapRedux.import("Options"):ConfirmReset() end)

    return panel
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(CreateConfigPanel(), "MiniMapRedux"))
    end)
end

local Options = {}
local defaultOptions = {
    hideButtons = true,
    minimapScale = 1.0,
    minimapMask = "square",
    barTransparency = 0.4,
    showBlizzardButtons = true,
    barPosition = "LEFT",
    anchorToMinimap = true,
    hideZoomButtons = false,
    hideCalendar = false,
    hideTime = false,
    hideAddonCompartment = false,
    detachBar = false,
    minimizeBar = false,
    autoCollapse = true,
    showDataTexts = false,
    hideButtonBar = true,  -- Auto-hide button bar by default
    moveTrackingButton = true,
    lockDataBars = false,
    showMinimapDataBar = true,
    showDataTextIcons = true,
    disableDataBarsModule = false,
    showMailIcon = false,
    showCraftingOrderIcon = false,
    showInstanceDifficulty = false,
    showMissionsButton = false,
    showCalendarButton = false,
    showAddonCompartment = false,
    showZoomButtons = false,
    zoomButtonsMode = nil,      -- "hidden" | "always" | "hover"; nil = migrate from showZoomButtons
    coordPrecision = 0,         -- decimal places in the Coordinates data text
    enableMinimapMovement = false,
    minimapPosition = nil,
    enableCombatFade = false,
    hideInCombat = false,
    combatFadeOutAlpha = 0.3,
    combatFadeDuration = 0.3,
    minimapBorderThickness = 1,
    minimapBorderColorR = 0.35,
    minimapBorderColorG = 0.35,
    minimapBorderColorB = 0.35,
    minimapBorderColorA = 1,
    borderClassColor = false,

    buttonBarBackgroundOpacity = 85,
    buttonBarButtonSize = 26,
    buttonBarOrientation = "VERTICAL",
    separateBlizzardBar = true,
    blizzardBarPosition = "RIGHT",
    addonBarPosition = "LEFT",
    showDataBar1 = true,
    showDataBar2 = false,
    showDataBar3 = false,
    showDataBar4 = false,
    showDataBar5 = false,
    showDataBar6 = false,
    showDataBar7 = false,
    showDataBar8 = false,
    showDataBar9 = false,
    showDataBar10 = false,
    minimapOpacity = 1.0,
    minimapDataBarOpacity = 0.9,
    minimapDataBarFontSize = 15,
    dataBar1Opacity = 0.9,
    dataBar2Opacity = 0.9,
    dataBar3Opacity = 0.9,
    dataBar4Opacity = 0.9,
    dataBar5Opacity = 0.9,
    dataBar6Opacity = 0.9,
    dataBar7Opacity = 0.9,
    dataBar8Opacity = 0.9,
    dataBar9Opacity = 0.9,
    dataBar10Opacity = 0.9,
    dataBar1FontSize = 13,
    dataBar2FontSize = 13,
    dataBar3FontSize = 13,
    dataBar4FontSize = 13,
    dataBar5FontSize = 13,
    dataBar6FontSize = 13,
    dataBar7FontSize = 13,
    dataBar8FontSize = 13,
    dataBar9FontSize = 13,
    dataBar10FontSize = 13,
    hideDataBarsInCombat = false,
    dataText_memory_position = "DataBar1",
    dataText_coordinates_position = "DataBar1",
    dataText_clock_position = "minimap",
    dataText_durability_position = "DataBar1",
    dataText_gold_position = "DataBar1",
    dataText_guild_position = "DataBar1",
    dataText_friends_position = "DataBar1",
    dataText_mail_position = "DataBar1",
    dataText_experience_position = "minimap",
    dataText_bags_position = "DataBar1",
    dataText_talents_position = "DataBar1",
    dataText_reputation_position = "DataBar1",
    dataText_currency_position = "DataBar1",
    dataText_zone_position = "DataBar1",
    dataText_session_position = "DataBar2",
    dataText_performance_position = "DataBar2",
    whitelist = {
        ZygorGuidesViewerMapIcon = true,
        TrinketMenu_IconFrame = true,
        CodexBrowserIcon = true,
        ExpansionLandingPageMinimapButton = true,
        KhazSummaryButton = true,
        KhazAlgarSummaryButton = true,
        KhazSummaryMinimapButton = true,
        CellMinimapButton = true,
        KalielTrackerMinimapButton = true,
        QuazziUIMinimapButton = true,
        WeakAurasMinimapButton = true,
        Cell = true,
        KalielTracker = true,
        QuazziUI = true,
        WeakAuras = true,
    },
    blacklist = {},
    buttonScale = 1.0,
    version = 0,
}

local function IsValidPosition(pos)
    if pos == "minimap" or pos == "hide" then return true end
    local n = type(pos) == "string" and tonumber(pos:match("^DataBar(%d+)$"))
    return n ~= nil and n >= 1 and n <= 10
end

local legacyPositions = { other = "DataBar1", second = "DataBar2", third = "DataBar1" }

local function CopyDefault(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = CopyDefault(x) end
    return t
end

function Options:EnsureDataTextPosition(key)
    local db = MiniMapReduxDB
    local k = "dataText_" .. key .. "_position"
    local v = legacyPositions[db[k]] or db[k]
    if not IsValidPosition(v) then v = defaultOptions[k] or "DataBar1" end
    db[k] = v
end

function Options:InitializeDataTextPositions()
    local DataTexts = MiniMapRedux.import("DataTexts")
    for key in pairs(DataTexts:GetAvailableDataTexts()) do
        self:EnsureDataTextPosition(key)
    end
end

function Options:init()
    MiniMapReduxDB = MiniMapReduxDB or {}
    local db = MiniMapReduxDB

    for k, v in pairs(defaultOptions) do
        if db[k] == nil then db[k] = CopyDefault(v) end
    end

    -- zoomButtonsMode replaced the old on/off flag; the button collector still reads showZoomButtons
    if db.zoomButtonsMode == nil then
        db.zoomButtonsMode = db.showZoomButtons and "always" or "hidden"
    end
    db.showZoomButtons = db.zoomButtonsMode ~= "hidden"

    -- v4 switched the minimap icon toggles off once
    if (db.version or 0) < 4 then
        for _, k in ipairs({ "showMailIcon", "showCraftingOrderIcon", "showInstanceDifficulty", "showMissionsButton", "showCalendarButton" }) do
            if db[k] == true then db[k] = false end
        end
        db.version = 4
    end

    -- data modules register before saved vars load, so positions are checked here
    self:InitializeDataTextPositions()
end

function Options:get(key)
    return MiniMapReduxDB and MiniMapReduxDB[key]
end

function Options:set(key, value)
    MiniMapReduxDB[key] = value
end

function Options:getDefault(key)
    return defaultOptions[key]
end

function Options:reset()
    MiniMapReduxDB = {}
    self:init()
end

-- reset touches the minimap, bars and every collected button; a reload is the only clean way back
StaticPopupDialogs["MINIMAPREDUX_RESET"] = {
    text = "Reset all MiniMapRedux settings to defaults?\n\nThis reloads your UI and cannot be undone.",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        Options:reset()
        ReloadUI()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function Options:ConfirmReset()
    StaticPopup_Show("MINIMAPREDUX_RESET")
end

MiniMapRedux.export("Options", Options)
