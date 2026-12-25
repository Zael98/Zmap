-- How to get there: the quickest way from where you are to a point, on foot (or riding), by the flights you
-- know, your faction's boats, zeppelins and airships, the Deeprun Tram, the portals, your hearthstone and the
-- teleports you can cast. Drawn on the map a leg at a time, listed with its times, and the arrow leads you leg by
-- leg (each leg's end reached, the next).
local _, ns = ...
local L, Geo = ns.L, ns.Geo
local R = {}
ns.Route = R

local CROSSING = 240      -- seconds a boat or zeppelin takes, waiting for it included (about)
local TRAM_RIDE = 120     -- seconds the Deeprun Tram takes, waiting for it included (about)
local PORTAL = 10         -- seconds a portal takes (about)
local CAST = 20           -- seconds a hearthstone or a teleport takes: the cast and the loading screen (about)
local TAKE_OFF = 10       -- seconds lost at each flight master
local REACHED = 40        -- yards from a leg's end that count as there
local JUMP_REACHED = 250  -- (where a hearthstone or a teleport lands is known about)
local HEARTHSTONE, ASTRAL_RECALL = 6948, 556
local ISLANDS = { [1438] = "teldrassil", [1457] = "teldrassil" }   -- zones you cannot walk out of
local TREE_FOOT = 8950    -- (Rut'theran Village, south of these yards, is at the tree's foot: only its portal goes up)
local COLORS = { walk = { 1, 1, 1 }, fly = { 1, 0.82, 0.1 }, boat = { 0.35, 0.68, 1 }, zeppelin = { 1, 0.5, 0.2 },
    airship = { 0.75, 0.6, 1 }, tram = { 0.8, 0.8, 0.8 } }

local lines = ns.Pins.Lines()
local route     -- { legs = { { mode, from = point, to = point, seconds, name } }, seconds, step, dest }
local panel

local function Island(p)
    local u, v = Geo.FromYards(p.instance, p.x, p.y)
    local mapID = u and Geo.ZoneAt(u, v)
    local island = mapID and ISLANDS[mapID] or "main"
    return island == "teldrassil" and p.x < TREE_FOOT and "rut'theran" or island
end

--------------------------------------------------------------------------------------------------------------
-- Your hearthstone and your teleports
--------------------------------------------------------------------------------------------------------------

-- seconds until a cooldown is over (0: ready)
local function Remaining(start, duration)
    if ns.IsSecret(start, duration) or not start or not duration or duration == 0 then return 0 end
    return math.max(0, start + duration - GetTime())
end

-- seconds until you can go home (your hearthstone, or a shaman's Astral Recall); nil: you cannot
local function HomeWait()
    local wait
    local count = C_Item and C_Item.GetItemCount and C_Item.GetItemCount(HEARTHSTONE) or (GetItemCount and GetItemCount(HEARTHSTONE)) or 0
    if count > 0 then
        local cooldown = C_Container and C_Container.GetItemCooldown or GetItemCooldown
        wait = cooldown and Remaining(cooldown(HEARTHSTONE)) or 0
    end
    if ns.You.Knows(ASTRAL_RECALL) and C_Spell and C_Spell.GetSpellCooldown then
        local cd = C_Spell.GetSpellCooldown(ASTRAL_RECALL)
        local w = cd and Remaining(cd.startTime, cd.duration) or 0
        if not wait or w < wait then wait = w end
    end
    return wait
end

-- the data's innkeeper in the place your hearthstone names (its subzone, or its city)
local function InnkeeperAt(bind)
    local want = ns.Fold(bind)
    for _, f in ipairs(ns.Npcs.Townsfolk()) do
        if f.kind == "innkeeper" and Geo.Kind(f.m) then
            local match = ns.Fold(Geo.Name(f.m)) == want
            for _, o in ipairs(not match and Geo.Overlays(f.m) or {}) do
                if Geo.InOverlay(o, f.x, f.y) then
                    for _, a in ipairs(o[5]) do
                        if ns.AREAS[a] and ns.Fold(ns.Name(ns.AREAS[a])) == want then match = true end
                    end
                end
            end
            if match then
                local instance = Geo.Instance(f.m)
                local x, y = Geo.ToYards(instance, Geo.ToWorld(f.m, f.x, f.y))
                return { instance = instance, x = x, y = y, name = bind }
            end
        end
    end
end

-- your inn: where you stood when you made it your home, else its innkeeper (nil: not known)
function R.Home()
    local bind = GetBindLocation and GetBindLocation()
    if ns.IsSecret(bind) or not bind or bind == "" then return end
    local h = ns.char.home
    if h and h.name == bind then return { instance = h.instance, x = h.x, y = h.y, name = bind } end
    return InnkeeperAt(bind)
end

ns.On("HEARTHSTONE_BOUND", function()
    local px, py, instance = Geo.PlayerYards()
    local bind = GetBindLocation and GetBindLocation()
    if px and bind then ns.char.home = { instance = instance, x = px, y = py, name = bind } end
end)

local function SpellName(spell)
    return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell) or (GetSpellInfo and GetSpellInfo(spell)) or tostring(spell)
end

-- a teleport you know and can cast now (its reagent in your bags)
local function CanCast(spell)
    if not ns.You.Knows(spell) then return false end
    if C_Spell and C_Spell.IsSpellUsable then return (C_Spell.IsSpellUsable(spell)) == true end
    return IsUsableSpell and (IsUsableSpell(spell)) == true or false
end

--------------------------------------------------------------------------------------------------------------
-- The way
--------------------------------------------------------------------------------------------------------------

-- Every place the way can go through: { { instance, x, y, name, island }, ... }; and the links between two of them that
-- are not on foot: [place] = { { to, seconds, mode, name }, ... }
local function Net(start, dest)
    local places, links = { start, dest }, {}
    local function Place(at, name)   -- (at: { instance, x, y }, as the data has them)
        local p = { instance = at[1], x = at[2], y = at[3], name = name }
        places[#places + 1] = p
        return p
    end
    local function Link(a, b, seconds, mode, name)
        links[a] = links[a] or {}
        table.insert(links[a], { b, seconds, mode, name })
    end
    local nodes, hops = ns.Flights.Network()
    local fly = {}   -- [flight node] = its place
    for id, n in pairs(nodes) do fly[id] = Place(n, ns.Flights.Name(id)) end
    for _, h in ipairs(hops) do Link(fly[h[1]], fly[h[2]], h[3] + TAKE_OFF, "fly") end
    for _, t in ipairs(ns.TRANSPORTS) do
        if ns.You.Side(t[2]) then
            local name, docks = ns.Name(t[6]), {}
            for i, d in ipairs(t[5]) do docks[i] = Place(d, L.DOCK:format(name)) end
            for i, d in ipairs(docks) do   -- (back and forth between two; of more, one way round, calling at each in turn)
                Link(d, docks[i % #docks + 1], CROSSING, t[1], name)
            end
        end
    end
    if ns.TRAM and ns.You.Side("A") then   -- (its doors are in Stormwind and Ironforge)
        local name = ns.Name(ns.TRAM.names)
        local a, b = Place(ns.TRAM[1], name), Place(ns.TRAM[2], name)
        Link(a, b, TRAM_RIDE, "tram", name)
        Link(b, a, TRAM_RIDE, "tram", name)
    end
    for _, p in ipairs(ns.Portals()) do
        local name = ("%s (%s)"):format(L.PORTAL, p.name)
        local a, b = Place(p.from, name), Place(p.to, name)
        Link(a, b, PORTAL, "portal", p.name)
        if p.both then Link(b, a, PORTAL, "portal", p.name) end
    end
    -- from where you are: home, and the teleports you can cast
    local wait = HomeWait()
    local home = wait and R.Home()
    if home then
        places[#places + 1] = home
        Link(start, home, wait + CAST, "hearth", home.name)
    end
    for spell, t in pairs(ns.TELEPORTS or {}) do
        if CanCast(spell) then
            local name = SpellName(spell)
            Link(start, Place(t, name), CAST, "teleport", name)
        end
    end
    for _, p in ipairs(places) do p.island = Island(p) end
    return places, links
end

-- the quickest way: { legs }, seconds (nil: there is none)
local WALK = { nil, nil, "walk" }
local function Plan(start, dest)
    local places, links = Net(start, dest)
    local speed = ns.You.Speed()
    local seconds, steps = ns.Quickest(start, dest, function(a, Way)
        for _, b in ipairs(places) do
            if a ~= b and a.instance == b.instance and a.island == b.island then
                Way(b, math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) / speed, WALK)
            end
        end
        for _, k in ipairs(links[a] or {}) do Way(k[1], k[2], k) end
    end)
    if not seconds then return end
    local legs = {}
    for _, step in ipairs(steps) do
        local last, mode, name = legs[#legs], step[4][3], step[4][4]
        if last and last.mode == "fly" and mode == "fly" then   -- (the hops of one flight are one leg)
            last.to, last.seconds = step[2], last.seconds + step[3]
        else
            legs[#legs + 1] = { mode = mode, from = step[1], to = step[2], seconds = step[3], name = name }
        end
    end
    -- a few steps on foot (to the flight master you stand by) are no leg
    for i = #legs, 1, -1 do
        local leg = legs[i]
        if leg.mode == "walk" and #legs > 1 and (leg.from.x - leg.to.x) ^ 2 + (leg.from.y - leg.to.y) ^ 2 < REACHED * REACHED then
            table.remove(legs, i)
        end
    end
    return legs, seconds
end

--------------------------------------------------------------------------------------------------------------
-- On the map and on screen
--------------------------------------------------------------------------------------------------------------

local JUMPS = { hearth = true, teleport = true, portal = true }   -- (no way between their ends: you appear at the other)

local function StepText(leg)
    if leg.mode == "walk" then return L.WAY_WALK:format(leg.to.name) end
    if leg.mode == "fly" then return L.WAY_FLY:format(leg.from.name, leg.to.name) end
    if leg.mode == "hearth" then
        local wait = leg.seconds - CAST
        if wait >= 1 then return L.WAY_HEARTH_WAIT:format(ns.Duration(wait), leg.to.name) end
        return L.WAY_HEARTH:format(leg.to.name)
    end
    if leg.mode == "teleport" then return L.WAY_TELEPORT:format(leg.name or "") end
    if leg.mode == "portal" then return L.WAY_PORTAL:format(leg.name or "") end
    return L.WAY_SAIL:format(leg.name or "")
end

local function Draw()
    if not ns.Map.Frame() then return end   -- (the map not made yet: drawn when it opens)
    lines:Clear()
    if not route then return end
    for i, leg in ipairs(route.legs) do
        local c = COLORS[leg.mode] or COLORS.walk
        local u1, v1 = Geo.FromYards(leg.from.instance, leg.from.x, leg.from.y)
        local u2, v2 = Geo.FromYards(leg.to.instance, leg.to.x, leg.to.y)
        if u1 and u2 and not JUMPS[leg.mode] then
            local done = i < route.step
            local way = leg.mode ~= "walk" and ns.Sailings.Between(leg.from, leg.to)   -- (by sea, not over the land)
            lines:AddPath(way or { u1, v1, u2, v2 }, c[1], c[2], c[3], done and 0.3 or 0.95, leg.mode == "walk" and 2 or 3)
        end
    end
end

local function Panel()
    if not ns.Map.Frame() then return end
    if not panel then
        panel = ns.MapPanel(0.92)
        panel:SetWidth(260)
        panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        panel.title:SetPoint("TOPLEFT", 10, -9)
        panel.title:SetPoint("RIGHT", -30, 0)
        panel.title:SetJustifyH("LEFT")
        ns.CloseButton(panel, function() R.Clear() end)
        panel.rows = {}
    end
    if not route then
        panel:Hide()
        return
    end
    panel:ClearAllPoints()   -- (left of the quest log, when it is open)
    local right = ns.QuestPanel.Shown() and ns.QuestPanel.Width() or 0   -- (0: the log is on the left side)
    panel:SetPoint("TOPRIGHT", right > 0 and -(right + 12) or -6, -6)
    panel.title:SetText(L.WAY_TITLE:format(route.dest.name or "?", ns.Duration(route.seconds)))
    for _, row in ipairs(panel.rows) do row:Hide() end
    local y = -30
    for i, leg in ipairs(route.legs) do
        local row = panel.rows[i]
        if not row then
            row = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row:SetJustifyH("LEFT")
            panel.rows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 10, y)
        row:SetPoint("RIGHT", -8, 0)
        row:SetText(("%d. %s  |cff999999%s|r"):format(i, StepText(leg), ns.Duration(leg.seconds)))
        if i < route.step then row:SetTextColor(0.5, 0.5, 0.5)
        elseif i == route.step then row:SetTextColor(1, 0.82, 0)
        else row:SetTextColor(1, 1, 1) end
        row:Show()
        y = y - 16
    end
    panel:SetHeight(-y + 8)
    panel:Show()
end

-- the arrow to the current leg's end
local function Guide()
    local leg = route and route.legs[route.step]
    if not leg then return end
    local u, v = Geo.FromYards(leg.to.instance, leg.to.x, leg.to.y)
    ns.Arrow.SetTarget({ instance = leg.to.instance, u = u, v = v, name = StepText(leg) })
end

local function Show()
    Draw()
    Panel()
    Guide()
end

function R.Clear()
    route = nil
    lines:Clear()
    if panel then panel:Hide() end
    ns.Arrow.Clear()
end

-- plan the way to a map point (u, v) and lead there; false if there is none from here
function R.To(u, v, name)
    local px, py, instance = Geo.PlayerYards()
    if not px then
        ns.Print(L.WAY_NO_POSITION)
        return false
    end
    local mapID = Geo.ZoneAt(u, v)
    local dx, dy = Geo.ToYards(Geo.Instance(mapID), u, v)
    if not dx then return false end
    local start = { instance = instance, x = px, y = py, name = L.WAY_HERE }
    local dest = { instance = Geo.Instance(mapID), x = dx, y = dy, name = name or Geo.Name(mapID) }
    local legs, seconds = Plan(start, dest)
    if not legs then
        ns.Print(L.WAY_NONE)
        return false
    end
    route = { legs = legs, seconds = seconds, step = 1, dest = dest }
    Show()
    return true
end

function R.Current() return route end

-- each leg's end reached: the next (checked every second)
local function Check()
    if not route then return end
    local leg = route.legs[route.step]
    local px, py, instance = Geo.PlayerYards()
    if not (leg and px) or instance ~= leg.to.instance then return end
    local reach = JUMPS[leg.mode] and JUMP_REACHED or REACHED
    if (px - leg.to.x) ^ 2 + (py - leg.to.y) ^ 2 < reach * reach then
        route.step = route.step + 1
        if route.step > #route.legs then
            ns.Print(L.ARRIVED:format(route.dest.name or ""))
            PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_SUPER_TRACK_OFF)
            R.Clear()
            return
        end
        ns.Print(StepText(route.legs[route.step]))
        Show()
    end
end
R.Check = Check

ns.On("PLAYER_LOGIN", function() C_Timer.NewTicker(1, function() ns.Safe(Check) end) end)
ns.On("ZMAP_SHOW", function() if route then Draw(); Panel() end end)
ns.On("ZMAP_PANELS", function() if route then Panel() end end)
ns.On("ZMAP_MENU", function(root, u, v, mapID)
    if mapID then root:CreateButton(L.MENU_ROUTE_HERE, function() R.To(u, v) end) end
end)
