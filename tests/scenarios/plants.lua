-- Felwood's plants: every place of each, one switch for all and one for each kind, what a mark says and does; no quest
-- mark of theirs besides.
START()
local Geo = ZNS.Geo
local MAP = ZNS.PLANT_MAP
OPEN()
local function Look(zoom)
    local u, v = Geo.ToWorld(MAP, 0.5, 0.5)
    ZNS.Map.GoTo(u, v, zoom)
    FRAMES(120)
end
local function Shown()
    local count, out = {}, {}
    for _, pin in ipairs(PINS("plants")) do count[pin.plant[1]] = (count[pin.plant[1]] or 0) + 1 end
    for _, plant in ipairs(ZNS.PLANTS) do out[#out + 1] = count[plant[1]] or 0 end
    return table.concat(out, " ")
end
Look(9)
OUT("in felwood: " .. Shown())

-- where they stand in the world (yards, from cMaNGOS), and no two in one place
local pins, off, close = PINS("plants"), 0, 0
for i, spot in pairs({ [1] = { 6900, -2033.33 }, [11] = { 6600, -800 }, [15] = { 6666.66, -1200 }, [30] = { 4066.66, -1233.34 } }) do
    local wx, wy = Geo.ToYards(1, pins[i].u, pins[i].v)
    off = math.max(off, math.abs(wx - spot[1]), math.abs(wy - spot[2]))
end
for i, a in ipairs(pins) do
    for j = i + 1, #pins do
        if Geo.Yards(1, a.u, a.v, pins[j].u, pins[j].v) < 60 then close = close + 1 end
    end
end
OUT(("in the world: off by less than a yard %s; closer than 60 yards: %d"):format(tostring(off < 1), close))
OUT("tooltip: " .. HOVER(pins[1]))
OUT("another: " .. HOVER(pins[11]))
pins[1].scripts.OnClick(pins[1], "LeftButton")
local goal = ZNS.Waypoints.Pin(ZNS.Waypoints.Active())
OUT(("click: arrow to %s, on the spot %s"):format(tostring(goal and goal.name), tostring(goal ~= nil and math.abs(goal.x - 0.6391) < 0.0005)))

-- the switches: one kind, all of them, and the rows under the layer only while it is on
local before = ZNS.LayerTexts()
ZNS.SetOpt("windblossoms", false)
OUT("without windblossoms: " .. Shown())
ZNS.SetOpt("plants", false)
OUT("layer off: " .. Shown())
local after = ZNS.LayerTexts()
OUT(("rows: %s | then: %s"):format(before:match("Plantas de Frondavil.*") or "?", after:match("Plantas de Frondavil.*") or "?"))
ZNS.SetOpt("plants", true)
OUT("on again: " .. Shown())
ZNS.SetOpt("windblossoms", true)
Look(3)
OUT("far away: " .. Shown())

-- their quests stay off the map, with every kind of quest shown
STATE.player.level = 60
for _, key in ipairs({ "available", "trivial", "repeatable" }) do ZNS.SetOpt(key, true) end
Look(9)
local marks = 0
for _, m in ipairs(ZNS.QuestMap.Givers()) do
    for _, id in ipairs(m.quests or {}) do
        for _, plant in ipairs(ZNS.PLANTS) do if ZNS.QUESTS[id][1] == ZNS.QUESTS[plant.quest][1] then marks = marks + 1 end end
    end
end
OUT("quest marks of theirs: " .. marks)
OUT("errors " .. #STATE.errors)
