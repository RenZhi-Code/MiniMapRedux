local MiniMapRedux = _G.MiniMapRedux

local _, _, _, toc = GetBuildInfo()
toc = tonumber(toc) or 0
local project = WOW_PROJECT_ID

-- game rules
MiniMapRedux.isRetail = project == WOW_PROJECT_MAINLINE
-- forever is vanilla content on the 12.x engine (16001 toc, but midnight FrameXML)
MiniMapRedux.isForever = project == (WOW_PROJECT_CAMELOT or 18)
-- engine
MiniMapRedux.modernEngine = MiniMapRedux.isForever or (MiniMapRedux.isRetail and toc >= 120000)

local labels = {
    [WOW_PROJECT_MAINLINE or 1] = "Retail",
    [WOW_PROJECT_CLASSIC or 2] = "Classic Era",
    [WOW_PROJECT_BURNING_CRUSADE_CLASSIC or 5] = "TBC Classic",
    [WOW_PROJECT_WRATH_CLASSIC or 11] = "Wrath Classic",
    [WOW_PROJECT_CATACLYSM_CLASSIC or 14] = "Cata Classic",
    [WOW_PROJECT_MISTS_CLASSIC or 19] = "MoP Classic",
    [WOW_PROJECT_CAMELOT or 18] = "WoW Forever",
}
MiniMapRedux.clientLabel = labels[project] or ("toc " .. toc)
