local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local SLOT_NAMES = {
    [1] = "Head", [2] = "Neck", [3] = "Shoulder", [4] = "Shirt", [5] = "Chest",
    [6] = "Waist", [7] = "Legs", [8] = "Feet", [9] = "Wrist", [10] = "Hands",
    [11] = "Finger", [12] = "Finger", [13] = "Trinket", [14] = "Trinket",
    [15] = "Back", [16] = "Main Hand", [17] = "Off Hand", [18] = "Ranged", [19] = "Tabard",
}

local overall, lowest = 100, 100
local items = {}

local function PercentColor(pct)
    if pct < 20 then return 1, 0.3, 0.3 end
    if pct < 50 then return 1, 1, 0.3 end
    if pct < 100 then return 0.6, 1, 0.3 end
    return 0.3, 1, 0.3
end

local function Refresh()
    local current, max = 0, 0
    lowest = 100
    wipe(items)
    for i = 1, 19 do
        local cur, top = GetInventoryItemDurability(i)
        if cur and top and top > 0 then
            current, max = current + cur, max + top
            local pct = cur / top * 100
            if pct < lowest then lowest = pct end
            -- the link has the name even when the item cache doesn't
            local link = GetInventoryItemLink("player", i)
            items[#items + 1] = {
                slot = SLOT_NAMES[i] or "",
                name = link and link:match("%[(.-)%]") or SLOT_NAMES[i] or ("Slot " .. i),
                percentage = pct,
                current = cur,
                max = top,
                rarity = GetInventoryItemQuality("player", i) or 1,
            }
        end
    end
    overall = max > 0 and current / max * 100 or 100
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UPDATE_INVENTORY_DURABILITY")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:SetScript("OnEvent", Refresh)

local durabilityDataText = {
    name = "Durability",
    color = { 0.8, 0.6, 0.3 },
    icon = "Interface\\Icons\\INV_Hammer_20",
    update = function(frame)
        -- the worst item only gets called out when it's well below the average
        if lowest < overall - 5 then
            frame.text:SetFormattedText("Dur: %.0f%% (Low: %.0f%%)", overall, lowest)
        else
            frame.text:SetFormattedText("Dur: %.0f%%", overall)
        end
        if lowest < 20 then
            frame.text:SetTextColor(1, 0.3, 0.3)
        elseif lowest < 50 then
            frame.text:SetTextColor(1, 1, 0.3)
        else
            frame.text:SetTextColor(0.3, 1, 0.3)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Equipment Durability")
        if #items == 0 then
            GameTooltip:AddLine("No equipped items with durability", 0.8, 0.8, 0.8)
        else
            GameTooltip:AddDoubleLine("Overall", string.format("%.0f%%", overall), 1, 1, 1, PercentColor(overall))
            GameTooltip:AddLine(" ")
            for _, item in ipairs(items) do
                local q = ITEM_QUALITY_COLORS[item.rarity]
                local r, g, b = 1, 1, 1
                if q then r, g, b = q.r, q.g, q.b end
                local pr, pg, pb = PercentColor(item.percentage)
                GameTooltip:AddDoubleLine(
                    string.format("|cffaaaaaa%s:|r %s", item.slot, item.name),
                    string.format("%.0f%% |cff888888(%d/%d)|r", item.percentage, item.current, item.max),
                    r, g, b, pr, pg, pb)
            end
            GameTooltip:AddLine(" ")
            if lowest >= 100 then
                GameTooltip:AddLine("All items are at full durability", 0.3, 1, 0.3)
            elseif lowest < 50 then
                GameTooltip:AddLine("Repair recommended", 1, 0.8, 0.3)
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open character panel", 0.8, 0.8, 0.8)
    end,
    secureClick = "CharacterMicroButton",
    -- only used when the secure button could not be made
    onClick = function()
        ToggleCharacter("PaperDollFrame")
    end,
}

DataTexts:RegisterDataText("durability", durabilityDataText)
