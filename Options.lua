-- Settings: the map's layers, and the panel with every option (Esc > Options > AddOns > Zmap, or /zmap opciones). The
-- layers panel on the map is LayersPanel.lua.
local _, ns = ...
local L = ns.L

-- What the map shows, by group: { option, its text, icon (texture, or atlas = true), and maybe:
--   tip = what it does, under the mouse; color = its icon's; addon, needs = only with that addon, that profession;
--   choices = what each click steps through (none: on and off), named names .. choice;
--   under = belongs to the row above it, offered while it changes something: while under() says so;
--   types, nodes, content = unfolds into the townsfolk's types, that profession's kinds of herb or ore, the raids and
--   events that are not open yet (which has no option of its own) }
local I = "Interface\\Icons\\"
local LAYERS = {}
ns.LAYERS = LAYERS
local function Group(name, layers)
    for _, layer in ipairs(layers) do
        layer.group = name
        LAYERS[#LAYERS + 1] = layer
    end
end

Group("LAYER_GROUP_MAP", {
    { "labels", "OPT_LABELS", I .. "INV_Misc_Note_01" },
    { "levels", "OPT_LEVELS", I .. "INV_Misc_Bone_Skull_01" },
    { "dungeons", "OPT_DUNGEONS", "Dungeon", atlas = true },
    { "minimap", "OPT_MINIMAP", I .. "INV_Misc_Spyglass_02" },
    { "caves", "OPT_CAVES", I .. "Trade_Mining" },
    { "harmonize", "OPT_HARMONIZE", I .. "INV_Misc_Map_01" },
})
-- (only in Hardcore: Hardcore.lua)
Group("LAYER_GROUP_HARDCORE", {
    { "hcDanger", "OPT_HC_DANGER", "Interface\\TargetingFrame\\UI-TargetingFrame-Skull", hardcore = true, tip = "OPT_HC_DANGER_TIP" },
    { "hcAlert", "OPT_HC_ALERT", I .. "Ability_Warrior_BattleShout", hardcore = true, tip = "OPT_HC_ALERT_TIP" },
    { "hcMinimap", "OPT_HC_MINIMAP", I .. "INV_Misc_Spyglass_02", hardcore = true, tip = "OPT_HC_MINIMAP_TIP" },
})
Group("LAYER_GROUP_PINS", {
    { "gamePin", "OPT_GAME_PIN", "Waypoint-MapPin-Untracked", atlas = true, tip = "OPT_GAME_PIN_TIP" },
    { "pins", "OPT_PINS", "Waypoint-MapPin-Untracked", atlas = true, tip = "OPT_PINS_TIP" },
    { "minimapPins", "OPT_MINIMAP_PINS", I .. "INV_Letter_15" },
    { "handynotes", "OPT_HANDYNOTES", I .. "INV_Misc_Note_02", addon = "HandyNotes" },
})
local function FlightsOn() return ns.Opt("flights") end
Group("LAYER_GROUP_FLIGHTS", {
    { "flights", "OPT_FLIGHTS", "TaxiNode_Neutral", atlas = true, tip = "OPT_FLIGHTS_TIP" },
    { "druidFlights", "OPT_DRUID_FLIGHTS", I .. "Spell_Arcane_TeleportMoonglade", under = FlightsOn, tip = "OPT_DRUID_FLIGHTS_TIP" },
    { "otherFlights", "OPT_OTHER_FLIGHTS", "TaxiNode_Undiscovered", atlas = true, under = FlightsOn, tip = "OPT_OTHER_FLIGHTS_TIP" },
})
Group("LAYER_GROUP_TRANSPORT", {
    { "boats", "OPT_BOATS", I .. "INV_AllianceShipMount" },
    { "zeppelins", "OPT_ZEPPELINS", I .. "INV_HordeZeppelinMount" },
    { "airships", "OPT_AIRSHIPS", I .. "INV_AllianceShipMount" },
    { "tram", "OPT_TRAM", I .. "Trade_Engineering" },
    { "portals", "OPT_PORTALS", I .. "Spell_Arcane_PortalDarnassus" },
    { "racePortal", "OPT_RACE_PORTAL", I .. "Spell_Arcane_PortalStormWind", tip = "OPT_RACE_PORTAL_TIP",
        under = function() return ns.Opt("portals") and ns.Opt("alliance") end },
})
Group("LAYER_GROUP_SIDES", {
    { "alliance", "OPT_ALLIANCE", I .. "INV_BannerPVP_02", tip = "OPT_SIDES_TIP" },
    { "horde", "OPT_HORDE", I .. "INV_BannerPVP_01", tip = "OPT_SIDES_TIP" },
    { "neutral", "OPT_NEUTRAL", I .. "INV_Misc_Coin_02", tip = "OPT_SIDES_TIP" },
})
Group("LAYER_GROUP_QUESTS", {
    { "available", "OPT_AVAILABLE", "QuestNormal", atlas = true },
    { "trivial", "OPT_TRIVIAL", "TrivialQuests", atlas = true },
    { "questContent", "OPT_INACTIVE", I .. "INV_Misc_PocketWatch_01", content = true, tip = "OPT_INACTIVE_TIP" },
    { "repeatable", "OPT_REPEATABLE", "QuestDaily", atlas = true },
})
-- (the quests you carry: their names say whose the marks are, the game's own or Zmap's data's; each works by itself)
Group("LAYER_GROUP_TRACKING", {
    { "quests", "OPT_GAME_MARKS", "QuestTurnin", atlas = true, tip = "OPT_GAME_MARKS_TIP" },
    { "gameAreas", "OPT_GAME_AREAS", "Interface\\WorldMap\\UI-QuestBlob-Inside", tip = "OPT_GAME_AREAS_TIP" },
    { "gameTracks", "OPT_GAME_TRACKS", "UI-QuestPoi-QuestNumber-SuperTracked", atlas = true, tip = "OPT_GAME_TRACKS_TIP",
        choices = { "off", "click", "nearest", "zone" }, names = "GAME_TRACKS_" },
    { "dataMarks", "OPT_DATA_MARKS", "WhiteCircle-RaidBlips", atlas = true, color = { 0.5, 1, 0.4 }, tip = "OPT_DATA_MARKS_TIP",
        choices = { "areas", "dots", "off" }, names = "DATA_MARKS_" },
    { "dataGaps", "OPT_DATA_GAPS", "Quest-In-Progress-Icon-yellow", atlas = true, tip = "OPT_DATA_GAPS_TIP",
        under = function() return ns.Opt("quests") and ns.Opt("dataMarks") ~= "off" end },
    { "trackedOnly", "OPT_TRACKED_ONLY", "Waypoint-MapPin-Tracked", atlas = true, tip = "OPT_TRACKED_ONLY_TIP" },
})
Group("LAYER_GROUP_PEOPLE", {
    { "townsfolk", "OPT_TOWNSFOLK", I .. "INV_Misc_Coin_01", types = true },
    { "rares", "OPT_RARES", "VignetteKill", atlas = true },
    { "rareAlert", "OPT_RARE_ALERT", "VignetteKillElite", atlas = true },
    { "group", "OPT_GROUP", I .. "INV_Misc_GroupNeedMore" },
    { "guild", "OPT_GUILD", I .. "INV_Misc_Tournaments_Banner_Human" },
})
local function PlantsOn() return ns.Opt("plants") end
Group("LAYER_GROUP_GATHER", {
    { "herbs", "OPT_HERBS", I .. "INV_Misc_Herb_01", needs = "herb", nodes = "herb" },
    { "ore", "OPT_ORE", I .. "INV_Ore_Copper_01", needs = "ore", nodes = "ore" },
    { "fishPools", "OPT_FISH_POOLS", I .. "Trade_Fishing", needs = "fish" },
    { "plants", "OPT_PLANTS", ns.ItemIcon(ns.PLANT_SALVE, "herb"), tip = "OPT_PLANTS_TIP" },
    { "songflowers", "OPT_SONGFLOWERS", I .. "Spell_Holy_MindVision", under = PlantsOn },
    { "nightDragons", "OPT_NIGHT_DRAGONS", ns.ItemIcon(11952, "herb"), under = PlantsOn },
    { "whipperRoots", "OPT_WHIPPER_ROOTS", ns.ItemIcon(11951, "herb"), under = PlantsOn },
    { "windblossoms", "OPT_WINDBLOSSOMS", ns.ItemIcon(11950, "herb"), under = PlantsOn },
})
local UNEXPLORED = { "show", "dim", "hide", "mark" }
ns.UNEXPLORED = UNEXPLORED

-- herbs and ore are only offered to whom has Herbalism or Mining (and HandyNotes' layer to whom has HandyNotes)
local function Offered(layer)
    if layer.hardcore then return ns.Hardcore.Active() end
    if layer.addon then return ns.HasAddon(layer.addon) end
    if layer.content then return #ns.QUEST_CONTENT > 0 end
    return not layer.needs or ns.GatherSkill(layer.needs) ~= nil
end
ns.LayerOffered = Offered

--------------------------------------------------------------------------------------------------------------
-- The panel
--------------------------------------------------------------------------------------------------------------

local panel, category
local refreshers = {}

local function Header(parent, text, x, y)
    local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    return fs
end

local function Check(parent, key, label, x, y, tip)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", x, y)
    cb:SetSize(26, 26)
    cb.Text:SetText(label)
    cb.Text:SetFontObject("GameFontHighlight")
    cb:SetScript("OnClick", function(self) ns.SetOpt(key, self:GetChecked() and true or false) end)
    if tip then ns.Explain(cb, label, tip) end
    refreshers[#refreshers + 1] = function() cb:SetChecked(ns.Opt(key)) end
    return cb
end

-- a button that steps through choices: "Unexplored areas: Dimmed" (names: [choice] = its text)
local function Cycle(parent, key, label, choices, names, x, y)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(300, 22)
    b:SetPoint("TOPLEFT", x, y)
    local function Show()
        local name = names[ns.Opt(key)]
        b:SetText(name and label .. ": " .. name or label)
    end
    b:SetScript("OnClick", function()
        ns.SetOpt(key, ns.NextOf(choices, ns.Opt(key)))
        Show()
    end)
    refreshers[#refreshers + 1] = Show
    return b
end

-- a value with - and + : "Icon size 100%"
local function Stepper(parent, key, label, lo, hi, step, x, y)
    local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x + 56, y - 4)
    local function Show() fs:SetText(("%s: %d%%"):format(label, math.floor(ns.Opt(key) * 100 + 0.5))) end
    local function Button(text, change, at)
        local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        b:SetSize(24, 22)
        b:SetPoint("TOPLEFT", at, y)
        b:SetText(text)
        b:SetScript("OnClick", function()
            local v = ns.Opt(key) + change
            ns.SetOpt(key, math.max(lo, math.min(hi, math.floor(v / step + 0.5) * step)))
            Show()
        end)
    end
    Button("-", -step, x)
    Button("+", step, x + 26)
    refreshers[#refreshers + 1] = Show
end

local function Build()
    panel = CreateFrame("Frame")
    panel:Hide()
    -- the options scroll inside the game's settings window: they are longer than it
    local scroll = CreateFrame("ScrollFrame", nil, panel, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -4)
    scroll:SetPoint("BOTTOMRIGHT", -28, 4)   -- (its bar goes on its right)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(600, 700)
    scroll:SetScrollChild(content)
    scroll:HookScript("OnSizeChanged", function(_, width) if width and width > 0 then content:SetWidth(width) end end)

    local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("|cff4fc3f7Z|rmap  |cff888888" .. (C_AddOns and C_AddOns.GetAddOnMetadata("Zmap", "Version") or "") .. "|r")
    local hint = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    hint:SetPoint("RIGHT", -16, 0)
    hint:SetJustifyH("LEFT")
    hint:SetText(L.OPTIONS_HINT)

    local y = -70
    Header(content, L.OPT_SECTION_MAP, 16, y)
    Check(content, "replaceMap", L.OPT_REPLACE, 16, y - 20, L.OPT_REPLACE_TIP)
    Check(content, "replaceQuestLog", L.OPT_REPLACE_LOG, 16, y - 46, L.OPT_REPLACE_LOG_TIP)
    Check(content, "fadeMoving", L.OPT_FADE, 16, y - 72, L.OPT_FADE_TIP)
    Cycle(content, "openOn", L.OPT_OPEN_ON, { "player", "last" }, { player = L.OPEN_PLAYER, last = L.OPEN_LAST }, 20, y - 104)
    Cycle(content, "unexplored", L.OPT_UNEXPLORED, UNEXPLORED,
        { show = L.UNEXPLORED_show, dim = L.UNEXPLORED_dim, hide = L.UNEXPLORED_hide, mark = L.UNEXPLORED_mark }, 20, y - 130)
    Check(content, "hideUnexploredIcons", L.OPT_UNEXPLORED_ICONS, 16, y - 154, L.OPT_UNEXPLORED_ICONS_TIP)
    Stepper(content, "iconScale", L.OPT_ICON_SIZE, 0.6, 2, 0.1, 20, y - 184)
    Stepper(content, "fadeAlpha", L.OPT_FADE_ALPHA, 0.2, 1, 0.05, 20, y - 210)
    Stepper(content, "questScale", L.OPT_QUEST_SIZE, 0.8, 2, 0.1, 20, y - 236)

    local GRID = 358   -- where the layers' grid starts (below its header)
    Header(content, L.OPT_SECTION_LAYERS, 16, -(GRID - 20))
    local layerChecks = {}
    for i, layer in ipairs(LAYERS) do
        if layer.choices then
            local names = {}
            for _, choice in ipairs(layer.choices) do names[choice] = L[layer.names .. choice] end
            layerChecks[i] = Cycle(content, layer[1], L[layer[2]], layer.choices, names, 0, 0)
            layerChecks[i]:SetSize(190, 22)   -- (a column of the grid)
        else
            layerChecks[i] = Check(content, layer[1], L[layer[2]], 0, 0, layer.tip and L[layer.tip])
        end
    end

    -- what comes after the grid, moved down as far as it reaches
    local after = CreateFrame("Frame", nil, content)
    after:SetSize(1, 1)
    Header(after, L.OPT_SECTION_SHARE, 16, 0)
    Check(after, "shareGuild", L.OPT_SHARE_GUILD, 16, -20, L.OPT_SHARE_GUILD_TIP)
    Check(after, "shareFinds", L.OPT_SHARE_FINDS, 16, -46, L.OPT_SHARE_FINDS_TIP)
    Header(after, L.OPT_SECTION_NAV, 16, -90)
    Check(after, "arrow", L.OPT_ARROW, 16, -110, L.OPT_ARROW_TIP)
    Check(after, "corpseArrow", L.OPT_CORPSE, 16, -136)
    Check(after, "flightTimer", L.OPT_FLIGHT_TIMER, 16, -162)
    Header(after, L.OPT_SECTION_QUESTLOG, 16, -206)
    Check(after, "autoTrack", L.OPT_AUTO_TRACK, 16, -226)
    Check(after, "autoUntrack", L.OPT_AUTO_UNTRACK, 16, -252)
    Cycle(after, "questSide", L.OPT_QUEST_SIDE, { "right", "left" }, { right = L.QUEST_SIDE_RIGHT, left = L.QUEST_SIDE_LEFT }, 20, -284)
    Stepper(after, "questAlpha", L.OPT_QUEST_ALPHA, 0.3, 1, 0.05, 20, -312)
    Check(after, "questTooltips", L.OPT_QUEST_TOOLTIPS, 16, -340)
    Check(after, "questPlates", L.OPT_QUEST_PLATES, 16, -366)
    Check(after, "minimapQuests", L.OPT_MINIMAP_QUESTS, 16, -392)
    local AFTER = 418   -- (its height, down to the last box)

    -- (laid out each time the panel opens: herbs and ore come and go with the professions)
    refreshers[#refreshers + 1] = function()
        local n = 0
        for i, layer in ipairs(LAYERS) do
            local cb = layerChecks[i]
            local listed = Offered(layer) and not layer.content   -- (that one is all in the layers panel)
            cb:SetShown(listed)
            if listed then
                local col, row = n % 3, math.floor(n / 3)
                cb:ClearAllPoints()
                cb:SetPoint("TOPLEFT", 16 + col * 200, -GRID - row * 26)
                n = n + 1
            end
        end
        local below = GRID + math.ceil(n / 3) * 26 + 14
        after:ClearAllPoints()
        after:SetPoint("TOPLEFT", 0, -below)
        content:SetHeight(below + AFTER + 16)
    end

    panel:SetScript("OnShow", function()
        for _, fn in ipairs(refreshers) do fn() end
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, "Zmap")
        Settings.RegisterAddOnCategory(category)
    end
end

function ns.OpenOptions()
    if not panel then Build() end
    if category and Settings.OpenToCategory then
        if ns.Map.IsShown() and ns.db.window.full then ns.Map.Close() end   -- (the panel sits under a full-screen map)
        Settings.OpenToCategory(category:GetID())
    end
end

ns.On("PLAYER_LOGIN", function() if not panel then Build() end end)
ns.commands.opciones = ns.OpenOptions
ns.commands.options = ns.OpenOptions
ns.commands.config = ns.OpenOptions
