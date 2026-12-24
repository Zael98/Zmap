-- The search box: zones, subzones (Goldshire, Crossroads...), flight masters, dungeons, every NPC (by name,
-- in English or in your language once Zmap knows it, by title or by service: "tabernero"), your pins and
-- the townsfolk and herbs found. Accents and case do not matter; the nearest come first. Enter or a click
-- goes there; an NPC gets a mark on every place it stands.
local _, ns = ...
local L, Geo = ns.L, ns.Geo
local Search = {}
ns.Search = Search

local MAX = 12
local ROW = 30   -- a result's height: its name, and under it what it is and where
local FULL = { 0, 1, 0, 1 }
local NPC_ICON = "Interface\\GossipFrame\\GossipGossipIcon"
local box, list, buttons = nil, nil, {}
local results = {}

local function Entry(kind, text, sub, u, v, zoom, icon, atlas, mapID)
    return { kind = kind, text = text, sub = sub, u = u, v = v, zoom = zoom, icon = icon, atlas = atlas, mapID = mapID,
        key = ns.Fold(text), subKey = sub and ns.Fold(sub) }
end

-- the NPCs, matched without an entry each (they are thousands): by NPC, its name as Zmap knows it in your
-- language, its English name (when that differs) and its title and services, folded; an entry is made for those
-- that match
local npcName, npcAlt, npcSub = {}, {}, {}

local function IndexNpc(id)
    local N = ns.Npcs
    local name, title, services = N.Name(id), N.Title(id), N.ServiceText(id)
    local sub = title ~= "" and title or services
    npcName[id] = ns.Fold(name)
    local english = ns.NPCS[id][1]
    npcAlt[id] = name ~= english and ns.Fold(english) or nil
    local subKey = ns.Fold(sub ~= "" and sub or L.NPC)
    if services ~= "" and services ~= sub then subKey = subKey .. " " .. ns.Fold(services) end
    npcSub[id] = subKey
end

local function NpcEntry(id)
    local N = ns.Npcs
    local spawn = N.Spawns(id)[1]
    local look = ns.FolkLook(id)
    local title = N.Title(id)
    local sub = title ~= "" and title or N.ServiceText(id)
    local e = { kind = "npc", npc = id, zoom = 10, text = N.Name(id), sub = sub ~= "" and sub or L.NPC,
        icon = look and look[1] or NPC_ICON, coords = look and look[2],
        atlas = (N.Rare(id) and "VignetteKill") or (look and look[3] and look[1]) or nil, zone = Geo.Name(spawn[1]) }
    e.u, e.v = Geo.ToWorld(spawn[1], spawn[2], spawn[3])
    return e
end

-- what does not change while you play: built once (each NPC kept up to date as Zmap learns its name). The NPCs
-- are indexed a few hundred at a time once the search box is first used, so neither logging in nor the first
-- search stalls the game (and no index is kept by those who never search); a search before that finishes them.
local static, npcIds, npcAt
local function Add(e) if e.text and e.u then static[#static + 1] = e end end

local function AddNpcs(budget)
    local N = ns.Npcs
    while npcAt <= #npcIds and budget > 0 do
        local id = npcIds[npcAt]
        npcAt, budget = npcAt + 1, budget - 1
        if N.Spawns(id)[1] then IndexNpc(id) end
    end
    return npcAt > #npcIds
end

-- the zones, places, flight masters and dungeons; the NPCs still to add
local function Base()
    if static then return end
    static = {}
    for _, id in ipairs(Geo.Zones()) do
        local l, r, t, b = Geo.Rect(id)
        Add(Entry("zone", Geo.Name(id), Geo.Kind(id) == "city" and L.CITY or L.ZONE, (l + r) / 2, (t + b) / 2, nil, nil, nil, id))
        -- its subzones: the middle of each overlay that names one
        for _, o in ipairs(Geo.Info(id)[7] or {}) do
            local area = o[5][1] and ns.AREAS[o[5][1]]
            if area then
                local u, v = Geo.ToWorld(id, (o[3] + o[1] / 2) / 1002, (o[4] + o[2] / 2) / 668)
                Add(Entry("subzone", ns.Name(area), Geo.Name(id), u, v, 8))
            end
        end
    end
    for id, n in pairs(ns.TAXI_NODES) do
        local u, v = Geo.FromYards(n[1], n[2], n[3])
        Add(Entry("flight", ns.Flights.Name(id), L.FLIGHT_MASTER, u, v, 8, nil, "TaxiNode_Neutral"))
    end
    for _, e in ipairs(ns.DungeonList()) do
        local entry = Entry("dungeon", e.name, e.raid and L.RAID or L.DUNGEON, e.u, e.v, 7, nil, e.raid and "Raid" or "Dungeon")
        entry.inst = e.inst and ns.Dungeon.Has(e.inst) and e.inst or nil   -- (its map opens)
        Add(entry)
    end
    -- the battlegrounds: no place in the world, their map
    for inst, d in pairs(ns.DUNGEON_MAPS or {}) do
        if d.map then
            local entry = Entry("battleground", ns.Name(d.floors[1][2]), L.BATTLEGROUND, 0.5, 0.5, nil, "Interface\\Icons\\INV_BannerPVP_01")
            entry.inst, entry.nowhere = inst, true
            Add(entry)
        end
    end
    npcIds, npcAt = {}, 1
    for id in pairs(ns.NPCS or {}) do npcIds[#npcIds + 1] = id end
    table.sort(npcIds)
end

local function Static()
    Base()
    AddNpcs(math.huge)
    return static
end

local indexing
local function StartIndex()
    if indexing then return end
    indexing = true
    Base()
    local ticker
    ticker = C_Timer.NewTicker(0.05, function()
        if AddNpcs(400) and ticker then ticker:Cancel() end
    end)
end

ns.Npcs.OnLearn = function(id)
    if npcName[id] then IndexNpc(id) end
end

-- what changes as you play: your pins, the NPCs and townsfolk met that the NPC data lacks, herbs and ore found
-- a quest's English title (the data's), folded: found by it too in another language
local function EnglishTitle(id)
    local q = ns.QUESTS and ns.QUESTS[id]
    return q and q[1] and ns.Fold(q[1]) or nil
end

local function Dynamic()
    local out = {}
    local function Add(e) if e.text and e.u then out[#out + 1] = e end end
    for _, p in pairs(ns.db.pins) do
        local u, v = Geo.ToWorld(p.m, p.x, p.y)
        Add(Entry("pin", p.name, L.MY_PIN, u, v, 10, nil, "Waypoint-MapPin-Untracked"))
    end
    -- every kind of herb and ore (by the item's name in your language): the nearest one
    for _, k in ipairs(ns.NodeKinds()) do
        local e = Entry("node", ns.ItemName(k.item, k.name), k.kind == "herb" and L.HERB or L.ORE, 0, 0, 9,
            k.kind == "herb" and "Interface\\Icons\\INV_Misc_Herb_01" or "Interface\\Icons\\INV_Ore_Copper_01")
        e.node = k   -- (where it grows, only once it matches: thousands of places, for every letter typed)
        Add(e)
    end
    -- the quests you carry: their nearest objective, or who takes them once done
    local marks = ns.QuestMap.Objectives()
    for _, id in ipairs(ns.QuestMap.InLog()) do
        local spawns, game = {}, ns.QuestMap.ByGame(id)
        for _, p in ipairs(game or {}) do spawns[#spawns + 1] = { p.m, p.x, p.y } end
        for _, m in ipairs(marks) do
            if m.quest == id and not (game and ns.QuestMap.Left(m)) then spawns[#spawns + 1] = { m.m, m.x, m.y } end
        end
        if spawns[1] then
            local u, v = Geo.ToWorld(spawns[1][1], spawns[1][2], spawns[1][3])
            local e = Entry("quest", ns.QuestMap.Title(id), L.QUEST, u, v, 9, nil, "QuestNormal")
            e.spawns, e.alt = spawns, EnglishTitle(id)
            Add(e)
        end
    end
    -- the quests you can pick up now (those the map marks with a "!"): where each is given, the nearest first
    if ns.Opt("available") then
        local given = {}
        for _, m in ipairs(ns.QuestMap.Givers()) do
            for _, id in ipairs(m.quests or {}) do
                local g = given[id]
                if not g then
                    g = { spawns = {}, who = m }
                    given[id] = g
                end
                g.spawns[#g.spawns + 1] = { m.m, m.x, m.y }
            end
        end
        for id, g in pairs(given) do
            local u, v = Geo.ToWorld(g.spawns[1][1], g.spawns[1][2], g.spawns[1][3])
            local who = g.who.npc and ns.Npcs.Name(g.who.npc) or (ns.OBJECTS and g.who.object and ns.OBJECTS[g.who.object] and ns.OBJECTS[g.who.object][1])
            local e = Entry("available", ns.QuestMap.Title(id), L.QUEST_TO_TAKE .. (who and (" · " .. who) or ""), u, v, 10,
                nil, g.who.trivial and "TrivialQuests" or "QuestNormal")
            e.spawns, e.questID, e.alt = g.spawns, id, EnglishTitle(id)
            Add(e)
        end
    end
    local met = {}
    for id, s in pairs(ns.Npcs.SeenList()) do
        if Geo.Kind(s.m) then
            local u, v = Geo.ToWorld(s.m, s.x, s.y)
            local e = Entry("npc", s.n, s.t or L.NPC, u, v, 12, NPC_ICON)
            e.npc, e.zone = id, Geo.Name(s.m)
            met[id] = true
            Add(e)
        end
    end
    for key, f in pairs(ns.FolkList()) do
        local npc = tonumber(key:match(":(%d+)$"))
        if not (npc and ((ns.NPCS and ns.NPCS[npc]) or met[npc])) then
            local u, v = Geo.ToWorld(f.m, f.x, f.y)
            Add(Entry("folk", f.name, (f.sub or L["FOLK_" .. f.kind]) .. " · " .. Geo.Name(f.m), u, v, 14,
                ns.FOLK_ICONS[f.kind], ns.FOLK_ATLASES[f.kind]))
        end
    end
    local seen = {}
    for _, g in ipairs(ns.GatherList()) do
        local key = g.mapID .. g.node.name
        if not seen[key] then   -- one entry per kind of herb or ore per zone
            seen[key] = true
            local u, v = Geo.ToWorld(g.mapID, g.node.x, g.node.y)
            Add(Entry("herb", g.node.name, Geo.Name(g.mapID), u, v, 6, g.node.kind == "herb" and "Interface\\Icons\\INV_Misc_Herb_01" or "Interface\\Icons\\INV_Ore_Copper_01"))
        end
    end
    return out
end

-- how good a match is: the name starts with it (0), a word of it does (1), it is inside (2); nil: no match
local function Score(name, want)
    if not name then return end
    local at = name:find(want, 1, true)
    if at == 1 then return 0 end
    if at and name:sub(at - 1, at - 1):match("[%s%p]") then return 1 end
    if at and #want >= 3 then return 2 end
end

-- zones and cities first, then subzones and your pins, dungeons, NPCs and flight masters, townsfolk and herbs
local KIND = { zone = 0, subzone = 1, pin = 1, quest = 1, available = 3, dungeon = 2, battleground = 2, node = 2, npc = 3, flight = 3, folk = 4, herb = 4 }

-- a match's rank (lower first), or nil
local function Rank(kind, key, alt, subKey, want)
    local score = Score(key, want)
    local a = Score(alt, want)
    if a and (not score or a < score) then score = a end
    if not score and Score(subKey, want) then score = 3 end
    return score and (KIND[kind] or 4) * 4 + score
end

local function Match(c, want, found)
    local rank = Rank(c.kind, c.key, c.alt, c.subKey, want)
    if not rank then return end
    if c.node then
        c.spawns = ns.NodeSpawns(c.node.item, c.node.name)
        if not c.spawns[1] then return end
    end
    c.rank = rank
    found[#found + 1] = c
end

function Search.Find(text)
    local want = ns.Fold(text or "")
    wipe(results)
    if #want < 2 then return results end
    local found = {}
    for _, c in ipairs(Static()) do Match(c, want, found) end
    for id, key in pairs(npcName) do
        local rank = Rank("npc", key, npcAlt[id], npcSub[id], want)
        if rank then
            local e = NpcEntry(id)
            e.rank = rank
            found[#found + 1] = e
        end
    end
    for _, c in ipairs(Dynamic()) do Match(c, want, found) end
    -- the nearest first among equals: an NPC at the spawn nearest to you
    local pu, pv = Geo.UnitPosition("player")
    for _, c in ipairs(found) do
        local m, x, y
        if c.npc and #found <= 300 then
            m, x, y = ns.Npcs.Nearest(c.npc)
        elseif c.spawns then
            m, x, y = ns.Npcs.NearestOf(c.spawns)
        end
        if m then
            c.u, c.v = Geo.ToWorld(m, x, y)
            c.zone = Geo.Name(m)
        end
        c.dist = pu and ((c.u - pu) ^ 2 + (c.v - pv) ^ 2) or 0
    end
    table.sort(found, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if a.dist ~= b.dist then return a.dist < b.dist end
        return a.text < b.text
    end)
    for i = 1, math.min(MAX, #found) do results[i] = found[i] end
    return results
end

function Search.Go(c)
    if not c then return end
    if c.inst then   -- a dungeon with its map (over its entrance) or a battleground
        ns.Npcs.Show(nil)
        if not c.nowhere then ns.Map.GoTo(c.u, c.v, math.max(ns.Map.Zoom(), c.zoom or 7)) end
        ns.Dungeon.Open(c.inst, c.text)
    elseif c.npc then
        local m, x, y = ns.Npcs.Nearest(c.npc)
        local u, v = Geo.ToWorld(m, x, y)
        ns.Map.GoTo(u, v, math.max(ns.Map.Zoom(), c.zoom or 10))
        ns.Npcs.Show(c.npc)
    elseif c.kind == "available" then   -- where it is given: the map there, and the arrow
        ns.Npcs.Show(nil)
        ns.Map.GoTo(c.u, c.v, math.max(ns.Map.Zoom(), c.zoom or 10))
        ns.Search.Mark(c.u, c.v, true)
        local m, x, y = Geo.ZoneAt(c.u, c.v)
        if m then ns.Waypoints.Add(m, x, y, c.text, { navigate = true, temp = true }) end
    else
        ns.Npcs.Show(nil)
        if c.mapID then
            ns.Map.GoToMap(c.mapID)
        else
            ns.Map.GoTo(c.u, c.v, c.zoom or 8)
        end
        ns.Search.Mark(c.u, c.v, c.mapID == nil)
    end
    if box then
        box:ClearFocus()
        list:Hide()
    end
end

-- a ring where the search went, for a few seconds
local mark = ns.Pins.New("searchmark", { level = 95, size = 40, mouse = false })
local markUntil = 0
function Search.Mark(u, v, show)
    mark:ReleaseAll()
    if not show then return end
    local pin = mark:Acquire()
    pin.icon:SetTexture("Interface\\Minimap\\UI-Minimap-Ping-Expand")
    pin.icon:SetBlendMode("ADD")
    mark:Place(pin, u, v)
    markUntil = GetTime() + 4
end
ns.On("ZMAP_TICK", function()
    if markUntil > 0 and GetTime() > markUntil then
        markUntil = 0
        mark:ReleaseAll()
    end
end)

--------------------------------------------------------------------------------------------------------------
-- The box, in the window's top bar
--------------------------------------------------------------------------------------------------------------

local function ShowResults()
    local found = Search.Find(box:GetText())
    for i = 1, MAX do
        local b = buttons[i]
        local c = found[i]
        if c then
            local sub = c.zone and ((c.sub or "") .. " · " .. c.zone) or c.sub or ""
            b.text:SetText(c.text)
            b.sub:SetText(sub)
            -- the name over what it is (alone, in the middle), each on its own line and cut short with "..."
            local up = sub ~= "" and 6 or 0
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, up)
            b.text:SetPoint("RIGHT", -4, up)
            local tc = c.coords or FULL
            b.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
            if c.atlas then b.icon:SetAtlas(c.atlas) elseif c.icon then b.icon:SetTexture(c.icon) else b.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01") end
            b.result = c
            b:Show()
        else
            b:Hide()
        end
    end
    list:SetHeight(math.max(1, #found) * ROW + 8)
    list:SetShown(#found > 0 and box:HasFocus())
end

ns.On("ZMAP_CREATED", function(frame)
    box = CreateFrame("EditBox", nil, frame.header, "SearchBoxTemplate")
    box:SetSize(220, 20)
    box:SetPoint("LEFT", frame.header, "LEFT", 70, 0)
    box:SetAutoFocus(false)
    if box.Instructions then box.Instructions:SetText(L.SEARCH) end
    list = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -2)
    list:SetWidth(320)
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    list:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    list:SetBackdropColor(0.05, 0.05, 0.06, 0.97)
    list:SetBackdropBorderColor(0.62, 0.55, 0.38, 1)
    list:Hide()
    for i = 1, MAX do
        local b = CreateFrame("Button", nil, list)
        b:SetSize(310, ROW)
        b:SetPoint("TOPLEFT", 5, -4 - (i - 1) * ROW)
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(22, 22)
        b.icon:SetPoint("LEFT", 2, 0)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")   -- (placed by ShowResults)
        b.text:SetJustifyH("LEFT")
        b.text:SetWordWrap(false)
        b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        b.sub:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -2)
        b.sub:SetPoint("TOPRIGHT", b.text, "BOTTOMRIGHT", 0, -2)
        b.sub:SetJustifyH("LEFT")
        b.sub:SetWordWrap(false)
        b:SetScript("OnClick", function(self) Search.Go(self.result) end)
        buttons[i] = b
    end
    box:HookScript("OnTextChanged", ShowResults)
    box:HookScript("OnEditFocusGained", function()
        StartIndex()
        ShowResults()
    end)
    box:HookScript("OnEditFocusLost", function() C_Timer.After(0.2, function() list:Hide() end) end)
    box:SetScript("OnEnterPressed", function() Search.Go(results[1]) end)
    box:HookScript("OnEscapePressed", function() box:ClearFocus() list:Hide() end)
end)

ns.commands.buscar = function(text)
    ns.Map.Open()
    local found = Search.Find(text)
    if found[1] then Search.Go(found[1]) else ns.Print(L.NOTHING_FOUND:format(text)) end
end
ns.commands.search = ns.commands.buscar
