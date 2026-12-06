local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

-- retail adds the reagent bag; on classic ids above 4 are bank bags
local LAST_BAG = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4

local total, used = 0, 0
local bags = {}

local function Refresh()
    total, used = 0, 0
    wipe(bags)
    for i = 0, LAST_BAG do
        local slots = C_Container.GetContainerNumSlots(i) or 0
        if slots > 0 then
            local free = C_Container.GetContainerNumFreeSlots(i) or 0
            total, used = total + slots, used + slots - free
            local name, quality = i == 0 and (BACKPACK_TOOLTIP or "Backpack") or "Bag " .. i, 1
            local link = i > 0 and GetInventoryItemLink("player", C_Container.ContainerIDToInventoryID(i))
            if link then
                local itemName, _, itemQuality = C_Item.GetItemInfo(link)
                if itemName then name, quality = itemName, itemQuality or 1 end
            end
            bags[#bags + 1] = { name = name, total = slots, used = slots - free, quality = quality }
        end
    end
end

-- BAG_UPDATE fires per bag several times per loot; the delayed event comes once after
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:SetScript("OnEvent", Refresh)

local white = { r = 1, g = 1, b = 1 }

local bagsDataText = {
    name = "Bags",
    color = { 0.8, 0.6, 0.3 },
    icon = "Interface\\Icons\\INV_Misc_Bag_08",
    update = function(frame)
        frame.text:SetFormattedText("Bags: %d/%d", total - used, total)
        local full = total > 0 and used / total * 100 or 0
        if total == 0 then
            frame.text:SetTextColor(0.7, 0.7, 0.7)
        elseif full > 90 then
            frame.text:SetTextColor(1, 0.3, 0.3)
        elseif full > 75 then
            frame.text:SetTextColor(1, 1, 0.3)
        else
            frame.text:SetTextColor(0.8, 0.6, 0.3)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Bag Space")
        if total > 0 then
            local full = used / total * 100
            GameTooltip:AddLine(string.format("Total: %d/%d slots used (%.1f%%)", used, total, full), 1, 1, 1)
            GameTooltip:AddLine(string.format("Free: %d slots", total - used), 1, 1, 1)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Bags:", 0.8, 0.8, 0.8)
            for _, bag in ipairs(bags) do
                local c = ITEM_QUALITY_COLORS[bag.quality] or white
                GameTooltip:AddLine(string.format("%s: %d/%d (%.0f%%)", bag.name, bag.used, bag.total, bag.used / bag.total * 100), c.r, c.g, c.b)
            end
            if full > 90 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Warning: bags nearly full", 1, 0.3, 0.3)
            end
        else
            GameTooltip:AddLine("No bags equipped", 0.7, 0.7, 0.7)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to open all bags", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        ToggleAllBags()
    end,
}

DataTexts:RegisterDataText("bags", bagsDataText)
