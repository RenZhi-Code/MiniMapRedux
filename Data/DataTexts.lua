local MiniMapRedux = _G.MiniMapRedux
local Options = MiniMapRedux.import("Options")

local FONT = "Interface\\AddOns\\MiniMapRedux\\UI\\Fonts\\BarlowCondensed-Bold.otf"
local MAX_BARS = 10
local HISTORY = 120 -- two minutes of fps/latency samples

local DataTexts = {}

local available = {}      -- config by key
local frames = {}         -- frame by key
local minimapTexts = {}   -- minimap bar frames by key
local barTexts = {}       -- [bar][key] = frame
local bars = {}           -- bar frame by number
local minimapBar
local ticker

-- flat background, no border
local BAR_BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 0 }

for i = 1, MAX_BARS do barTexts[i] = {} end

-- session stats. gold/xp are summed from deltas, so a baseline read before money
-- finished loading can't count the whole balance as earned
local session = { fps = {}, lag = {}, n = 0, head = 0 }

local function InitializeSessionStats()
    session.startTime = GetTime()
    session.startLevel = UnitLevel("player")
    wipe(session.fps)
    wipe(session.lag)
    session.n, session.head = 0, 0
    session.goldGained, session.xpGained = 0, 0
    session.lastGold = GetMoney()
    session.lastXP = UnitXP("player")
    session.lastXPMax = UnitXPMax("player")
    session.initialized = true
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_MONEY")
    f:RegisterEvent("PLAYER_XP_UPDATE")
    f:SetScript("OnEvent", function(_, event)
        if not session.initialized then return end
        if event == "PLAYER_MONEY" then
            local money = GetMoney() or 0
            local last = session.lastGold or money
            -- money that only shows up right after login is a late load, not income
            if last == 0 and session.goldGained == 0 and GetTime() - session.startTime < 30 then
                last = money
            end
            session.goldGained = session.goldGained + (money - last)
            session.lastGold = money
        else
            local xp, xpMax = UnitXP("player") or 0, UnitXPMax("player") or 0
            local last = session.lastXP or xp
            if xp >= last then
                session.xpGained = session.xpGained + (xp - last)
            else
                -- levelled: rest of the old level plus progress into the new one
                session.xpGained = session.xpGained + math.max(0, (session.lastXPMax or 0) - last) + xp
            end
            session.lastXP, session.lastXPMax = xp, xpMax
        end
    end)
end

local function SampleSession()
    local _, _, home, world = GetNetStats()
    session.head = session.head % HISTORY + 1
    session.fps[session.head] = GetFramerate()
    session.lag[session.head] = math.max(home or 0, world or 0)
    if session.n < HISTORY then session.n = session.n + 1 end
end

local function Stats(t, n)
    if n == 0 then return 0, 0, 0 end
    local total, lo, hi = 0, math.huge, 0
    for i = 1, n do
        local v = t[i]
        total = total + v
        if v < lo then lo = v end
        if v > hi then hi = v end
    end
    return total / n, lo, hi
end

-- tooltip only, allocating is fine here
local function GetSessionStats()
    local duration = session.initialized and GetTime() - session.startTime or 0
    local xp = session.initialized and session.xpGained or 0
    local gold = session.initialized and session.goldGained or 0
    -- first minute skipped so one quest reward isn't an absurd hourly rate
    local hours = duration >= 60 and duration / 3600 or 0
    local avgFPS, minFPS, maxFPS = Stats(session.fps, session.n)
    local avgLag, minLag, maxLag = Stats(session.lag, session.n)
    return {
        duration = duration,
        xpGained = xp,
        goldGained = gold,
        levelsGained = session.initialized and UnitLevel("player") - session.startLevel or 0,
        xpPerHour = hours > 0 and xp / hours or 0,
        goldPerHour = hours > 0 and gold / hours or 0,
        avgFPS = avgFPS, minFPS = minFPS, maxFPS = maxFPS,
        avgLatency = avgLag, minLatency = minLag, maxLatency = maxLag,
    }
end

-- cheap per-second read for the bar text
local function GetSessionTotals()
    if not session.initialized then return 0, 0, 0 end
    return GetTime() - session.startTime, session.goldGained, session.xpGained
end

DataTexts.InitializeSessionStats = InitializeSessionStats
DataTexts.GetSessionTotals = GetSessionTotals
DataTexts.GetSessionStats = GetSessionStats

local function ByMemory(a, b) return a.mem > b.mem end

-- expensive: callers run it from tooltips or on a slow throttle.
-- cpu numbers only exist when the user has turned on script profiling
function DataTexts.GetAddonUsage()
    local list, totalMem, totalCPU = {}, 0, 0
    if not UpdateAddOnMemoryUsage then return list, 0, 0, false end
    local profiling = GetCVarBool("scriptProfile")
    UpdateAddOnMemoryUsage()
    if profiling then UpdateAddOnCPUUsage() end
    for i = 1, C_AddOns.GetNumAddOns() do
        if C_AddOns.IsAddOnLoaded(i) then
            local mem = GetAddOnMemoryUsage(i) or 0
            local cpu = profiling and GetAddOnCPUUsage(i) or 0
            totalMem, totalCPU = totalMem + mem, totalCPU + cpu
            if mem > 0 or cpu > 0 then
                list[#list + 1] = { name = C_AddOns.GetAddOnInfo(i), mem = mem / 1024, cpu = cpu / 1000 }
            end
        end
    end
    table.sort(list, ByMemory)
    return list, totalMem / 1024, totalCPU / 1000, profiling
end

function DataTexts:RegisterDataText(key, config)
    available[key] = config
    if not frames[key] then
        frames[key] = self:CreateDataTextFrame(key, config, UIParent)
        frames[key]:Hide()
    end
end

function DataTexts:GetAvailableDataTexts()
    return available
end

-- macrotext that toggles a blizzard panel to one tab through a secure /click, so it opens untainted.
-- already on that tab: close it
function MiniMapRedux.SecurePanelMacro(microBtn, panel, tabBtn, subFrame)
    local p, s = _G[panel], _G[subFrame]
    if p and p:IsShown() then
        if s and s:IsShown() then return "/click " .. microBtn end
        return "/click " .. tabBtn
    end
    return "/click " .. microBtn .. "\n/click " .. tabBtn
end

-- one progress bar shared by every data text tooltip; hidden by our own enter/leave
-- so nothing has to hook GameTooltip
local tipBar

local function Layer(level)
    local bar = CreateFrame("StatusBar", nil, tipBar)
    bar:SetAllPoints()
    bar:SetFrameLevel(tipBar:GetFrameLevel() + level)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    return bar
end

-- extra, optional: a lighter stretch drawn past value, such as quest xp waiting to be handed in.
-- rested, optional: a faint stretch past that
function DataTexts.ShowTooltipBar(value, max, r, g, b, extra, rested)
    if not tipBar then
        tipBar = CreateFrame("Frame", nil, GameTooltip)
        tipBar:SetHeight(10)
        tipBar:SetPoint("BOTTOMLEFT", GameTooltip, "BOTTOMLEFT", 6, 8)
        tipBar:SetPoint("BOTTOMRIGHT", GameTooltip, "BOTTOMRIGHT", -6, 8)
        local bg = tipBar:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.6)
        tipBar.rested = Layer(1)
        tipBar.rested:SetStatusBarColor(0.31, 0.56, 1, 0.45)
        tipBar.extra = Layer(2)
        tipBar.extra:SetStatusBarColor(1, 0.59, 0, 0.85)
        tipBar.main = Layer(3)
        local spark = tipBar.main:CreateTexture(nil, "OVERLAY")
        spark:SetSize(2, 10)
        spark:SetColorTexture(1, 1, 1, 0.7)
        spark:SetPoint("CENTER", tipBar.main:GetStatusBarTexture(), "RIGHT")
    end
    local upto = value + (extra or 0)
    for _, bar in ipairs({ tipBar.main, tipBar.extra, tipBar.rested }) do bar:SetMinMaxValues(0, max) end
    tipBar.main:SetValue(value)
    tipBar.main:SetStatusBarColor(r, g, b)
    tipBar.extra:SetValue(math.min(max, upto))
    tipBar.rested:SetValue(math.min(max, upto + (rested or 0)))
    tipBar:Show()
end

-- inline coloured square for tooltip lines, a key for each part of the bar
function DataTexts.Swatch(r, g, b)
    return string.format("|TInterface\\Buttons\\WHITE8X8:8:8:0:0:8:8:0:8:0:8:%d:%d:%d|t ", r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5)
end

local function HideTooltip()
    if tipBar then tipBar:Hide() end
    GameTooltip:Hide()
end

local function ShowTooltip(self)
    local tip = self.config.tooltip
    if not tip then return end
    if tipBar then tipBar:Hide() end
    GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
    tip()
    GameTooltip:Show()
end

function DataTexts:CreateDataTextFrame(key, config, parent)
    local frame = CreateFrame("Frame", "MiniMapReduxDataText" .. key, parent)
    frame:SetSize(100, 20)
    frame.config = config
    frame.key = key

    local text = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    text:SetJustifyH("LEFT")
    text:SetJustifyV("MIDDLE")
    text:SetWordWrap(false)
    text:SetNonSpaceWrap(false)
    if text.SetMaxLines then text:SetMaxLines(1) end
    text:SetFont(FONT, 13, "OUTLINE")
    if type(config.color) == "table" and #config.color > 0 then
        text:SetTextColor(unpack(config.color))
    else
        text:SetTextColor(1, 1, 1)
    end
    text:SetPoint("LEFT", frame, "LEFT", 2, 0)
    text:SetPoint("RIGHT", frame, "RIGHT", -2, 0)
    frame.text = text
    -- icon texture is made on demand, once settings are known
    frame.hasIcon = config.icon ~= nil

    frame:EnableMouse(true)
    frame:SetScript("OnEnter", ShowTooltip)
    frame:SetScript("OnLeave", HideTooltip)

    -- opening CharacterFrame and friends from addon code taints their OnShow and trips
    -- secret-value errors. a secure button that clicks blizzard's own micro button doesn't.
    -- secureClick = global name of the button, secureMacro = function returning macrotext
    -- (rebuilt in PreClick so it can depend on what's open)
    local target = config.secureClick and _G[config.secureClick]
    if (target or config.secureMacro) and not InCombatLockdown() then
        local sb = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate")
        sb:SetAllPoints(frame)
        sb:RegisterForClicks("AnyUp", "AnyDown")
        if target then
            sb:SetAttribute("type1", "click")
            sb:SetAttribute("clickbutton1", target)
        else
            sb:SetAttribute("type1", "macro")
            sb:SetAttribute("macrotext1", config.secureMacro())
            sb:SetScript("PreClick", function(self, button)
                if button == "LeftButton" and not InCombatLockdown() then
                    local ok, macro = pcall(config.secureMacro)
                    if ok and macro then self:SetAttribute("macrotext1", macro) end
                end
            end)
        end
        sb:SetScript("OnEnter", function() ShowTooltip(frame) end)
        sb:SetScript("OnLeave", HideTooltip)
        -- other mouse buttons still go to the normal handler
        if config.onClick then
            sb:HookScript("OnMouseDown", function(_, button)
                if button ~= "LeftButton" then config.onClick(frame, button) end
            end)
        end
        frame.secureButton = sb
    elseif config.onClick then
        frame:SetScript("OnMouseDown", config.onClick)
    end

    if config.onMouseWheel then
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", config.onMouseWheel)
    end

    return frame
end

local function SavePosition(bar, key)
    local point, rel, relPoint, x, y = bar:GetPoint()
    if point then
        Options:set(key, { point, rel and rel:GetName() or nil, relPoint, x, y })
    end
end

local function OnBarEnter(self)
    -- fully transparent bars get a faint background while hovered so you can find them
    if (Options:get(self.opacityKey) or 0.9) <= 0 and not self:GetBackdrop() then
        self:SetBackdrop(BAR_BACKDROP)
        self:SetBackdropColor(0.05, 0.05, 0.08, 0.1)
    end
end

local function OnBarLeave(self)
    if (Options:get(self.opacityKey) or 0.9) <= 0 then self:SetBackdrop(nil) end
end

local function OnDragStart(self)
    if not Options:get("lockDataBars") then self:StartMoving() end
end

local function SetupBar(bar, opacityKey, positionKey)
    bar.opacityKey = opacityKey
    bar:SetFrameStrata("MEDIUM")
    bar:SetBackdrop(BAR_BACKDROP)
    bar:SetBackdropColor(0.05, 0.05, 0.08, 0.85)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetMovable(true)
    bar:SetScript("OnEnter", OnBarEnter)
    bar:SetScript("OnLeave", OnBarLeave)
    bar:SetScript("OnDragStart", OnDragStart)
    bar:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition(self, positionKey)
    end)
end

function DataTexts:UpdateMinimapDataBarScale()
    if not minimapBar then return end
    if InCombatLockdown() then self.layoutPending = true return end
    minimapBar:ClearAllPoints()
    minimapBar:SetPoint("TOPLEFT", Minimap, "BOTTOMLEFT", 0, -8)
    minimapBar:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT", 0, -8)
end

local function CreateMinimapDataBar()
    if minimapBar then return minimapBar end
    minimapBar = CreateFrame("Frame", "MiniMapReduxMinimapDataBar", Minimap, "BackdropTemplate")
    minimapBar:SetHeight(24)
    SetupBar(minimapBar, "minimapDataBarOpacity", "minimapDataBarPosition")
    minimapBar:SetFrameLevel(Minimap:GetFrameLevel() + 2)
    DataTexts:UpdateMinimapDataBarScale()
    return minimapBar
end

function DataTexts:CreateCustomDataBar(n)
    if n < 1 or n > MAX_BARS then return nil end
    if bars[n] then return bars[n] end

    local bar = CreateFrame("Frame", "MiniMapReduxDataBar" .. n, UIParent, "BackdropTemplate")
    bar:SetSize(300, 24)
    bar.barNumber = n

    local saved = Options:get("DataBar" .. n .. "Position")
    if type(saved) == "table" then
        local point, relName, relPoint, x, y = unpack(saved)
        bar:SetPoint(point, relName and _G[relName] or UIParent, relPoint, x, y)
    else
        -- default: stacked down the left side
        bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 32, -160 - 32 * n)
    end

    SetupBar(bar, "dataBar" .. n .. "Opacity", "DataBar" .. n .. "Position")
    bar:SetFrameLevel(10)

    local title = bar:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOP", bar, "TOP", 0, -2)
    title:SetFont(FONT, 8, "OUTLINE")
    title:SetText("Data Bar " .. n)
    title:SetTextColor(0.8, 0.8, 0.8)
    bar.titleText = title

    -- small red grip, visible while unlocked
    local mover = CreateFrame("Frame", nil, bar, "BackdropTemplate")
    mover:SetSize(12, 12)
    mover:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    mover:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    mover:SetBackdropColor(1, 0, 0, 0.8)
    mover:SetBackdropBorderColor(0.5, 0, 0, 1)
    mover:EnableMouse(true)
    mover:RegisterForDrag("LeftButton")
    mover:SetScript("OnDragStart", function() OnDragStart(bar) end)
    mover:SetScript("OnDragStop", function()
        bar:StopMovingOrSizing()
        SavePosition(bar, "DataBar" .. n .. "Position")
    end)
    mover:SetScript("OnEnter", function(self) self:SetBackdropColor(1, 0.3, 0.3, 1) end)
    mover:SetScript("OnLeave", function(self) self:SetBackdropColor(1, 0, 0, 0.8) end)
    bar.mover = mover

    bars[n] = bar
    self:UpdateDataBarLocks()
    return bar
end

local sorted = {}
local function ByKey(a, b) return a.key < b.key end

-- frames sit left to right, sorted by key; bar grows to fit
local function LayoutBar(bar, texts, minWidth)
    wipe(sorted)
    for _, f in pairs(texts) do
        if f:IsShown() then sorted[#sorted + 1] = f end
    end
    table.sort(sorted, ByKey)

    local x = 8
    for i = 1, #sorted do
        local f = sorted[i]
        local w = f.text:GetStringWidth() + 4 + (f.icon and f.icon:IsShown() and 20 or 4)
        f:ClearAllPoints()
        f:SetPoint("LEFT", bar, "LEFT", x, 0)
        f:SetWidth(w)
        f.laidWidth = f.text:GetStringWidth()
        x = x + w + 8
    end
    bar:SetWidth(math.max(minWidth, x))
end

-- data frames hold secure buttons, so the bars are protected in combat: no anchoring there
function DataTexts:PositionDataTextsOnBar(n)
    if InCombatLockdown() then self.layoutPending = true return end
    local bar = bars[n]
    if not bar or Options:get("showDataBar" .. n) ~= true then return end
    LayoutBar(bar, barTexts[n], 200)
end

function DataTexts:PositionMinimapDataTexts()
    if InCombatLockdown() then self.layoutPending = true return end
    if not minimapBar or Options:get("showMinimapDataBar") ~= true then return end
    self:UpdateMinimapDataBarScale()
    LayoutBar(minimapBar, minimapTexts, 100)
end

local function LayoutAll()
    DataTexts:PositionMinimapDataTexts()
    for i = 1, MAX_BARS do DataTexts:PositionDataTextsOnBar(i) end
end

local function UpdateAll()
    SampleSession()
    local moved = false
    for _, frame in pairs(frames) do
        if frame:IsShown() and frame.config.update then
            frame.config.update(frame)
            if frame.text:GetStringWidth() ~= frame.laidWidth then moved = true end
        end
    end
    if moved then LayoutAll() end
end

function DataTexts:UpdateAllDataTexts()
    UpdateAll()
end

local function SetTicker(on)
    if on and not ticker then
        ticker = C_Timer.NewTicker(1, UpdateAll)
    elseif not on and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

local function HideEverything()
    for _, f in pairs(frames) do f:Hide() end
    if minimapBar then minimapBar:Hide() end
    for i = 1, MAX_BARS do
        if bars[i] then bars[i]:Hide() end
    end
end

-- assign every data text to its bar, then fonts, icons and layout
function DataTexts:RefreshDataTexts()
    -- show/hide/anchor of the protected data frames is blocked in combat
    if InCombatLockdown() then self.refreshPending = true return end

    if Options:get("disableDataBarsModule") then
        HideEverything()
        SetTicker(false)
        return
    end

    for _, f in pairs(frames) do f:Hide() end
    wipe(minimapTexts)
    for i = 1, MAX_BARS do wipe(barTexts[i]) end

    local showMinimap = Options:get("showMinimapDataBar") == true
    if showMinimap then CreateMinimapDataBar() end
    for i = 1, MAX_BARS do
        if Options:get("showDataBar" .. i) == true then self:CreateCustomDataBar(i) end
    end

    for key, config in pairs(available) do
        local pos = Options:get("dataText_" .. key .. "_position") or "DataBar1"
        local parent, list
        if pos == "minimap" then
            if showMinimap then parent, list = minimapBar, minimapTexts end
        else
            local n = tonumber(pos:match("^DataBar(%d+)$"))
            if n and Options:get("showDataBar" .. n) == true then parent, list = bars[n], barTexts[n] end
        end
        if parent then
            local f = frames[key] or self:CreateDataTextFrame(key, config, parent)
            frames[key] = f
            f:SetParent(parent)
            f:SetFrameStrata(parent:GetFrameStrata())
            f:SetFrameLevel(parent:GetFrameLevel() + 1)
            list[key] = f
            f:Show()
            if config.update then config.update(f) end
        end
    end

    if minimapBar then minimapBar:SetShown(showMinimap) end
    for i = 1, MAX_BARS do
        if bars[i] then bars[i]:SetShown(Options:get("showDataBar" .. i) == true) end
    end

    self:UpdateDataBarLocks()
    self:UpdateDataBarOpacity()
    self:ApplyFontsAndIcons()
    LayoutAll()
    SetTicker(true)
end

local refreshQueued = false
function DataTexts:RequestRefresh()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0, function()
        refreshQueued = false
        self:RefreshDataTexts()
    end)
end

function DataTexts:ApplyFontsAndIcons()
    local showIcons = Options:get("showDataTextIcons") ~= false
    local minimapSize = Options:get("minimapDataBarFontSize") or 15
    for key, f in pairs(frames) do
        local size = 13
        if minimapTexts[key] then
            size = minimapSize
        else
            for i = 1, MAX_BARS do
                if barTexts[i][key] then
                    size = Options:get("dataBar" .. i .. "FontSize") or 13
                    break
                end
            end
        end
        f.text:SetFont(FONT, size, "OUTLINE")

        if f.hasIcon then
            f.text:ClearAllPoints()
            if showIcons then
                if not f.icon then
                    f.icon = f:CreateTexture(nil, "ARTWORK")
                    f.icon:SetSize(16, 16)
                    f.icon:SetPoint("LEFT", f, "LEFT", 2, 0)
                end
                f.icon:SetTexture(f.config.icon)
                f.icon:Show()
                f.text:SetPoint("LEFT", f.icon, "RIGHT", 4, 0)
            else
                if f.icon then f.icon:Hide() end
                f.text:SetPoint("LEFT", f, "LEFT", 2, 0)
            end
            f.text:SetPoint("RIGHT", f, "RIGHT", -2, 0)
        end
    end
end

function DataTexts:UpdateDataTextIconVisibility()
    self:ApplyFontsAndIcons()
    LayoutAll()
end

function DataTexts:UpdateDataBarFontSizes()
    self:ApplyFontsAndIcons()
    LayoutAll()
end

function DataTexts:UpdateDataBarLocks()
    local locked = Options:get("lockDataBars")
    for i = 1, MAX_BARS do
        local bar = bars[i]
        if bar then
            bar.titleText:SetShown(not locked)
            bar.mover:SetShown(not locked)
        end
    end
end

-- backdrop alpha only, so the text stays readable
local function ApplyOpacity(bar, opacity)
    if opacity <= 0 then
        bar:SetBackdrop(nil)
    else
        if not bar:GetBackdrop() then bar:SetBackdrop(BAR_BACKDROP) end
        bar:SetBackdropColor(0.05, 0.05, 0.08, 0.85 * opacity)
    end
end

function DataTexts:UpdateDataBarOpacity()
    if minimapBar then ApplyOpacity(minimapBar, Options:get("minimapDataBarOpacity") or 0.9) end
    for i = 1, MAX_BARS do
        if bars[i] then ApplyOpacity(bars[i], Options:get("dataBar" .. i .. "Opacity") or 0.9) end
    end
end

function DataTexts:UpdateCombatVisibility()
    local alpha = (Options:get("hideDataBarsInCombat") and UnitAffectingCombat("player")) and 0 or 1
    if minimapBar then minimapBar:SetAlpha(alpha) end
    for i = 1, MAX_BARS do
        if bars[i] then bars[i]:SetAlpha(alpha) end
    end
end

function DataTexts:ForceShowEnabledBars()
    if Options:get("showDataBar1") == true and bars[1] then
        bars[1]:Show()
        self:PositionDataTextsOnBar(1)
    end
    if Options:get("showMinimapDataBar") == true then
        CreateMinimapDataBar():Show()
        self:PositionMinimapDataTexts()
    end
end

-- some texts want to update right away instead of on the next tick
local function UpdateNow(key)
    local f = frames[key]
    if f and f:IsShown() then available[key].update(f) end
end

function DataTexts:Init()
    -- wait for money/xp to be real before taking the session baseline
    C_Timer.After(3, InitializeSessionStats)

    local f = CreateFrame("Frame")
    for _, e in ipairs({ "MAIL_INBOX_UPDATE", "UPDATE_PENDING_MAIL", "MAIL_CLOSED" }) do
        f:RegisterEvent(e)
    end
    for _, e in ipairs({ "FRIENDLIST_UPDATE", "BN_FRIEND_LIST_SIZE_CHANGED", "BN_FRIEND_INFO_CHANGED",
                         "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE" }) do
        f:RegisterEvent(e)
    end
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            self:UpdateCombatVisibility()
        elseif event == "PLAYER_REGEN_ENABLED" then
            self:UpdateCombatVisibility()
            if self.refreshPending then
                self.refreshPending, self.layoutPending = nil, nil
                self:RefreshDataTexts()
            elseif self.layoutPending then
                self.layoutPending = nil
                LayoutAll()
            end
        elseif event:find("MAIL") then
            UpdateNow("mail")
        else
            UpdateNow("friends")
        end
    end)

    self:RequestRefresh()
    self:UpdateCombatVisibility()
end

MiniMapRedux.export("DataTexts", DataTexts)
