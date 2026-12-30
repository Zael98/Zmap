-- How to get there: the quickest way from where you are to a point, on foot (or riding), by the flights you
-- know, your faction's boats, zeppelins and airships, the Deeprun Tram, the portals, your hearthstone and the
-- teleports you can cast. Drawn on the map a leg at a time, listed with its times, and the arrow leads you leg by
-- leg (each leg's end reached, the next). RoutePlan.lua works it out.
local _, ns = ...
local L, Geo = ns.L, ns.Geo
local R = {}
ns.Route = R

R.CAST = 20               -- seconds a hearthstone or a teleport takes: the cast and the loading screen (about)
R.REACHED = 40            -- yards from a leg's end that count as there
local JUMP_REACHED = 250  -- (where a hearthstone or a teleport lands is known about)
local COLORS = { walk = { 1, 1, 1 }, fly = { 1, 0.82, 0.1 }, boat = { 0.35, 0.68, 1 }, zeppelin = { 1, 0.5, 0.2 },
    airship = { 0.75, 0.6, 1 }, tram = { 0.8, 0.8, 0.8 } }

local lines = ns.Pins.Lines()
local route     -- { legs = { { mode, from = point, to = point, seconds, name } }, seconds, step, dest }
local panel

--------------------------------------------------------------------------------------------------------------
-- On the map and on screen
--------------------------------------------------------------------------------------------------------------

local JUMPS = { hearth = true, teleport = true, portal = true }   -- (no way between their ends: you appear at the other)

local function StepText(leg)
    if leg.mode == "walk" then return L.WAY_WALK:format(leg.to.name) end
    if leg.mode == "fly" then return L.WAY_FLY:format(leg.from.name, leg.to.name) end
    if leg.mode == "hearth" then
        local wait = leg.seconds - R.CAST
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
    local legs, seconds = R.Plan(start, dest)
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
    local reach = JUMPS[leg.mode] and JUMP_REACHED or R.REACHED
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
