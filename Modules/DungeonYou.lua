-- Where you are inside a dungeon. The game tells addons nothing there, but DungeonNav (Dungeon Maps Navigation,
-- by smitrovic), when it is installed, works it out: Zmap asks its locator (DungeonNavLocator: Start, Get,
-- IsRunning, Stop, what it offers other code) and draws your arrow on the floor that holds you. Nothing of
-- DungeonNav is copied into Zmap; its own option to find you ("locate") is followed.
local _, ns = ...
local D = ns.Dungeon

local you             -- your arrow inside a dungeon (from DungeonNav)
D.pins.you = {}

local TILE_YARDS = 1600 / 3   -- a terrain tile's side
local CHOSEN = 15             -- seconds a floor you picked stays, wherever your arrow is
local startedNav              -- (Zmap started DungeonNav's locator: it stops it when the map closes)

-- an instance's world yards (x north, y west) on a floor's picture (0..1 of it)
function D.WorldToFloor(floor, wx, wy)
    local w = floor.world
    if w then
        return (w[4] - wy) / (w[4] - w[2]), (w[3] - wx) / (w[3] - w[1])
    end
    local c = floor.crop
    if c then
        local col, row = 32 - wy / TILE_YARDS, 32 - wx / TILE_YARDS
        return (col - c[2]) / (c[4] - c[2]), (row - c[1]) / (c[3] - c[1])
    end
end

local function OnFloor(floor, wx, wy)
    local u, v = D.WorldToFloor(floor, wx, wy)
    if u and u >= 0 and u <= 1 and v >= 0 and v <= 1 then return u, v end
end

local function Navigator()
    local nav = _G.DungeonNavLocator
    if type(nav) ~= "table" or not (nav.Start and nav.Get and nav.IsRunning) then return end
    if type(_G.DungeonNavDB) == "table" and _G.DungeonNavDB.locate == false then return end
    return nav
end

-- the dungeon shown is the one you are in, and DungeonNav can find you there
local function Finding()
    if not (D.Current() and IsInInstance()) then return end
    local _, _, _, _, _, _, _, inst = GetInstanceInfo()
    return inst == D.Current().inst and Navigator()
end

local function YouArrow()
    if not you then
        local art = D.Art()
        you = CreateFrame("Frame", nil, art)
        you:SetSize(24, 24)
        you:SetFrameLevel(art:GetFrameLevel() + 7)
        you.icon = you:CreateTexture(nil, "OVERLAY")
        you.icon:SetAllPoints()
        you.icon:SetAtlas("minimaparrow")
        D.pins.you[1] = you
    end
    return you
end

local function UpdateYou()
    local nav, current = Finding(), D.Current()
    if not nav then
        if you then you:Hide() end
        return
    end
    if not nav.IsRunning() then
        local ok, started = pcall(nav.Start, current.inst)
        if ok and started then startedNav = true end
    end
    local ok, wx, wy, _, yaw, age = pcall(nav.Get)
    if not (ok and wx and wy) or (age and age > 10) then
        if you then you:Hide() end
        return
    end
    local floors = D.Data(current.inst).floors
    local u, v = OnFloor(floors[current.floor], wx, wy)
    if not u and not (current.chosen and GetTime() - current.chosen < CHOSEN) then
        for i, floor in ipairs(floors) do   -- (the first floor that holds you: the map goes there)
            if i ~= current.floor and OnFloor(floor, wx, wy) then
                D.ShowFloor(i)
                u, v = OnFloor(floor, wx, wy)
                break
            end
        end
    end
    local arrow = YouArrow()
    if not u then
        arrow:Hide()
        return
    end
    arrow.x, arrow.y = u, v
    if yaw then arrow.icon:SetRotation(yaw) end
    arrow:Show()
    D.Place(arrow)
end

local function StopYou()
    if you then you:Hide() end
    local nav = _G.DungeonNavLocator
    if startedNav and type(nav) == "table" and nav.Stop and nav.IsRunning and nav.IsRunning() then pcall(nav.Stop) end
    startedNav = nil
end

ns.On("ZMAP_HIDE", StopYou)   -- (the map closed with the dungeon's shown: its OnHide does it too)

-- for /zmap check and the tests: your arrow on the floor shown (x, y), or nil
function D.You()
    if you and you:IsShown() then return you.x, you.y, D.Current() and D.Current().floor end
end

local youWait = 0
local function DungeonUpdate(_, elapsed)
    youWait = youWait - elapsed
    if youWait <= 0 then
        youWait = 0.1
        UpdateYou()
    end
end

local function Start()
    youWait = 0
    if not D.Data(D.Current().inst).map and Finding() then return DungeonUpdate end   -- (a battleground says itself)
    if you then you:Hide() end
end
table.insert(D.layers, { Start = Start, Stop = StopYou })
