-- What the scenarios do as a player would: log in, open the map, move the cursor, click, scroll, wait.

function EVENT(name, ...) ZNS.Fire(name, ...) end

function START()
    EVENT("ADDON_LOADED", "Zmap")
    EVENT("PLAYER_LOGIN")
    EVENT("PLAYER_ENTERING_WORLD")
end

-- one frame: every visible frame's OnUpdate runs, timers come due
function FRAME(dt)
    dt = dt or 0.05
    STATE.layoutPending = false
    ADVANCE(dt)
    for _, w in ipairs(ALL_WIDGETS) do
        local fn = w.scripts.OnUpdate
        if fn and w:IsVisible() then fn(w, dt) end
    end
end

function FRAMES(n, dt) for _ = 1, n do FRAME(dt) end end

function OPEN()
    ZNS.Map.Open()
    FRAMES(3)
end

function VIEWPORT() return ZmapFrame.viewport end

-- the screen point over a map point (u, v)
function SCREEN_OF(u, v)
    local left, top = ZNS.Map.ViewRect()
    local k = ZNS.Map.K()
    local vl, vt = VIEWPORT():Rect()
    return vl + (u * ZNS.Geo.W - left) * k, vt - (v * ZNS.Geo.H - top) * k
end

function CURSOR_AT(u, v)
    STATE.cursor = { SCREEN_OF(u, v) }
    VIEWPORT().mouseOver = true
end

function CLICK_MAP(u, v, button)
    CURSOR_AT(u, v)
    local vp = VIEWPORT()
    if (button or "LeftButton") == "LeftButton" then vp.scripts.OnMouseDown(vp, "LeftButton") end
    vp.scripts.OnMouseUp(vp, button or "LeftButton")
end

function WHEEL(u, v, delta, frames)
    CURSOR_AT(u, v)
    VIEWPORT().scripts.OnMouseWheel(VIEWPORT(), delta)
    FRAMES(frames or 20)
end

function DRAG(fromU, fromV, toU, toV)
    CURSOR_AT(fromU, fromV)
    local vp = VIEWPORT()
    vp.scripts.OnMouseDown(vp, "LeftButton")
    local sx, sy = SCREEN_OF(fromU, fromV)
    local ex, ey = SCREEN_OF(toU, toV)
    for i = 1, 10 do
        STATE.cursor = { sx + (ex - sx) * i / 10, sy + (ey - sy) * i / 10 }
        FRAME()
    end
    vp.scripts.OnMouseUp(vp, "LeftButton")
    FRAMES(3)
end

function PROVIDER(name)
    for _, p in ipairs(ZNS.Pins.providers) do if p.name == name then return p end end
end

-- the pins a provider shows now
function PINS(name)
    local p = PROVIDER(name)
    local out = {}
    if p.frame and p.frame:IsVisible() then
        for _, pin in ipairs(p.active) do if pin.shown then out[#out + 1] = pin end end
    end
    return out
end

function HOVER(pin)
    pin.scripts.OnEnter(pin)
    local text = table.concat(STATE.tooltip, " / ")
    pin.scripts.OnLeave(pin)
    return text
end

-- the right-click menus (Modules/Menu.lua). STATE.menu: what the last one offers
local open = ZNS.ContextMenu
function ZNS.ContextMenu(...)
    STATE.menu = open(...)
    return STATE.menu
end

function MENU_TEXTS(node)
    local out = {}
    for _, item in ipairs((node or STATE.menu).items) do out[#out + 1] = item.text end
    return table.concat(out, " | ")
end

-- the open menu's frame (1), or a submenu's (2, 3); nil when there is none
function MENU(level)
    if not (ZmapMenu and ZmapMenu:IsVisible()) then return end
    if level == 1 then return ZmapMenu end
    for _, f in ipairs(ZmapMenu.children) do if f.level == level and f:IsVisible() then return f end end
end

-- the row of an entry, by (part of) its text
function MENU_ROW(level, text)
    for _, row in ipairs(MENU(level) and MENU(level).rows or {}) do
        if row.shown and row.text:GetText():find(text, 1, true) then return row end
    end
end

-- pick an entry as a player does: the mouse rests on each entry on the way until its submenu opens, and clicks the
-- last. PICK("Compartir", "Con mi hermandad")
function PICK(...)
    local n = select("#", ...)
    for i = 1, n do
        local row = MENU_ROW(i, (select(i, ...)))
        assert(row, "menu has no entry '" .. select(i, ...) .. "'")
        assert(row:IsEnabled(), "menu entry has no action")
        if i == n then return row:Click() end
        row.scripts.OnEnter(row)
        FRAMES(6)
    end
end

-- Escape, as the game does it: all that is open closes at once. Whether anything was open.
-- (The game goes through the list with pairs, in no certain order: here from its end.)
function ESCAPE()
    local found = false
    for i = #UISpecialFrames, 1, -1 do
        local f = _G[UISpecialFrames[i]]
        if f and f:IsShown() then
            f:Hide()
            found = true
        end
    end
    return found
end

function LAST_PRINT() return STATE.printed[#STATE.printed] or "" end

-- the prompt dialog: type and accept
function ANSWER(text)
    local p = ZmapPrompt
    assert(p and p.shown, "no prompt open")
    p.edit.text = text
    p.edit.scripts.OnEnterPressed(p.edit)
end

-- everything the art layers draw, for tools/preview.py: one line per visible texture
local LAYERS = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }
function DUMP_ART()
    local canvas = ZNS.Map.Canvas()
    local lines = {}
    local function Under(w)
        local f, alpha = w.parent, w.alpha
        while f and f ~= canvas do
            if not f.shown then return end
            alpha = alpha * f.alpha
            f = f.parent
        end
        return f == canvas and alpha
    end
    for _, w in ipairs(ALL_WIDGETS) do
        if w.kind == "Texture" and w.shown and w.file and w.file ~= "color" and w.points.TOPLEFT then
            local alpha = Under(w)
            if alpha and alpha > 0.01 then
                local p = w.points.TOPLEFT
                local tc = w.tc or { 0, 1, 0, 1 }
                local c = w.color or { 1, 1, 1, 1 }
                local m = w.masks and w.masks[1]
                local mask = "-"
                if m then
                    local mp = m.points.TOPLEFT
                    mask = ("%s;%f;%f;%f;%f"):format(m.file, mp.x, -mp.y, m.w, m.h)
                end
                lines[#lines + 1] = ("%s|%f|%f|%f|%f|%f|%f|%f|%f|%d|%d|%d|%f|%f|%f|%f|%f|%s|%d"):format(
                    tostring(w.file), p.x, -p.y, w.w, w.h, tc[1], tc[2], tc[3], tc[4], w.parent._level,
                    LAYERS[w.layer] or 3, w.sublevel or 0, alpha, c[1], c[2], c[3], w.desat or 0, mask, w.id)
            end
        end
    end
    local l, t, r, b = ZNS.Map.ViewRect()
    return ("view|%f|%f|%f|%f\n"):format(l, t, r, b) .. table.concat(lines, "\n")
end
