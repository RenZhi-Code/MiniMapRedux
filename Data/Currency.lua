local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local project = WOW_PROJECT_ID or 0

-- ids differ per expansion; tbc has no currency api at all and uses the honor/arena globals
local tracked = {}
if project == WOW_PROJECT_MAINLINE then
    tracked = { { id = 1602 }, { id = 1792 }, { id = 2123 } }
elseif _G.WOW_PROJECT_WRATH_CLASSIC and project == _G.WOW_PROJECT_WRATH_CLASSIC then
    tracked = { { id = 391 }, { id = 392 } }
elseif _G.WOW_PROJECT_CATACLYSM_CLASSIC and project == _G.WOW_PROJECT_CATACLYSM_CLASSIC then
    tracked = { { id = 395 }, { id = 392 }, { id = 396 }, { id = 390 } }
end

local tbc = _G.WOW_PROJECT_BURNING_CRUSADE_CLASSIC and project == _G.WOW_PROJECT_BURNING_CRUSADE_CLASSIC
if tbc then
    tracked = { { name = HONOR_POINTS or "Honor Points" }, { name = ARENA_POINTS or "Arena Points" } }
end

local colors = {
    [1602] = { 1, 0.3, 0.3 },
    [1792] = { 0.3, 0.3, 1 },
}
local white = { 1, 1, 1 }

local function Refresh()
    if tbc then
        tracked[1].quantity = _G.GetHonorCurrency and _G.GetHonorCurrency() or 0
        tracked[2].quantity = _G.GetArenaCurrency and _G.GetArenaCurrency() or 0
        return
    end
    for _, c in ipairs(tracked) do
        local info = C_CurrencyInfo.GetCurrencyInfo(c.id)
        c.quantity = info and info.quantity or 0
        if info then
            c.name = info.name
            c.weekly = info.quantityEarnedThisWeek or 0
            c.weeklyMax = info.maxWeeklyQuantity or 0
            c.max = info.maxQuantity or 0
            c.discovered = info.discovered ~= false
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
events:RegisterEvent("PLAYER_MONEY")
events:SetScript("OnEvent", Refresh)

local currencyDataText = {
    name = "Currency",
    color = { 1, 0.8, 0.3 },
    icon = "Interface\\Icons\\INV_Misc_Coin_05",
    update = function(frame)
        local shown
        for _, c in ipairs(tracked) do
            if (c.quantity or 0) > 0 then shown = c break end
        end
        if shown then
            local amount = shown.quantity >= 1000 and string.format("%.1fk", shown.quantity / 1000) or shown.quantity
            frame.text:SetFormattedText("%s: %s", shown.name, amount)
            frame.text:SetTextColor(1, 0.8, 0.3)
        else
            frame.text:SetText("Currency: N/A")
            frame.text:SetTextColor(0.7, 0.7, 0.7)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Currency Information")
        local any = false
        for _, c in ipairs(tracked) do
            if c.name and c.quantity and (tbc and c.quantity > 0 or c.discovered) then
                any = true
                local text = string.format("%s: %d", c.name, c.quantity)
                if (c.weeklyMax or 0) > 0 then
                    text = text .. string.format(" (%d/%d weekly)", c.weekly, c.weeklyMax)
                end
                -- huge caps mean uncapped
                if (c.max or 0) > 0 and c.max < 1000000 then
                    text = text .. string.format(" (Max: %d)", c.max)
                end
                local color = colors[c.id] or white
                GameTooltip:AddLine(text, color[1], color[2], color[3])
            end
        end
        if not any then
            GameTooltip:AddLine("No supported currencies for this client", 0.7, 0.7, 0.7)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open currency panel", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        if ToggleTokenFrame then
            ToggleTokenFrame()
        elseif TokenFrame then
            ToggleCharacter("TokenFrame")
        end
    end,
}

DataTexts:RegisterDataText("currency", currencyDataText)
