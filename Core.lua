-- Zmap core: saved settings, the event hub every module listens on, slash commands and small helpers.
local ADDON, ns = ...
local L = ns.L

ns.ADDON = ADDON
ns.WORLD = 947   -- Azeroth's map: the whole stitched map lives in its 0..1 coordinates
ns.PREFIX = "|cff4fc3f7Zmap|r: "
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

function ns.Print(msg)
    print(ns.PREFIX .. msg)
end

-- An error in one module is reported (BugSack, the error frame) without stopping the others.
-- the last errors caught, for /zmap diag
ns.errors = {}
local function Note(err)
    table.insert(ns.errors, tostring(err))
    if #ns.errors > 10 then table.remove(ns.errors, 1) end
end

function ns.Safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        Note(err)
        geterrorhandler()(err)
    end
    return ok, err
end

-- For what runs every frame (OnUpdate): each distinct error is reported once, not sixty times a second.
local reported = {}
function ns.Guard(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok and not reported[err] then
            reported[err] = true
            Note(err)
            geterrorhandler()(err)
        end
    end
end

--------------------------------------------------------------------------------------------------------------
-- Events: game events and Zmap's own (ZMAP_*), dispatched to every listener
--------------------------------------------------------------------------------------------------------------

local hub = CreateFrame("Frame")
local listeners = {}

-- unit: only that unit's (UNIT_HEALTH comes many times a second in a raid; one unit for an event)
function ns.On(event, fn, unit)
    local list = listeners[event]
    if not list then
        list = {}
        listeners[event] = list
        if unit then
            hub:RegisterUnitEvent(event, unit)
        elseif not event:find("^ZMAP_") then
            pcall(hub.RegisterEvent, hub, event)   -- (an event this client lacks is simply never heard)
        end
    end
    list[#list + 1] = fn
end

function ns.Fire(event, ...)
    local list = listeners[event]
    if not list then return end
    for i = 1, #list do ns.Safe(list[i], ...) end
end

hub:SetScript("OnEvent", function(_, event, ...) ns.Fire(event, ...) end)

-- Runs fn once, `delay` seconds after the last call (bursts of events become one refresh).
function ns.Debounce(delay, fn)
    local pending = false
    return function()
        if pending then return end
        pending = true
        C_Timer.After(delay, function()
            pending = false
            ns.Safe(fn)
        end)
    end
end

--------------------------------------------------------------------------------------------------------------
-- Saved settings
--------------------------------------------------------------------------------------------------------------

-- each character's own choice, as what fits depends on who it is; until it makes one:
local function Of(faction) return function() return UnitFactionGroup("player") == faction end end
local PERSONAL = {
    alliance = Of("Alliance"), horde = Of("Horde"),             -- whose boats, zeppelins... the map shows
    neutral = function() return true end,
    otherFlights = function() return false end,                 -- the other faction's flight masters
    druidFlights = function() return select(2, UnitClass("player")) == "DRUID" end,
    racePortal = function() return select(3, UnitRace("player")) == ns.HIGH_ORDER end,
}
ns.HIGH_ORDER = 95   -- (the High Order Skyborne's race ID)

ns.DEFAULTS = {
    replaceMap = true,        -- M opens Zmap instead of Blizzard's map
    replaceQuestLog = true,   -- L opens Zmap's quest log instead of Blizzard's map
    openOn = "player",        -- "player": on your zone; "last": where you left it
    unexplored = "dim",       -- areas you have not explored: "show", "dim", "hide" or "mark" (highlighted)
    hideUnexploredIcons = false,   -- the data's icons (givers, townsfolk, flights...) hidden where you have not been
    minimap = true,           -- the minimap's terrain when zoomed in close
    iconScale = 1,
    questScale = 1,           -- size of the quest log on the map (text, icons and buttons)
    questSide = "right",      -- the quest log on the map's "right" or "left" side
    questAlpha = 0.9,         -- its background
    autoTrack = false,        -- quests you take are tracked
    autoUntrack = false,      -- quests ready to turn in are no longer tracked
    questTooltips = true,     -- an NPC's tooltip says what it is for your quests
    questPlates = true,       -- a mark over the nameplates of the NPCs your quests need
    minimapQuests = true,     -- quest givers and your quests' objectives on the minimap
    fadeMoving = true,        -- the window fades while you move
    fadeAlpha = 0.55,
    -- layers
    gamePin = true,           -- Blizzard's own map pin (pins: Zmap's)
    labels = true, levels = true, flights = true, dungeons = true,
    boats = true, zeppelins = true, airships = true, tram = true, portals = true,
    quests = true, group = true, guild = true, pins = true, herbs = false, ore = false, fishPools = true, handynotes = true, townsfolk = true, rares = true,
    available = true, trivial = false, repeatable = false, trackedOnly = false, gameAreas = false, gameTracks = "off", dataMarks = "areas", dataGaps = false, minimapPins = true, harmonize = false, folkMine = true, rareAlert = true, caves = true,
    -- sharing (only with Zmap users of your guild or group)
    shareGuild = true,        -- your position on their map
    shareFinds = true,        -- herbs, ore and townsfolk you find
    -- navigation
    arrow = true,             -- the arrow on screen towards the waypoint
    corpseArrow = true,       -- when you die, the arrow points to your corpse
    flightTimer = true,       -- a timer while you fly
}

function ns.Opt(key)
    if PERSONAL[key] then
        local chosen = ns.char and ns.char.travel and ns.char.travel[key]
        if chosen ~= nil then return chosen end
        return PERSONAL[key]()
    end
    local v = ns.db and ns.db.opt[key]
    if v == nil then return ns.DEFAULTS[key] end
    return v
end

function ns.SetOpt(key, value)
    if PERSONAL[key] then
        ns.char.travel = ns.char.travel or {}
        ns.char.travel[key] = value
    else
        ns.db.opt[key] = value
    end
    ns.Fire("ZMAP_OPTION", key, value)
end

ns.On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    ZmapDB = type(ZmapDB) == "table" and ZmapDB or {}
    ZmapCharDB = type(ZmapCharDB) == "table" and ZmapCharDB or {}
    local db = ZmapDB
    db.opt = db.opt or {}              -- what you set yourself, where it differs from the defaults (ns.Opt)
    for key, value in pairs(db.opt) do
        if value == ns.DEFAULTS[key] then db.opt[key] = nil end   -- (up to 1.7.13 every default was stored too)
    end
    db.pins = db.pins or {}            -- [id] = { m = uiMapID, x, y, name, note, color, t }
    db.nodes = db.nodes or {}          -- [uiMapID] = { { x, y, kind, name, n (times seen), t, by } }
    db.folk = db.folk or {}            -- [key] = { m, x, y, kind, name, sub, t, by }
    db.flights = db.flights or {}      -- ["from-to"] = seconds, measured
    db.window = db.window or {}
    if db.opt.transports == false then   -- (one switch for all of them, up to 1.7.13)
        for _, key in ipairs({ "boats", "zeppelins", "airships", "tram", "portals" }) do db.opt[key] = false end
    end
    db.opt.transports = nil
    ns.db = db
    ns.char = ZmapCharDB
    ns.Fire("ZMAP_DB")
end)

-- Questie shows quests on the minimap, on the nameplates and in the NPCs' tooltips too: with it installed, Zmap's
-- own are turned off the first time (each one you never set yourself), and it says so; Options turns them back on.
-- (Up to 1.7.13 none ever was: the stored defaults passed for your own settings. Hence the new flag.)
local QUESTIE_SHOWS = { "minimapQuests", "questPlates", "questTooltips" }
local function QuestieOverlap()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Questie")
    if not loaded or ns.db.questieOverlap then return end
    ns.db.questieOverlap, ns.db.questieSeen = true, nil
    local changed = false
    for _, key in ipairs(QUESTIE_SHOWS) do
        if ns.db.opt[key] == nil then
            ns.SetOpt(key, false)
            changed = true
        end
    end
    if changed then ns.Print(L.QUESTIE_OVERLAP) end
end

ns.On("PLAYER_LOGIN", function()
    if not ns.db.welcomed then
        ns.db.welcomed = true
        ns.Print(L.WELCOME)
    end
    QuestieOverlap()
end)

--------------------------------------------------------------------------------------------------------------
-- Text helpers
--------------------------------------------------------------------------------------------------------------

-- "Páramos de Poniente" -> "paramos de poniente": what the search compares
local ACCENTS = {
    ["á"] = "a", ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["ã"] = "a", ["é"] = "e", ["è"] = "e", ["ê"] = "e",
    ["ë"] = "e", ["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i", ["ó"] = "o", ["ò"] = "o", ["ô"] = "o",
    ["ö"] = "o", ["õ"] = "o", ["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ñ"] = "n", ["ç"] = "c",
    ["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ñ"] = "n", ["Ü"] = "u",
}
function ns.Fold(text)
    return (text:gsub("[\195][\128-\191]", ACCENTS):lower())
end

-- The client's language among the data's (enUS, esES, esMX): the index into the data's name lists.
local LOCALE_INDEX = { esES = 2, esMX = 3, deDE = 4, frFR = 5, ptBR = 6, itIT = 7, ruRU = 8, koKR = 9, zhCN = 10, zhTW = 11 }
function ns.Name(names)
    if not names then return "?" end
    return names[LOCALE_INDEX[GetLocale()] or 1] or names[1]
end

function ns.Coords(x, y)
    return ("%.1f, %.1f"):format(x * 100, y * 100)
end

-- Zmap's buttons: dark, a thin gold edge, gold text; brighter under the mouse, dimmed when off. tooltip: shown
-- under the mouse
local EDGE, EDGE_HOVER = { 0.62, 0.55, 0.38 }, { 1, 0.82, 0.25 }
local function Hover(b, on)
    local c = on and b:IsEnabled() and EDGE_HOVER or EDGE
    b:SetBackdropBorderColor(c[1], c[2], c[3], on and 1 or 0.75)
    b:SetBackdropColor(on and 0.17 or 0.09, on and 0.14 or 0.08, on and 0.09 or 0.07, 0.95)
end
function ns.Button(parent, text, width, onClick, tooltip)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, 22)
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("CENTER")
    b:SetFontString(fs)
    b:SetNormalFontObject("GameFontNormalSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
    b:SetDisabledFontObject("GameFontDisableSmall")
    b:SetPushedTextOffset(1, -1)
    b:SetText(text)
    if onClick then b:SetScript("OnClick", onClick) end
    b:SetScript("OnEnter", function(self)
        Hover(self, true)
        if tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(tooltip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        Hover(self, false)
        if tooltip then GameTooltip:Hide() end
    end)
    Hover(b, false)
    return b
end

function ns.Duration(seconds)
    seconds = math.floor(seconds + 0.5)
    local floor = math.floor
    if seconds >= 3600 then
        return ("%d:%02d:%02d"):format(floor(seconds / 3600), floor(seconds % 3600 / 60), seconds % 60)
    end
    return ("%d:%02d"):format(floor(seconds / 60), seconds % 60)
end

function ns.ClassColor(classFile)
    local c = classFile and C_ClassColor and C_ClassColor.GetClassColor(classFile)
    if c then return c.r, c.g, c.b end
    return 0.8, 0.8, 0.8
end

-- Is a name yours (an addon message's sender, a guild roster entry)? Names come as "Name-Realm", or "Name" for
-- your own realm; on WoW Forever the surname stands where the realm does ("Name-Surname"), in UnitFullName too,
-- so the name is compared whole: someone else with your first name and another surname is not you.
function ns.IsMe(who)
    if type(who) ~= "string" or (issecretvalue and issecretvalue(who)) then return false end
    local name, realm = (UnitFullName or UnitName)("player")
    if not name then return false end
    local first, rest = who:gsub(" ", "-"):match("^([^-]+)-(.+)$")
    if not first then return who == name end
    return first == name and (realm == nil or realm == "" or rest == (realm:gsub(" ", "")))
end

--------------------------------------------------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------------------------------------------------

local commands = {}
ns.commands = commands

SLASH_ZMAP1 = "/zmap"
SlashCmdList.ZMAP = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = ns.Fold(cmd or "")
    local fn = commands[cmd]
    if fn then
        fn(rest)
    elseif cmd == "" then
        ns.Map.Toggle()
    else
        ns.Print(L.HELP)
    end
end

commands.help = function() ns.Print(L.HELP) end
commands.ayuda = commands.help

-- the addon compartment (the minimap's addons button)
function Zmap_OnCompartmentClick(_, button)
    if button == "RightButton" then
        ns.OpenOptions()
    else
        ns.Map.Toggle()
    end
end
