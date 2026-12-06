local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE or not C_WowTokenPublic then return end

-- the price only needs asking for while the text is on screen
local REQUEST_EVERY = 300

local price, lastUpdate, lastRequest = 0, 0, -REQUEST_EVERY

local function FormatGold(copper)
    local gold = math.floor(copper / 10000)
    if gold >= 1000 then
        return string.format("%dk|cffffd700g|r", math.floor(gold / 1000))
    end
    return string.format("%d|cffffd700g|r", gold)
end

local function Request()
    lastRequest = GetTime()
    C_WowTokenPublic.UpdateMarketPrice()
end

local events = CreateFrame("Frame")
events:RegisterEvent("TOKEN_MARKET_PRICE_UPDATED")
events:SetScript("OnEvent", function()
    local p = C_WowTokenPublic.GetCurrentMarketPrice()
    if p and p > 0 then
        price, lastUpdate = p, GetTime()
    end
end)

local tokenDataText = {
    name = "WoW Token",
    color = {0, 0.8, 1},
    icon = "Interface\\Icons\\WoWToken01",
    update = function(frame)
        if GetTime() - lastRequest >= REQUEST_EVERY then Request() end
        if price > 0 then
            frame.text:SetText("Token: " .. FormatGold(price))
            frame.text:SetTextColor(0, 0.8, 1)
        else
            frame.text:SetText("Token: --")
            frame.text:SetTextColor(0.5, 0.5, 0.5)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("WoW Token")
        if price > 0 then
            GameTooltip:AddLine(string.format("Current Price: %d gold %d silver", math.floor(price / 10000), math.floor(price % 10000 / 100)), 1, 0.8, 0.3)
            local mins = math.floor((GetTime() - lastUpdate) / 60)
            GameTooltip:AddLine(mins > 0 and string.format("Updated: %dm ago", mins) or "Updated: just now", 0.6, 0.6, 0.6)
        else
            GameTooltip:AddLine("Price data unavailable", 0.5, 0.5, 0.5)
            GameTooltip:AddLine("Try again in a moment", 0.6, 0.6, 0.6)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open Shop", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        if StoreFrame_Open then StoreFrame_Open() end
    end,
}

DataTexts:RegisterDataText("wowtoken", tokenDataText)
