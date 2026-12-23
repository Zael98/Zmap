-- Blizzard's map pin: the one you put on the game's own map (Ctrl+click there), which the game shows on the minimap too
-- and, while it tracks it, out in the world. There is only one. Zmap shows it as a layer of its own ("Blizzard: map
-- pin") and changes that same pin. Zmap's own pins, as many as you like, are in Waypoints.lua; while the arrow leads to
-- one, the game's pin goes there with it, and the one you had is put back afterwards.
local _, ns = ...
local L, Geo = ns.L, ns.Geo
local GP = {}
ns.GamePin = GP

local P = ns.Pins.New("gamePin", { level = 61, size = 22, option = "gamePin" })

local lent   -- { m, x, y }: where the game's pin is for Zmap's arrow; nil: it is yours
local kept   -- { m, x, y, tracked }: yours from before, put back when the arrow is done

--------------------------------------------------------------------------------------------------------------
-- The game's side of it
--------------------------------------------------------------------------------------------------------------

local function Point()
    local p = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    return p and p.position and { m = p.uiMapID, x = p.position.x, y = p.position.y } or nil
end

local function Same(a, b)
    return a and b and a.m == b.m and math.abs(a.x - b.x) < 0.0005 and math.abs(a.y - b.y) < 0.0005 or false
end

local function Tracked()
    return C_SuperTrack and C_SuperTrack.IsSuperTrackingUserWaypoint and C_SuperTrack.IsSuperTrackingUserWaypoint() or false
end

-- (said only when it changes: it would end the tracking of a quest)
local function Track(on)
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint and Tracked() ~= on then C_SuperTrack.SetSuperTrackedUserWaypoint(on) end
end

local function Settable(mapID)
    return UiMapPoint and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(mapID) or false
end

local function Set(p, tracked)
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(p.m, p.x, p.y))
    Track(tracked)
end

local function Clear()
    Track(false)
    C_Map.ClearUserWaypoint()
end

-- Blizzard's map, while it is open, draws its pin again inside those calls, as Zmap's code, and in a fight the game
-- refuses that to addons: with that map open too, the change waits for the end of the fight.
local waiting
local function Safely(change)
    waiting = nil
    if InCombatLockdown() and WorldMapFrame and WorldMapFrame:IsShown() then waiting = change else change() end
end
ns.On("PLAYER_REGEN_ENABLED", function()
    local change = waiting
    waiting = nil
    if change then change() end
end)

--------------------------------------------------------------------------------------------------------------
-- For Zmap's arrow (Waypoints.lua)
--------------------------------------------------------------------------------------------------------------

-- the arrow leads there: the game's pin too, tracked
function GP.Lend(mapID, x, y)
    if not Settable(mapID) then return GP.Back() end
    Safely(function()
        local to, now = { m = mapID, x = x, y = y }, Point()
        if now and not Same(now, lent) then
            now.tracked = Tracked()
            kept = not Same(now, to) and now or nil
        end
        lent = to
        Set(to, true)
    end)
end

-- the arrow is done: yours again, unless you have moved the game's pin meanwhile
function GP.Back()
    Safely(function()
        local now = Point()
        if lent and (not now or Same(now, lent)) then
            if kept then Set(kept, kept.tracked) elseif now then Clear() end
        end
        lent, kept = nil, nil
    end)
end

-- one of Zmap's pins is deleted: with the game's, when that is at the same place (a map link clicked in chat sets both)
function GP.Forget(p)
    if Same(Point(), p) then Safely(Clear) end
end

--------------------------------------------------------------------------------------------------------------
-- What you do with it
--------------------------------------------------------------------------------------------------------------

function GP.PutAt(u, v)
    local mapID, x, y = Geo.ZoneAt(u, v)
    if not (mapID and Settable(mapID)) then return ns.Print(L.NO_ZONE_HERE) end
    Safely(function()
        Set({ m = mapID, x = x, y = y }, false)   -- (put or moved, it is not tracked, as on Blizzard's map)
        PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_CLICK_TO_PLACE)
    end)
end

function GP.Remove()
    Safely(function()
        Clear()
        PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_REMOVE)
    end)
end

local function Toggle()
    local on = not Tracked()
    Track(on)
    PlaySound(on and SOUNDKIT.UI_MAP_WAYPOINT_SUPER_TRACK_ON or SOUNDKIT.UI_MAP_WAYPOINT_SUPER_TRACK_OFF)
end

local function Link()
    local link = C_Map.GetUserWaypointHyperlink()
    if not link then return end
    local insert = ChatFrameUtil and ChatFrameUtil.InsertLink or ChatEdit_InsertLink
    local open = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
    if not (insert and insert(link)) and open then open(link) end
    PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_CHAT_SHARE)
end

-- where it is on the stitched map; nil: on none of its continents
local function World(p)
    if Geo.Kind(p.m) then return Geo.ToWorld(p.m, p.x, p.y) end
    if not (C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local instance, pos = C_Map.GetWorldPosFromMapPos(p.m, CreateVector2D(p.x, p.y))   -- (a cave's map, say)
    if pos then return Geo.FromYards(instance, pos.x, pos.y) end
end

-- Zmap's pin in its place: with a name, and the game's is free for another
local function ToZmap()
    local p = Point()
    local u, v
    if p then u, v = World(p) end
    if not u then return end
    GP.Remove()
    ns.Waypoints.AddAt(u, v, { ask = true })
end

local function Fill(menu)
    menu:CreateButton(Tracked() and L.GAME_PIN_UNTRACK or L.GAME_PIN_TRACK, Toggle)
    menu:CreateButton(L.GAME_PIN_TO_ZMAP, ToZmap)
    menu:CreateButton(L.SHARE_CHAT, Link)
    menu:CreateButton(L.DELETE, GP.Remove)
end

--------------------------------------------------------------------------------------------------------------
-- On the map
--------------------------------------------------------------------------------------------------------------

-- the pin to show, and where; nil when there is none, or a pin of Zmap's shown at the same place stands for both
local function Shown()
    local p = ns.Opt("gamePin") and Point()
    if not p then return end
    if ns.Opt("pins") then
        for _, own in pairs(ns.db.pins) do if Same(p, own) then return end end
    end
    return p, World(p)
end

function P:Refresh()
    self:ReleaseAll()
    local p, u, v = Shown()
    if not u then return end
    local pin = self:Acquire()
    pin.icon:SetAtlas(Tracked() and "Waypoint-MapPin-Tracked" or "Waypoint-MapPin-Untracked")
    pin.point = p
    self:Place(pin, u, v)
end
function GP.Update() P:Update() end

function P:Tooltip(pin, tip)
    local p, mapID, x, y = pin.point, Geo.ZoneAt(pin.u, pin.v)
    if Geo.Kind(p.m) == "zone" or Geo.Kind(p.m) == "city" then mapID, x, y = p.m, p.x, p.y end
    tip:SetText(L.GAME_PIN, 1, 0.82, 0)
    if mapID then tip:AddLine(("%s  %s"):format(Geo.Name(mapID), ns.Coords(x, y)), 1, 1, 1) end
    tip:AddLine(Tracked() and L.GAME_PIN_HINT_ACTIVE or L.GAME_PIN_HINT, 0.6, 0.6, 0.6, true)
end

function P:OnClick(pin, button)
    if button == "RightButton" then
        if not MenuUtil then return end
        MenuUtil.CreateContextMenu(pin, function(_, root)
            root:CreateTitle(L.GAME_PIN)
            Fill(root)
        end)
    elseif IsControlKeyDown() then   -- (these two as on Blizzard's map)
        GP.Remove()
    elseif IsShiftKeyDown() then
        Link()
    else
        Toggle()
    end
end

-- its entry in the list of pins (Waypoints.lua); whether there is one
function GP.Entry(root)
    local p, u, v = Shown()
    if not u then return false end
    local zone = Geo.Kind(p.m) and p.m or Geo.ZoneAt(u, v)
    local entry = root:CreateButton(("%s |cff999999(%s)|r"):format(L.GAME_PIN, zone and Geo.Name(zone) or "?"))
    entry:CreateButton(L.SHOW_ON_MAP, function() ns.Map.GoTo(u, v, math.max(ns.Map.Zoom(), 6)) end)
    Fill(entry)
    return true
end

ns.On("USER_WAYPOINT_UPDATED", GP.Update)
ns.On("SUPER_TRACKING_CHANGED", GP.Update)
ns.On("ZMAP_OPTION", function(key) if key == "pins" then GP.Update() end end)
