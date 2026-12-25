-- Settings: the layers panel on the map's left side, and the full panel (Esc > Options > AddOns > Zmap, or
-- /zmap opciones).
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
Group("LAYER_GROUP_GATHER", {
    { "herbs", "OPT_HERBS", I .. "INV_Misc_Herb_01", needs = "herb", nodes = "herb" },
    { "ore", "OPT_ORE", I .. "INV_Ore_Copper_01", needs = "ore", nodes = "ore" },
    { "fishPools", "OPT_FISH_POOLS", I .. "Trade_Fishing", needs = "fish" },
})
local UNEXPLORED = { "show", "dim", "hide", "mark" }

-- herbs and ore are only offered to whom has Herbalism or Mining (and HandyNotes' layer to whom has HandyNotes)
local function Offered(layer)
    if layer.addon then return ns.HasAddon(layer.addon) end
    if layer.content then return #ns.QUEST_CONTENT > 0 end
    return not layer.needs or ns.GatherSkill(layer.needs) ~= nil
end

local function Turn(option) ns.SetOpt(option, not ns.Opt(option)) end

--------------------------------------------------------------------------------------------------------------
-- The layers panel: down the map's left side, a click on a layer turns it on or off; folded, a tab
--------------------------------------------------------------------------------------------------------------

local WIDTH, ROW, HEAD, INDENT = 196, 20, 18, 16
local side
local Layout

-- a row of it: icon (atlas: it is one), text, isOn() (nil: no switch), what a click does
local function Row(icon, atlas, text, isOn, onClick)
    local b = CreateFrame("Button", nil, side.list)
    b:SetHeight(ROW)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", 6, 0)
    if atlas then b.icon:SetAtlas(icon) elseif icon then b.icon:SetTexture(icon) end
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.text:SetPoint("RIGHT", -4, 0)
    b.text:SetJustifyH("LEFT")
    if text then b.text:SetText(text) end
    ns.Lights(b)
    b.isOn = isOn
    b:SetScript("OnClick", onClick)
    return b
end

-- a row as its option stands: on in full colour, off greyed
local function Paint(b)
    if not b.isOn then return end
    local on = b.isOn()
    on = on and on ~= "off"   -- (a layer with choices)
    b.icon:SetDesaturated(not on)
    b.icon:SetAlpha(on and 1 or 0.45)
    local c = on and b.layer and b.layer.color
    if c then b.icon:SetVertexColor(c[1], c[2], c[3]) else b.icon:SetVertexColor(1, 1, 1) end
    if on then b.text:SetTextColor(1, 1, 1) else b.text:SetTextColor(0.5, 0.5, 0.5) end
end

-- a click on one of the kinds a layer unfolds into. With the layer off every kind looks off: it asks for this one alone
local function TurnKind(option, shown, set, setAll)
    if ns.Opt(option) then return set(not shown) end
    setAll(false)
    set(true)
    ns.SetOpt(option, true)
end

-- the townsfolk's types: "all" (every type on, or every type off), only yours, then one row each
local function FolkRows()
    local function AllShown() return ns.Opt("townsfolk") and ns.AllFolkTypesShown() end
    local rows = {
        Row(I .. "INV_Misc_Coin_01", false, L.FOLK_ALL, AllShown, function()
            local on = not AllShown()
            ns.SetAllFolkTypes(on)
            if on and not ns.Opt("townsfolk") then ns.SetOpt("townsfolk", true) end
        end),
        Row("Interface\\Minimap\\Tracking\\Class", false, L.FOLK_MINE, function() return ns.Opt("folkMine") end, function() Turn("folkMine") end),
    }
    rows[1].isAll = true
    for _, t in ipairs(ns.FolkTypes()) do
        local cat = t[1]
        local b = Row(t[2], t.atlas, L["FOLK_TYPE_" .. cat], function() return ns.Opt("townsfolk") and ns.FolkTypeShown(cat) end, function()
            TurnKind("townsfolk", ns.FolkTypeShown(cat), function(on) ns.SetFolkTypeShown(cat, on) end, ns.SetAllFolkTypes)
        end)
        b.cat = cat
        rows[#rows + 1] = b
    end
    return rows
end

-- the raids and events that are not open yet: all of them, then one row each
local function ContentRows()
    local QC, rows = ns.QuestContent, {}
    local function Add(key, text, isOn, onClick)
        local b = Row(I .. "INV_Misc_PocketWatch_01", false, text, isOn, onClick)
        b.content = key
        rows[#rows + 1] = b
    end
    local function AllShown() return (select(2, QC.Shown())) end
    Add(true, L.FOLK_ALL, AllShown, function() QC.SetAllShown(not AllShown()) end)
    for _, g in ipairs(ns.QUEST_CONTENT) do
        Add(g.key, QC.Name(g), function() return QC.IsShown(g.key) end, function() QC.SetShown(g.key, not QC.IsShown(g.key)) end)
    end
    return rows
end

-- a profession's kinds of herb or ore: "all" (those you can gather, or the layer off), then one row each (its item, the
-- skill it needs)
local NODE_OPTION = { herb = "herbs", ore = "ore" }
local function NodeRows(kind)
    local option, types = NODE_OPTION[kind], ns.GatherTypes(kind)
    local rows = side.nodeSubs[kind]
    if not rows then
        local function AllShown()
            if not ns.Opt(option) then return false end
            for _, t in ipairs(types) do
                if (ns.GatherSkill(kind) or -1) >= t.skill and not ns.GatherTypeShown(t) then return false end
            end
            return true
        end
        local function SetAll(on) ns.SetGatherTypeShown({ kind = kind }, on) end
        rows = { Row(ns.NODE_ICONS[kind], false, L.FOLK_ALL, AllShown, function()
            if AllShown() then return ns.SetOpt(option, false) end
            SetAll(nil)   -- (back to those you can gather)
            ns.SetOpt(option, true)
        end) }
        for i, t in ipairs(types) do
            rows[i + 1] = Row(nil, false, nil, function() return ns.Opt(option) and ns.GatherTypeShown(t) end, function()
                TurnKind(option, ns.GatherTypeShown(t), function(on) ns.SetGatherTypeShown(t, on) end, SetAll)
            end)
        end
        side.nodeSubs[kind] = rows
    end
    for i, t in ipairs(types) do   -- (their names and icons, as the game gets to know them)
        rows[i + 1].icon:SetTexture(ns.ItemIcon(t.item, kind))
        rows[i + 1].text:SetText(("%s |cff999999(%d)|r"):format(ns.ItemName(t.item, t.name), t.skill))
    end
    return rows
end

-- What a layer unfolds into: its rows, whether they are unfolded, and turning that round (kept in ns.db.window)
local function Subs(layer) return layer.types and side.subs or layer.content and side.contentSubs or NodeRows(layer.nodes) end
local function IsOpen(layer)
    local w = ns.db.window
    if layer.nodes then return w.nodesOpen and w.nodesOpen[layer.nodes] end
    return w[layer.types and "folkOpen" or "contentOpen"]
end
local function Unfold(layer)
    local w, key = ns.db.window, layer.nodes or layer.types and "folkOpen" or "contentOpen"
    if layer.nodes then
        w.nodesOpen = w.nodesOpen or {}
        w = w.nodesOpen
    end
    w[key] = not w[key]
    Layout()
end

-- the rows in place and as their options stand: some come and go (herbs and ore with the professions), some unfold
function Layout()
    if not side then return end
    local y = -4
    local function Put(b, indent)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", indent or 0, y)
        b:SetPoint("RIGHT", side.list, "RIGHT")
        b:Show()
        y = y - ROW
        Paint(b)
    end
    local lastGroup
    for _, h in pairs(side.heads) do h:Hide() end
    for _, rows in ipairs({ side.subs, side.contentSubs, side.nodeSubs.herb or {}, side.nodeSubs.ore or {} }) do
        for _, b in ipairs(rows) do b:Hide() end
    end
    for _, b in ipairs(side.rows) do
        local layer = b.layer
        local shown = Offered(layer) and (not layer.under or layer.under())
        b:SetShown(shown)
        if shown then
            if layer.group ~= lastGroup then
                if lastGroup == "LAYER_GROUP_MAP" then
                    Put(side.unexplored)
                    Put(side.unexploredIcons)
                end
                lastGroup = layer.group
                local h = side.heads[lastGroup]
                h:ClearAllPoints()
                h:SetPoint("TOPLEFT", 8, y - 4)
                h:Show()
                y = y - HEAD - 2
            end
            if layer.choices then b.text:SetText(L[layer[2]] .. ": " .. L[layer.names .. ns.Opt(layer[1])]) end
            Put(b, layer.under and INDENT)
            if b.fold then
                local open = IsOpen(layer)
                ns.FoldMark(b.fold, open)
                for _, sub in ipairs(open and Subs(layer) or {}) do Put(sub, INDENT) end
            end
        end
    end
    y = y - 6
    Put(side.more)
    side.unexplored.text:SetText(L.OPT_UNEXPLORED .. ": " .. L["UNEXPLORED_" .. ns.Opt("unexplored")])
    side.list:SetHeight(-y + 4)
end

local function SetOpen(open)
    ns.db.window.layers = open
    side:SetShown(open)
    side.tab:SetShown(not open)
    if open then Layout() end
    ns.Fire("ZMAP_PANELS")   -- (a quest log on the left side moves beside it)
end

local function LayerRow(layer)
    local option = layer[1]
    local b = Row(layer[3], layer.atlas, L[layer[2]], function() return ns.Opt(option) end, function() Turn(option) end)
    b.layer = layer
    if layer.tip then ns.Explain(b, L[layer[2]], L[layer.tip]) end
    if layer.content then b.isOn = function() return (ns.QuestContent.Shown()) end end
    if layer.choices then
        b:SetScript("OnClick", function() ns.SetOpt(option, ns.NextOf(layer.choices, ns.Opt(option))) end)
    elseif layer.types or layer.nodes or layer.content then   -- (a click unfolds it: each row turned on and off by itself)
        b.fold = b:CreateTexture(nil, "OVERLAY")
        b.fold:SetSize(14, 14)
        b.fold:SetPoint("RIGHT", -4, 0)
        b.text:SetPoint("RIGHT", b.fold, "LEFT", -2, 0)
        b:SetScript("OnClick", function() Unfold(layer) end)
    end
    return b
end

local function CreateSide(frame)
    side = ns.SidePanel(WIDTH, "Prev", 84, L.LAYERS, SetOpen)
    side:SetPoint("TOPLEFT", 6, -6)
    side:SetPoint("BOTTOMLEFT", 6, 6)
    side.title:SetText(L.LAYERS)
    side.tab:SetPoint("TOPLEFT", 6, -6)
    side.tab.icon:SetTexture(I .. "INV_Misc_Map_01")
    frame.layersPanel, frame.layersButton = side, side.tab

    -- the list scrolls with the wheel when the window is too short for it
    local scroll = CreateFrame("ScrollFrame", nil, side)
    scroll:SetPoint("TOPLEFT", 4, -30)
    scroll:SetPoint("BOTTOMRIGHT", -4, 6)
    local list = CreateFrame("Frame", nil, scroll)
    list:SetSize(WIDTH - 8, 10)
    scroll:SetScrollChild(list)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local most = math.max(0, list:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(most, self:GetVerticalScroll() - delta * ROW * 2)))
    end)
    side.list = list

    side.heads, side.rows, side.nodeSubs = {}, {}, {}
    for _, layer in ipairs(LAYERS) do
        if not side.heads[layer.group] then
            local h = list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            h:SetText(L[layer.group])
            side.heads[layer.group] = h
        end
        side.rows[#side.rows + 1] = LayerRow(layer)
    end
    side.contentSubs = ContentRows()
    side.subs = FolkRows()
    side.unexplored = Row(I .. "INV_Misc_Map_01", false, nil, nil, function()
        ns.SetOpt("unexplored", ns.NextOf(UNEXPLORED, ns.Opt("unexplored")))
    end)
    -- (the data's icons left off where you have not been)
    side.unexploredIcons = Row(I .. "INV_Misc_Spyglass_03", false, L.OPT_UNEXPLORED_ICONS,
        function() return ns.Opt("hideUnexploredIcons") end, function() Turn("hideUnexploredIcons") end)
    side.more = Row("Interface\\Buttons\\UI-OptionsButton", false, L.MORE_OPTIONS, nil, function() ns.OpenOptions() end)

    SetOpen(ns.db.window.layers ~= false)
end

ns.On("ZMAP_CREATED", CreateSide)
local function Refresh() if side and side:IsShown() then Layout() end end
ns.On("ZMAP_OPTION", Refresh)
ns.On("SKILL_LINES_CHANGED", Refresh)
ns.On("ZMAP_SHOW", Refresh)

-- for the tests: the texts of the layers the panel offers now
function ns.LayerTexts()
    local out = {}
    for _, b in ipairs(side and side.rows or {}) do
        if b:IsShown() then out[#out + 1] = b.text:GetText() end
    end
    return table.concat(out, " | ")
end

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
