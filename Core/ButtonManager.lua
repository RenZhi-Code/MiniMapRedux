local MiniMapRedux = _G.MiniMapRedux
local Options = MiniMapRedux.import("Options")

local HIDE_DELAY = 0.75
local FADE_DURATION = 0.3
local MAX_COLLECTION_ATTEMPTS = 3
local GLOBAL_SCAN_INTERVAL = 5

local BAR_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

-- everything we remember about a collected button lives here, never on the frame itself
local state = setmetatable({}, { __mode = "k" })
local function S(button)
    local t = state[button]
    if not t then
        t = {}
        state[button] = t
    end
    return t
end

local isCollecting = false
local collectionTimer
local collectionAttempts = 0
local globalScanCounter = 0
local barIsMouse = false

local collected = {}      -- ordered list
local processed = {}      -- by button name

-- >0 while we show/hide collected buttons ourselves, so the visibility hooks ignore it
local internalVisibility = 0
local function Internal(fn, button)
    internalVisibility = internalVisibility + 1
    fn(button)
    internalVisibility = internalVisibility - 1
end
local function ShowIt(b) b:Show() end
local function HideIt(b) b:Hide() end

local function fade(self, elapsed)
    self.timer = self.timer - elapsed
    if self.timer <= 0 then
        self:SetScript("OnUpdate", nil)
        self:SetAlpha(self.endAlpha)
        if self.endAlpha == 0 then self:Hide() end
    else
        self:SetAlpha(self.endAlpha - self.deltaAlpha * self.timer)
    end
end

local function FadeBar(bar, delay, endAlpha)
    bar.timer = delay
    bar.endAlpha = endAlpha
    bar.deltaAlpha = (endAlpha - bar:GetAlpha()) / delay
    bar:SetScript("OnUpdate", fade)
end

local function StopFade(bar, alpha)
    bar:SetScript("OnUpdate", nil)
    bar:SetAlpha(alpha)
end

-- unnamed frames get looked up in _G once, the answer is cached either way
local names = setmetatable({}, { __mode = "k" })
local function GetButtonIdentifier(button)
    if not button then return nil end
    local name = names[button]
    if name ~= nil then return name or nil end

    if MinimapCluster and button == MinimapCluster.Tracking then
        name = "MinimapCluster.Tracking"
    elseif type(button.GetName) == "function" then
        name = button:GetName()
    end
    if not name then
        for k, v in pairs(_G) do
            if v == button and type(k) == "string" then
                name = k
                break
            end
        end
    end
    names[button] = name or false
    return name
end

local function IsRetailTrackingWrapper(button)
    return MinimapCluster and button == MinimapCluster.Tracking
end

local classicTrackingNames = {
    MiniMapTracking = true, MinimapTracking = true, MiniMapTrackingFrame = true, MinimapTrackingFrame = true,
}

local calendarButtonNames = {
    GameTimeFrame = true, TimeManagerClockButton = true, MinimapClusterClock = true,
    MinimapClusterCalendar = true, CalendarButtonFrame = true,
}

local function GetPreferredCalendarButton()
    local b = _G.GameTimeFrame or _G.TimeManagerClockButton or (MinimapCluster and MinimapCluster.Clock)
        or _G.MinimapClusterClock or _G.MinimapClusterCalendar or _G.CalendarButtonFrame
    return b, GetButtonIdentifier(b)
end

local function IsDuplicateCalendarButton(name)
    if not calendarButtonNames[name] then return false end
    local _, preferred = GetPreferredCalendarButton()
    return preferred and preferred ~= name
end

local function SavePoints(frame)
    local points = {}
    if frame then
        for i = 1, frame:GetNumPoints() do
            points[i] = { frame:GetPoint(i) }
        end
    end
    return points
end

local function RestorePoints(frame, points)
    if not frame then return end
    frame:ClearAllPoints()
    for _, p in ipairs(points or {}) do
        frame:SetPoint(unpack(p))
    end
end

local function RestoreRetailTracking(button)
    local st = state[button]
    local orig = st and st.retailTracking
    if not orig then return end

    local tb = button.Button
    if tb then
        tb:SetScale(orig.scale or 1)
        if orig.width > 0 and orig.height > 0 then tb:SetSize(orig.width, orig.height) end
        RestorePoints(tb, orig.points)
    end
    if button.Background then button.Background:SetShown(orig.backgroundShown) end
    if orig.indicatorPoint and MinimapCluster.IndicatorFrame then
        MinimapCluster.IndicatorFrame:ClearAllPoints()
        MinimapCluster.IndicatorFrame:SetPoint(unpack(orig.indicatorPoint))
    end
    st.retailTracking = nil
end

local function RestoreClassicTracking(button)
    local st = state[button]
    local orig = st and st.classicTracking
    if not orig then return end

    if orig.button then
        orig.button:SetScale(orig.scale or 1)
        if orig.width > 0 and orig.height > 0 then orig.button:SetSize(orig.width, orig.height) end
    end
    RestorePoints(orig.button, orig.buttonPoints)
    RestorePoints(orig.icon, orig.iconPoints)
    RestorePoints(orig.background, orig.backgroundPoints)
    if orig.background then orig.background:SetShown(orig.backgroundShown) end
    st.classicTracking = nil
end

local function PrepareRetailTracking(button)
    if not IsRetailTrackingWrapper(button) or not button.Button then return end
    local st, tb = S(button), button.Button

    if not st.retailTracking then
        local orig = {
            points = SavePoints(tb),
            scale = tb:GetScale(),
            width = tb:GetWidth() or 0,
            height = tb:GetHeight() or 0,
            backgroundShown = button.Background and button.Background:IsShown() or false,
        }
        local indicator = MinimapCluster.IndicatorFrame
        if indicator then
            local point, rel, relPoint, x, y = indicator:GetPoint()
            if rel == button then orig.indicatorPoint = { point, rel, relPoint, x, y } end
        end
        st.retailTracking = orig
    end

    if button.Background then button.Background:Hide() end
    tb:SetScale(1)
    if st.orig then tb:SetSize(st.orig.width or button:GetWidth(), st.orig.height or button:GetHeight()) end
    tb:ClearAllPoints()
    tb:SetPoint("CENTER", button, "CENTER", 0, 0)

    -- the indicator frame was anchored to the tracking wrapper, give it a new home
    if st.retailTracking.indicatorPoint and MinimapCluster.IndicatorFrame then
        MinimapCluster.IndicatorFrame:ClearAllPoints()
        if MinimapCluster.BorderTop then
            MinimapCluster.IndicatorFrame:SetPoint("TOPRIGHT", MinimapCluster.BorderTop, "BOTTOMLEFT", 0, 0)
        else
            MinimapCluster.IndicatorFrame:SetPoint("TOPRIGHT", Minimap, "TOPRIGHT", 0, 0)
        end
    end
end

local function PrepareClassicTracking(button)
    if not classicTrackingNames[GetButtonIdentifier(button) or ""] then return end
    local st = S(button)
    local tb, icon, bg = _G.MiniMapTrackingButton, _G.MiniMapTrackingIcon, _G.MiniMapTrackingBackground

    if not st.classicTracking then
        st.classicTracking = {
            button = tb,
            scale = tb and tb:GetScale() or 1,
            width = tb and tb:GetWidth() or 0,
            height = tb and tb:GetHeight() or 0,
            buttonPoints = SavePoints(tb),
            icon = icon,
            iconPoints = SavePoints(icon),
            background = bg,
            backgroundPoints = SavePoints(bg),
            backgroundShown = bg and bg:IsShown() or false,
        }
    end

    if tb then
        tb:SetScale(1)
        if st.orig then tb:SetSize(st.orig.width or button:GetWidth(), st.orig.height or button:GetHeight()) end
        tb:ClearAllPoints()
        tb:SetPoint("CENTER", button, "CENTER", 0, 0)
    end
    if icon then
        icon:ClearAllPoints()
        icon:SetPoint("CENTER", tb or button, "CENTER", 0, 0)
    end
    if bg then
        bg:ClearAllPoints()
        bg:SetPoint("CENTER", tb or button, "CENTER", 0, 0)
    end
end

local function ShouldStayOnMinimap(name)
    if name:match("Mail") then return Options:get("showMailIcon") end
    if name:match("CraftingOrder") then return Options:get("showCraftingOrderIcon") end
    if name:match("InstanceDifficulty") or name:match("ChallengeMode") then return Options:get("showInstanceDifficulty") end
    if name == "ExpansionLandingPageMinimapButton" or name == "GarrisonLandingPageMinimapButton" then
        return Options:get("showMissionsButton")
    end
    if name == "GameTimeFrame" then return Options:get("showCalendarButton") end
    if name == "AddonCompartmentFrame" then return Options:get("showAddonCompartment") end
    if name:match("ZoomIn") or name:match("ZoomOut") then return Options:get("showZoomButtons") end
    return false
end

-- loot rolls, bg widgets and alerts live near the minimap but must never be collected
local protectedPatterns = {
    "^UIWidgetBelowMinimapContainerFrame$", "^UIWidgetTopCenterContainerFrame$", "^UIWidgetPowerBarContainerFrame$",
    "^GroupLootContainer$", "^GroupLootFrame%d+$", "^LootRollFrame%d*$", "LootRoll", "BonusRoll",
    "^AlertFrame$", "^AlertFrameHolder$",
}

local function IsProtectedMinimapFrame(name)
    if not name then return false end
    for i = 1, #protectedPatterns do
        if name:match(protectedPatterns[i]) then return true end
    end
    return false
end

local blizzardButtons = {
    GameTimeFrame = "Calendar", MinimapClusterCalendar = "Calendar", CalendarButtonFrame = "Calendar",
    TimeManagerClockButton = "Clock", MinimapClusterClock = "Clock",

    MinimapTracking = "Tracking", MinimapClusterTracking = "Tracking", MiniMapTracking = "Tracking",
    ["MinimapCluster.Tracking"] = "Tracking", MinimapClusterTrackingButton = "Tracking",
    MiniMapTrackingFrame = "Tracking", MinimapTrackingFrame = "Tracking", MinimapBackdrop = "Tracking",
    MinimapClusterIndicatorFrame = "Tracking", MiniMapTrackingIcon = "Tracking", MiniMapTrackingBackground = "Tracking",

    QueueStatusButton = "Queue", QueueStatusMinimapButton = "Queue", MiniMapLFGFrame = "Queue",
    MinimapQueueFrame = "Queue", EyeTemplate = "Queue",

    MinimapToggleButton = "Map", MiniMapWorldMapButton = "Map", MinimapClusterWorldMap = "Map",
    MiniMapCraftingOrderFrame = "Crafting",
    AddonCompartmentFrame = "AddonCompartment", MinimapClusterAddonCompartment = "AddonCompartment",
    QuickJoinToastButton = "Social", QuickJoinFrame = "Social", MinimapClusterSocialButton = "Social",
    MinimapPingFrame = "Ping", MinimapPing = "Ping",

    -- instance difficulty is left out on purpose, it stays on the minimap

    MiniMapBattlefieldFrame = "PvP",
    MiniMapVoiceChatFrame = "VoiceChat",
    MiniMapRecordingButton = "Recording",
    MinimapZoomIn = "Zoom", MinimapZoomOut = "Zoom", MinimapZoomHitArea = "Zoom",
    MinimapZoneTextButton = "Zone", MinimapZoneText = "Zone", MinimapClusterZoneTextButton = "Zone",
    MinimapClusterMinimapContainer = "Container", MinimapContainer = "Container",
    MinimapClusterBorderTop = "Border", MinimapBorderTop = "Border",
    ExpansionLandingPageMinimapButton = "Expansion", GarrisonLandingPageMinimapButton = "Expansion",
    OrderHallCommandBar = "Expansion",
    MinimapAccountBankerButton = "Banker",
}

local buttonPatterns = {
    "^LibDBIcon%d+_",
    "MinimapButton", "MinimapFrame", "MinimapIcon", "[-_]Minimap[-_]", "Minimap$",
    "Summary.*Button$", "^Khaz.*Summary.*Button", "LandingPage.*Minimap", "Report.*Button$",
    "^Cell", "^Kaliel", "^Quazzi", "^WeakAuras", "Tracker.*Button",
    "^MiniMap.*Frame$", "^Minimap.*Button$", "^MinimapCluster.*Button$", "UI.*Button", "Widget.*Minimap",
    "Craft.*Order.*Button", "Profession.*Button", "Account.*Button",
}

local function MatchesButtonPattern(name)
    for i = 1, #buttonPatterns do
        if name:match(buttonPatterns[i]) then return true end
    end
    return false
end

local function IdentifyButton(button)
    if IsRetailTrackingWrapper(button) then return "Tracking" end

    local name = GetButtonIdentifier(button) or ""
    if IsProtectedMinimapFrame(name) then return nil end

    local whitelist = Options:get("whitelist")
    if whitelist and whitelist[name] then return "Addon" end
    if name:match("^Khaz.*Summary") or name:match("Summary.*Button$") then return "Addon" end
    if blizzardButtons[name] then return blizzardButtons[name] end
    if name:find("^LibDBIcon") then return "Addon" end

    -- numbered frames are usually pins or list rows, tomcats is the exception
    if name ~= "" and not name:find("^Minimap")
        and (not name:match("%d$") or name:match("^TomCats%-"))
        and MatchesButtonPattern(name) then
        return "Addon"
    end
    return nil
end

local function IsCollected(button)
    local name = GetButtonIdentifier(button)
    return name and processed[name]
end

local function AddButton(button)
    if not button then return end
    local name = GetButtonIdentifier(button) or ("UnnamedButton_" .. tostring(button):gsub("^%a+: ", ""))
    if processed[name] then return end
    collected[#collected + 1] = button
    processed[name] = true
end

local function ClearCollection()
    wipe(collected)
    wipe(processed)
end

local function RestoreButtons(restoreBlizzard)
    for _, button in ipairs(collected) do
        local isBlizzard = blizzardButtons[GetButtonIdentifier(button) or ""] ~= nil
        local st = state[button]
        if st and (restoreBlizzard ~= false or not isBlizzard) then
            local orig = st.orig
            if orig then
                button:SetParent(orig.parent)
                button:SetScale(orig.scale)
                button:SetFrameStrata(orig.strata)
                button:SetFrameLevel(orig.level)
                RestorePoints(button, orig.points)
                st.orig = nil
                st.slot = nil
            end

            RestoreRetailTracking(button)
            RestoreClassicTracking(button)

            local info = st.info
            if info then
                button:SetAlpha(info.alpha or 1)
                button:EnableMouse(info.mouseEnabled ~= false)
                Internal(info.shown and ShowIt or HideIt, button)
                st.info = nil
            end

            if st.tooltipScripts then
                if st.tooltipScripts.OnEnter then button:SetScript("OnEnter", st.tooltipScripts.OnEnter) end
                if st.tooltipScripts.OnLeave then button:SetScript("OnLeave", st.tooltipScripts.OnLeave) end
                st.tooltipScripts = nil
            end
        end
    end
    ClearCollection()
end

local highPriorityButtons = {
    "MiniMapCraftingOrderFrame",
    "QueueStatusMinimapButton",
    "EyeTemplate",
    "ExpansionLandingPageMinimapButton",
    "GarrisonLandingPageMinimapButton",
    "QuickJoinToastButton",
    "AddonCompartmentFrame",
    "MinimapAccountBankerButton",
    "MiniMapVoiceChatFrame",
    "MiniMapRecordingButton",
}

local classicTrackingCandidates = {
    "MiniMapTracking", "MinimapTracking", "MiniMapTrackingFrame", "MinimapTrackingFrame",
    "MinimapClusterTracking", "MinimapClusterTrackingButton",
}

local UpdateBarVisibility, LayoutCollectedButtons, CollectMinimapButtons

local function IsMenuOpen()
    local mgr = Menu and Menu.GetManager and Menu.GetManager()
    local menu = mgr and mgr.GetOpenMenu and mgr:GetOpenMenu()
    if menu and menu:IsShown() then return true end
    for i = 1, 3 do
        local dd = _G["DropDownList" .. i]
        if dd and dd:IsShown() then return true end
    end
    return false
end

local function BarEnter()
    local bar = MiniMapRedux.buttonBar
    if not bar or not Options:get("hideButtonBar") then return end
    barIsMouse = true
    bar:Show()
    StopFade(bar, 1)
end

-- waits out HIDE_DELAY (and any open dropdown from a bar button) before fading
local function HideWait(self, dt)
    if barIsMouse or IsMenuOpen() then
        self.waited = 0
        return
    end
    self.waited = self.waited + dt
    if self.waited >= HIDE_DELAY then
        FadeBar(self, FADE_DURATION, 0)
    end
end

local function BarLeave()
    local bar = MiniMapRedux.buttonBar
    if not bar or not Options:get("hideButtonBar") then return end
    barIsMouse = false
    if not bar:IsShown() then return end
    bar.waited = 0
    bar:SetScript("OnUpdate", HideWait)
end

local hideHooksInstalled = false
local function InstallHideHooks()
    if hideHooksInstalled then return end
    hideHooksInstalled = true
    Minimap:HookScript("OnEnter", BarEnter)
    Minimap:HookScript("OnLeave", BarLeave)
    MiniMapRedux.buttonBar:HookScript("OnEnter", BarEnter)
    MiniMapRedux.buttonBar:HookScript("OnLeave", BarLeave)
end

local function StopAutoHide()
    local bar = MiniMapRedux.buttonBar
    if bar then bar:SetScript("OnUpdate", nil) end
    barIsMouse = false
end

UpdateBarVisibility = function()
    local bar = MiniMapRedux.buttonBar
    if Options:get("disableButtonBarModule") or not Options:get("hideButtons") then
        if bar then bar:Hide() end
        StopAutoHide()
        return
    end
    if not bar then return end

    -- hidden by hand (middle-click / /mmr bar), or nothing to show
    if Options:get("buttonBarManuallyHidden") or MiniMapRedux.visibleButtonCount == 0 then
        StopAutoHide()
        bar:Hide()
        return
    end

    if Options:get("hideButtonBar") then
        InstallHideHooks()
        FadeBar(bar, FADE_DURATION, 0)
    else
        StopAutoHide()
        bar:Show()
        StopFade(bar, 1)
    end
end

local function ApplyBarBackdrop(bar)
    local alpha = (Options:get("buttonBarBackgroundOpacity") or 85) / 100
    if alpha > 0 then
        bar:SetBackdrop(BAR_BACKDROP)
        bar:SetBackdropColor(0.05, 0.05, 0.1, alpha * 0.85)
        bar:SetBackdropBorderColor(0.3, 0.6, 1, alpha * 0.8)
    else
        bar:SetBackdrop(nil)
    end
end

local barAnchors = {
    LEFT = { "TOPRIGHT", "TOPLEFT", -9, 0 },
    TOP = { "BOTTOM", "TOP", 0, 9 },
    BOTTOM = { "TOP", "BOTTOM", 0, -9 },
    TOPRIGHT = { "BOTTOMLEFT", "TOPRIGHT", 9, 9 },
    TOPLEFT = { "BOTTOMRIGHT", "TOPLEFT", -9, 9 },
    BOTTOMRIGHT = { "TOPLEFT", "BOTTOMRIGHT", 9, -9 },
    BOTTOMLEFT = { "TOPRIGHT", "BOTTOMLEFT", -9, -9 },
    RIGHT = { "TOPLEFT", "TOPRIGHT", 9, 0 },
}

local function UpdateBarPosition()
    local bar = MiniMapRedux.buttonBar
    if not bar then return end
    local a = barAnchors[Options:get("barPosition")] or barAnchors.RIGHT
    bar:ClearAllPoints()
    bar:SetPoint(a[1], Minimap, a[2], a[3], a[4])
end

local function CreateButtonBar()
    local bar = MiniMapRedux.buttonBar
    if not bar then
        bar = CreateFrame("Frame", "MiniMapReduxButtonBar", UIParent, "BackdropTemplate")
        bar:SetSize((Options:get("buttonBarButtonSize") or 26) + 8, 100)
        bar:SetFrameStrata("MEDIUM")
        -- below the buttons it holds
        bar:SetFrameLevel(Minimap:GetFrameLevel() + 2)
        bar:EnableMouse(true)
        MiniMapRedux.buttonBar = bar
        UpdateBarPosition()
    end
    ApplyBarBackdrop(bar)
    return bar
end

-- conditional buttons (mail, queue, LibDBIcon buttons the user hid) come and go. remember
-- whether their owner wants them shown, lay out only those, re-pack when that changes
local relayoutPending = false
local function RequestRelayout()
    if relayoutPending then return end
    relayoutPending = true
    C_Timer.After(0.1, function()
        relayoutPending = false
        LayoutCollectedButtons()
    end)
end

local function TrackWantedVisibility(button)
    local st = S(button)
    if st.visHooked then return end
    st.visHooked = true

    if st.wanted == nil then
        if st.info and st.info.shown ~= nil then
            st.wanted = st.info.shown and true or false
        else
            st.wanted = button:IsShown() and true or false
        end
    end

    local function onChange(wanted)
        if internalVisibility > 0 or st.wanted == wanted then return end
        st.wanted = wanted
        RequestRelayout()
    end
    hooksecurefunc(button, "Show", function() onChange(true) end)
    hooksecurefunc(button, "Hide", function() onChange(false) end)
    if button.SetShown then
        hooksecurefunc(button, "SetShown", function(_, shown) onChange(shown and true or false) end)
    end
end

-- some addons (mob info 2) keep re-anchoring their own button; snap it back to its slot
local function LockToBarSlot(button)
    local st = S(button)
    if st.pointLocked then return end
    st.pointLocked = true
    local function snapBack(self)
        local slot = st.slot
        if st.placing or not slot or self:GetParent() ~= slot.bar then return end
        st.placing = true
        self:ClearAllPoints()
        self:SetPoint("CENTER", slot.bar, "TOPLEFT", slot.x, slot.y)
        st.placing = false
    end
    hooksecurefunc(button, "SetPoint", snapBack)
    hooksecurefunc(button, "SetAllPoints", snapBack)
end

local function HookForAutoHide(button)
    local st = S(button)
    if st.autoHideHooked then return end
    st.autoHideHooked = true
    button:HookScript("OnEnter", BarEnter)
    button:HookScript("OnLeave", BarLeave)
end

local function IsLayoutCandidate(button)
    return type(button) == "table" and button.GetParent and button.SetParent
        and button.ClearAllPoints and button.SetScript
end

local function SafeStrata(button)
    -- forever 1.60.1+: GetFrameStrata can come back secret
    local s = button:GetFrameStrata()
    if s == nil or (issecretvalue and issecretvalue(s)) then return "MEDIUM" end
    return s
end

local function SaveOriginal(button)
    local st = S(button)
    if st.orig then return st.orig end
    local w, h = button:GetSize()
    st.orig = {
        parent = button:GetParent(),
        points = SavePoints(button),
        scale = button:GetScale(),
        strata = SafeStrata(button),
        level = button:GetFrameLevel(),
        width = w,
        height = h,
    }
    return st.orig
end

local function PositionButtons(buttonList, bar)
    if not buttonList or not bar then return 0 end

    local list = {}
    for _, button in ipairs(buttonList) do
        if IsLayoutCandidate(button) then
            TrackWantedVisibility(button)
            if S(button).wanted == false then
                Internal(HideIt, button)
            else
                list[#list + 1] = button
            end
        end
    end
    MiniMapRedux.visibleButtonCount = #list

    local size = Options:get("buttonBarButtonSize") or 26
    local vertical = (Options:get("buttonBarOrientation") or "VERTICAL") ~= "HORIZONTAL"
    local padding = 6
    local cell = size + padding
    local mscale = Options:get("minimapScale") or 1
    local room = (vertical and Minimap:GetHeight() or Minimap:GetWidth()) * mscale
    local total = #list

    -- "lines" are columns when vertical, rows when horizontal
    local perLineMax = math.max(1, math.floor((room - padding * 2) / cell))
    local lines = math.max(1, math.ceil(total / perLineMax))
    local perLine = math.max(1, math.ceil(total / lines))

    local width, height
    if vertical then
        width, height = lines * cell + padding, perLine * cell + padding
    else
        width, height = perLine * cell + padding, lines * cell + padding
    end
    bar:SetSize(math.max(width, size + padding), math.max(height, size + padding * 2))
    ApplyBarBackdrop(bar)

    for i, button in ipairs(list) do
        local st = S(button)
        local orig = SaveOriginal(button)

        local origSize = math.max(orig.width or size, orig.height or size)
        if origSize == 0 or origSize ~= origSize then origSize = size end -- zero or NaN
        local scale = size / origSize

        local line, pos = math.floor((i - 1) / perLine), (i - 1) % perLine
        local col, row = line, pos
        if not vertical then col, row = pos, line end
        local x = padding + col * cell + size / 2
        local y = -(padding + row * cell + size / 2)

        button:SetParent(bar)
        button:SetScale(scale)

        -- offsets are in the button's own scaled space
        local s = button:GetScale()
        if not s or s == 0 then s = 1 end
        st.slot = { bar = bar, x = x / s, y = y / s }
        st.placing = true
        button:ClearAllPoints()
        button:SetPoint("CENTER", bar, "TOPLEFT", x / s, y / s)
        st.placing = false
        LockToBarSlot(button)
        HookForAutoHide(button)

        button:SetFrameLevel(bar:GetFrameLevel() + i)
        button:SetFrameStrata("MEDIUM")

        PrepareRetailTracking(button)
        PrepareClassicTracking(button)

        if not st.tooltipScripts then
            st.tooltipScripts = { OnEnter = button:GetScript("OnEnter"), OnLeave = button:GetScript("OnLeave") }
        end
        -- blizz tooltip on the expansion button errors when it has no tooltipText yet (12.x)
        if GetButtonIdentifier(button) == "ExpansionLandingPageMinimapButton" then
            button:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:SetText(self.tooltipText or self:GetName() or "Button", 1, 1, 1)
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", GameTooltip_Hide)
        end

        Internal(ShowIt, button)
        button:SetAlpha(1)
        button:EnableMouse(true)
        if button.SetMouseClickEnabled then button:SetMouseClickEnabled(true) end
        if button.RegisterForClicks then button:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
        button:SetHitRectInsets(0, 0, 0, 0)
        if button.SetClipsChildren then button:SetClipsChildren(false) end
    end

    UpdateBarVisibility()
    return #list
end

local function SortedCollected()
    local sorted = {}
    for i = 1, #collected do sorted[i] = collected[i] end
    table.sort(sorted, function(a, b)
        local na, nb = GetButtonIdentifier(a) or "", GetButtonIdentifier(b) or ""
        local ba, bb = blizzardButtons[na] ~= nil, blizzardButtons[nb] ~= nil
        if ba ~= bb then return ba end
        return na < nb
    end)
    return sorted
end

local combatWait = CreateFrame("Frame")
combatWait:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    LayoutCollectedButtons()
end)

LayoutCollectedButtons = function()
    local bar = MiniMapRedux.buttonBar
    if not bar or #collected == 0 then return end
    -- a protected button (some addons use secure ones) can't be moved in combat
    if InCombatLockdown() then
        for i = 1, #collected do
            if collected[i].IsProtected and collected[i]:IsProtected() then
                combatWait:RegisterEvent("PLAYER_REGEN_ENABLED")
                return
            end
        end
    end
    PositionButtons(SortedCollected(), bar)
end

local excludedNames = {
    MiniMapLFGFrame = true, MinimapBackdrop = true, MiniMapBattlefieldFrame = true,
    MiniMapBattlefieldFrameIcon = true, MiniMapTrackingIcon = true, MiniMapTrackingBackground = true,
    MinimapZoneTextButton = true,
}

local function IsExcluded(name)
    return excludedNames[name] or name:match("^MiniMap.*Backdrop") or name:match("^MiniMap.*Border")
        or name:match("^MiniMap.*Background") or name:match("^MiniMap.*Texture")
        or name:match("Battlefield") or name:match("ZoneText")
end

local function IsMinimapChild(button)
    if MinimapCluster and button == MinimapCluster.Tracking then return true end
    local p = button:GetParent()
    for _ = 1, 6 do
        if not p then return false end
        if p == Minimap or p == MinimapCluster then return true end
        p = p:GetParent()
    end
    return false
end

local function HideFromMinimap(button)
    if type(button) ~= "table" or not button.GetParent then return end
    local name = GetButtonIdentifier(button)
    if not name or IsProtectedMinimapFrame(name) or not IsCollected(button) then return end
    if not IsMinimapChild(button) then return end

    local st = S(button)
    if not st.info then
        st.info = { shown = button:IsShown(), alpha = button:GetAlpha(), mouseEnabled = button:IsMouseEnabled() }
    end
    button:ClearAllPoints()
    Internal(HideIt, button)
end

local function ProcessButton(button)
    if not button or not IdentifyButton(button) then return end
    local name = GetButtonIdentifier(button) or "Unknown"
    if IsProtectedMinimapFrame(name) or IsDuplicateCalendarButton(name) or IsExcluded(name) then return end
    if ShouldStayOnMinimap(name) then return end
    if blizzardButtons[name] and not Options:get("showBlizzardButtons") then return end
    AddButton(button)
end

local function AddAndHide(button)
    if button and not IsCollected(button) then
        AddButton(button)
        HideFromMinimap(button)
    end
end

local function Collect()
    collectionTimer = nil

    if not Options:get("hideButtons") then
        RestoreButtons(true)
        if MiniMapRedux.buttonBar then MiniMapRedux.buttonBar:Hide() end
        isCollecting = false
        return
    end

    local bar = CreateButtonBar()
    ClearCollection()

    for name in pairs(Options:get("whitelist")) do
        if _G[name] then AddButton(_G[name]) end
    end
    if not Options:get("showMissionsButton") then
        AddButton(_G.ExpansionLandingPageMinimapButton)
    end

    local libdb = {}
    for name in pairs(_G) do
        if type(name) == "string" and name:find("^LibDBIcon10_") then libdb[#libdb + 1] = name end
    end
    table.sort(libdb)
    for i = 1, #libdb do AddButton(_G[libdb[i]]) end

    if Options:get("showBlizzardButtons") then
        local cal = GetPreferredCalendarButton()
        AddAndHide(cal)
        for _, name in ipairs(highPriorityButtons) do AddAndHide(_G[name]) end
        -- UIWidgetBelowMinimapContainerFrame is never collected, loot rolls live in it

        if MinimapCluster and MinimapCluster.Tracking then
            AddAndHide(MinimapCluster.Tracking)
        else
            for _, name in ipairs(classicTrackingCandidates) do
                local b = _G[name]
                if b and not IsCollected(b) then
                    AddAndHide(b)
                    break
                end
            end
        end
    end

    if MinimapCluster then
        for _, child in ipairs({ MinimapCluster:GetChildren() }) do
            if child ~= MinimapCluster.Tracking then
                ProcessButton(child)
                HideFromMinimap(child)
            end
        end
    end
    for _, child in ipairs({ Minimap:GetChildren() }) do
        ProcessButton(child)
        HideFromMinimap(child)
    end

    -- full _G sweep for late addons is expensive, only every few collections
    globalScanCounter = globalScanCounter + 1
    if globalScanCounter >= GLOBAL_SCAN_INTERVAL then
        globalScanCounter = 0
        for _, obj in pairs(_G) do
            if type(obj) == "table" and type(obj.GetObjectType) == "function" and type(obj.GetParent) == "function" then
                local ok, kind = pcall(obj.GetObjectType, obj)
                if ok and (kind == "Button" or kind == "Frame") then
                    local parent = obj:GetParent()
                    if (parent == Minimap or parent == MinimapCluster) and not IsCollected(obj) then
                        ProcessButton(obj)
                        HideFromMinimap(obj)
                    end
                end
            end
        end
    end

    if #collected > 0 then
        bar:Show()
        PositionButtons(SortedCollected(), bar)
        C_Timer.After(0.1, function()
            if MinimapCluster and MinimapCluster.BorderTop then MinimapCluster.BorderTop:Hide() end
        end)
    else
        bar:Hide()
    end

    MiniMapRedux.collectedAddonButtons = collected
    UpdateBarVisibility()

    -- addons that create their button late: try again a couple of times
    if #collected < 3 and collectionAttempts < MAX_COLLECTION_ATTEMPTS then
        collectionAttempts = collectionAttempts + 1
        C_Timer.After(collectionAttempts * 2, CollectMinimapButtons)
    else
        collectionAttempts = 0
    end
    isCollecting = false
end

CollectMinimapButtons = function()
    if isCollecting then return end
    isCollecting = true
    if collectionTimer then collectionTimer:Cancel() end
    collectionTimer = C_Timer.NewTimer(0.05, Collect)
end

local function ToggleButtonBar()
    local hidden = not Options:get("buttonBarManuallyHidden")
    Options:set("buttonBarManuallyHidden", hidden)
    UpdateBarVisibility()
    print("|cFF33CCFFMiniMapRedux|r: Button bar " .. (hidden and "hidden" or "shown")
        .. ". Middle-click the minimap or type /mmr bar to toggle.")
    return hidden
end

MiniMapRedux.export("ButtonManager", {
    UpdateBarVisibility = UpdateBarVisibility,
    UpdateBarPosition = UpdateBarPosition,
    Relayout = LayoutCollectedButtons,
    CollectMinimapButtons = CollectMinimapButtons,
    RestoreButtons = RestoreButtons,
    ToggleButtonBar = ToggleButtonBar,
})
