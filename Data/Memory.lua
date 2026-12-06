local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

-- the full addon scan is too heavy for every tick; the bar total is refreshed this often
local REFRESH = 15

local totalMB, lastScan = 0, -REFRESH

local function Scan()
    local addons, mem = DataTexts.GetAddonUsage()
    totalMB, lastScan = mem, GetTime()
    return addons
end

local memoryDataText = {
    name = "Memory",
    color = { 0.3, 1, 0.8 },
    icon = "Interface\\Icons\\INV_Misc_Book_01",
    update = function(frame)
        if GetTime() - lastScan >= REFRESH then Scan() end
        frame.text:SetFormattedText("Memory: %.1f MB", totalMB)
        if totalMB < 50 then
            frame.text:SetTextColor(0.3, 1, 0.3)
        elseif totalMB < 100 then
            frame.text:SetTextColor(1, 1, 0.3)
        else
            frame.text:SetTextColor(1, 0.3, 0.3)
        end
    end,
    tooltip = function()
        local addons = Scan()
        GameTooltip:SetText("Memory Usage")
        GameTooltip:AddLine(string.format("Total Memory: %.2f MB", totalMB), 1, 1, 1)
        if #addons > 0 then
            -- sorted, so the first entry is the peak
            GameTooltip:AddLine(string.format("Average: %.2f MB", totalMB / #addons), 0.8, 0.8, 0.8)
            GameTooltip:AddLine(string.format("Peak: %.2f MB (%s)", addons[1].mem, addons[1].name), 0.8, 0.8, 0.8)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("AddOns by Memory Usage:", 1, 1, 0)
            for _, a in ipairs(addons) do
                local r, g = 0.3, 1
                if a.mem > 5 then r, g = 1, 0.3 elseif a.mem > 2 then r, g = 1, 1 end
                GameTooltip:AddLine(string.format("%s: %.2f MB", a.name, a.mem), r, g, 0.3)
            end
        else
            GameTooltip:AddLine("No AddOns loaded", 0.7, 0.7, 0.7)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to collect garbage", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        collectgarbage("collect")
        DEFAULT_CHAT_FRAME:AddMessage("MiniMapRedux: Memory collected", 0.3, 1, 0.3)
        lastScan = -REFRESH
    end,
}

DataTexts:RegisterDataText("memory", memoryDataText)
