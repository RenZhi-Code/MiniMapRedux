local MiniMapRedux = _G.MiniMapRedux
local DataTexts = MiniMapRedux.import("DataTexts")

local BASE_MOVEMENT_SPEED = 7.0

local hasGliding = C_PlayerInfo and C_PlayerInfo.GetGlidingInfo

local function GetSpeedInfo()
    -- GetUnitSpeed reads 0 while skyriding
    if hasGliding then
        local isGliding, _, forwardSpeed = C_PlayerInfo.GetGlidingInfo()
        if isGliding then return forwardSpeed, true end
    end
    return (GetUnitSpeed("player") or 0) / BASE_MOVEMENT_SPEED * 100, false
end

local speedDataText = {
    name = "Speed",
    color = {0.3, 1, 0.8},
    icon = "Interface\\Icons\\Ability_Rogue_Sprint",
    update = function(frame)
        local speed, isSkyriding = GetSpeedInfo()
        if isSkyriding then
            frame.text:SetFormattedText("Sky: %.0f yd/s", speed)
            frame.text:SetTextColor(0.4, 0.8, 1)
        elseif speed >= 155 then
            -- mounts start at 160%
            frame.text:SetFormattedText("Mount: %.0f%%", speed)
            frame.text:SetTextColor(0.3, 1, 0.3)
        elseif speed > 105 then
            frame.text:SetFormattedText("Speed: %.0f%%", speed)
            frame.text:SetTextColor(1, 0.8, 0.2)
        elseif speed > 0 then
            frame.text:SetFormattedText("Run: %.0f%%", speed)
            frame.text:SetTextColor(1, 1, 1)
        else
            frame.text:SetText("Speed: Idle")
            frame.text:SetTextColor(0.5, 0.5, 0.5)
        end
    end,
    tooltip = function()
        local speed, isSkyriding = GetSpeedInfo()
        if isSkyriding then
            GameTooltip:SetText("Skyriding Speed")
            GameTooltip:AddLine(string.format("Forward speed: %.1f yd/s", speed), 1, 1, 1)
            GameTooltip:AddLine("Max dive: ~65 yd/s", 0.6, 0.6, 0.6)
            GameTooltip:AddLine("Max boosted: ~100 yd/s", 0.6, 0.6, 0.6)
        else
            GameTooltip:SetText("Movement Speed")
            GameTooltip:AddLine(string.format("Current: %.1f%%  (%.2f yd/s)", speed, speed * BASE_MOVEMENT_SPEED / 100), 1, 1, 1)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Walk: ~35%   Run: 100%", 0.6, 0.6, 0.6)
            GameTooltip:AddLine("Land mount: 160% / 200%", 0.6, 0.6, 0.6)
            GameTooltip:AddLine("Flying: 250% / 380% / 410%+", 0.6, 0.6, 0.6)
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

DataTexts:RegisterDataText("speed", speedDataText)
