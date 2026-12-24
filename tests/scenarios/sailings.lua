-- The lines of the boats, zeppelins and airships: dotted from dock to dock as on the game's loading screens, round the
-- land and not straight over it, evenly at every zoom, for the vessels you can take; and the arrow's way by boat goes
-- the same way.
START()
STATE.player.level = 60
OPEN()
DRAG(0.5, 0.5, 0.52, 0.52)   -- (the map no longer follows you: it stays where it is put)
local W, H = ZNS.Geo.W, ZNS.Geo.H
local P = PROVIDER("sailings")
local function View(u, v, z)
    ZNS.Map.SetView(u * W, v * H, z)
    FRAMES(3)
end
-- the dots on the map: { x, y, size } (world units)
local function Dots()
    local out = {}
    if P.frame:IsShown() then
        for _, w in ipairs(ALL_WIDGETS) do
            if w.kind == "Texture" and w.parent == P.frame and w.shown then
                out[#out + 1] = { w.points.CENTER.x, -w.points.CENTER.y, w.w }
            end
        end
    end
    return out
end
local function Lines()
    local out = {}
    for _, w in ipairs(ALL_WIDGETS) do if w.kind == "Line" and w.shown then out[#out + 1] = w end end
    return out
end
local function Near(list, u, v, r)
    local n = 0
    for _, d in ipairs(list) do if math.sqrt((d[1] - u * W) ^ 2 + (d[2] - v * H) ^ 2) < r then n = n + 1 end end
    return n
end
local function At(dock) return ZNS.Geo.FromYards(dock[1], dock[2], dock[3]) end
-- some transports alone, on the map at once
local all, routes = ZNS.TRANSPORTS, {}
for _, t in ipairs(all) do routes[t[3]] = t end
local function Only(list)
    ZNS.TRANSPORTS = list
    PROVIDER("transports"):Update()
    P:Update()
end

-- the data: a line for every route, each from and to docks it has
local known, wrong = 0, 0
for _, t in ipairs(all) do
    if ZNS.SAILINGS[t[3]] then known = known + 1 end
    for _, leg in ipairs(ZNS.SAILINGS[t[3]] or {}) do
        if not (t[5][leg[1]] and t[5][leg[2]] and leg[1] ~= leg[2] and #leg[3] % 2 == 0) then wrong = wrong + 1 end
    end
end
OUT(("data: without a line %d, wrong %d"):format(#all - known, wrong))

ZNS.SetOpt("objectives", false)   -- (their areas have outlines)
View(0.5, 0.5, 1)
OUT("the whole world: dots " .. #Dots())
View(0.5, 0.5, 1.5)
OUT(("alliance: dots %d, other lines %d"):format(#Dots(), #Lines()))
for _, key in ipairs({ "boats", "zeppelins", "airships" }) do ZNS.SetOpt(key, false) end
OUT("layers off: dots " .. #Dots())
for _, key in ipairs({ "boats", "zeppelins", "airships" }) do ZNS.SetOpt(key, true) end

-- the boats to Auberdine round Kalimdor in the north: nothing of them in the straight way's middle; and they share
-- their row of dots: none on another
View(0.30, 0.30, 2)
local here, close = Dots(), 0
for i, a in ipairs(here) do
    for j = i + 1, #here do
        if math.sqrt((a[1] - here[j][1]) ^ 2 + (a[2] - here[j][2]) ^ 2) * ZNS.Map.K() < 7.9 then close = close + 1 end
    end
end
OUT(("north of kalimdor: dots %s, on another %d; across ashenvale: %d"):format(tostring(Near(here, 0.286, 0.163, 12) > 0), close,
    Near(here, 0.27, 0.36, 30)))

-- every route by itself: from its first dock to its last, a dot at one end and one near the other
local missing = 0
ZNS.SetOpt("horde", true)
View(0.5, 0.5, 1.31)
for _, t in ipairs(all) do
    do
        Only({ t })
        View(0.5, 0.5, 1.31)
        for _, leg in ipairs(ZNS.SAILINGS[t[3]] or {}) do
            for i = 1, 2 do
                local u, v = At(t[5][leg[i]])
                View(u, v, 4)
                if Near(Dots(), u, v, 18.1 / ZNS.Map.K()) == 0 then missing = missing + 1 end
            end
        end
    end
end
OUT("from dock to dock: missing " .. missing)
-- along the coast: Menethil Harbor - Southshore goes round, as it sails
Only({ routes["Menethil Harbor - Southshore - Auberdine"] })
View(0.745, 0.41, 5)
OUT("menethil to southshore: round the coast " .. tostring(Near(Dots(), 0.752, 0.405, 3) > 0))

-- one alone: even gaps on screen at any zoom, and closer in the dots there stay where they are
local one = routes["Booty Bay - Ratchet"]
Only({ one })
local least, most, moved, odd, last = 99, 0, 0, 0, nil
for _, z in ipairs({ 1.3, 1.6, 2, 2.7, 4, 7, 12, 30, 128 }) do
    View(0.5256, 0.7485, z)
    local now, k = Dots(), ZNS.Map.K()
    for _, d in ipairs(now) do if math.abs(d[3] * k - 9) > 0.01 then odd = odd + 1 end end
    for i = 2, #now do
        local gap = math.sqrt((now[i][1] - now[i - 1][1]) ^ 2 + (now[i][2] - now[i - 1][2]) ^ 2) * k
        least, most = math.min(least, gap), math.max(most, gap)
    end
    local left, top, right, bottom = ZNS.Map.ViewRect()
    for _, d in ipairs(last or {}) do
        if d[1] > left and d[1] < right and d[2] > top and d[2] < bottom and Near(now, d[1] / W, d[2] / H, 0.01) == 0 then moved = moved + 1 end
    end
    last = now
end
OUT(("gaps: %s, moved %d, of another size %d, at the closest dots %s"):format(tostring(least > 8.5 and most < 18.1), moved, odd, tostring(#last > 0 and #last < 250)))
-- a route the data has no line for: straight, but dotted
Only({ { one[1], one[2], "Nowhere", one[4], one[5], one[6] } })
View(0.5, 0.65, 1.3)
local u, v = At(one[5][1])
local u2, v2 = At(one[5][2])
OUT(("no line known: dots %s, one in the middle %s"):format(tostring(#Dots() > 20), tostring(Near(Dots(), (u + u2) / 2, (v + v2) / 2, 10) > 0)))
Only(all)

ZNS.char.travel = nil   -- (each faction as it comes)
-- the horde: its zeppelins, not the alliance's boats
STATE.player.faction = "Horde"
View(0.5, 0.5, 1.3)
Only(all)
local horde = Dots()
OUT(("horde: orgrimmar - undercity %s, menethil - theramore %s"):format(tostring(Near(horde, 0.5238, 0.3188, 12) > 0), tostring(Near(horde, 0.455, 0.6178, 8) > 0)))
STATE.player.faction = "Alliance"
Only(all)

-- the arrow's way: by the boat, along the same line; and back the same way
ZNS.char.flights = nil
local function Way(wx, wy, inst, x, y)
    STATE.player.wx, STATE.player.wy, STATE.player.inst = wx, wy, 0
    local du, dv = ZNS.Geo.FromYards(inst, x, y)
    ZNS.Route.To(du, dv, "destino")
    local top, longest, modes = 1, 0, {}
    for _, w in ipairs(Lines()) do
        top = math.min(top, math.abs(w.p1[2]) / H)
        longest = math.max(longest, math.sqrt((w.p1[1] - w.p2[1]) ^ 2 + (w.p1[2] - w.p2[2]) ^ 2) / W)
    end
    for _, leg in ipairs(ZNS.Route.Current().legs) do modes[#modes + 1] = leg.mode end
    ZNS.Route.Clear()
    return ("%s, round kalimdor %s, straight across %s"):format(table.concat(modes, ","), tostring(top < 0.18), tostring(longest > 0.1))
end
OUT("stormwind to auberdine: " .. Way(-8640, 1330, 1, 6420, 830))
local function Between(name, i, j)
    local docks = routes[name][5]
    local a, b = docks[i], docks[j]
    return ZNS.Sailings.Between({ instance = a[1], x = a[2], y = a[3] }, { instance = b[1], x = b[2], y = b[3] }) ~= nil
end
OUT(("between docks: there %s, back %s; menethil to southshore %s, and back, the other way round: %s"):format(tostring(Between(one[3], 1, 2)),
    tostring(Between(one[3], 2, 1)), tostring(Between("Menethil Harbor - Southshore - Auberdine", 1, 2)),
    tostring(Between("Menethil Harbor - Southshore - Auberdine", 2, 1))))
OUT("errors " .. #STATE.errors)
