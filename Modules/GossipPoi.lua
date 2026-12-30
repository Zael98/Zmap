-- The place a guard shows you when you ask them for directions (the flag on Blizzard's map and minimap). The game
-- keeps one at a time, on the map of the city you asked in, and says so with DYNAMIC_GOSSIP_POI_UPDATED. Zmap shows it
-- with Blizzard's map pin ("Blizzard: map pin"); a click on it sends Zmap's arrow there.
local _, ns = ...
local L = ns.L

local P = ns.Pins.New("gossipPoi", { level = 61, size = 20, option = "gamePin" })

-- the game's flag on your map or on one of the maps around it: { m, x, y, name, icon }; nil when there is none
local function Find()
    local info = C_GossipInfo
    if not (info and info.GetPoiForUiMapID and info.GetPoiInfo) then return end
    local m, seen = C_Map.GetBestMapForUnit("player"), {}
    while m and m > 0 and not seen[m] do
        seen[m] = true
        local id = info.GetPoiForUiMapID(m)
        local poi = id and info.GetPoiInfo(m, id)
        if poi and poi.position then
            local x, y = poi.position:GetXY()
            return { m = m, x = x, y = y, name = poi.name, icon = poi.textureIndex }
        end
        local map = C_Map.GetMapInfo(m)
        m = map and map.parentMapID
    end
end

function P:Refresh()
    self:ReleaseAll()
    local p = Find()
    local u, v
    if p then u, v = ns.GamePin.World(p) end
    if not u then return end
    local pin = self:Acquire()
    pin.icon:SetTexture("Interface\\Minimap\\POIIcons")
    local coords = C_Minimap and C_Minimap.GetPOITextureCoords or GetPOITextureCoords
    if coords then pin.icon:SetTexCoord(coords(p.icon or 0)) end
    pin.point = p
    self:Place(pin, u, v)
end

local function Go(pin) ns.Waypoints.GoAt(pin.u, pin.v, pin.point.name) end

-- one of Zmap's pins there, with the place's name, that stays
local function Keep(pin)
    local mapID, x, y = ns.Geo.ZoneAt(pin.u, pin.v)
    if not mapID then return ns.Print(L.NO_ZONE_HERE) end
    PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_CLICK_TO_PLACE)
    ns.Waypoints.Add(mapID, x, y, pin.point.name, {})
end

function P:Tooltip(pin, tip)
    tip:SetText(pin.point.name or "?", 1, 0.82, 0)
    ns.Hint(tip, L.MENU_GO_HERE, true)
end

function P:OnClick(pin, button)
    if button == "RightButton" then
        ns.ContextMenu(pin, function(_, root)
            root:CreateTitle(pin.point.name or "?")
            root:CreateButton(L.MENU_GO_HERE, function() Go(pin) end)
            root:CreateButton(L.MENU_PIN_HERE, function() Keep(pin) end)
        end)
    else
        Go(pin)
    end
end

ns.On("DYNAMIC_GOSSIP_POI_UPDATED", function() P:Update() end)
