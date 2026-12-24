-- What only a rare drops: a click on its mark opens a window beside it (its items, with the game's names once they are
-- loaded); how it closes; Shift+click links an item; a rare with nothing known; the mark of a rare just seen.
local loaded, linked = {}, nil
local KINDS = { [6201] = { "Armadura", "Tela", "INVTYPE_FEET", 4 }, [1917] = { "Arma", "Dagas", "INVTYPE_WEAPON", 2 } }
INVTYPE_FEET, INVTYPE_WEAPON = "Pies", "Una mano"
function C_Item.GetItemInfo(id)
    if loaded[id] then return "Objeto " .. id, "|Hitem:" .. id .. "|h[Objeto " .. id .. "]|h", 2 end
end
function C_Item.GetItemInfoInstant(id)
    local k = KINDS[id] or { "Miscelánea", "Chatarra", "", 15 }
    return id, k[1], k[2], k[3], 134000, k[4], 0
end
function C_Item.GetItemQualityColor() return 0.12, 1, 0 end
function HandleModifiedItemClick(link)
    if STATE.shift then linked = link end
    return STATE.shift
end
function IsModifiedClick() return STATE.shift end

START()
OPEN()
local Geo = ZNS.Geo
local bad, items = 0, 0
for id, list in pairs(ZNS.RARE_LOOT) do
    items = items + #list
    if #list == 0 or not ZNS.Npcs.Rare(id) or #ZNS.Npcs.Places(id) == 0 then bad = bad + 1 end
end
OUT(("data: %d items, of what is no rare on the map %d"):format(items, bad))

ZNS.SetOpt("rares", true)
local MORGAINE = 99
local function Look(npc)   -- the map over one of a rare's places; its mark
    local s = ZNS.Npcs.Places(npc)[1]
    local u, v = Geo.ToWorld(s[1], s[2], s[3])
    ZNS.Map.GoTo(u, v, 12)
    FRAMES(30)
    for _, pin in ipairs(PINS("rares")) do if pin.npc == npc then return pin, u, v end end
end
local function Click(pin) pin.scripts.OnClick(pin, "LeftButton") FRAMES(2) end
local function Window()
    local w = ZNS.RareLootWindow()
    if not w then return "closed" end
    local out = { w.title:GetText(), w.about:GetText(), w.head:GetText() }
    for _, row in ipairs(w.rows) do if row:IsShown() then out[#out + 1] = row.name:GetText() .. " (" .. row.kind:GetText() .. ")" end end
    return table.concat(out, " | ")
end

local pin, u, v = Look(MORGAINE)
OUT("hint: " .. HOVER(pin))
Click(pin)
OUT("not loaded: " .. Window())
loaded[1917], loaded[6201] = true, true
EVENT("ITEM_DATA_LOAD_RESULT", 1917, true)
ADVANCE(1)
OUT("loaded: " .. Window())
local w = ZNS.RareLootWindow()
STATE.shift = true
w.rows[1].scripts.OnClick(w.rows[1])
STATE.shift = false
OUT("linked: " .. tostring(linked))
OUT(("hangs from its mark: %s"):format(tostring(PINS("rareloot")[1] ~= nil and PINS("rareloot")[1].u == pin.u and PINS("rareloot")[1].v == pin.v)))

-- how it closes
Click(pin)
local again = Window()
Click(pin)
CLICK_MAP(u + 0.0005, v)
FRAMES(2)
local click = Window()
Click(pin)
ZNS.Map.GoTo(u + 0.25, v, 12)
FRAMES(30)
local away = Window()
pin = Look(MORGAINE)
Click(pin)
ZNS.SetOpt("rares", false)
local off = Window()
ZNS.SetOpt("rares", true)
Click((Look(MORGAINE)))
ZNS.Map.Close()
local closed = Window()
OPEN()
Click((Look(MORGAINE)))
ZNS.Dungeon.Open(36, "Las Minas de la Muerte")
OUT(("closes: by its mark %s, by the map %s, out of view %s, rares off %s, map closed %s, a dungeon's map %s"):format(again, click, away, off,
    closed, Window()))
ZNS.Dungeon.Close()

-- Ctrl+click goes there, as before; "Go there" in the window too
STATE.ctrl = true
Click((Look(MORGAINE)))
STATE.ctrl = false
OUT(("ctrl+click: window %s, arrow to %s"):format(Window(), tostring(ZNS.Arrow.Target() and ZNS.Arrow.Target().name)))

-- a rare nothing is known of
local none
for id in pairs(ZNS.NPCS) do if ZNS.Npcs.Rare(id) and ZNS.RareLootCount(id) == 0 and #ZNS.Npcs.Places(id) > 0 and (not none or id < none) then none = id end end
pin = Look(none)
OUT(("nothing known: %s; hint %s"):format(Window(Click(pin)):match("[^|]+$"), tostring(HOVER(pin):find("exclusivo") ~= nil)))
Click(pin)

-- one just seen: a click on its mark goes there, and shows its loot
STATE.units.nameplate7 = { id = MORGAINE, name = "Morgaine la Taimada" }
EVENT("NAME_PLATE_UNIT_ADDED", "nameplate7")
FRAMES(2)
Click(PINS("rareseen")[1])
OUT("seen: " .. Window())
OUT("errors " .. #STATE.errors)
for _, e in ipairs(STATE.errors) do OUT(e) end
