local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")


local volumeDataText = {
    name = "Volume",
    color = {0.8, 0.8, 1},
    icon = "Interface\\Icons\\INV_Misc_Ear_NightElf_02",
    update = function(frame)
        local enabled = GetCVar("Sound_EnableAllSound") == "1"
        local master = tonumber(GetCVar("Sound_MasterVolume")) or 0
        local pct = math.floor(master * 100 + 0.5)

        if not enabled then
            frame.text:SetText("Muted")
            frame.text:SetTextColor(1, 0.3, 0.3)
        else
            frame.text:SetFormattedText("Vol: %d%%", pct)
            if pct > 50 then
                frame.text:SetTextColor(0.3, 1, 0.3)
            elseif pct > 0 then
                frame.text:SetTextColor(1, 0.8, 0.3)
            else
                frame.text:SetTextColor(0.5, 0.5, 0.5)
            end
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Volume Control")

        local enabled = GetCVar("Sound_EnableAllSound") == "1"
        local master = tonumber(GetCVar("Sound_MasterVolume")) or 0
        local music = tonumber(GetCVar("Sound_MusicVolume")) or 0
        local sfx = tonumber(GetCVar("Sound_SFXVolume")) or 0
        local ambience = tonumber(GetCVar("Sound_AmbienceVolume")) or 0
        local dialog = tonumber(GetCVar("Sound_DialogVolume")) or 0

        if not enabled then
            GameTooltip:AddLine("All Sound: MUTED", 1, 0.3, 0.3)
        else
            GameTooltip:AddLine("All Sound: Enabled", 0.3, 1, 0.3)
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Volumes:", 0.8, 0.8, 0.8)
        GameTooltip:AddLine(string.format("  Master: %d%%", math.floor(master * 100 + 0.5)), 1, 1, 1)
        GameTooltip:AddLine(string.format("  Music: %d%%", math.floor(music * 100 + 0.5)), 0.8, 0.8, 0.8)
        GameTooltip:AddLine(string.format("  Effects: %d%%", math.floor(sfx * 100 + 0.5)), 0.8, 0.8, 0.8)
        GameTooltip:AddLine(string.format("  Ambience: %d%%", math.floor(ambience * 100 + 0.5)), 0.8, 0.8, 0.8)
        GameTooltip:AddLine(string.format("  Dialog: %d%%", math.floor(dialog * 100 + 0.5)), 0.8, 0.8, 0.8)

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Controls:", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("  Scroll: Change master volume by 5%", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("  Shift+Scroll: Change music volume by 5%", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("  Ctrl+Scroll: Change effects volume by 5%", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("  Click: Toggle mute", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        SetCVar("Sound_EnableAllSound", GetCVar("Sound_EnableAllSound") == "1" and "0" or "1")
    end,
    onMouseWheel = function(frame, delta)
        local cvar = IsShiftKeyDown() and "Sound_MusicVolume" or IsControlKeyDown() and "Sound_SFXVolume" or "Sound_MasterVolume"
        local value = (tonumber(GetCVar(cvar)) or 0) + (delta > 0 and 0.05 or -0.05)
        SetCVar(cvar, string.format("%.2f", math.max(0, math.min(1, value))))

        DataTexts:UpdateAllDataTexts()
    end,
}

DataTexts:RegisterDataText("volume", volumeDataText)
