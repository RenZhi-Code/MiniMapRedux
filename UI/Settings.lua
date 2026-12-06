local addonName = ...
local MiniMapRedux = _G.MiniMapRedux

local Settings = {}
local builders = {}
local pages = {}
local sidebarButtons = {}
local current

local PANEL_BACKDROP = {
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}
local BUTTON_BACKDROP = {
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

-- a category opens the page listed under it
local SIDEBAR = {
    { name = "Overview", text = "Overview" },
    { text = "Minimap" },
    { name = "Shape", text = "Shape & Size" },
    { name = "Border", text = "Border" },
    { name = "Combat", text = "Combat Fade" },
    { name = "Icons", text = "Icons & Zoom" },
    { text = "Buttons" },
    { name = "ButtonBar", text = "Button Bar" },
    { text = "Data Texts" },
    { name = "DataBars", text = "Data Bars" },
    { name = "Assign", text = "Assignments" },
    { name = "TextOptions", text = "Clock & Coordinates" },
    { text = "Advanced" },
    { name = "Reset", text = "Reset" },
}

function Settings:AddPage(name, builder)
    builders[name] = builder
end

local function Tooltip(frame, title, text)
    if not text then return end
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.82, 0)
        GameTooltip:AddLine(text, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", GameTooltip_Hide)
end

-- one menu serves every dropdown, so forty assignment rows don't make forty menus
local menu, catcher
local menuRows = {}

local function CloseMenu()
    if menu then
        menu:Hide()
        catcher:Hide()
    end
end

local function OpenMenu(owner, items, selected, onPick)
    if not menu then
        menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetFrameLevel(1000)
        menu:SetBackdrop(PANEL_BACKDROP)
        menu:SetBackdropColor(0.1, 0.1, 0.1, 0.95)
        menu:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
        catcher = CreateFrame("Frame", nil, UIParent)
        catcher:SetAllPoints()
        catcher:SetFrameStrata("FULLSCREEN_DIALOG")
        catcher:SetFrameLevel(999)
        catcher:EnableMouse(true)
        catcher:SetScript("OnMouseDown", CloseMenu)
    end
    if menu:IsShown() and menu.owner == owner then
        CloseMenu()
        return
    end

    for i, item in ipairs(items) do
        local row = menuRows[i]
        if not row then
            row = CreateFrame("Button", nil, menu)
            row:SetHeight(20)
            row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20)
            row:SetPoint("RIGHT", -4, 0)
            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(0.3, 0.3, 0.3, 0.4)
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text:SetPoint("LEFT", 8, 0)
            row.check = row:CreateTexture(nil, "ARTWORK")
            row.check:SetSize(12, 12)
            row.check:SetPoint("RIGHT", -6, 0)
            row.check:SetTexture("Interface\\Common\\Indicator-Yellow")
            menuRows[i] = row
        end
        row.text:SetText(item.text)
        row.check:SetShown(item.value == selected)
        row:SetScript("OnClick", function()
            CloseMenu()
            onPick(item.value)
        end)
        row:Show()
    end
    for i = #items + 1, #menuRows do menuRows[i]:Hide() end

    menu.owner = owner
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    menu:SetSize(owner:GetWidth(), #items * 20 + 8)
    catcher:Show()
    menu:Show()
end

-- page layout: controls stack down the page; Side() puts the next one beside the last
local Layout = {}
Layout.__index = Layout

local LEFT, SIDE_X, WIDTH = 16, 290, 540

function Layout:Place(frame, height)
    if self.side then
        frame:SetPoint("TOPLEFT", SIDE_X, self.rowTop)
        self.side = false
        self.y = math.min(self.y, self.rowTop - height)
    else
        self.rowTop = self.y
        frame:SetPoint("TOPLEFT", LEFT, self.y)
        self.y = self.y - height
    end
end

function Layout:Side()
    self.side = true
end

function Layout:Gap(n)
    self.y = self.y - (n or 10)
end

function Layout:Refresh(fn)
    self.page.refresh[#self.page.refresh + 1] = fn
end

function Layout:Title(text)
    if self.y < -12 then self:Gap(12) end
    local fs = self.child:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    self:Place(fs, 26)
    fs:SetText(text)
    local line = self.child:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
    line:SetWidth(WIDTH)
    return fs
end

function Layout:Note(text, r, g, b)
    local fs = self.child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetWidth(WIDTH)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    fs:SetTextColor(r or 0.7, g or 0.7, b or 0.7)
    self:Place(fs, fs:GetStringHeight() + 8)
    return fs
end

function Layout:Check(label, get, set, tip)
    local cb = CreateFrame("CheckButton", nil, self.child, "ChatConfigCheckButtonTemplate")
    self:Place(cb, 30)
    cb.Text:SetText(label)
    -- the template's own click handler calls func and plays the checkbox sound
    cb.func = function(_, checked) set(checked and true or false) end
    Tooltip(cb, label, tip)
    self:Refresh(function() cb:SetChecked(get() and true or false) end)
    return cb
end

-- plain on/off option; after() applies it
function Layout:Option(label, key, after, tip)
    local Options = MiniMapRedux.import("Options")
    return self:Check(label,
        function() return Options:get(key) end,
        function(v)
            Options:set(key, v)
            if after then after(v) end
        end, tip)
end

function Layout:Slider(label, minVal, maxVal, step, get, set, fmt)
    local holder = CreateFrame("Frame", nil, self.child)
    holder:SetSize(250, 46)
    self:Place(holder, 50)

    local text = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("TOPLEFT", 4, 0)
    text:SetText(label)

    local slider = CreateFrame("Slider", nil, holder, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", 4, -18)
    slider:SetWidth(180)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider.Low:SetText(fmt(minVal))
    slider.High:SetText(fmt(maxVal))
    slider.Text:ClearAllPoints()
    slider.Text:SetPoint("LEFT", slider, "RIGHT", 10, 0)

    local updating
    slider:SetScript("OnValueChanged", function(self, value)
        value = math.floor(value / step + 0.5) * step
        self.Text:SetText(fmt(value))
        if not updating then set(value) end
    end)
    self:Refresh(function()
        updating = true
        local v = get()
        slider:SetValue(v)
        slider.Text:SetText(fmt(v))
        updating = false
    end)
    return slider
end

function Layout:Dropdown(label, items, get, set, tip, width)
    width = width or 220
    local holder = CreateFrame("Frame", nil, self.child)
    holder:SetSize(width, 46)
    self:Place(holder, 50)

    local text = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("TOPLEFT", 4, 0)
    text:SetText(label)

    local btn = Settings.Button(holder, "", width, 24)
    btn:SetPoint("TOPLEFT", 0, -18)
    btn.text:ClearAllPoints()
    btn.text:SetPoint("LEFT", 8, 0)
    btn.text:SetPoint("RIGHT", -22, 0)
    btn.text:SetJustifyH("LEFT")
    local arrow = btn:CreateTexture(nil, "ARTWORK")
    arrow:SetSize(14, 14)
    arrow:SetPoint("RIGHT", -6, 0)
    arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    Tooltip(btn, label, tip)

    local function Show()
        local value = get()
        for _, item in ipairs(items) do
            if item.value == value then btn.text:SetText(item.text) return end
        end
        btn.text:SetText("")
    end
    btn:SetScript("OnClick", function(self)
        OpenMenu(self, items, get(), function(value)
            set(value)
            Show()
        end)
    end)
    self:Refresh(Show)
    return btn
end

function Layout:Button(text, onClick, tip, width)
    local btn = Settings.Button(self.child, text, width or 160, 26)
    self:Place(btn, 32)
    btn:SetScript("OnClick", onClick)
    Tooltip(btn, text, tip)
    return btn
end

-- r, g, b, a from get(); set(r, g, b, a). Cancel puts back what the picker opened with
function Layout:Color(label, get, set, tip)
    local holder = CreateFrame("Frame", nil, self.child)
    holder:SetSize(250, 24)
    self:Place(holder, 30)

    local swatch = CreateFrame("Button", nil, holder, "BackdropTemplate")
    swatch:SetSize(20, 20)
    swatch:SetPoint("LEFT", 4, 0)
    swatch:SetBackdrop(PANEL_BACKDROP)
    swatch:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)

    local text = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", swatch, "RIGHT", 8, 0)
    text:SetText(label)

    local function Paint()
        local r, g, b, a = get()
        swatch:SetBackdropColor(r, g, b, a)
    end
    swatch:SetScript("OnClick", function()
        local r0, g0, b0, a0 = get()
        local function Apply(r, g, b, a)
            set(r, g, b, a)
            Paint()
        end
        Settings.PickColor(r0, g0, b0, a0, Apply)
    end)
    Tooltip(swatch, label, tip)
    self:Refresh(Paint)
    return swatch
end

-- the 10.2.5+ picker takes alpha as-is and has GetColorAlpha; the older one used a transparency slider
function Settings.PickColor(r, g, b, a, apply)
    local modern = ColorPickerFrame.GetColorAlpha ~= nil
    local function Alpha()
        if modern then return ColorPickerFrame:GetColorAlpha() end
        return 1 - OpacitySliderFrame:GetValue()
    end
    local function Changed()
        local nr, ng, nb = ColorPickerFrame:GetColorRGB()
        apply(nr, ng, nb, Alpha())
    end
    local function Cancel() apply(r, g, b, a) end

    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r, g = g, b = b,
            hasOpacity = true,
            opacity = modern and a or 1 - a,
            swatchFunc = Changed,
            opacityFunc = Changed,
            cancelFunc = Cancel,
        })
    else
        ColorPickerFrame.hasOpacity = true
        ColorPickerFrame.opacity = 1 - a
        ColorPickerFrame.previousValues = { r, g, b, a }
        ColorPickerFrame.func = Changed
        ColorPickerFrame.opacityFunc = Changed
        ColorPickerFrame.cancelFunc = Cancel
        ColorPickerFrame:SetColorRGB(r, g, b)
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()
    end
end

function Settings.Button(parent, text, width, height)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, height)
    btn:SetBackdrop(BUTTON_BACKDROP)
    btn:SetBackdropColor(0.15, 0.15, 0.15, 0.8)
    btn:SetBackdropBorderColor(0.3, 0.3, 0.3, 0.8)
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(0.3, 0.3, 0.3, 0.3)
    btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    btn.text:SetPoint("CENTER")
    btn.text:SetText(text)
    btn:HookScript("OnEnter", function(self) self:SetBackdropBorderColor(0.6, 0.6, 0.6, 1) end)
    btn:HookScript("OnLeave", function(self) self:SetBackdropBorderColor(0.3, 0.3, 0.3, 0.8) end)
    return btn
end

local function BuildPage(name)
    local page = CreateFrame("Frame", nil, Settings.content)
    page:SetAllPoints()
    page:Hide()
    page.refresh = {}

    local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -4)
    scroll:SetPoint("BOTTOMRIGHT", -26, 4)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(WIDTH + 2 * LEFT, 1)
    scroll:SetScrollChild(child)

    local lay = setmetatable({ child = child, page = page, y = -8 }, Layout)
    builders[name](lay)
    child:SetHeight(-lay.y + 16)

    page:SetScript("OnShow", function(self)
        for _, fn in ipairs(self.refresh) do fn() end
    end)
    pages[name] = page
    return page
end

function Settings:ShowPage(name)
    if not builders[name] then return end
    CloseMenu()
    for _, p in pairs(pages) do p:Hide() end
    current = name
    local page = pages[name] or BuildPage(name)
    page:Show()
    for item, btn in pairs(sidebarButtons) do
        if item.name == current then
            btn:SetBackdropColor(0.2, 0.2, 0.2, 1)
            btn:SetBackdropBorderColor(1, 0.82, 0, 1)
            btn.text:SetTextColor(1, 0.82, 0)
        elseif btn.category then
            btn:SetBackdropColor(0.15, 0.15, 0.15, 0.8)
            btn:SetBackdropBorderColor(0.35, 0.35, 0.35, 0.8)
            btn.text:SetTextColor(0.9, 0.9, 0.9)
        else
            btn:SetBackdropColor(0.12, 0.12, 0.12, 0.7)
            btn:SetBackdropBorderColor(0.25, 0.25, 0.25, 0.6)
            btn.text:SetTextColor(0.7, 0.7, 0.7)
        end
    end
end

local function CreateSidebar(frame)
    local bar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    bar:SetPoint("TOPLEFT", 10, -50)
    bar:SetPoint("BOTTOMLEFT", 10, 10)
    bar:SetWidth(190)
    bar:SetBackdrop(PANEL_BACKDROP)
    bar:SetBackdropColor(0.1, 0.1, 0.1, 0.9)
    bar:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

    local y = -8
    for i, item in ipairs(SIDEBAR) do
        local category = not item.name or item.name == "Overview"
        local height = category and 32 or 26
        local btn = CreateFrame("Button", nil, bar, "BackdropTemplate")
        btn:SetSize(category and 174 or 160, height)
        btn:SetPoint("TOPLEFT", category and 8 or 22, y)
        btn:SetBackdrop(BUTTON_BACKDROP)
        local hl = btn:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(0.3, 0.3, 0.3, 0.3)
        btn.text = btn:CreateFontString(nil, "OVERLAY", category and "GameFontNormal" or "GameFontNormalSmall")
        btn.text:SetPoint("LEFT", 10, 0)
        btn.text:SetText(item.text)
        if category then
            local accent = btn:CreateTexture(nil, "ARTWORK")
            accent:SetSize(3, height - 8)
            accent:SetPoint("LEFT", 3, 0)
            accent:SetColorTexture(1, 0.82, 0, 0.6)
        end
        btn.category = category
        local target = item.name or SIDEBAR[i + 1].name
        btn:SetScript("OnClick", function() Settings:ShowPage(target) end)
        sidebarButtons[item] = btn
        y = y - height - 2
    end
end

function Settings:Create()
    if self.frame then return self.frame end

    local frame = CreateFrame("Frame", "MiniMapReduxSettings", UIParent, "BackdropTemplate")
    frame:SetSize(820, 620)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    frame:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
    frame:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:Hide()
    frame:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then self:StartMoving() end
    end)
    frame:SetScript("OnMouseUp", frame.StopMovingOrSizing)
    frame:SetScript("OnHide", CloseMenu)
    -- escape closes it; a key handler of our own would need input propagation, which is blocked in combat
    tinsert(UISpecialFrames, "MiniMapReduxSettings")

    local gradient = frame:CreateTexture(nil, "BACKGROUND")
    gradient:SetPoint("TOPLEFT", 4, -4)
    gradient:SetPoint("BOTTOMRIGHT", -4, 4)
    gradient:SetGradient("VERTICAL", CreateColor(0.1, 0.1, 0.15, 1), CreateColor(0.05, 0.05, 0.1, 1))

    local titleBg = frame:CreateTexture(nil, "ARTWORK")
    titleBg:SetPoint("TOPLEFT", 4, -4)
    titleBg:SetPoint("TOPRIGHT", -4, -4)
    titleBg:SetHeight(40)
    titleBg:SetColorTexture(0.15, 0.15, 0.15, 0.8)
    local titleLine = frame:CreateTexture(nil, "ARTWORK")
    titleLine:SetPoint("TOPLEFT", titleBg, "BOTTOMLEFT")
    titleLine:SetPoint("TOPRIGHT", titleBg, "BOTTOMRIGHT")
    titleLine:SetHeight(1)
    titleLine:SetColorTexture(0.5, 0.5, 0.5, 0.5)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    title:SetPoint("LEFT", titleBg, "LEFT", 16, 0)
    title:SetText("|cFFFF3333Mini|r|cFFFFFFFFMap|r|cFF33CCFFRedux|r")

    local version = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    version:SetPoint("RIGHT", titleBg, "RIGHT", -34, 0)
    version:SetTextColor(0.6, 0.6, 0.6)
    version:SetText("v" .. (C_AddOns.GetAddOnMetadata(addonName, "Version") or ""))

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", 210, -50)
    content:SetPoint("BOTTOMRIGHT", -10, 10)
    self.content = content

    CreateSidebar(frame)
    self.frame = frame
    self:ShowPage("Overview")
    return frame
end

function Settings:Open(page)
    self:Create():Show()
    if page then self:ShowPage(page) end
end

function Settings:Toggle()
    if self.frame and self.frame:IsShown() then
        self.frame:Hide()
    else
        self:Open()
    end
end

MiniMapRedux.export("Settings", Settings)
