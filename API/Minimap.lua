local MiniMapRedux = _G.MiniMapRedux
local Options = MiniMapRedux.import("Options")

local MinimapModule = {}

local SQUARE_MASK = "Interface\\Buttons\\WHITE8X8"
local CIRCLE_MASK = "Interface\\AddOns\\MiniMapRedux\\Media\\circle"
local RING_TEXTURE = "Interface\\AddOns\\MiniMapRedux\\Media\\ring"

local hiddenFrame = CreateFrame("Frame")
hiddenFrame:Hide()

local function IsCircle()
    return Options:get("minimapMask") == "circle"
end

-- protected stuff (reparenting, scripts on secure children) has to wait for combat to end
local afterCombat = {}
local function DeferInCombat(fn)
    if not InCombatLockdown() then return false end
    afterCombat[fn] = true
    return true
end

local function HideTextures(frame, a, b, c, d)
    if not frame then return end
    for _, region in ipairs({ frame:GetRegions() }) do
        if region:IsObjectType("Texture") then
            local tex = region:GetTexture()
            if type(tex) == "string" and (tex:find(a) or tex:find(b) or tex:find(c) or (d and tex:find(d))) then
                region:SetAlpha(0)
                region:Hide()
            end
        end
    end
end

local function HideCompassAndBorderElements()
    if MinimapCompassTexture then
        MinimapCompassTexture:SetAlpha(0)
        MinimapCompassTexture:Hide()
    end
    if Minimap.CompassTexture then
        Minimap.CompassTexture:SetAlpha(0)
        Minimap.CompassTexture:Hide()
    end
    if MinimapNorthTag then MinimapNorthTag:Hide() end
    HideTextures(Minimap, "Compass", "Border", "Ring", "cardinal")
    if MinimapCluster then
        HideTextures(MinimapCluster, "Compass", "Border", "Ring", "Background")
        HideTextures(MinimapCluster.MinimapContainer, "Compass", "Border", "Ring")
    end
end
MinimapModule.HideCompassAndBorderElements = HideCompassAndBorderElements

function MinimapModule.ApplyMask()
    local tex = IsCircle() and CIRCLE_MASK or SQUARE_MASK
    Minimap:SetMaskTexture(tex)
    -- hybrid minimap (instances with a canvas map) has its own CircleMask
    local hybrid = HybridMinimap
    if hybrid and hybrid.MapCanvas and hybrid.CircleMask then
        hybrid.MapCanvas:SetUseMaskTexture(false)
        hybrid.CircleMask:SetTexture(tex)
        hybrid.MapCanvas:SetUseMaskTexture(true)
    end
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:SetScript("OnEvent", function(_, _, name)
        if name == "Blizzard_Minimap" then
            C_Timer.After(0.1, HideCompassAndBorderElements)
            C_Timer.After(0.5, HideCompassAndBorderElements)
        elseif name == "Blizzard_HybridMinimap" then
            MinimapModule.ApplyMask()
        end
    end)
end

local function ShouldLeaveForButtonBar(key)
    return Options:get("hideButtons") and Options:get("showBlizzardButtons") and not Options:get(key)
end

local function GetPreferredCalendarFrame()
    return _G.GameTimeFrame or _G.TimeManagerClockButton or (MinimapCluster and MinimapCluster.Clock)
        or _G.MinimapClusterClock or _G.MinimapClusterCalendar or _G.CalendarButtonFrame
end

-- built once; switching shape just swaps backdrop for the ring texture
local border
local function UpdateBorder()
    if not border then
        border = CreateFrame("Frame", "MiniMapReduxMinimapBorder", UIParent, "BackdropTemplate")
        border:SetFrameStrata("MEDIUM")
        border:EnableMouse(false)
        border:SetAllPoints(Minimap)
        border.ring = border:CreateTexture(nil, "ARTWORK")
        border.ring:SetAllPoints()
        local mask = border:CreateMaskTexture()
        mask:SetAllPoints(border)
        mask:SetTexture(CIRCLE_MASK, "CLAMP", "CLAMP", "LINEAR")
        border.ring:AddMaskTexture(mask)
        MiniMapRedux.minimapBorder = border
    end
    border:SetFrameLevel(Minimap:GetFrameLevel() + 1)

    local thickness = Options:get("minimapBorderThickness") or 1
    local r, g, b, a = Options:get("minimapBorderColorR") or 0, Options:get("minimapBorderColorG") or 0,
        Options:get("minimapBorderColorB") or 0, Options:get("minimapBorderColorA") or 1

    if IsCircle() then
        -- ring1..ring12 are pre-drawn line widths
        border:SetBackdrop(nil)
        border.ring:SetTexture(RING_TEXTURE .. math.max(1, math.min(12, thickness)))
        border.ring:SetVertexColor(r, g, b, a)
        border.ring:Show()
    else
        border.ring:Hide()
        border:SetBackdrop({ edgeFile = SQUARE_MASK, edgeSize = thickness })
        border:SetBackdropBorderColor(r, g, b, a)
    end
    border:Show()
end

MinimapModule.CreateMinimapBorder = UpdateBorder
MinimapModule.UpdateBorderThickness = UpdateBorder
MinimapModule.UpdateBorderColor = UpdateBorder

local isInCombat = false

local function IsFaded()
    if not Options:get("enableCombatFade") then return false end
    if Options:get("combatFadeMode") == "outOfCombat" then return not isInCombat end
    return isInCombat
end

-- some children (LibDBIcon) ignore parent alpha, so near-zero fade hides them outright
local combatHidden = {}

local function IsFadeExempt(frame)
    return frame == _G.QueueStatusFrame or frame == _G.QueueStatusMinimapButton
        or frame == _G.PVPReadyDialog or frame == _G.MicroButtonAndBagsBar
end

local function HideChildren(parent)
    if not parent then return end
    for _, child in ipairs({ parent:GetChildren() }) do
        -- protected children can't be hidden in combat, leave them
        if not IsFadeExempt(child) and not child:IsProtected() and child:IsVisible() then
            child:Hide()
            combatHidden[#combatHidden + 1] = child
        end
    end
end

local function RestoreChildren()
    for i = #combatHidden, 1, -1 do
        combatHidden[i]:Show()
        combatHidden[i] = nil
    end
end

local fadeGroups = {}
local function FadeTo(frame, alpha, duration)
    local ag = fadeGroups[frame]
    if not ag then
        ag = frame:CreateAnimationGroup()
        ag.anim = ag:CreateAnimation("Alpha")
        ag:SetScript("OnFinished", function(self) frame:SetAlpha(self.target) end)
        fadeGroups[frame] = ag
    end
    local cur = frame:GetAlpha()
    ag:Stop()
    if math.abs(cur - alpha) < 0.01 then
        frame:SetAlpha(alpha)
        return
    end
    ag.target = alpha
    ag.anim:SetDuration(duration)
    ag.anim:SetFromAlpha(cur)
    ag.anim:SetToAlpha(alpha)
    ag:Play()
end

local function UpdateCombatFade()
    local base = Options:get("minimapOpacity") or 1

    if Options:get("hideInCombat") and isInCombat then
        RestoreChildren()
        Minimap:Hide()
        if border then border:Hide() end
        return
    end
    Minimap:Show()
    if border then border:Show() end

    if not Options:get("enableCombatFade") then
        RestoreChildren()
        -- MinimapCluster stays at 0, it's blizzard's original art
        Minimap:SetAlpha(base)
        if border then border:SetAlpha(base) end
        return
    end

    local faded = IsFaded() and not Minimap:IsMouseOver()
    local target = faded and base * (Options:get("combatFadeOutAlpha") or 0.3) or base
    if target < 0.1 then HideChildren(Minimap); HideChildren(MinimapCluster) else RestoreChildren() end

    local duration = Options:get("combatFadeDuration") or 0.3
    FadeTo(Minimap, target, duration)
    if border then FadeTo(border, target, duration) end
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(_, event)
        isInCombat = event == "PLAYER_REGEN_DISABLED"
        if not isInCombat then
            for fn in pairs(afterCombat) do
                afterCombat[fn] = nil
                fn()
            end
        end
        UpdateCombatFade()
    end)
end

local function ApplyParenting()
    if DeferInCombat(ApplyParenting) then return end
    Minimap:SetParent(UIParent)
    Minimap:Show()
    if MinimapCluster then
        MinimapCluster:SetParent(UIParent)
        MinimapCluster:SetAlpha(0)
        MinimapCluster:EnableMouse(false)
    end
end

local function HideBlobRings()
    if Minimap.SetQuestBlobRingScalar then Minimap:SetQuestBlobRingScalar(0) end
    if Minimap.SetQuestBlobRingAlpha then Minimap:SetQuestBlobRingAlpha(0) end
    if Minimap.SetTaskBlobRingScalar then Minimap:SetTaskBlobRingScalar(0) end
    if Minimap.SetTaskBlobRingAlpha then Minimap:SetTaskBlobRingAlpha(0) end
end

local function OpenTracking(control)
    if not control then return false end
    -- DropdownButton on retail 11+ and the newer classics, plain button or frame elsewhere
    if control.OpenMenu then return pcall(control.OpenMenu, control) end
    if control.Click then return pcall(control.Click, control) end
    local onMouseUp = control:GetScript("OnMouseUp")
    if onMouseUp then return pcall(onMouseUp, control, "LeftButton") end
    return false
end

local function OpenTrackingMenu()
    local tracking = MinimapCluster and MinimapCluster.Tracking
    if tracking and (OpenTracking(tracking.Button) or OpenTracking(tracking)) then return end
    if OpenTracking(_G.MiniMapTrackingButton) then return end
    if ToggleDropDownMenu and MiniMapTrackingDropDown then
        ToggleDropDownMenu(1, nil, MiniMapTrackingDropDown, "cursor")
        return
    end
    if OpenTracking(_G.MiniMapTracking) then return end
    for _, name in ipairs({ "MiniMapTrackingFrame", "MinimapTracking", "MinimapClusterTracking", "MinimapClusterTrackingButton" }) do
        local f = _G[name]
        if f and f.Click then f:Click() return end
    end
end

local function PingAtCursor(self)
    local cx, cy = self:GetCenter()
    if not cx then return end
    local x, y = GetCursorPosition()
    local scale = self:GetEffectiveScale()
    self:PingLocation(x / scale - cx, y / scale - cy)
end

local origOnMouseUp
local dragging = false

local function OnMouseUp(self, button, ...)
    if button == "MiddleButton" then
        MiniMapRedux.import("ButtonManager").ToggleButtonBar()
        return
    end
    if button == "RightButton" then
        OpenTrackingMenu()
        return
    end
    -- no ping at the end of a drag
    if dragging then
        dragging = false
        return
    end
    -- blizz only pings inside radius width/2, so square corners ignored clicks
    if GetMinimapShape() ~= "ROUND" or not origOnMouseUp then
        PingAtCursor(self)
    else
        return origOnMouseUp(self, button, ...)
    end
end

local function OnMouseWheel(_, delta)
    -- Minimap_ZoomIn/Out are gone on 12.x
    if delta > 0 then
        if Minimap_ZoomIn then Minimap_ZoomIn()
        elseif Minimap.ZoomIn then Minimap.ZoomIn:Click()
        else
            local zoom, max = Minimap:GetZoom(), Minimap:GetZoomLevels() - 1
            if zoom < max then Minimap:SetZoom(zoom + 1) end
        end
    else
        if Minimap_ZoomOut then Minimap_ZoomOut()
        elseif Minimap.ZoomOut then Minimap.ZoomOut:Click()
        else
            local zoom = Minimap:GetZoom()
            if zoom > 0 then Minimap:SetZoom(zoom - 1) end
        end
    end
end

local hooksDone = false

local function InstallHooks()
    if hooksDone then return end
    hooksDone = true

    origOnMouseUp = Minimap:GetScript("OnMouseUp")
    Minimap:SetScript("OnMouseUp", OnMouseUp)
    Minimap:EnableMouseWheel(true)
    Minimap:SetScript("OnMouseWheel", OnMouseWheel)

    -- faded minimap comes back while hovered
    Minimap:HookScript("OnEnter", function()
        if Options:get("enableCombatFade") then UpdateCombatFade() end
    end)
    Minimap:HookScript("OnLeave", function()
        if Options:get("enableCombatFade") then C_Timer.After(0.15, UpdateCombatFade) end
    end)

    -- never overwrite SetScale on MinimapCluster, it's an edit mode system and that taints the layout pass
    local function OnScaleChanged()
        C_Timer.After(0.1, MinimapModule.UpdateUIElementVisibility)
    end
    hooksecurefunc(Minimap, "SetScale", OnScaleChanged)
    if MinimapCluster then hooksecurefunc(MinimapCluster, "SetScale", OnScaleChanged) end

    -- blizzard re-shows these on its own; put them back where the options say
    local function Limit(frame, key, indicator)
        if not frame then return end
        hooksecurefunc(frame, "Show", function(self)
            C_Timer.After(0.1, function()
                if Options:get(key) then return end
                if indicator then
                    self:Hide()
                elseif not ShouldLeaveForButtonBar(key) then -- the bar shows its own copy
                    self:SetParent(hiddenFrame)
                end
            end)
        end)
    end
    local indicator = MinimapCluster and MinimapCluster.IndicatorFrame
    if indicator then
        Limit(indicator.MailFrame, "showMailIcon", true)
        Limit(indicator.CraftingOrderFrame, "showCraftingOrderIcon", true)
    end
    Limit(MinimapCluster and MinimapCluster.InstanceDifficulty, "showInstanceDifficulty")
    Limit(_G.ExpansionLandingPageMinimapButton, "showMissionsButton")
    Limit(_G.GameTimeFrame, "showCalendarButton")
    Limit(_G.AddonCompartmentFrame, "showAddonCompartment")
end

function MinimapModule.SetupSquareMinimap()
    ApplyParenting()
    MinimapModule.ApplyMask()

    -- LibDBIcon and the engine ask this for button placement
    function GetMinimapShape()
        return IsCircle() and "ROUND" or "SQUARE"
    end

    UpdateBorder()

    if MinimapCluster then
        MinimapCluster:EnableMouse(false)
        MinimapCluster:SetClampedToScreen(false)
        if MinimapCluster.SetResizeBounds then
            MinimapCluster:SetResizeBounds(0, 0, 9999, 9999)
        end
        if MinimapCluster.BorderTop then MinimapCluster.BorderTop:Hide() end
    end
    Minimap:SetClampedToScreen(false)

    HideCompassAndBorderElements()

    -- reparent, not Hide(), so FrameXML can't show them again
    if MinimapBorderTop then MinimapBorderTop:SetParent(hiddenFrame) end
    if _G.MinimapBorder then _G.MinimapBorder:SetParent(hiddenFrame) end
    if _G.MinimapBackdrop then
        -- on the classics tracking, the clock and lfg sit inside MinimapBackdrop. move them
        -- onto the minimap first or hiding the backdrop takes them with it
        local skip = { MinimapZoomIn = true, MinimapZoomOut = true, MiniMapWorldMapButton = true }
        for _, child in ipairs({ _G.MinimapBackdrop:GetChildren() }) do
            local name = child:GetName()
            if not (name and skip[name]) then child:SetParent(Minimap) end
        end
        _G.MinimapBackdrop:SetParent(hiddenFrame)
    end

    -- quest/arch blob rings draw a circle on the square map. outside retail, touching
    -- them before the world is loaded can crash the client, so wait for it there
    if MiniMapRedux.isRetail then
        Minimap:SetArchBlobRingScalar(0)
        Minimap:SetArchBlobRingAlpha(0)
        HideBlobRings()
    elseif IsPlayerInWorld and IsPlayerInWorld() then
        C_Timer.After(0, HideBlobRings)
    else
        local f = CreateFrame("Frame")
        f:RegisterEvent("PLAYER_ENTERING_WORLD")
        f:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            C_Timer.After(1, HideBlobRings)
        end)
    end

    InstallHooks()

    MinimapModule.UpdateScale()

    Minimap:SetFrameStrata("LOW")
    Minimap:SetFrameLevel(2)
    if MinimapCluster then
        MinimapCluster:SetFrameStrata("LOW")
        MinimapCluster:SetFrameLevel(1)
    end

    C_Timer.After(0.2, MinimapModule.UpdateIconVisibility)
    C_Timer.After(0.3, function()
        isInCombat = UnitAffectingCombat("player")
        MinimapModule.UpdateMinimapOpacity()
        UpdateCombatFade()
    end)
end

-- show: put it on the minimap (optionally anchored); otherwise hide it unless the button bar owns it
local function Place(frame, show, key, point, x, y, forceShow)
    if not frame then return end
    if show then
        frame:SetParent(Minimap)
        if point then
            frame:ClearAllPoints()
            frame:SetPoint(point, Minimap, point, x, y)
        end
        if forceShow then frame:Show() end
    elseif not ShouldLeaveForButtonBar(key) then
        frame:SetParent(hiddenFrame)
        if forceShow then frame:Hide() end
    end
end

function MinimapModule.UpdateIconVisibility()
    if DeferInCombat(MinimapModule.UpdateIconVisibility) then return end

    local indicator = MinimapCluster and MinimapCluster.IndicatorFrame
    if indicator then
        indicator:SetParent(Minimap)
        indicator:Show()
        -- mail/crafting order: never Show() these, the game decides when they're up
        local mail, crafting = indicator.MailFrame, indicator.CraftingOrderFrame
        if mail then
            if Options:get("showMailIcon") then
                mail:SetParent(indicator)
                mail:ClearAllPoints()
                mail:SetPoint("BOTTOMLEFT", Minimap, "BOTTOMLEFT", 5, 5)
            else
                mail:Hide()
            end
        end
        if crafting then
            if Options:get("showCraftingOrderIcon") then
                crafting:SetParent(indicator)
                crafting:ClearAllPoints()
                crafting:SetPoint("BOTTOM", Minimap, "BOTTOM", 0, 2)
            else
                crafting:Hide()
            end
        end
    end

    local mail = Options:get("showMailIcon")
    Place(_G.MiniMapMailFrame, mail, "showMailIcon", "BOTTOMLEFT", 5, 5)
    Place(_G.MinimapMailIcon, mail, "showMailIcon", "BOTTOMLEFT", 5, 5)

    local diff = Options:get("showInstanceDifficulty")
    Place(MinimapCluster and MinimapCluster.InstanceDifficulty, diff, "showInstanceDifficulty", "TOPRIGHT", -5, -5, true)
    Place(_G.MiniMapInstanceDifficulty, diff, "showInstanceDifficulty", "TOPRIGHT", -5, -5, true)
    Place(_G.GuildInstanceDifficulty, diff, "showInstanceDifficulty", "TOPRIGHT", -5, -5, true)
    Place(_G.MiniMapChallengeMode, diff, "showInstanceDifficulty", "TOPRIGHT", -5, -5, true)

    -- 12.x: never Show() the expansion button, blizz sets its tooltip late and SetTooltip errors
    local missions = Options:get("showMissionsButton")
    if _G.ExpansionLandingPageMinimapButton then
        Place(_G.ExpansionLandingPageMinimapButton, missions, "showMissionsButton", nil, nil, nil, not MiniMapRedux.modernEngine)
    else
        Place(_G.GarrisonLandingPageMinimapButton, missions, "showMissionsButton", nil, nil, nil, true)
    end

    local calendar = Options:get("showCalendarButton")
    local preferred = GetPreferredCalendarFrame()
    Place(_G.GameTimeFrame, calendar and preferred == _G.GameTimeFrame, "showCalendarButton", "TOPLEFT", 2, -2, true)
    Place(MinimapCluster and MinimapCluster.Clock, calendar and preferred == MinimapCluster.Clock, "showCalendarButton", "TOPLEFT", 2, -2, true)

    -- the clock is hidden either way when it isn't the preferred calendar frame
    local clock = _G.TimeManagerClockButton
    if clock then
        local show = calendar and preferred == clock
        if show then
            clock:SetParent(Minimap)
            clock:ClearAllPoints()
            clock:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 2, -2)
        else
            clock:SetParent(hiddenFrame)
        end
        clock:SetShown(show)
        if _G.TimeManagerClockTicker then _G.TimeManagerClockTicker:SetShown(show) end
    end

    Place(_G.AddonCompartmentFrame, Options:get("showAddonCompartment"), "showAddonCompartment", nil, nil, nil, true)

    local zoom = Options:get("showZoomButtons")
    Place(Minimap.ZoomIn, zoom, "showZoomButtons", nil, nil, nil, true)
    Place(Minimap.ZoomOut, zoom, "showZoomButtons", nil, nil, nil, true)
    Place(_G.MinimapZoomIn, zoom, "showZoomButtons", nil, nil, nil, true)
    Place(_G.MinimapZoomOut, zoom, "showZoomButtons", nil, nil, nil, true)

    MinimapModule.UpdateZoomButtonFade()
end

-- zoom buttons "on hover": alpha only, so it's combat safe and doesn't fight blizzard show/hide.
-- the fader only runs while the alpha is moving
local ZOOM_FADE_TIME = 0.2
local zoomButtons, zoomAlpha
local zoomFader = CreateFrame("Frame")
zoomFader:Hide()

local function ZoomHovered()
    if Minimap:IsVisible() and Minimap:IsMouseOver() then return true end
    for i = 1, #zoomButtons do
        local b = zoomButtons[i]
        if b:IsVisible() and b:IsMouseOver() then return true end
    end
    return false
end

zoomFader:SetScript("OnUpdate", function(self, elapsed)
    local target = ZoomHovered() and 1 or 0
    local step = elapsed / ZOOM_FADE_TIME
    if target > zoomAlpha then
        zoomAlpha = math.min(target, zoomAlpha + step)
    else
        zoomAlpha = math.max(target, zoomAlpha - step)
    end
    for i = 1, #zoomButtons do zoomButtons[i]:SetAlpha(zoomAlpha) end
    if zoomAlpha == target then self:Hide() end
end)

local function WakeZoomFader()
    if zoomAlpha then zoomFader:Show() end
end

function MinimapModule.UpdateZoomButtonFade()
    if not zoomButtons then
        zoomButtons = {}
        local function Add(b)
            if not b or tContains(zoomButtons, b) then return end
            zoomButtons[#zoomButtons + 1] = b
            b:HookScript("OnEnter", WakeZoomFader)
            b:HookScript("OnLeave", WakeZoomFader)
        end
        Add(Minimap.ZoomIn)
        Add(Minimap.ZoomOut)
        Add(_G.MinimapZoomIn)
        Add(_G.MinimapZoomOut)
        Minimap:HookScript("OnEnter", WakeZoomFader)
        Minimap:HookScript("OnLeave", WakeZoomFader)
    end
    if #zoomButtons == 0 then return end

    if Options:get("zoomButtonsMode") ~= "hover" then
        zoomFader:Hide()
        zoomAlpha = nil
        for i = 1, #zoomButtons do zoomButtons[i]:SetAlpha(1) end
        return
    end
    if not zoomAlpha then
        zoomAlpha = Minimap:IsMouseOver() and 1 or 0
        for i = 1, #zoomButtons do zoomButtons[i]:SetAlpha(zoomAlpha) end
    end
end

function MinimapModule.UpdateUIElementVisibility()
    if DeferInCombat(MinimapModule.UpdateUIElementVisibility) then return end

    MinimapModule.UpdateIconVisibility()
    if border then border:Show() end

    if MinimapCluster then
        if MinimapCluster.ZoneText then MinimapCluster.ZoneText:Hide() end
        if MinimapCluster.ZoneTextButton then MinimapCluster.ZoneTextButton:Hide() end
    end
    for _, f in pairs({ _G.MinimapToggleButton, _G.MiniMapWorldMapButton, MinimapCluster and MinimapCluster.WorldMap }) do
        f:Hide()
        f:SetParent(hiddenFrame)
    end
end

function MinimapModule.UpdateScale()
    if DeferInCombat(MinimapModule.UpdateScale) then return end
    local scale = Options:get("minimapScale") or 1
    Minimap:SetScale(scale)
    if MinimapCluster then MinimapCluster:SetScale(scale) end
end

function MinimapModule.UpdateMinimapMask()
    MinimapModule.ApplyMask()
    UpdateBorder()
end

function MinimapModule.UpdateCombatFade()
    UpdateCombatFade()
    MinimapModule.UpdateMinimapOpacity()
end

function MinimapModule.UpdateMinimapOpacity()
    local opacity = Options:get("minimapOpacity") or 1
    if IsFaded() then
        opacity = opacity * (Options:get("combatFadeOutAlpha") or 0.3)
    end
    Minimap:SetAlpha(opacity)
    if border then border:SetAlpha(opacity) end
end

-- mostly for clients without edit mode
function MinimapModule.SetMinimapMovable(enabled)
    if enabled then
        Minimap:SetMovable(true)
        Minimap:EnableMouse(true)
        Minimap:RegisterForDrag("LeftButton")
        Minimap:SetScript("OnDragStart", function(self)
            dragging = true
            self:StartMoving()
        end)
        Minimap:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local point, _, relativePoint, x, y = self:GetPoint()
            Options:set("minimapPosition", { point = point, relativePoint = relativePoint, xOfs = x, yOfs = y })
        end)
    else
        -- mouse stays on for zoom and pings
        Minimap:SetMovable(false)
        Minimap:RegisterForDrag()
        Minimap:SetScript("OnDragStart", nil)
        Minimap:SetScript("OnDragStop", nil)
    end
end

function MinimapModule.RestoreMinimapPosition()
    local pos = Options:get("minimapPosition")
    if pos and pos.point then
        Minimap:ClearAllPoints()
        Minimap:SetPoint(pos.point, UIParent, pos.relativePoint, pos.xOfs, pos.yOfs)
    end
end

MiniMapRedux.export("Minimap", MinimapModule)
