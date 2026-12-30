-- NPCs on the map: the rares, and every place the NPC the search went to stands.
local _, ns = ...
local L, Geo = ns.L, ns.Geo
local N = ns.Npcs

local NPCS = ns.NPCS or {}

local rares = ns.Pins.New("rares", { land = true, level = 32, size = 20, option = "rares", minZoom = 2.6, cull = true })
local rareList

function rares:Refresh()
    self:ReleaseAll()
    if not rareList then
        rareList = {}
        for id in pairs(NPCS) do
            if N.Rare(id) then
                for _, s in ipairs(N.Places(id)) do rareList[#rareList + 1] = { id = id, m = s[1], x = s[2], y = s[3] } end
            end
        end
    end
    local u0, v0, u1, v1 = ns.Pins.ViewBox()
    -- one icon for a rare's places that would lie on top of each other at this zoom (closer in, they part):
    -- some roam a long way and the data has them all along it
    local apart = (self.size * (ns.Opt("iconScale") or 1) / ns.Map.K()) ^ 2   -- (squared, in world units)
    local placed = {}   -- [id] = { x, y, x, y, ... } its icons so far
    for _, r in ipairs(rareList) do
        local u, v = Geo.ToWorld(r.m, r.x, r.y)
        local clear = u > u0 and u < u1 and v > v0 and v < v1
        local list = clear and placed[r.id]
        if clear and not list then
            list = {}
            placed[r.id] = list
        end
        for i = 1, clear and #list or 0, 2 do
            if (list[i] - u * Geo.W) ^ 2 + (list[i + 1] - v * Geo.H) ^ 2 < apart then clear = false end
        end
        if clear then
            list[#list + 1], list[#list + 2] = u * Geo.W, v * Geo.H
            local pin = self:Acquire()
            pin.icon:SetAtlas(N.Elite(r.id) and "VignetteKillElite" or "VignetteKill")
            pin.icon:SetDesaturated(ns.RareDead(r.id))   -- (dead, not back yet)
            pin.npc, pin.m, pin.x, pin.y = r.id, r.m, r.x, r.y
            self:Place(pin, u, v)
        end
    end
end

ns.On("ZMAP_RARES", function() rares:Update() end)   -- (one died, Rares.lua)

local function NpcTooltip(pin, tip)
    local id = pin.npc
    tip:SetText(N.Name(id), 1, 1, 1)
    local title = N.Title(id)
    if title ~= "" then tip:AddLine(title, 1, 0.82, 0) end
    local services = N.ServiceText(id)
    if services ~= "" then tip:AddLine(services, 0.7, 0.9, 1, true) end
    local level = N.LevelText(id)
    if level ~= "" then tip:AddLine(level, 0.8, 0.8, 0.8) end
    ns.Hint(tip, Geo.Where(pin.m, pin.x, pin.y))
    local seen = not NPCS[id] and N.Seen(id)
    if seen and seen.by then tip:AddLine(L.FOUND_BY:format(seen.by), 0.6, 0.8, 1) end
    if N.Rare(id) then ns.RareTooltip(tip, id) end
    ns.Hint(tip, L.CTRL_NAVIGATE)
end
N.Tooltip = NpcTooltip

local function NpcClick(pin, button)
    if button == "LeftButton" and (IsControlKeyDown() or pin.provider.name == "found") then
        ns.Waypoints.Go(pin.m, pin.x, pin.y, N.Name(pin.npc))
    end
end

function rares:Tooltip(pin, tip)
    NpcTooltip(pin, tip)
    local items = ns.RareLootCount(pin.npc)
    if items > 0 then ns.Hint(tip, L.RARE_LOOT_HINT:format(items)) end
end

-- a click: what only it drops (RareLoot.lua)
function rares:OnClick(pin, button)
    if button == "LeftButton" and not IsControlKeyDown() then
        ns.ShowRareLoot(pin.npc, N.Name(pin.npc), pin.m, pin.x, pin.y)
    else
        NpcClick(pin, button)
    end
end

--------------------------------------------------------------------------------------------------------------
-- What the search found
--------------------------------------------------------------------------------------------------------------

-- the NPC the search went to: a mark on every place it stands, until the next search
local found = ns.Pins.New("found", { level = 96, size = 26 })
local shown   -- the NPC marked

function found:OnCreate(pin) ns.Pins.Ring(pin, 40) end

function found:Refresh()
    self:ReleaseAll()
    if not shown then return end
    for _, s in ipairs(N.Places(shown)) do
        local u, v = Geo.ToWorld(s[1], s[2], s[3])
        local pin = self:Acquire()
        pin.icon:SetAtlas("Waypoint-MapPin-Tracked")
        pin.icon:SetVertexColor(0.4, 1, 0.5)
        pin.npc, pin.m, pin.x, pin.y = shown, s[1], s[2], s[3]
        self:Place(pin, u, v)
    end
end

function found:Tooltip(pin, tip)
    NpcTooltip(pin, tip)
    ns.Hint(tip, L.FOUND_HINT)
end

function found:OnClick(pin, button)
    if button == "RightButton" then
        N.Show(nil)
    else
        NpcClick(pin, button)
    end
end

-- mark an NPC (nil: clear the marks)
function N.Show(id)
    shown = id
    found:Update()
end
