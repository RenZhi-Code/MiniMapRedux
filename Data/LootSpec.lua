local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")
if WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE then return end

-- 12.x moved the spec functions under C_SpecializationInfo
local Spec = C_SpecializationInfo or {}
local GetSpecialization = Spec.GetSpecialization or GetSpecialization
local GetSpecializationInfo = Spec.GetSpecializationInfo or GetSpecializationInfo

local lootSpecData = {
    specName = "",
    specIcon = nil,
    specID = 0,
    isCurrentSpec = false, -- loot follows the active spec
}

local roleColors = {
    TANK = {0.2, 0.6, 1},
    HEALER = {0.3, 1, 0.3},
    DAMAGER = {1, 0.5, 0.5},
}
local defaultColor = {1, 0.8, 0.3}
local white = {1, 1, 1}

local function RefreshLootSpecData()
    local success = pcall(function()
        local lootSpecID = GetLootSpecialization()

        if lootSpecID == 0 then
            lootSpecData.isCurrentSpec = true
            local currentSpecIndex = GetSpecialization()
            if currentSpecIndex then
                local specID, specName, _, icon, role = GetSpecializationInfo(currentSpecIndex)
                if specID then
                    lootSpecData.specName = specName or "Unknown"
                    lootSpecData.specIcon = icon
                    lootSpecData.specID = specID
                    lootSpecData.role = role
                end
            else
                lootSpecData.specName = "None"
                lootSpecData.specIcon = nil
                lootSpecData.specID = 0
                lootSpecData.role = nil
            end
        else
            lootSpecData.isCurrentSpec = false
            local specID, specName, _, icon, role = GetSpecializationInfoByID(lootSpecID)
            if specID then
                lootSpecData.specName = specName or "Unknown"
                lootSpecData.specIcon = icon
                lootSpecData.specID = specID
                lootSpecData.role = role
            end
        end
    end)

    if not success then
        lootSpecData.specName = "Unknown"
        lootSpecData.specIcon = nil
        lootSpecData.specID = 0
        lootSpecData.isCurrentSpec = false
        lootSpecData.role = nil
    end
end

local lootSpecEventFrame = CreateFrame("Frame")
lootSpecEventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
lootSpecEventFrame:RegisterEvent("PLAYER_LOOT_SPEC_UPDATED")
lootSpecEventFrame:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
lootSpecEventFrame:SetScript("OnEvent", RefreshLootSpecData)

local lootSpecDataText = {
    name = "Loot Spec",
    color = {1, 0.8, 0.3},
    icon = "Interface\\Icons\\INV_Misc_Coin_02",
    update = function(frame)
        if lootSpecData.specName ~= "" and lootSpecData.specName ~= "None" then
            -- the star marks a fixed loot spec
            frame.text:SetText("Loot: " .. lootSpecData.specName .. (lootSpecData.isCurrentSpec and "" or " *"))
            local color = roleColors[lootSpecData.role] or defaultColor
            frame.text:SetTextColor(color[1], color[2], color[3])
        else
            frame.text:SetText("Loot: None")
            frame.text:SetTextColor(0.7, 0.7, 0.7)
        end
    end,
    tooltip = function()
        GameTooltip:SetText("Loot Specialization")

        if lootSpecData.isCurrentSpec then
            GameTooltip:AddLine("Current: " .. lootSpecData.specName .. " (follows active spec)", 0.3, 1, 0.3)
        else
            GameTooltip:AddLine("Current: " .. lootSpecData.specName, 1, 0.8, 0.3)
            GameTooltip:AddLine("Loot will drop for this spec regardless of active spec", 0.8, 0.8, 0.8, true)
        end

        GameTooltip:AddLine(" ")

        local numSpecs = GetNumSpecializations()
        if numSpecs and numSpecs > 0 then
            GameTooltip:AddLine("Available Specs:", 0.8, 0.8, 0.8)
            for i = 1, numSpecs do
                local specID, specName, _, _, role = GetSpecializationInfo(i)
                if specID then
                    local color = roleColors[role] or white
                    local marker = ""
                    if lootSpecData.specID == specID then
                        marker = " |cffffd700<|r"
                    end
                    GameTooltip:AddLine("  " .. specName .. marker, color[1], color[2], color[3])
                end
            end
        end

        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to cycle loot spec", 0.8, 0.8, 0.8)
    end,
    onClick = function()
        -- cycles: follow active spec, then each spec in order, then back
        local success = pcall(function()
            local currentLootSpecID = GetLootSpecialization()
            local numSpecs = GetNumSpecializations()
            if not numSpecs or numSpecs == 0 then return end

            if currentLootSpecID == 0 then
                local specID = GetSpecializationInfo(1)
                if specID then
                    SetLootSpecialization(specID)
                end
            else
                local foundIndex = nil
                for i = 1, numSpecs do
                    local specID = GetSpecializationInfo(i)
                    if specID == currentLootSpecID then
                        foundIndex = i
                        break
                    end
                end

                if foundIndex and foundIndex < numSpecs then
                    local nextSpecID = GetSpecializationInfo(foundIndex + 1)
                    if nextSpecID then
                        SetLootSpecialization(nextSpecID)
                    end
                else
                    SetLootSpecialization(0)
                end
            end
        end)

        if not success then
            print("|cff3399ffMiniMapRedux:|r Failed to change loot spec")
        end
    end,
}

DataTexts:RegisterDataText("lootspec", lootSpecDataText)
