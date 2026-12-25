-- Zmap's own right-click menus (Modules/Menu.lua): opening, submenus, what closes them, long lists, near the edges.
-- (The game's own, MenuUtil, count as an error in the stubs.)
local L = ZNS.L

local function Down(button) ZmapMenu.scripts.OnEvent(ZmapMenu, "GLOBAL_MOUSE_DOWN", button or "LeftButton") end
local function Over(level)      -- the mouse over that menu, or over none
    for i = 1, 3 do if MENU(i) then MENU(i).mouseOver = i == level end end
end
local function Listed()         -- Zmap's in the list of what Escape closes
    local out = {}
    for _, name in ipairs(UISpecialFrames) do if name:find("^Zmap") then out[#out + 1] = name end end
    table.sort(out)
    return table.concat(out, ",")
end
local function Open() return tostring(MENU(1) ~= nil) end
local function Rows(level)
    local out = {}
    for _, row in ipairs(MENU(level) and MENU(level).rows or {}) do if row.shown then out[#out + 1] = row end end
    return out
end
local function Rest(level, text, frames)
    local row = MENU_ROW(level, text)
    row.scripts.OnEnter(row)
    FRAMES(frames or 6)
    return row
end

-- the arrow's menu before the map was ever opened; its checkbox stays open and shows its new state
START()
ZNS.Arrow.SetTarget({ instance = 0, u = 0.5, v = 0.5, name = "Lejos" })
ZmapArrow:Click("RightButton")
local lock = MENU_ROW(1, L.ARROW_LOCK)
local before = lock.on.shown
lock:Click()
local locked, open = lock.on.shown, Open()
lock:Click()
OUT(("arrow: %s; lock %s, clicked %s, open %s, again %s; escape: %s, open %s"):format(MENU_TEXTS(), tostring(before),
    tostring(locked), open, tostring(lock.on.shown), tostring(ESCAPE()), Open()))
FRAMES(1)
ZNS.Arrow.Clear()

-- on the map: at the cursor, every row inside, a title that does nothing
OPEN()
local id = ZNS.Waypoints.Add(1429, 0.42, 0.62, "Casa")
local U, V = ZNS.Geo.ToWorld(1429, 0.5, 0.5)
FRAMES(3)
CLICK_MAP(U, V, "RightButton")
local rows, inside = Rows(1), true
local left, top, right, bottom = ZmapMenu:Rect()
local s = UIParent:GetEffectiveScale()
for _, row in ipairs(rows) do
    local l, t, r, b = row:Rect()
    if l < left or r > right or t > top or b < bottom then inside = false end
end
local there = math.abs(left - STATE.cursor[1] / s) < 1 and math.abs(top - STATE.cursor[2] / s) < 1
OUT(("map: rows %d of %d, inside %s, at the cursor %s, title clickable %s"):format(#rows, #STATE.menu.items,
    tostring(inside), tostring(there), tostring(rows[1]:IsEnabled())))

-- Escape closes the menu alone, and the next one the map
local first, map = ESCAPE(), ZmapFrame.shown
local menu = Open()
FRAMES(1)
OUT(("escape: closed %s, menu %s, map %s; again: closed %s, map %s; listed %s"):format(tostring(first), menu,
    tostring(map), tostring(ESCAPE()), tostring(ZmapFrame.shown), Listed()))

-- a click on it, elsewhere, and with a mouse button that is no click
OPEN()
local function Reopen() CLICK_MAP(U, V, "RightButton") end
Reopen() Over(1) Down()
local on = Open()
Over() Down("Button4")
local side = Open()
Down()
local off = Open()
Reopen()
ZNS.Map.Close()
FRAMES(2)
OUT(("click on it: open %s; side button: %s; elsewhere: %s; map closed: %s; listed %s"):format(on, side, off, Open(),
    Listed()))

-- a pin's menu: submenus open as the mouse rests on their entry, not as it passes, and close for another entry
OPEN()
FRAMES(3)
local function PinMenu()
    local pin = PINS("pins")[1]
    pin.scripts.OnClick(pin, "RightButton")
end
PinMenu()
Rest(1, L.SHARE, 1)
local passing = MENU(2) ~= nil
Rest(1, L.SHARE)
local resting = MENU(2) ~= nil
Rest(2, L.SHARE_WHISPER)
local third = MENU(3) ~= nil
Rest(2, L.SHARE_GUILD)
local closed = MENU(3) == nil and MENU(2) ~= nil
Rest(1, L.COLOR)
local chosen = {}
for i, row in ipairs(Rows(2)) do if row.on.shown then chosen[#chosen + 1] = i end end
OUT(("submenus: passing %s, resting %s, a third %s, beside it closed %s; colour now %s of %d"):format(
    tostring(passing), tostring(resting), tostring(third), tostring(closed), table.concat(chosen, ","), #Rows(2)))
Rows(2)[3]:Click()
OUT(("colour chosen: %s, open %s, submenu %s"):format(tostring(ZNS.db.pins[id].color), Open(),
    tostring(MENU(2) ~= nil)))

-- a click on such an entry opens its submenu at once; a second menu takes the first one's place
PinMenu()
MENU_ROW(1, L.SHARE):Click()
local atOnce = MENU(2) ~= nil
Reopen()
OUT(("clicked: submenu %s, open %s; another menu: submenu %s, first row %s"):format(tostring(atOnce), Open(),
    tostring(MENU(2) ~= nil), Rows(1)[1].text:GetText()))
ESCAPE()
FRAMES(1)

-- near the screen's bottom it goes up, near its right side a submenu goes left
STATE.cursor = { 1900, 40 }
PinMenu()
Rest(1, L.SHARE)
OUT(("in the corner: up %s, submenu left %s"):format(tostring(ZmapMenu.points.BOTTOMLEFT ~= nil),
    tostring(MENU(2).points.TOPRIGHT ~= nil)))
ESCAPE()
FRAMES(1)

-- more pins than fit: the wheel goes to the last entry and back, not past them
for i = 1, 60 do ZNS.Waypoints.Add(1429, 0.2 + i / 200, 0.3, "Pin " .. i) end
ZmapFrame.pinsButton:Click()
local n, all = #Rows(1), #STATE.menu.items
local arrows = tostring(ZmapMenu.up.shown) .. "/" .. tostring(ZmapMenu.down.shown)
local fits = ZmapMenu:GetHeight() < UIParent:GetHeight()
for _ = 1, 100 do ZmapMenu.scripts.OnMouseWheel(ZmapMenu, -1) end
local last = Rows(1)[n].text:GetText()
local arrowsLast = tostring(ZmapMenu.up.shown) .. "/" .. tostring(ZmapMenu.down.shown)
for _ = 1, 100 do ZmapMenu.scripts.OnMouseWheel(ZmapMenu, 1) end
OUT(("long: fewer rows than entries %s, fits %s, arrows %s; wheel: last %s, arrows %s; back: first %s"):format(
    tostring(n < all), tostring(fits), arrows, tostring(last == L.DELETE_ALL), arrowsLast,
    tostring(Rows(1)[1].text:GetText() == L.MY_PINS)))
ESCAPE()
FRAMES(1)
OUT("listed at the end: " .. Listed())
OUT("errors " .. #STATE.errors)
