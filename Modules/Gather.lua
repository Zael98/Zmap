-- Herbs, ore and fishing pools on the map: those of the data for the professions you have (GatherNodes.lua), and those
-- you or your guild found (GatherFinds.lua).
local _, ns = ...
local L, Geo, Nodes = ns.L, ns.Geo, ns.Nodes
local ICONS = ns.NODE_ICONS

local MAX_PINS = 600
local DATA_MIN_ZOOM = 5   -- the data's nodes: there are thousands, so only from a zone's view in

local P = ns.Pins.New("gather", { land = true, level = 30, size = 16, minZoom = 3, cull = true, options = { "herbs", "ore", "fishPools" } })

function P:Shown()
    return (ns.Opt("herbs") or ns.Opt("ore") or ns.Opt("fishPools")) and ns.Map.Zoom() >= self.minZoom
end

function P:OnCreate(pin)
    pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

-- the data's nodes in view: where each is (its zone, its packed list, its place in it), kept from one refresh to
-- the next (thousands of them as the view zooms: none is made a table, only those shown, in their pin's)
local inMap, inList, inAt = {}, {}, {}

function P:Refresh()
    self:ReleaseAll()
    local u0, v0, u1, v1 = ns.Pins.ViewBox()
    local count = 0
    -- what you and your guild found first: few, and what is really there (the data's thousands fill the rest)
    for mapID, list in pairs(ns.db.nodes) do
        if Geo.Meets(mapID, u0, v0, u1, v1) then
            for i, n in ipairs(list) do
                if Nodes.Wanted(n.kind) then
                    local u, v = Geo.ToWorld(mapID, n.x, n.y)
                    if u > u0 and u < u1 and v > v0 and v < v1 and count < MAX_PINS then
                        count = count + 1
                        local pin = self:Acquire()
                        pin.icon:SetTexture(ICONS[n.kind])
                        pin.icon:SetDesaturated(false)
                        pin.icon:SetAlpha(1)
                        pin.data, pin.node, pin.mapID, pin.index = nil, n, mapID, i
                        self:Place(pin, u, v)
                    end
                end
            end
        end
    end
    if ns.Map.Zoom() >= DATA_MIN_ZOOM then
        local found = 0
        if Nodes.Wanted("herb") or Nodes.Wanted("ore") or Nodes.Wanted("fish") then
            for mapID in pairs(Nodes.Zones()) do
                if Geo.Meets(mapID, u0, v0, u1, v1) then
                    local p = Nodes.Of(mapID)
                    for i = 1, #p, 5 do
                        local u, v = p[i], p[i + 1]
                        if u > u0 and u < u1 and v > v0 and v < v1 and Nodes.Shown(ns.OBJECTS[p[i + 4]]) then
                            found = found + 1
                            inMap[found], inList[found], inAt[found] = mapID, p, i
                        end
                    end
                end
            end
        end
        -- at most MAX_PINS of them, every k-th (as Pins.Spread)
        local room = MAX_PINS - count
        local step = found > room and found / room or 1
        for k = 1, math.min(found, room) do
            local j = math.floor((k - 1) * step) + 1
            count = count + 1
            local pin = self:Acquire()
            local n = Nodes.Fill(inMap[j], inList[j], inAt[j], pin.nodeData)
            pin.nodeData = n
            pin.icon:SetTexture(ns.ItemIcon(n.item, n.kind))
            local reach = Nodes.CanGather(n.kind, n.skill)
            pin.icon:SetDesaturated(not reach)
            pin.icon:SetAlpha(reach and 1 or 0.6)
            pin.data, pin.node, pin.mapID, pin.index = n, nil, n.m, nil
            self:Place(pin, n.u, n.v)
        end
        for k = found + 1, #inMap do inMap[k], inList[k], inAt[k] = nil, nil, nil end   -- (let go of the rest)
    end
end

function P:Tooltip(pin, tip)
    if pin.data then
        local d = pin.data
        local o = ns.OBJECTS[d.object]
        if d.kind == "fish" then
            tip:SetText(ns.PoolName(d.object), 1, 1, 1)
            tip:AddLine(L.FISH_POOL, 0.7, 0.7, 0.7)
        else
            tip:SetText(ns.ItemName(d.item, o[1]), 1, 1, 1)
            tip:AddLine(d.kind == "herb" and L.HERB or L.ORE, 0.7, 0.7, 0.7)
            local r, g, b = 0.4, 1, 0.4
            if not Nodes.CanGather(d.kind, d.skill) then r, g, b = 1, 0.4, 0.4 end
            tip:AddLine(L.NEEDS_SKILL:format(d.skill, d.kind == "herb" and L.HERBALISM or L.MINING), r, g, b)
        end
        ns.Hint(tip, Geo.Where(pin.mapID, d.x, d.y))
        ns.Hint(tip, L.CLICK_NAVIGATE)
        return
    end
    local n = pin.node
    tip:SetText(n.name, 1, 1, 1)
    tip:AddLine(n.kind == "fish" and L.FISH_POOL or n.kind == "herb" and L.HERB or L.ORE, 0.7, 0.7, 0.7)
    if n.n and n.n > 0 then tip:AddLine(L.GATHERED_TIMES:format(n.n), 1, 0.82, 0) end
    if n.by then tip:AddLine(L.FOUND_BY:format(n.by), 0.6, 0.8, 1) end
    ns.Hint(tip, L.NODE_HINT)
end

function P:OnClick(pin, button)
    if pin.data then
        if button == "LeftButton" then
            local d = pin.data
            ns.Waypoints.Go(pin.mapID, d.x, d.y, ns.ItemName(d.item, ns.OBJECTS[d.object][1]))
        end
    elseif button == "RightButton" and IsShiftKeyDown() then
        table.remove(ns.db.nodes[pin.mapID], pin.index)
        P:Update()
    end
end

-- (none on the minimap: the data knows every place a herb or vein can grow, most of them empty at any time, and
-- only the game's own tracking, Find Herbs and Find Minerals, shows the ones there to gather now)

ns.On("SKILL_LINES_CHANGED", function() P:Update() end)   -- (types you could not gather may be shown now)
ns.On("ZMAP_FINDS", function() P:Update() end)   -- (you or a guildmate found one, GatherFinds.lua)
