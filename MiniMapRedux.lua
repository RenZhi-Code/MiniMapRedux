local addonName = ...
local MMR = _G.MiniMapRedux
local import = MMR.import

local function RefreshBars()
    local dt = import("DataTexts")
    dt:RefreshDataTexts()
    dt:ForceShowEnabledBars()
end

SLASH_MINIMAPREDUX1 = "/mmr"
SLASH_MINIMAPREDUX2 = "/minimapredux"
SLASH_MINIMAPREDUX3 = "/mmap"

SlashCmdList["MINIMAPREDUX"] = function(msg)
    local cmd, arg, arg2 = strsplit(" ", (msg or ""):lower())
    local Options = import("Options")

    if cmd == "" or cmd == "config" then
        import("Settings"):Toggle()
    elseif cmd == "bar" then
        import("ButtonManager").ToggleButtonBar()
    elseif cmd == "buttons" and arg == "collect" then
        import("ButtonManager").CollectMinimapButtons()
    elseif cmd == "reset" then
        Options:ConfirmReset()
    elseif cmd == "gold" then
        local gold = import("GoldDataText")
        if arg == "remove" then gold.Remove(arg2)
        elseif arg == "reset" then gold.Reset()
        elseif arg == "prune" then gold.Prune()
        else gold.List() end
    elseif cmd == "databars" or cmd == "databar" then
        if arg == "on" then
            Options:set("disableDataBarsModule", false)
            Options:set("showDataBar1", true)
            Options:set("showMinimapDataBar", true)
        elseif arg == "off" then
            Options:set("disableDataBarsModule", true)
        end
        RefreshBars()
    elseif cmd == "showbars" then
        Options:set("disableDataBarsModule", false)
        Options:set("showDataBar1", true)
        RefreshBars()
    elseif cmd == "datatexts" or cmd == "datatext" then
        import("DataTexts"):RefreshDataTexts()
    else
        print("|cFF33CCFFMiniMapRedux|r: /mmr [config | bar | buttons collect | databars on/off | showbars | gold [remove n | reset | prune] | reset]")
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= addonName then return end
        self:UnregisterEvent("ADDON_LOADED")
        MiniMapRedux_GoldTrackerDB = MiniMapRedux_GoldTrackerDB or {}
        MiniMapRedux_GoldTrackerDB.characters = MiniMapRedux_GoldTrackerDB.characters or {}
        import("Options"):init()
        import("DataTexts"):Init()
        return
    end

    local mm = import("Minimap")
    mm.SetupSquareMinimap()
    mm.UpdateUIElementVisibility()
    -- blizz_minimap re-applies its art and mask for a few seconds after login
    C_Timer.NewTicker(1, function()
        mm.ApplyMask()
        mm.HideCompassAndBorderElements()
    end, 5)
    C_Timer.After(0.5, function()
        mm.RestoreMinimapPosition()
        if import("Options"):get("enableMinimapMovement") then
            mm.SetMinimapMovable(true)
        end
    end)

    C_Timer.After(0.5, import("ButtonManager").CollectMinimapButtons)
    import("DataTexts"):RequestRefresh()

    print("|cFFFF0000Mini|rMap|cFF33CCFFRedux|r loaded (" .. MMR.clientLabel .. "). Type |cFF00FF00/mmr|r for settings")
end)
