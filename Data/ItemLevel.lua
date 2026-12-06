local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE then return end

local overall, equipped = 0, 0

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("PLAYER_AVG_ITEM_LEVEL_UPDATE")
events:SetScript("OnEvent", function()
    local a, e = GetAverageItemLevel()
    overall, equipped = a or 0, e or 0
end)

local itemLevelDataText = {
    name = "Item Level",
    color = { 0.3, 0.8, 1 },
    icon = "Interface\\Icons\\INV_Misc_ArmorKit_17",
    update = function(frame)
        -- bag items only matter once they'd raise the number noticeably
        if overall > equipped + 1 then
            frame.text:SetFormattedText("iLvl: %.1f (%.1f)", equipped, overall)
        else
            frame.text:SetFormattedText("iLvl: %.1f", equipped)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Item Level")
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(string.format("Equipped: %.1f", equipped), 0.3, 1, 0.3)
        GameTooltip:AddLine(string.format("Overall: %.1f", overall), 0.3, 0.8, 1)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Overall includes items in bags", 0.6, 0.6, 0.6)
    end,
    secureClick = "CharacterMicroButton",
    -- only used when the secure button could not be made
    onClick = function()
        if not CharacterFrame:IsShown() then
            ToggleCharacter("PaperDollFrame")
        end
    end,
}

DataTexts:RegisterDataText("itemlevel", itemLevelDataText)
