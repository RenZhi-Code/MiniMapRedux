local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local function Latency()
    local _, _, home, world = GetNetStats()
    return home or 0, world or 0
end

local performanceDataText = {
    name = "Performance",
    color = { 1, 0.8, 0.3 },
    icon = "Interface\\Icons\\Ability_Rogue_Sprint",
    update = function(frame)
        local fps = GetFramerate()
        local lag = math.max(Latency())
        frame.text:SetFormattedText("FPS:%d | L:%dms", fps, lag)
        -- one colour for two numbers: average of the fps and latency ratings
        local fr, fg = 1, 0.3
        if fps > 60 then fr, fg = 0.3, 1 elseif fps > 30 then fr, fg = 1, 1 end
        local lr, lg = 0.3, 1
        if lag > 300 then lr, lg = 1, 0.3 elseif lag > 100 then lr, lg = 1, 1 end
        frame.text:SetTextColor((fr + lr) / 2, (fg + lg) / 2, 0.3)
    end,
    tooltip = function()
        local fps = GetFramerate()
        local home, world = Latency()
        local addons, totalMem, totalCPU, profiling = DataTexts.GetAddonUsage()

        GameTooltip:SetText("Performance Metrics")
        GameTooltip:AddLine(string.format("FPS: %.1f", fps), 1, 1, 1)
        GameTooltip:AddLine(string.format("Home Latency: %d ms", home), 1, 1, 1)
        GameTooltip:AddLine(string.format("World Latency: %d ms", world), 1, 1, 1)

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(string.format("AddOn Memory: %.2f MB", totalMem), 1, 1, 1)
        GameTooltip:AddLine(string.format("Lua Memory: %.2f MB", collectgarbage("count") / 1024), 1, 1, 1)
        if profiling then
            GameTooltip:AddLine(string.format("Total AddOn CPU: %.1f s", totalCPU), 1, 1, 1)
        end

        if #addons > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(profiling and "Top AddOns (Mem / CPU):" or "Top AddOns (Mem):", 1, 1, 0)
            for i = 1, math.min(#addons, 8) do
                local a = addons[i]
                if profiling then
                    GameTooltip:AddLine(string.format("%s: %.2f MB, %.1f s", a.name, a.mem, a.cpu), 0.8, 0.8, 0.8)
                else
                    GameTooltip:AddLine(string.format("%s: %.2f MB", a.name, a.mem), 0.8, 0.8, 0.8)
                end
            end
        end

        GameTooltip:AddLine(" ")
        if fps < 30 then
            GameTooltip:AddLine("FPS is low. Consider:", 1, 1, 0)
            GameTooltip:AddLine("- Reducing graphics settings", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("- Disabling some addons", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("- Closing other applications", 0.8, 0.8, 0.8)
        elseif fps < 60 then
            GameTooltip:AddLine("FPS is acceptable but could be better", 1, 1, 0)
        else
            GameTooltip:AddLine("FPS is good", 0.3, 1, 0.3)
        end
        if home > 100 or world > 100 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Latency is high. Consider:", 1, 1, 0)
            GameTooltip:AddLine("- Checking your internet connection", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("- Using a wired connection", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("- Closing bandwidth-intensive applications", 0.8, 0.8, 0.8)
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open system settings", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        if Settings.GRAPHICS_CATEGORY_ID then
            Settings.OpenToCategory(Settings.GRAPHICS_CATEGORY_ID)
        else
            SettingsPanel:SetShown(not SettingsPanel:IsShown())
        end
    end,
}

DataTexts:RegisterDataText("performance", performanceDataText)
