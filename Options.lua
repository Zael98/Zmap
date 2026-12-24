-- Settings: the layers panel on the map's left side, and the full panel (Esc > Options > AddOns > Zmap, or
-- /zmap opciones).
local _, ns = ...
local L = ns.L

-- what the map shows, by group: { option, its text, icon (texture, or atlas = true), needs = a profession,
--   types = unfolds into the townsfolk's types, nodes = unfolds into that profession's kinds of herb or ore,
--   content = unfolds into the raids and events that are not open yet (no option of its own) }
local I = "Interface\\Icons\\"
local LAYERS = {
    { "labels", "OPT_LABELS", I .. "INV_Misc_Note_01", group = "LAYER_GROUP_MAP" },
    { "levels", "OPT_LEVELS", I .. "INV_Misc_Bone_Skull_01", group = "LAYER_GROUP_MAP" },
    { "dungeons", "OPT_DUNGEONS", "Dungeon", atlas = true, group = "LAYER_GROUP_MAP" },
    { "minimap", "OPT_MINIMAP", I .. "INV_Misc_Spyglass_02", group = "LAYER_GROUP_MAP" },
    { "caves", "OPT_CAVES", I .. "Trade_Mining", group = "LAYER_GROUP_MAP" },
    { "harmonize", "OPT_HARMONIZE", I .. "INV_Misc_Map_01", group = "LAYER_GROUP_MAP" },
    -- (tip = what it does, under the mouse)
    { "gamePin", "OPT_GAME_PIN", "Waypoint-MapPin-Untracked", atlas = true, tip = "OPT_GAME_PIN_TIP", group = "LAYER_GROUP_PINS" },
    { "pins", "OPT_PINS", "Waypoint-MapPin-Untracked", atlas = true, tip = "OPT_PINS_TIP", group = "LAYER_GROUP_PINS" },
    { "minimapPins", "OPT_MINIMAP_PINS", I .. "INV_Letter_15", group = "LAYER_GROUP_PINS" },
    { "handynotes", "OPT_HANDYNOTES", I .. "INV_Misc_Note_02", addon = "HandyNotes", group = "LAYER_GROUP_PINS" },
    -- (whom you can fly with: under = the ones not everyone can use)
    { "flights", "OPT_FLIGHTS", "TaxiNode_Neutral", atlas = true, tip = "OPT_FLIGHTS_TIP", group = "LAYER_GROUP_FLIGHTS" },
    { "druidFlights", "OPT_DRUID_FLIGHTS", I .. "Spell_Arcane_TeleportMoonglade", under = true, tip = "OPT_DRUID_FLIGHTS_TIP", group = "LAYER_GROUP_FLIGHTS" },
    { "otherFlights", "OPT_OTHER_FLIGHTS", "TaxiNode_Undiscovered", atlas = true, under = true, tip = "OPT_OTHER_FLIGHTS_TIP", group = "LAYER_GROUP_FLIGHTS" },
    { "boats", "OPT_BOATS", I .. "INV_AllianceShipMount", group = "LAYER_GROUP_TRANSPORT" },
    { "zeppelins", "OPT_ZEPPELINS", I .. "INV_HordeZeppelinMount", group = "LAYER_GROUP_TRANSPORT" },
    { "airships", "OPT_AIRSHIPS", I .. "INV_AllianceShipMount", group = "LAYER_GROUP_TRANSPORT" },
    { "tram", "OPT_TRAM", I .. "Trade_Engineering", group = "LAYER_GROUP_TRANSPORT" },
    { "portals", "OPT_PORTALS", I .. "Spell_Arcane_PortalDarnassus", group = "LAYER_GROUP_TRANSPORT" },
    { "racePortal", "OPT_RACE_PORTAL", I .. "Spell_Arcane_PortalStormWind", under = true, tip = "OPT_RACE_PORTAL_TIP", group = "LAYER_GROUP_TRANSPORT" },
    { "alliance", "OPT_ALLIANCE", I .. "INV_BannerPVP_02", tip = "OPT_SIDES_TIP", group = "LAYER_GROUP_SIDES" },
    { "horde", "OPT_HORDE", I .. "INV_BannerPVP_01", tip = "OPT_SIDES_TIP", group = "LAYER_GROUP_SIDES" },
    { "neutral", "OPT_NEUTRAL", I .. "INV_Misc_Coin_02", tip = "OPT_SIDES_TIP", group = "LAYER_GROUP_SIDES" },
    { "available", "OPT_AVAILABLE", "QuestNormal", atlas = true, group = "LAYER_GROUP_QUESTS" },
    { "trivial", "OPT_TRIVIAL", "TrivialQuests", atlas = true, group = "LAYER_GROUP_QUESTS" },
    { "questContent", "OPT_INACTIVE", I .. "INV_Misc_PocketWatch_01", content = true, group = "LAYER_GROUP_QUESTS" },
    { "repeatable", "OPT_REPEATABLE", "QuestDaily", atlas = true, group = "LAYER_GROUP_QUESTS" },
    -- the quests you carry: their names say whose the marks are, the game's own or Zmap's data's, and each works by itself
    -- (tip = what it does, under the mouse; choices = what each click steps through, named names .. choice; under = belongs
    -- to the rows above it, offered while it changes something)
    { "quests", "OPT_GAME_MARKS", "QuestTurnin", atlas = true, tip = "OPT_GAME_MARKS_TIP", group = "LAYER_GROUP_TRACKING" },
    { "gameAreas", "OPT_GAME_AREAS", "Interface\\WorldMap\\UI-QuestBlob-Inside", tip = "OPT_GAME_AREAS_TIP", group = "LAYER_GROUP_TRACKING" },
    { "gameTracks", "OPT_GAME_TRACKS", "UI-QuestPoi-QuestNumber-SuperTracked", atlas = true, choices = { "off", "click", "nearest", "zone" }, names = "GAME_TRACKS_", tip = "OPT_GAME_TRACKS_TIP", group = "LAYER_GROUP_TRACKING" },
    { "dataMarks", "OPT_DATA_MARKS", "WhiteCircle-RaidBlips", atlas = true, color = { 0.5, 1, 0.4 }, choices = { "areas", "dots", "off" }, names = "DATA_MARKS_", tip = "OPT_DATA_MARKS_TIP", group = "LAYER_GROUP_TRACKING" },
    { "dataGaps", "OPT_DATA_GAPS", "Quest-In-Progress-Icon-yellow", atlas = true, under = true, tip = "OPT_DATA_GAPS_TIP", group = "LAYER_GROUP_TRACKING" },
    { "trackedOnly", "OPT_TRACKED_ONLY", "Waypoint-MapPin-Tracked", atlas = true, tip = "OPT_TRACKED_ONLY_TIP", group = "LAYER_GROUP_TRACKING" },
    { "townsfolk", "OPT_TOWNSFOLK", I .. "INV_Misc_Coin_01", types = true, group = "LAYER_GROUP_PEOPLE" },
    { "rares", "OPT_RARES", "VignetteKill", atlas = true, group = "LAYER_GROUP_PEOPLE" },
    { "rareAlert", "OPT_RARE_ALERT", "VignetteKillElite", atlas = true, group = "LAYER_GROUP_PEOPLE" },
    { "group", "OPT_GROUP", I .. "INV_Misc_GroupNeedMore", group = "LAYER_GROUP_PEOPLE" },
    { "guild", "OPT_GUILD", I .. "INV_Misc_Tournaments_Banner_Human", group = "LAYER_GROUP_PEOPLE" },
    { "herbs", "OPT_HERBS", I .. "INV_Misc_Herb_01", needs = "herb", nodes = "herb", group = "LAYER_GROUP_GATHER" },
    { "ore", "OPT_ORE", I .. "INV_Ore_Copper_01", needs = "ore", nodes = "ore", group = "LAYER_GROUP_GATHER" },
    { "fishPools", "OPT_FISH_POOLS", I .. "Trade_Fishing", needs = "fish", group = "LAYER_GROUP_GATHER" },
}
local UNEXPLORED = { "show", "dim", "hide", "mark" }

-- a row under another is offered while it changes something: "Only what Blizzard lacks" with both kinds of marks on, the
-- flight masters and the portal not everyone can use with the rest of theirs
local MATTERS = {
    dataGaps = function() return ns.Opt("quests") and ns.Opt("dataMarks") ~= "off" end,
    druidFlights = function() return ns.Opt("flights") end,
    otherFlights = function() return ns.Opt("flights") end,
    racePortal = function() return ns.Opt("portals") and ns.Opt("alliance") end,
}

-- herbs and ore are only offered to whom has Herbalism or Mining
-- (and HandyNotes' layer to whom has HandyNotes)
local function Offered(layer)
    if layer.addon then return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(layer.addon) or false end
    if layer.content then return #ns.QUEST_CONTENT > 0 end
    return not layer.needs or ns.GatherSkill(layer.needs) ~= nil
end

--------------------------------------------------------------------------------------------------------------
-- The layers panel: down the map's left side, a click on a layer turns it on or off; folded, a tab
--------------------------------------------------------------------------------------------------------------

local WIDTH, ROW, HEAD, INDENT = 196, 20, 18, 16
local CLASS_ICON = "Interface\\Minimap\\Tracking\\Class"
local side

local function Row(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(ROW)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", 6, 0)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.text:SetPoint("RIGHT", -4, 0)
    b.text:SetJustifyH("LEFT")
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    return b
end

local NODE_OPTION = { herb = "herbs", ore = "ore" }

-- every kind of a profession you can gather shown
local function AllNodesShown(kind)
    for _, t in ipairs(ns.GatherTypes(kind)) do
        if (ns.GatherSkill(kind) or -1) >= t.skill and not ns.GatherTypeShown(t) then return false end
    end
    return true
end

local function Look(b, on, color)
    on = on and on ~= "off"   -- (a layer with choices)
    b.icon:SetDesaturated(not on)
    b.icon:SetAlpha(on and 1 or 0.45)
    if color and on then b.icon:SetVertexColor(color[1], color[2], color[3]) else b.icon:SetVertexColor(1, 1, 1) end
    if on then b.text:SetTextColor(1, 1, 1) else b.text:SetTextColor(0.5, 0.5, 0.5) end
end

-- what a click makes of a layer's option: the other way round, or the next of its choices
local function Turned(layer)
    local now = ns.Opt(layer[1])
    if not layer.choices then return not now end
    for i, choice in ipairs(layer.choices) do
        if choice == now then return layer.choices[i % #layer.choices + 1] end
    end
    return layer.choices[1]
end

-- each row as its option stands: on in full colour, off greyed
local function Paint(b)
    if b.layer and b.layer.content then
        Look(b, (ns.QuestContent.Shown()))
    elseif b.content then   -- (a raid or an event; true: the "all" row)
        Look(b, b.content == true and select(2, ns.QuestContent.Shown()) or b.content ~= true and ns.QuestContent.IsShown(b.content))
    elseif b.layer then
        Look(b, ns.Opt(b.layer[1]), b.layer.color)
    elseif b.option then
        Look(b, ns.Opt(b.option))
    elseif b.isAll then   -- (the townsfolk's "all" row: every type at once)
        Look(b, ns.Opt("townsfolk") and ns.AllFolkTypesShown())
    elseif b.cat then
        Look(b, ns.Opt("townsfolk") and ns.FolkTypeShown(b.cat))
    elseif b.nodeAll then
        Look(b, ns.Opt(NODE_OPTION[b.nodeAll]) and AllNodesShown(b.nodeAll))
    elseif b.nodeType then
        Look(b, ns.Opt(NODE_OPTION[b.nodeType.kind]) and ns.GatherTypeShown(b.nodeType))
    end
end

-- rows in place (herbs and ore come and go with the professions; the townsfolk's types unfold under them) and
-- as their options stand
-- a profession's kinds of herb or ore, unfolded under its layer: "all" (those you can gather, or the layer off),
-- then one row each (its item, the skill it needs); made as the kinds come
local Layout
local function NodeRows(kind)
    local rows = side.nodeSubs[kind]
    if not rows then
        rows = {}
        side.nodeSubs[kind] = rows
        local all = Row(side.list)
        all.nodeAll = kind
        all.icon:SetTexture(kind == "herb" and I .. "INV_Misc_Herb_01" or I .. "INV_Ore_Copper_01")
        all.text:SetText(L.FOLK_ALL)
        all:SetScript("OnClick", function()
            local option = NODE_OPTION[kind]
            if ns.Opt(option) and AllNodesShown(kind) then
                ns.SetOpt(option, false)
            else
                ns.SetGatherTypeShown({ kind = kind }, nil)   -- (back to those you can gather)
                ns.SetOpt(option, true)
            end
            Layout()
        end)
        rows[1] = all
    end
    local list = ns.GatherTypes(kind)
    local out = { rows[1] }
    for i, t in ipairs(list) do
        local b = rows[i + 1]
        if not b then
            b = Row(side.list)
            b:SetScript("OnClick", function(self)
                local option = NODE_OPTION[kind]
                if not ns.Opt(option) then   -- (with the layer off, every kind looks off: this one alone)
                    ns.SetGatherTypeShown({ kind = kind }, false)
                    ns.SetGatherTypeShown(self.nodeType, true)
                    ns.SetOpt(option, true)
                else
                    ns.SetGatherTypeShown(self.nodeType, not ns.GatherTypeShown(self.nodeType))
                end
                Layout()
            end)
            rows[i + 1] = b
        end
        b.nodeType = t
        b.icon:SetTexture(ns.ItemIcon(t.item, kind))
        b.text:SetText(("%s |cff999999(%d)|r"):format(ns.ItemName(t.item, t.name), t.skill))
        out[#out + 1] = b
    end
    return out
end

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
    for _, b in ipairs(side.subs) do b:Hide() end
    for _, b in ipairs(side.contentSubs) do b:Hide() end
    for _, rows in pairs(side.nodeSubs) do
        for _, b in ipairs(rows) do b:Hide() end
    end
    for _, b in ipairs(side.rows) do
        local shown = Offered(b.layer) and (not b.layer.under or MATTERS[b.layer[1]]())
        b:SetShown(shown)
        if shown then
            local g = b.layer.group
            if g ~= lastGroup then
                if lastGroup == "LAYER_GROUP_MAP" then
                    Put(side.unexplored)
                    Put(side.unexploredIcons)
                end
                lastGroup = g
                local h = side.heads[g]
                h:ClearAllPoints()
                h:SetPoint("TOPLEFT", 8, y - 4)
                h:Show()
                y = y - HEAD - 2
            end
            if b.layer.choices then b.text:SetText(L[b.layer[2]] .. ": " .. L[b.layer.names .. ns.Opt(b.layer[1])]) end
            Put(b, b.layer.under and INDENT)
            if b.layer.types then
                local open = ns.db.window.folkOpen
                b.fold:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
                if open then
                    for _, sub in ipairs(side.subs) do Put(sub, INDENT) end
                end
            elseif b.layer.content then
                local open = ns.db.window.contentOpen
                b.fold:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
                if open then
                    for _, sub in ipairs(side.contentSubs) do Put(sub, INDENT) end
                end
            elseif b.layer.nodes then
                local open = ns.db.window.nodesOpen and ns.db.window.nodesOpen[b.layer.nodes]
                b.fold:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
                if open then
                    for _, sub in ipairs(NodeRows(b.layer.nodes)) do Put(sub, INDENT) end
                end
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

local function CreateSide(frame)
    local viewport = frame.viewport
    side = CreateFrame("Frame", nil, viewport, "BackdropTemplate")
    side:SetPoint("TOPLEFT", 6, -6)
    side:SetPoint("BOTTOMLEFT", 6, 6)
    side:SetWidth(WIDTH)
    side:SetFrameLevel(viewport:GetFrameLevel() + 200)   -- (over the map's icons, under the top bar)
    side:EnableMouse(true)
    side:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    side:SetBackdropColor(0.05, 0.05, 0.06, 0.9)
    side:SetBackdropBorderColor(0.62, 0.55, 0.38, 0.9)

    local title = side:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 10, -9)
    title:SetText(L.LAYERS)
    local fold = CreateFrame("Button", nil, side)
    fold:SetSize(22, 22)
    fold:SetPoint("TOPRIGHT", -4, -4)
    fold:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up")
    fold:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down")
    fold:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    fold:SetScript("OnClick", function() SetOpen(false) end)
    side.foldButton = fold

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

    side.heads, side.rows, side.subs, side.nodeSubs, side.contentSubs = {}, {}, {}, {}, {}
    for _, layer in ipairs(LAYERS) do
        if not side.heads[layer.group] then
            local h = list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            h:SetText(L[layer.group])
            side.heads[layer.group] = h
        end
        local b = Row(list)
        b.layer = layer
        if layer.tip then
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(L[layer[2]], 1, 1, 1)
                GameTooltip:AddLine(L[layer.tip], 1, 0.82, 0, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", GameTooltip_Hide)
        end
        if layer.atlas then b.icon:SetAtlas(layer[3]) else b.icon:SetTexture(layer[3]) end
        b.text:SetText(L[layer[2]])
        if layer.types or layer.nodes or layer.content then
            -- a click unfolds its types (the townsfolk's, the kinds of herb or ore, the raids and events that are not
            -- open yet), each turned on and off by itself
            b.fold = b:CreateTexture(nil, "OVERLAY")
            b.fold:SetSize(14, 14)
            b.fold:SetPoint("RIGHT", -4, 0)
            b.text:SetPoint("RIGHT", b.fold, "LEFT", -2, 0)
            b:SetScript("OnClick", function()
                if layer.nodes then
                    ns.db.window.nodesOpen = ns.db.window.nodesOpen or {}
                    ns.db.window.nodesOpen[layer.nodes] = not ns.db.window.nodesOpen[layer.nodes]
                elseif layer.content then
                    ns.db.window.contentOpen = not ns.db.window.contentOpen
                else
                    ns.db.window.folkOpen = not ns.db.window.folkOpen
                end
                Layout()
            end)
        else
            b:SetScript("OnClick", function(self)
                ns.SetOpt(layer[1], Turned(layer))
                Paint(self)
            end)
        end
        if layer.content then
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(L.OPT_INACTIVE, 1, 1, 1)
                GameTooltip:AddLine(L.OPT_INACTIVE_TIP, 1, 0.82, 0, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        side.rows[#side.rows + 1] = b
    end

    -- the raids and events that are not open yet: all of them, then one row each
    local function Content(key, text)
        local b = Row(list)
        b.content = key
        b.icon:SetTexture(I .. "INV_Misc_PocketWatch_01")
        b.text:SetText(text)
        b:SetScript("OnClick", function()
            if key == true then
                ns.QuestContent.SetAllShown(not select(2, ns.QuestContent.Shown()))
            else
                ns.QuestContent.SetShown(key, not ns.QuestContent.IsShown(key))
            end
        end)
        side.contentSubs[#side.contentSubs + 1] = b
    end
    Content(true, L.FOLK_ALL)
    for _, g in ipairs(ns.QUEST_CONTENT) do Content(g.key, ns.QuestContent.Name(g)) end

    -- the townsfolk's types: "all" (every type on, or every type off), then one row each
    local all = Row(list)
    all.isAll = true
    all.icon:SetTexture(I .. "INV_Misc_Coin_01")
    all.text:SetText(L.FOLK_ALL)
    all:SetScript("OnClick", function()
        local on = not (ns.Opt("townsfolk") and ns.AllFolkTypesShown())
        ns.SetAllFolkTypes(on)
        if on and not ns.Opt("townsfolk") then ns.SetOpt("townsfolk", true) end
        Layout()
    end)
    side.subs[1] = all
    local only = Row(list)
    only.option = "folkMine"
    only.icon:SetTexture(CLASS_ICON)
    only.text:SetText(L.FOLK_MINE)
    only:SetScript("OnClick", function()
        ns.SetOpt("folkMine", not ns.Opt("folkMine"))
        Layout()
    end)
    side.subs[2] = only
    for _, t in ipairs(ns.FolkTypes()) do
        local b = Row(list)
        b.cat = t[1]
        if t.atlas then b.icon:SetAtlas(t[2]) else b.icon:SetTexture(t[2]) end
        b.text:SetText(L["FOLK_TYPE_" .. t[1]])
        b:SetScript("OnClick", function(self)
            -- (with the layer off, every type looks off: a click asks for this one alone)
            if not ns.Opt("townsfolk") then
                ns.SetAllFolkTypes(false)
                ns.SetFolkTypeShown(self.cat, true)
                ns.SetOpt("townsfolk", true)
            else
                ns.SetFolkTypeShown(self.cat, not ns.FolkTypeShown(self.cat))
            end
            Layout()
        end)
        side.subs[#side.subs + 1] = b
    end

    local unexplored = Row(list)
    unexplored.icon:SetTexture(I .. "INV_Misc_Map_01")
    unexplored:SetScript("OnClick", function()
        local now, nextMode = ns.Opt("unexplored"), UNEXPLORED[1]
        for i, mode in ipairs(UNEXPLORED) do
            if mode == now then nextMode = UNEXPLORED[i % #UNEXPLORED + 1] end
        end
        ns.SetOpt("unexplored", nextMode)
        Layout()
    end)
    side.unexplored = unexplored
    -- the data's icons left off where you have not been (on/off)
    local unexploredIcons = Row(list)
    unexploredIcons.icon:SetTexture(I .. "INV_Misc_Spyglass_03")
    unexploredIcons.option = "hideUnexploredIcons"
    unexploredIcons.text:SetText(L.OPT_UNEXPLORED_ICONS)
    unexploredIcons:SetScript("OnClick", function()
        ns.SetOpt("hideUnexploredIcons", not ns.Opt("hideUnexploredIcons"))
        Layout()
    end)
    side.unexploredIcons = unexploredIcons
    local more = Row(list)
    more.icon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
    more.text:SetText(L.MORE_OPTIONS)
    more:SetScript("OnClick", function() ns.OpenOptions() end)
    side.more = more

    -- folded: a tab at the map's top left corner
    local tab = CreateFrame("Button", nil, viewport, "BackdropTemplate")
    tab:SetSize(84, 24)
    tab:SetPoint("TOPLEFT", 6, -6)
    tab:SetFrameLevel(viewport:GetFrameLevel() + 200)
    tab:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    tab:SetBackdropColor(0.05, 0.05, 0.06, 0.9)
    tab:SetBackdropBorderColor(0.62, 0.55, 0.38, 0.9)
    tab.icon = tab:CreateTexture(nil, "ARTWORK")
    tab.icon:SetSize(16, 16)
    tab.icon:SetPoint("LEFT", 6, 0)
    tab.icon:SetTexture(I .. "INV_Misc_Map_01")
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tab.text:SetPoint("LEFT", tab.icon, "RIGHT", 5, 0)
    tab.text:SetText(L.LAYERS)
    tab:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    tab:SetScript("OnClick", function() SetOpen(true) end)
    side.tab = tab
    frame.layersButton = tab
    frame.layersPanel = side

    SetOpen(ns.db.window.layers ~= false)
end

ns.On("ZMAP_CREATED", CreateSide)
ns.On("ZMAP_OPTION", function() if side and side:IsShown() then Layout() end end)
ns.On("SKILL_LINES_CHANGED", function() if side and side:IsShown() then Layout() end end)
ns.On("ZMAP_SHOW", function() if side and side:IsShown() then Layout() end end)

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
    if tip then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label, 1, 1, 1)
            GameTooltip:AddLine(tip, 1, 0.82, 0, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", GameTooltip_Hide)
    end
    refreshers[#refreshers + 1] = function() cb:SetChecked(ns.Opt(key)) end
    return cb
end

-- a button that steps through choices: "Unexplored areas: Dimmed"
local function Cycle(parent, key, label, choices, names, x, y)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(300, 22)
    b:SetPoint("TOPLEFT", x, y)
    local function Text()
        local v = ns.Opt(key)
        for i, c in ipairs(choices) do
            if c == v then return label .. ": " .. names[i] end
        end
        return label
    end
    b:SetScript("OnClick", function(self)
        local v, nextIndex = ns.Opt(key), 1
        for i, c in ipairs(choices) do
            if c == v then nextIndex = i % #choices + 1 end
        end
        ns.SetOpt(key, choices[nextIndex])
        self:SetText(Text())
    end)
    refreshers[#refreshers + 1] = function() b:SetText(Text()) end
    return b
end

-- a value with - and + : "Icon size 100%"
local function Stepper(parent, key, label, lo, hi, step, x, y)
    local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x + 56, y - 4)
    local function Set(v)
        v = math.max(lo, math.min(hi, math.floor(v / step + 0.5) * step))
        ns.SetOpt(key, v)
        fs:SetText(("%s: %d%%"):format(label, math.floor(v * 100 + 0.5)))
    end
    local minus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    minus:SetSize(24, 22)
    minus:SetPoint("TOPLEFT", x, y)
    minus:SetText("-")
    minus:SetScript("OnClick", function() Set(ns.Opt(key) - step) end)
    local plus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    plus:SetSize(24, 22)
    plus:SetPoint("TOPLEFT", x + 26, y)
    plus:SetText("+")
    plus:SetScript("OnClick", function() Set(ns.Opt(key) + step) end)
    refreshers[#refreshers + 1] = function() fs:SetText(("%s: %d%%"):format(label, math.floor(ns.Opt(key) * 100 + 0.5))) end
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
    Cycle(content, "openOn", L.OPT_OPEN_ON, { "player", "last" }, { L.OPEN_PLAYER, L.OPEN_LAST }, 20, y - 104)
    Cycle(content, "unexplored", L.OPT_UNEXPLORED, UNEXPLORED,
        { L.UNEXPLORED_show, L.UNEXPLORED_dim, L.UNEXPLORED_hide, L.UNEXPLORED_mark }, 20, y - 130)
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
            for k, choice in ipairs(layer.choices) do names[k] = L[layer.names .. choice] end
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
    Cycle(after, "questSide", L.OPT_QUEST_SIDE, { "right", "left" }, { L.QUEST_SIDE_RIGHT, L.QUEST_SIDE_LEFT }, 20, -284)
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
