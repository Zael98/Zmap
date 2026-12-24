-- M opens Zmap; the options panel and the layers menu; your corpse; quests; dungeons; boats; zone levels.
START()
OUT("binding: M -> " .. tostring(STATE.bindings.M))
ZNS.SetOpt("replaceMap", false)
OUT("binding off: " .. (STATE.bindings.M or "none"))
STATE.combat = true
ZNS.SetOpt("replaceMap", true)
local during = STATE.bindings.M
STATE.combat = false
EVENT("PLAYER_REGEN_ENABLED")
ZNS.Map.Open()
STATE.combat = true
ZNS.Map.OpenBlizzard()
OUT(("blizzard map in combat: blocked %s, zmap shown %s, told %s"):format(tostring(STATE.blocked), tostring(ZmapFrame:IsShown()), tostring(LAST_PRINT():find(ERR_NOT_IN_COMBAT, 1, true) ~= nil)))
STATE.combat = false
ZNS.Map.OpenBlizzard()
OUT(("blizzard map: shown %s, toggled %s, zmap shown %s"):format(tostring(STATE.blizzardMap), tostring(STATE.toggledWorldMap), tostring(ZmapFrame:IsShown())))
STATE.blizzardMap = nil
OUT("binding in combat: " .. (during and "applied" or "deferred") .. ", then " .. tostring(STATE.bindings.M and "M"))

local checks, replace = 0, nil
for _, w in ipairs(ALL_WIDGETS) do
    if w.Text and w.scripts.OnClick and w.kind == "CheckButton" then
        checks = checks + 1
        if w.Text.text == ZNS.L.OPT_REPLACE then replace = w end
    end
end
ZNS.OpenOptions()
local panel = replace and replace.parent
while panel and not panel.scripts.OnShow do panel = panel.parent end   -- (the boxes sit in its scroll frame)
if panel and panel.scripts.OnShow then panel.scripts.OnShow(panel) end
OUT(("options panel: checks %d, replace checked %s"):format(checks, tostring(replace and replace.checked)))
-- longer than the game's settings window: it scrolls, and what follows the layers' grid starts below its last row
local content = replace and replace.parent
local deepest, last = 0, nil
for _, w in ipairs(ALL_WIDGETS) do
    if w.kind == "CheckButton" and w.shown and w.parent == content and w.points.TOPLEFT then
        deepest = math.max(deepest, -w.points.TOPLEFT.y + 26)
    end
    if w.kind == "CheckButton" and w.Text and w.Text.text == ZNS.L.OPT_FLIGHT_TIMER then last = w end
end
local after = last and last.parent
local start = after and after.points.TOPLEFT and -after.points.TOPLEFT.y or 0
local bottom = start - (last and last.points.TOPLEFT.y or 0) + 26
OUT(("options layout: scrolls %s, after the grid %s, all inside %s"):format(
    tostring(content ~= nil and content.parent ~= nil and content.parent.kind == "ScrollFrame"),
    tostring(start >= deepest), tostring(content ~= nil and content.h ~= nil and content.h >= bottom)))

STATE.player.wx, STATE.player.wy = -9460, 62
OPEN()
local side = ZmapFrame.layersPanel
OUT(("layers panel: open %s, %s"):format(tostring(side:IsShown()), ZNS.LayerTexts()))
ZmapFrame.layersButton.scripts.OnClick(ZmapFrame.layersButton)   -- (the tab is hidden while open: nothing)
local function Row(text)
    for _, b in ipairs(side.rows) do if b.text:GetText() == text then return b end end
end
local flightsRow = Row(ZNS.L.OPT_FLIGHTS)
flightsRow.scripts.OnClick(flightsRow)
FRAMES(2)
OUT(("row off: alpha %.2f"):format(flightsRow.icon:GetAlpha()))
OUT("layer off: flights hidden " .. tostring(not PROVIDER("flights").frame:IsVisible()))
ZNS.SetOpt("flights", true)
-- the panel's switch for the data's icons where you have not been: shown under the unexplored areas, off, a click on
local icons = ZmapFrame.layersPanel.unexploredIcons
local before = ZNS.Opt("hideUnexploredIcons")
icons.scripts.OnClick(icons)
OUT(("unexplored icons row: shown %s, %s, off %s, on after click %s"):format(tostring(icons:IsShown()), icons.text:GetText(),
    tostring(before == false), tostring(ZNS.Opt("hideUnexploredIcons"))))
ZNS.SetOpt("hideUnexploredIcons", false)

STATE.ghost = true
STATE.corpse = { map = 1415, x = 0.4, y = 0.6 }
EVENT("PLAYER_ALIVE")
local t = ZNS.Arrow.Target()
OUT("corpse: arrow to corpse " .. tostring(t ~= nil and t.corpse == true))
STATE.ghost, STATE.corpse = false, nil
EVENT("PLAYER_UNGHOST")
OUT("alive: arrow cleared " .. tostring(ZNS.Arrow.Target() == nil))
-- dead, then released before the game knows where the corpse is: Zmap keeps asking, and marks it once it knows
STATE.dead = true
EVENT("PLAYER_DEAD")
ADVANCE(5)   -- (a few seconds before you release)
STATE.dead, STATE.ghost = false, true
EVENT("PLAYER_ALIVE")
local atRelease = ZNS.Arrow.Target()
STATE.corpse = { map = 1415, x = 0.4, y = 0.6 }
ADVANCE(1.1)
FRAMES(2)
local later = ZNS.Arrow.Target()
local grave = PINS("corpse")[1]
local tombstone = grave ~= nil and grave.icon.file == "Interface\\Minimap\\POIIcons" and grave.icon.tc[1] == 0.56640625
OUT(("corpse known later: at release %s; a second after: arrow %s, on the map %d, tombstone %s"):format(
    tostring(atRelease ~= nil), tostring(later ~= nil and later.corpse == true), #PINS("corpse"), tostring(tombstone)))
STATE.ghost, STATE.corpse = false, nil
EVENT("PLAYER_UNGHOST")
FRAMES(2)
local cleared, mapClear = ZNS.Arrow.Target() == nil, #PINS("corpse") == 0
-- (alive, it no longer asks: a corpse the game would now report, with no event, is not looked for)
STATE.ghost, STATE.corpse = true, { map = 1415, x = 0.4, y = 0.6 }
ADVANCE(3)
local asked = ZNS.Arrow.Target() ~= nil
STATE.ghost, STATE.corpse = false, nil
OUT(("alive again: arrow cleared %s, map clear %s, stopped asking %s"):format(tostring(cleared), tostring(mapClear),
    tostring(not asked)))

local l, r, tt, b = ZNS.Geo.Rect(1429)
ZNS.Map.SetView((l + r) / 2 * ZNS.Geo.W, (tt + b) / 2 * ZNS.Geo.H, 4)
FRAMES(3)
local q = PINS("quests")
local turnin = false
for _, p in ipairs(q) do if p.icon.atlas == "QuestTurnin" then turnin = true end end
OUT(("quests: %d pins, turn-in %s"):format(#q, tostring(turnin)))
for _, p in ipairs(q) do if p.questID == 101 then p.scripts.OnClick(p, "LeftButton") end end
OUT(("quest click: zmap %s, blizzard %s"):format(tostring(select(3, ZNS.QuestPanel.Lines())), tostring(STATE.openedQuest)))

OPEN()
ZNS.Map.SetView(501, 334, 2)
FRAMES(3)
local d = PINS("dungeons")
local forever, dm = false, nil
for _, p in ipairs(d) do
    if p.entry.name == "Excavation Site: Wetlands" then forever = p.entry.level == 26 end
    if p.entry.name == "Minas de la Muerte" or p.entry.name == "Deadmines" then dm = HOVER(p) end
end
OUT(("dungeons: %d entrances, forever one %s, level text %s"):format(#d, tostring(forever), tostring(dm)))
local lines, docks = 0, #PINS("transports")
for _, w in ipairs(ALL_WIDGETS) do if w.parent == PROVIDER("sailings").frame and w.shown then lines = lines + 1 end end   -- (dots)
OUT(("transports: lines %d, docks %d"):format(lines, docks))
local lo, hi = ZNS.ZoneLevels(2548)
OUT(("levels: Riverglades %s-%s"):format(tostring(lo), tostring(hi)))
local welcomes = 0
for _, p in ipairs(STATE.printed) do if p:find(ZNS.L.WELCOME, 1, true) then welcomes = welcomes + 1 end end
EVENT("PLAYER_LOGIN")
local again = 0
for _, p in ipairs(STATE.printed) do if p:find(ZNS.L.WELCOME, 1, true) then again = again + 1 end end
OUT("welcome once: " .. tostring(welcomes == 1 and again == 1))
-- Questie installed: Zmap's quest marks on the minimap, nameplates and tooltips go off once (not one you set
-- yourself), with a line saying so; a later login changes nothing
local loaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "Questie" end
ZNS.db.questieSeen, ZNS.db.opt.minimapQuests, ZNS.db.opt.questPlates = nil, nil, nil
ZNS.db.opt.questTooltips = true   -- (set by you: kept)
local printed = #STATE.printed
EVENT("PLAYER_LOGIN")
local said = 0
for k = printed + 1, #STATE.printed do if STATE.printed[k]:find(ZNS.L.QUESTIE_OVERLAP, 1, true) then said = said + 1 end end
local minimapOff = ZNS.Opt("minimapQuests")
ZNS.SetOpt("minimapQuests", true)
EVENT("PLAYER_LOGIN")
OUT(("questie: minimap %s, plates %s, tooltips kept %s, said %d, later login keeps your choice %s"):format(
    tostring(minimapOff), tostring(ZNS.db.opt.questPlates), tostring(ZNS.Opt("questTooltips")),
    said, tostring(ZNS.Opt("minimapQuests"))))
-- the same with what 1.7.13 left saved, every default stored as if you had set it: they go off at the first login,
-- and what you did set stays
ZmapDB = { welcomed = true, questieSeen = true, opt = {} }
for key, value in pairs(ZNS.DEFAULTS) do ZmapDB.opt[key] = value end
ZmapDB.opt.trivial = true
EVENT("ADDON_LOADED", "Zmap")
EVENT("PLAYER_LOGIN")
OUT(("questie after 1.7.13: minimap %s, plates %s, tooltips %s; low-level quests still %s, labels still %s"):format(
    tostring(ZNS.Opt("minimapQuests")), tostring(ZNS.Opt("questPlates")), tostring(ZNS.Opt("questTooltips")),
    tostring(ZNS.Opt("trivial")), tostring(ZNS.Opt("labels"))))
C_AddOns.IsAddOnLoaded = loaded
OUT("errors " .. #STATE.errors)
