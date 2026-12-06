local MiniMapRedux = _G.MiniMapRedux
local Settings = MiniMapRedux.import("Settings")
local Options = MiniMapRedux.import("Options")
local MinimapModule = MiniMapRedux.import("Minimap")
local ButtonManager = MiniMapRedux.import("ButtonManager")
local DataTexts = MiniMapRedux.import("DataTexts")

local function Getter(key, default)
    return function()
        local v = Options:get(key)
        if v == nil then return default end
        return v
    end
end

local function Setter(key, after)
    return function(v)
        Options:set(key, v)
        after()
    end
end

local function Percent(v) return string.format("%d%%", v * 100 + 0.5) end

local function Recollect()
    C_Timer.After(0.1, ButtonManager.CollectMinimapButtons)
end

local function RefreshTexts()
    DataTexts:RefreshDataTexts()
end

local function IndicatorChild(key)
    local indicator = MinimapCluster and MinimapCluster.IndicatorFrame
    return indicator and indicator[key]
end

-- only icons this client has are offered
local ICONS = {
    { "Mail", "showMailIcon", function() return IndicatorChild("MailFrame") or _G.MiniMapMailFrame end },
    { "Crafting orders", "showCraftingOrderIcon", function() return IndicatorChild("CraftingOrderFrame") end },
    { "Instance difficulty", "showInstanceDifficulty", function() return (MinimapCluster and MinimapCluster.InstanceDifficulty) or _G.MiniMapInstanceDifficulty end },
    { "Expansion / missions button", "showMissionsButton", function() return _G.ExpansionLandingPageMinimapButton or _G.GarrisonLandingPageMinimapButton end },
    { "Calendar", "showCalendarButton", function() return _G.GameTimeFrame end },
    { "Addon compartment", "showAddonCompartment", function() return _G.AddonCompartmentFrame end },
}
Settings.ICONS = ICONS

Settings.ZOOM_MODES = {
    { value = "hidden", text = "Hidden" },
    { value = "hover", text = "Show on hover" },
    { value = "always", text = "Always show" },
}

Settings.FADE_MODES = {
    { value = "inCombat", text = "In combat" },
    { value = "outOfCombat", text = "Out of combat" },
}

Settings.BAR_POSITIONS = {
    { value = "LEFT", text = "Left of minimap" },
    { value = "RIGHT", text = "Right of minimap" },
    { value = "TOP", text = "Above minimap" },
    { value = "BOTTOM", text = "Below minimap" },
    { value = "TOPLEFT", text = "Top left corner" },
    { value = "TOPRIGHT", text = "Top right corner" },
    { value = "BOTTOMLEFT", text = "Bottom left corner" },
    { value = "BOTTOMRIGHT", text = "Bottom right corner" },
}

Settings.CLOCK_FORMATS = {
    { value = "auto", text = "Match WoW clock" },
    { value = "12hr", text = "12-hour" },
    { value = "24hr", text = "24-hour" },
}

Settings.CLOCK_SOURCES = {
    { value = "auto", text = "Match WoW clock" },
    { value = "local", text = "Local (your computer)" },
    { value = "realm", text = "Realm (server)" },
}

Settings.PRECISIONS = {
    { value = 0, text = "Whole numbers (45, 62)" },
    { value = 1, text = "1 decimal (45.3, 62.1)" },
    { value = 2, text = "2 decimals (45.32, 62.18)" },
}

local POSITIONS = { { value = "minimap", text = "Minimap bar" } }
for i = 1, 10 do POSITIONS[#POSITIONS + 1] = { value = "DataBar" .. i, text = "Data Bar " .. i } end
POSITIONS[#POSITIONS + 1] = { value = "hide", text = "Hidden" }

Settings:AddPage("Shape", function(lay)
    lay:Title("Shape & Size")
    lay:Dropdown("Shape", { { value = "square", text = "Square" }, { value = "circle", text = "Circle" } },
        Getter("minimapMask", "square"), Setter("minimapMask", MinimapModule.UpdateMinimapMask))
    lay:Slider("Scale", 0.5, 2, 0.05, Getter("minimapScale", 1), Setter("minimapScale", MinimapModule.UpdateScale), Percent)
    lay:Side()
    lay:Slider("Opacity", 0, 1, 0.05, Getter("minimapOpacity", 1), Setter("minimapOpacity", MinimapModule.UpdateMinimapOpacity), Percent)

    lay:Title("Position")
    lay:Option("Let me drag the minimap", "enableMinimapMovement", function(v)
        MinimapModule.SetMinimapMovable(v)
        if v then MinimapModule.RestoreMinimapPosition() end
    end, "Drag the minimap with the left mouse button. Mostly for clients without Edit Mode.")
end)

local function ApplyClassColor()
    local _, class = UnitClass("player")
    local color = (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class]) or RAID_CLASS_COLORS[class]
    if not color then return end
    Options:set("minimapBorderColorR", color.r)
    Options:set("minimapBorderColorG", color.g)
    Options:set("minimapBorderColorB", color.b)
    Options:set("minimapBorderColorA", 1)
    MinimapModule.UpdateBorderColor()
end

Settings:AddPage("Border", function(lay)
    lay:Title("Border")
    lay:Slider("Thickness", 1, 12, 1, Getter("minimapBorderThickness", 1), Setter("minimapBorderThickness", MinimapModule.UpdateBorderThickness), function(v) return v .. " px" end)
    local swatch = lay:Color("Border colour",
        function()
            return Options:get("minimapBorderColorR") or 0, Options:get("minimapBorderColorG") or 0,
                Options:get("minimapBorderColorB") or 0, Options:get("minimapBorderColorA") or 1
        end,
        function(r, g, b, a)
            Options:set("minimapBorderColorR", r)
            Options:set("minimapBorderColorG", g)
            Options:set("minimapBorderColorB", b)
            Options:set("minimapBorderColorA", a)
            MinimapModule.UpdateBorderColor()
        end, "Click to pick a colour and opacity.")
    lay:Option("Use my class colour", "borderClassColor", function(v)
        if v then ApplyClassColor() end
        swatch:SetEnabled(not v)
        swatch:SetAlpha(v and 0.4 or 1)
    end, "Overrides the colour above.")
    lay:Refresh(function()
        local locked = Options:get("borderClassColor")
        swatch:SetEnabled(not locked)
        swatch:SetAlpha(locked and 0.4 or 1)
    end)
end)

Settings:AddPage("Combat", function(lay)
    lay:Title("Combat")
    lay:Option("Hide the minimap in combat", "hideInCombat", MinimapModule.UpdateCombatFade)
    lay:Option("Fade the minimap", "enableCombatFade", MinimapModule.UpdateCombatFade,
        "Hovering the minimap always shows it fully.")
    lay:Dropdown("Fade when", Settings.FADE_MODES, Getter("combatFadeMode", "inCombat"), Setter("combatFadeMode", MinimapModule.UpdateCombatFade),
        "In combat: fades while fighting. Out of combat: stays faded until you fight or hover it.")
    lay:Side()
    lay:Slider("Faded opacity", 0, 1, 0.05, Getter("combatFadeOutAlpha", 0.3), Setter("combatFadeOutAlpha", MinimapModule.UpdateCombatFade), Percent)
end)

Settings:AddPage("Icons", function(lay)
    lay:Title("Minimap Icons")
    lay:Note("Icons you turn off are hidden, or moved into the button bar when it collects Blizzard buttons.")
    local function Apply()
        MinimapModule.UpdateUIElementVisibility()
        Recollect()
    end
    for _, icon in ipairs(ICONS) do
        if icon[3]() then lay:Option(icon[1], icon[2], Apply) end
    end

    lay:Title("Zoom Buttons")
    lay:Dropdown("Zoom buttons", Settings.ZOOM_MODES, Getter("zoomButtonsMode", "hidden"), function(value)
        local wasShown = Options:get("showZoomButtons")
        Options:set("zoomButtonsMode", value)
        Options:set("showZoomButtons", value ~= "hidden")
        MinimapModule.UpdateUIElementVisibility()
        -- shown or not decides whether the button bar collects them
        if wasShown ~= (value ~= "hidden") then ButtonManager.CollectMinimapButtons() end
    end, "Hidden: scroll the mouse wheel over the map to zoom.")
end)

Settings:AddPage("ButtonBar", function(lay)
    lay:Title("Collection")
    lay:Option("Collect minimap buttons into a bar", "hideButtons", Recollect,
        "Turning this off puts every button back where it came from.")
    lay:Option("Include Blizzard buttons", "showBlizzardButtons", Recollect)
    lay:Option("Auto-hide the bar", "hideButtonBar", ButtonManager.UpdateBarVisibility,
        "Hidden until you hover the bar or the minimap. Middle-click the minimap, or type /mmr bar, to show or hide it by hand.")
    lay:Button("Collect buttons now", ButtonManager.CollectMinimapButtons, "Picks up buttons from addons that loaded late.")

    lay:Title("Layout")
    lay:Dropdown("Position", Settings.BAR_POSITIONS, Getter("barPosition", "LEFT"), Setter("barPosition", ButtonManager.UpdateBarPosition))
    lay:Side()
    lay:Dropdown("Direction", { { value = "VERTICAL", text = "Vertical" }, { value = "HORIZONTAL", text = "Horizontal" } },
        Getter("buttonBarOrientation", "VERTICAL"), Setter("buttonBarOrientation", ButtonManager.Relayout))
    lay:Slider("Button size", 16, 40, 1, Getter("buttonBarButtonSize", 26), Setter("buttonBarButtonSize", ButtonManager.Relayout), function(v) return v .. " px" end)
    lay:Side()
    lay:Slider("Background opacity", 0, 100, 5, Getter("buttonBarBackgroundOpacity", 85), Setter("buttonBarBackgroundOpacity", ButtonManager.Relayout), function(v) return v .. "%" end)
end)

Settings:AddPage("DataBars", function(lay)
    lay:Title("Data Bars")
    lay:Check("Enable data bars",
        function() return not Options:get("disableDataBarsModule") end,
        function(v)
            Options:set("disableDataBarsModule", not v)
            if v then
                Options:set("showDataBar1", true)
                Options:set("showMinimapDataBar", true)
            end
            DataTexts:RefreshDataTexts()
            if v then DataTexts:ForceShowEnabledBars() end
        end, "The bars that show data texts. Off frees everything they use.")
    lay:Option("Lock bars in place", "lockDataBars", function() DataTexts:UpdateDataBarLocks() end)
    lay:Option("Show icons", "showDataTextIcons", function() DataTexts:UpdateDataTextIconVisibility() end)
    lay:Option("Hide in combat", "hideDataBarsInCombat", function() DataTexts:UpdateCombatVisibility() end)

    local function Opacity() DataTexts:UpdateDataBarOpacity() end
    local function Fonts() DataTexts:UpdateDataBarFontSizes() end
    local function Size(v) return v .. " pt" end

    lay:Title("Minimap Bar")
    lay:Option("Show the minimap bar", "showMinimapDataBar", RefreshTexts)
    lay:Slider("Opacity", 0, 1, 0.05, Getter("minimapDataBarOpacity", 0.9), Setter("minimapDataBarOpacity", Opacity), Percent)
    lay:Side()
    lay:Slider("Font size", 8, 20, 1, Getter("minimapDataBarFontSize", 15), Setter("minimapDataBarFontSize", Fonts), Size)

    for i = 1, 10 do
        lay:Title("Data Bar " .. i)
        lay:Option("Show", "showDataBar" .. i, RefreshTexts)
        lay:Slider("Opacity", 0, 1, 0.05, Getter("dataBar" .. i .. "Opacity", 0.9), Setter("dataBar" .. i .. "Opacity", Opacity), Percent)
        lay:Side()
        lay:Slider("Font size", 8, 20, 1, Getter("dataBar" .. i .. "FontSize", 13), Setter("dataBar" .. i .. "FontSize", Fonts), Size)
    end
end)

local GROUPS = {
    { "Character", { "experience", "reputation", "gold", "durability", "repair", "itemlevel", "bags", "talents", "lootspec", "professions", "played" } },
    { "World", { "zone", "coordinates", "clock", "calendar", "quests", "currency", "renown", "speed" } },
    { "Social", { "friends", "guild", "mail" } },
    { "Dungeons & PvP", { "keystone", "vault", "lockouts", "delves", "pvprating", "queuemaster" } },
    { "System", { "performance", "memory", "session", "volume", "wowtoken", "housing" } },
}
Settings.TEXT_GROUPS = GROUPS

Settings:AddPage("Assign", function(lay)
    lay:Title("Assignments")
    lay:Note("Choose where each data text shows. Texts this client doesn't have aren't listed.")
    local available = DataTexts:GetAvailableDataTexts()
    Options:InitializeDataTextPositions()

    local listed = {}
    local function Row(key)
        listed[key] = true
        local k = "dataText_" .. key .. "_position"
        lay:Dropdown(available[key].name or key, POSITIONS, Getter(k, "DataBar1"), Setter(k, RefreshTexts), nil, 200)
    end

    for _, group in ipairs(GROUPS) do
        lay:Title(group[1])
        local column = 0
        for _, key in ipairs(group[2]) do
            if available[key] then
                if column == 1 then lay:Side() end
                Row(key)
                column = 1 - column
            end
        end
    end

    local others = {}
    for key in pairs(available) do
        if not listed[key] then others[#others + 1] = key end
    end
    if #others == 0 then return end
    table.sort(others)
    lay:Title("Other")
    for i, key in ipairs(others) do
        if i % 2 == 0 then lay:Side() end
        Row(key)
    end
end)

Settings:AddPage("TextOptions", function(lay)
    lay:Title("Clock")
    lay:Dropdown("Time format", Settings.CLOCK_FORMATS, Getter("clockFormat", "auto"), Setter("clockFormat", RefreshTexts),
        "Match WoW clock follows the 24-hour setting on Blizzard's clock (left-click the clock text to open it).")
    lay:Side()
    lay:Dropdown("Time shown", Settings.CLOCK_SOURCES, Getter("clockSource", "auto"), Setter("clockSource", RefreshTexts),
        "Local is your computer's time zone. Realm is the server's.")

    lay:Title("Coordinates")
    lay:Dropdown("Precision", Settings.PRECISIONS, function() return tonumber(Options:get("coordPrecision")) or 0 end,
        Setter("coordPrecision", RefreshTexts), nil, 240)
end)

Settings:AddPage("Reset", function(lay)
    lay:Title("Reset")
    lay:Note("Puts every MiniMapRedux setting back to its default and reloads your UI. Collected buttons, bar positions and data text assignments are all reset. This can't be undone.", 1, 0.8, 0.8)
    lay:Button("Reset all settings", function() Options:ConfirmReset() end)
end)
