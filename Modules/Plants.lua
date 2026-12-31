-- Felwood's corrupted plants on the map (Data/Plants.lua), each kind with its own switch. They need no profession, only the
-- salve that cleanses them.
local _, ns = ...
local L, Geo = ns.L, ns.Geo

local OPTIONS = {}
for i, plant in ipairs(ns.PLANTS) do OPTIONS[i] = plant[1] end

local P = ns.Pins.New("plants", { land = true, level = 30, size = 16, option = "plants", options = OPTIONS, minZoom = 5 })

function P:OnCreate(pin)
    pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

function P:Refresh()
    self:ReleaseAll()
    ns.ItemName(ns.PLANT_SALVE)   -- (asked for now: the tooltips have the items' names then)
    for _, plant in ipairs(ns.PLANTS) do
        ns.ItemName(plant.item)
        if ns.Opt(plant[1]) then
            local icon, spots = plant.icon or ns.ItemIcon(plant.item, "herb"), plant[2]
            for i = 1, #spots, 2 do
                local pin = self:Acquire()
                pin.icon:SetTexture(icon)
                pin.plant, pin.x, pin.y = plant, spots[i] / 100, spots[i + 1] / 100
                self:Place(pin, Geo.ToWorld(ns.PLANT_MAP, pin.x, pin.y))
            end
        end
    end
end

-- (its quest's title is the plant's name, which the game has in your language)
function P:Tooltip(pin, tip)
    local plant = pin.plant
    tip:SetText(ns.QuestMap.Title(plant.quest), 1, 1, 1)
    local gives = plant.item and ns.ItemName(plant.item) or plant.spell and C_Spell.GetSpellName(plant.spell)
    if gives then tip:AddLine(gives, 0.4, 1, 0.4) end
    tip:AddLine(L.PLANT_SALVE:format(plant.salve, ns.ItemName(ns.PLANT_SALVE, "Cenarion Plant Salve")), 1, 0.82, 0)
    ns.Hint(tip, Geo.Where(ns.PLANT_MAP, pin.x, pin.y))
    ns.Hint(tip, L.CLICK_NAVIGATE)
end

function P:OnClick(pin, button)
    if button == "LeftButton" then ns.Waypoints.Go(ns.PLANT_MAP, pin.x, pin.y, ns.QuestMap.Title(pin.plant.quest)) end
end
