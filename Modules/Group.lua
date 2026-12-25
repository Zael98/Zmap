-- Your party or raid on the map, in their class colours (the game gives their positions outside instances).
local _, ns = ...
local Geo = ns.Geo

local P = ns.Pins.New("group", { level = 80, size = 14, option = "group" })

function P:OnCreate(pin) pin.label = ns.Pins.Label(pin, "GameFontHighlightSmall") end

local function Units()
    local list = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do list[#list + 1] = "raid" .. i end
    elseif IsInGroup() then
        for i = 1, GetNumSubgroupMembers() do list[#list + 1] = "party" .. i end
    end
    return list
end

function P:Refresh()
    self:ReleaseAll()
    for _, unit in ipairs(Units()) do
        if UnitExists(unit) and not UnitIsUnit(unit, "player") then
            local u, v, mapID, x, y = Geo.UnitPosition(unit)
            if u then
                local pin = self:Acquire()
                local _, class = UnitClass(unit)
                local r, g, b = ns.ClassColor(class)
                if UnitIsDeadOrGhost(unit) then
                    pin.icon:SetAtlas("playerdeadblip")
                    pin.icon:SetVertexColor(1, 1, 1)
                else
                    pin.icon:SetAtlas("WhiteCircle-RaidBlips")
                    pin.icon:SetVertexColor(r, g, b)
                end
                pin.label:SetText(UnitName(unit))
                pin.label:SetTextColor(r, g, b)
                pin.unit, pin.mapID, pin.x, pin.y = unit, mapID, x, y
                self:Place(pin, u, v)
            end
        end
    end
end

function P:Tooltip(pin, tip)
    local _, class = UnitClass(pin.unit)
    local r, g, b = ns.ClassColor(class)
    tip:SetText(UnitName(pin.unit) or "?", r, g, b)
    tip:AddLine(LEVEL .. " " .. (UnitLevel(pin.unit) or "?"), 1, 1, 1)
    tip:AddLine(Geo.Where(pin.mapID, pin.x, pin.y), 1, 0.82, 0)
    if UnitIsDeadOrGhost(pin.unit) then tip:AddLine(DEAD, 1, 0.3, 0.3) end
end

function P:OnClick(pin, button)
    if button == "LeftButton" and IsControlKeyDown() then
        ns.Waypoints.Go(pin.mapID, pin.x, pin.y, UnitName(pin.unit))
    end
end

ns.On("ZMAP_TICK", ns.Every(0.5, function() P:Update() end))
ns.On("GROUP_ROSTER_UPDATE", function() P:Update() end)
