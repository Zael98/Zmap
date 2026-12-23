-- A dungeon's or a battleground's own map, over the world map: inside an instance when you open the map, or with
-- a click on a dungeon's entrance. The game's pictures of it a floor at a time (Data/DungeonMaps.lua: Forever's
-- tables have none of the dungeons', its install has the pictures; Forever's new dungeons, that no game has a map
-- of, by the game's minimap of them), a dungeon's bosses in order beside it (numbered on the map where their place
-- is known), and back to the world map (the button, or a right-click).
-- Inside a dungeon, your arrow where DungeonNav (when it is installed) works out you are.
-- On a battleground, what the game says moves on it: your group (drawn by the game's own frame, which knows where
-- they are even where Lua is not told), its objectives (bases, towers, graveyards, in their owner's colours) and
-- the flags.
local _, ns = ...
local L = ns.L
local D = {}
ns.Dungeon = D

local ART_W, ART_H, TILE = 1002, 668, 256
local MINIMAP = 512   -- a minimap tile's side
local LIST_W = 190
local IsSecret = issecretvalue or function() return false end
local view, art, title, back, list
local tiles, overlayTex, floorButtons, bossPins, bossRows = {}, {}, {}, {}, {}
local cuts = {}       -- the floor shown's tiles: { x, y, w, h (on its picture), left, right, top, bottom (of the tile) }
local pictureW, pictureH = ART_W, ART_H
local current   -- { inst, floor, name }
local units     -- the game's group frame (false: this client has none)
local poiPins, flagPins = {}, {}
local you             -- your arrow inside a dungeon (from DungeonNav)
local youPins = {}

local function Data(inst) return ns.DUNGEON_MAPS and ns.DUNGEON_MAPS[inst] end

function D.Has(inst) return Data(inst) ~= nil end

-- its floors' names in your language (a dungeon of wings: its wings), when it has more than one
function D.Floors(inst)
    local d = Data(inst)
    if not (d and d.floors and #d.floors > 1) then return end
    local out = {}
    for i, floor in ipairs(d.floors) do
        local name = ns.Name(floor[2])
        out[#out + 1] = name ~= "" and name or tostring(i)
    end
    return out
end

-- DungeonJournal's page for what is shown: the wing on screen, when DungeonJournal has it as a page of its own
-- (Scarlet Monastery: Library), else the dungeon's
function D.JournalPageFor(inst, name, floorIndex)
    local d = inst and Data(inst)
    local floor = d and d.floors[floorIndex or 1]
    local english = inst and ns.Journal.EnglishName(inst)
    local wing = floor and floor[2] and floor[2][1]
    if english and wing and wing ~= "" and floorIndex then
        local page = ns.Journal.Page(english .. ": " .. wing)
        if page and page:find(wing, 1, true) then return page end
    end
    return ns.Journal.Page(english, name)
end

function D.JournalPage()
    if not current then return end
    return D.JournalPageFor(current.inst, current.name, current.floor)
end
function D.IsShown() return view ~= nil and view:IsShown() end

-- the battleground's uiMap, while one is shown
local function LiveMap()
    return view and view:IsShown() and current and Data(current.inst).map
end

-- a pin at its place on the picture (x, y: 0..1 of it)
local function Place(pin)
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", art, "TOPLEFT", pin.x * art:GetWidth(), -pin.y * art:GetHeight())
end

local function Layout()
    if not (view and current) then return end
    local listW = #Data(current.inst).bosses > 0 and LIST_W or 0
    local vw, vh = view:GetSize()
    local s = math.min((vw - listW - 16) / pictureW, (vh - 34) / pictureH)
    if not (s > 0) then return end
    art:ClearAllPoints()
    art:SetPoint("CENTER", -listW / 2, -14)
    art:SetSize(pictureW * s, pictureH * s)
    for i, c in ipairs(cuts) do
        local tex = tiles[i]
        tex:SetSize(c[3] * s, c[4] * s)
        tex:SetTexCoord(c[5], c[6], c[7], c[8])
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", art, "TOPLEFT", c[1] * s, -c[2] * s)
    end
    for _, tex in ipairs(overlayTex) do
        if tex:IsShown() then
            tex:SetSize(tex.w * s, tex.h * s)
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", art, "TOPLEFT", tex.x * s, -tex.y * s)
        end
    end
    for _, pins in ipairs({ bossPins, poiPins, flagPins, youPins }) do
        for _, pin in ipairs(pins) do
            if pin:IsShown() then Place(pin) end
        end
    end
end

local function BackOnRightClick(_, button) if button == "RightButton" then D.Close() end end

local function FileSize(px)
    local s = 16
    while s < px do s = s * 2 end
    return s
end

-- a floor's overlays (a battleground's map is drawn whole), tiled as Blizzard's map tiles them
local function ShowOverlays(overlays)
    for _, tex in ipairs(overlayTex) do tex:Hide() end
    local n = 0
    for _, o in ipairs(overlays or {}) do
        local ow, oh, x, y = o[1], o[2], o[3], o[4]
        local cols, rows = math.ceil(ow / TILE), math.ceil(oh / TILE)
        for j = 1, rows do
            local ph = j < rows and TILE or (oh - TILE * (rows - 1))
            for k = 1, cols do
                local pw = k < cols and TILE or (ow - TILE * (cols - 1))
                local fileID = o[4 + (j - 1) * cols + k]
                if fileID then
                    n = n + 1
                    local tex = overlayTex[n] or art:CreateTexture(nil, "ARTWORK", nil, 1)
                    overlayTex[n] = tex
                    tex:SetTexture(fileID, nil, nil, "TRILINEAR")
                    tex:SetTexCoord(0, pw / (k < cols and TILE or FileSize(pw)), 0, ph / (j < rows and TILE or FileSize(ph)))
                    tex.x, tex.y, tex.w, tex.h = x + TILE * (k - 1), y + TILE * (j - 1), pw, ph
                    tex:Show()
                end
            end
        end
    end
end

-- the bosses beside the map: on this floor in gold, elsewhere in white (a click goes to their floor), and those
-- whose place is not known in grey
local function PaintList()
    for i, row in ipairs(bossRows) do
        local boss = row:IsShown() and Data(current.inst).bosses[i]
        if boss then
            if boss[2] == 0 then
                row.text:SetTextColor(0.55, 0.55, 0.55)
            elseif boss[2] == current.floor then
                row.text:SetTextColor(1, 0.82, 0)
            else
                row.text:SetTextColor(1, 1, 1)
            end
        end
    end
end

-- where a floor's tiles go on its picture and what of each shows: Blizzard's 4 x 3 (1002 x 668 of them), or the
-- part of the game's minimap tiles its crop says (top, left, bottom, right, in those tiles)
local function Cut(floor)
    wipe(cuts)
    local crop = floor.crop
    if not crop then
        pictureW, pictureH = ART_W, ART_H
        for i = 1, #floor[1] do
            local row, col = math.floor((i - 1) / 4), (i - 1) % 4
            local w, h = math.min(TILE, ART_W - col * TILE), math.min(TILE, ART_H - row * TILE)
            cuts[i] = { col * TILE, row * TILE, w, h, 0, w / TILE, 0, h / TILE }
        end
        return
    end
    local top, left, bottom, right = crop[1], crop[2], crop[3], crop[4]
    local row0, col0 = math.floor(top), math.floor(left)
    local cols = math.ceil(right) - col0
    pictureW, pictureH = (right - left) * MINIMAP, (bottom - top) * MINIMAP
    for i = 1, #floor[1] do
        local ty, tx = row0 + math.floor((i - 1) / cols), col0 + (i - 1) % cols
        local l, r = math.max(tx, left), math.min(tx + 1, right)
        local t, b = math.max(ty, top), math.min(ty + 1, bottom)
        cuts[i] = { (l - left) * MINIMAP, (t - top) * MINIMAP, (r - l) * MINIMAP, (b - t) * MINIMAP, l - tx, r - tx, t - ty, b - ty }
    end
end

local function ShowFloor(index)
    local d = Data(current.inst)
    local floor = d.floors[index]
    current.floor = index
    Cut(floor)
    for i = 1, math.max(#tiles, #cuts) do
        local fileID = floor[1][i]
        tiles[i] = tiles[i] or art:CreateTexture(nil, "ARTWORK")
        if fileID and fileID ~= 0 then tiles[i]:SetTexture(fileID, nil, nil, "TRILINEAR") end
        tiles[i]:SetShown(fileID ~= nil and fileID ~= 0)
    end
    ShowOverlays(floor[3])
    for _, pin in ipairs(bossPins) do pin:Hide() end
    local n = 0
    for i, boss in ipairs(d.bosses) do
        if boss[2] == index then
            n = n + 1
            local pin = bossPins[n]
            if not pin then
                pin = CreateFrame("Button", nil, art)
                pin:SetSize(22, 22)
                pin.icon = pin:CreateTexture(nil, "ARTWORK")
                pin.icon:SetAllPoints()
                pin.icon:SetAtlas("DungeonSkull")
                pin.label = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                pin.label:SetPoint("TOP", pin, "BOTTOM", 0, -1)
                pin.label:SetShadowOffset(1, -1)
                pin:SetScript("OnMouseUp", BackOnRightClick)
                bossPins[n] = pin
            end
            pin.x, pin.y = boss[3], boss[4]
            pin.label:SetText(("%d. %s"):format(i, ns.Name(boss[1])))
            pin:Show()
        end
    end
    for i, b in ipairs(floorButtons) do
        if b:IsShown() then
            if i == index then b:LockHighlight() else b:UnlockHighlight() end
        end
    end
    local floorName = ns.Name(floor[2])
    title:SetText(current.name .. (#d.floors > 1 and floorName ~= "" and ("  ·  " .. floorName) or ""))
    PaintList()
    Layout()
end

--------------------------------------------------------------------------------------------------------------
-- A battleground's live layer
--------------------------------------------------------------------------------------------------------------

local function PinTooltip(pin)
    if not pin.name then return end
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:SetText(pin.name, 1, 1, 1)
    if pin.desc and pin.desc ~= "" then GameTooltip:AddLine(pin.desc, nil, nil, nil, true) end
    GameTooltip:Show()
end

local SIDE_COLOR = { A = { 0.35, 0.65, 1 }, H = { 1, 0.3, 0.25 } }

local function NewPin(size, level)
    local pin = CreateFrame("Button", nil, art)
    pin:SetSize(size, size)
    pin:SetFrameLevel(art:GetFrameLevel() + level)
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetAllPoints()
    pin.label = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pin.label:SetPoint("TOP", pin, "BOTTOM", 0, -1)
    pin.label:SetShadowOffset(1, -1)
    pin:SetScript("OnEnter", PinTooltip)
    pin:SetScript("OnLeave", GameTooltip_Hide)
    pin:SetScript("OnMouseUp", BackOnRightClick)
    return pin
end

-- The objectives' states while you are in a battleground, heard with the map closed too (an objective's state
-- is a point of interest of its own): [its name] = { id, since (false: it was so when Zmap first saw it) }
local states, trackedMap = {}, nil
local function TrackObjectives()
    local _, kind, _, _, _, _, _, inst = GetInstanceInfo()
    local d = kind == "pvp" and inst and Data(inst)
    local map = d and d.map
    if map ~= trackedMap then
        wipe(states)
        trackedMap = map
    end
    if not (map and C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap) then return end
    for _, id in ipairs(C_AreaPoiInfo.GetAreaPOIForMap(map) or {}) do
        local info = C_AreaPoiInfo.GetAreaPOIInfo(map, id)
        local key = info and info.name
        if key and not IsSecret(key) then
            local s = states[key]
            if not s then
                states[key] = { id = id, since = false }
            elseif s.id ~= id then
                s.id, s.since = id, GetTime()
            end
        end
    end
end

-- seconds until an assaulted objective falls (nil: not known, it was assaulted before Zmap saw it change)
local function TimeLeft(d, id, name)
    if C_AreaPoiInfo.GetAreaPOISecondsLeft then
        local s = C_AreaPoiInfo.GetAreaPOISecondsLeft(id)
        if s and not IsSecret(s) and s > 0 then return s end
    end
    local st = states[name]
    if st and st.id == id and st.since and d.capture then
        return math.max(0, d.capture - (GetTime() - st.since))
    end
end

-- the countdowns under the objectives in conflict, in the colour of who assaults
local function UpdateTimers()
    local d = current and Data(current.inst)
    for _, pin in ipairs(poiPins) do
        local left = pin:IsShown() and pin.side and TimeLeft(d, pin.poi, pin.name)
        if left and left > 0 then
            local c = SIDE_COLOR[pin.side]
            pin.label:SetText(("%d:%02d"):format(math.floor(left / 60), math.floor(left % 60)))
            pin.label:SetTextColor(c[1], c[2], c[3])
            pin.label:Show()
        else
            pin.label:Hide()
        end
    end
end

-- the objectives: the game's points of interest on the map, their icon showing who holds them
local function UpdatePOIs()
    for _, pin in ipairs(poiPins) do pin:Hide() end
    local map = LiveMap()
    if not (map and C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap) then return end
    local conflicts = Data(current.inst).conflicts or {}
    local n = 0
    for _, id in ipairs(C_AreaPoiInfo.GetAreaPOIForMap(map) or {}) do
        local info = C_AreaPoiInfo.GetAreaPOIInfo(map, id)
        local x, y
        if info and info.position then x, y = info.position:GetXY() end
        if x and not IsSecret(x) and not IsSecret(y) then
            n = n + 1
            local pin = poiPins[n] or NewPin(20, 2)
            poiPins[n] = pin
            if info.atlasName then
                local atlas = info.atlasName
                if info.textureKit then atlas = (ATLAS_WITH_TEXTURE_KIT_PREFIX or "%s-%s"):format(info.textureKit, atlas) end
                pin.icon:SetAtlas(atlas)
            else
                pin.icon:SetTexture("Interface\\Minimap\\POIIcons")
                local coords = C_Minimap and C_Minimap.GetPOITextureCoords or GetPOITextureCoords
                pin.icon:SetTexCoord(coords(info.textureIndex or 0))
            end
            pin.name, pin.desc, pin.poi, pin.side = info.name, info.description, id, conflicts[id]
            pin.x, pin.y = x, y
            Place(pin)
            pin:Show()
        end
    end
    UpdateTimers()
end

-- who carries a flag: one of your faction's, an enemy (the game shows them as arena units); the enemies' one,
-- one of your group (its aura on them). name, class, or nil
local FLAG_AURAS = { 23333, 23335, 301089, 301091 }   -- Warsong Flag, Silverwing Flag, Horde Flag, Alliance Flag
local function Named(unit)
    local name = UnitName(unit)
    if name and not IsSecret(name) then return name, select(2, UnitClass(unit)) end
end
local function HasFlag(unit)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return false end
    for _, spell in ipairs(FLAG_AURAS) do
        local name = C_Spell.GetSpellName(spell)
        local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, name or "", "HELPFUL")
        if name and ok and aura then return true end
    end
    return false
end
local function Carrier(texture)
    local flag = type(texture) == "string" and (texture:find("Alliance") and "Alliance" or texture:find("Horde") and "Horde")
    if not flag then return end
    if flag == UnitFactionGroup("player") then
        for i = 1, 5 do
            if UnitExists("arena" .. i) then return Named("arena" .. i) end
        end
        return
    end
    if HasFlag("player") then return Named("player") end
    local prefix, count = IsInRaid() and "raid" or "party", IsInRaid() and 40 or 4
    for i = 1, count do
        local unit = prefix .. i
        if UnitExists(unit) and HasFlag(unit) then return Named(unit) end
    end
end

-- the flags (or what is carried like one), where they are or who carries them
local carrierWait = 0
local function UpdateFlags(elapsed)
    local map = LiveMap()
    local count = map and GetNumBattlefieldFlagPositions and GetNumBattlefieldFlagPositions() or 0
    carrierWait = carrierWait - (elapsed or 1)
    local carriers = carrierWait <= 0   -- (who carries them: once a second, they are looked for in the group)
    if carriers then carrierWait = 1 end
    for i = 1, math.max(count, #flagPins) do
        local x, y, texture
        if i <= count then x, y, texture = C_PvP.GetBattlefieldFlagPosition(i, map) end
        local pin = flagPins[i]
        if x and texture and not IsSecret(x) and not IsSecret(y) then
            pin = pin or NewPin(26, 4)
            flagPins[i] = pin
            pin.icon:SetTexture(texture)
            pin.x, pin.y = x, y
            if carriers then
                local name, class = Carrier(texture)
                pin.name = name
                local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
                pin.label:SetText(name or "")
                pin.label:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
                pin.label:SetShown(name ~= nil)
            end
            Place(pin)
            pin:Show()
        elseif pin then
            pin:Hide()
        end
    end
end

-- your group: the game's own frame (Blizzard's map draws it with it), over the picture
local function Units()
    if units == nil then
        local ok, f = pcall(CreateFrame, "UnitPositionFrame", nil, art, "UnitPositionFrameTemplate")
        units = ok and f or false
        if units then
            units:SetAllPoints(art)
            units:SetFrameLevel(art:GetFrameLevel() + 6)
            units:SetPinSize("player", 26)
            units:SetPinSize("party", 12)
            units:SetPinSize("raid", 9)
            units:SetPinTexture("player", "UI-WorldMapArrow")
            units:SetMouseOverUnitExcluded("player", true)
        end
    end
    return units or nil
end

local flagWait = 0
local function LiveUpdate(_, elapsed)
    if units and units:IsShown() then
        units:UpdatePlayerPins()
        units:UpdateTooltips(GameTooltip)
    end
    flagWait = flagWait - elapsed
    if flagWait <= 0 then
        UpdateFlags(0.1 - flagWait)
        UpdateTimers()
        flagWait = 0.1
    end
end

--------------------------------------------------------------------------------------------------------------
-- Where you are inside a dungeon. The game tells addons nothing there, but DungeonNav (Dungeon Maps Navigation,
-- by smitrovic), when it is installed, works it out: Zmap asks its locator (DungeonNavLocator: Start, Get,
-- IsRunning, Stop, what it offers other code) and draws your arrow on the floor that holds you. Nothing of
-- DungeonNav is copied into Zmap; its own option to find you ("locate") is followed.
--------------------------------------------------------------------------------------------------------------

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
    if not (current and IsInInstance()) then return end
    local _, _, _, _, _, _, _, inst = GetInstanceInfo()
    return inst == current.inst and Navigator()
end

local function YouArrow()
    if not you then
        you = CreateFrame("Frame", nil, art)
        you:SetSize(24, 24)
        you:SetFrameLevel(art:GetFrameLevel() + 7)
        you.icon = you:CreateTexture(nil, "OVERLAY")
        you.icon:SetAllPoints()
        you.icon:SetAtlas("minimaparrow")
        youPins[1] = you
    end
    return you
end

local function UpdateYou()
    local nav = Finding()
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
    local floors = Data(current.inst).floors
    local u, v = OnFloor(floors[current.floor], wx, wy)
    if not u and not (current.chosen and GetTime() - current.chosen < CHOSEN) then
        for i, floor in ipairs(floors) do   -- (the first floor that holds you: the map goes there)
            if i ~= current.floor and OnFloor(floor, wx, wy) then
                ShowFloor(i)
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
    Place(arrow)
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
    if you and you:IsShown() then return you.x, you.y, current and current.floor end
end

local youWait = 0
local function DungeonUpdate(_, elapsed)
    youWait = youWait - elapsed
    if youWait <= 0 then
        youWait = 0.1
        UpdateYou()
    end
end

local function StartLive()
    local map = LiveMap()
    local f = map and Units()
    if f then
        local hidden = C_Map.GetMapDisplayInfo and C_Map.GetMapDisplayInfo(map)
        f:SetUiMapID(map)
        f:SetNeedsFullUpdate()
        f:SetShown(not hidden)
    elseif units then
        units:Hide()
    end
    TrackObjectives()
    UpdatePOIs()
    flagWait, carrierWait = 0, 0
    UpdateFlags()
    youWait = 0
    if map then
        view:SetScript("OnUpdate", ns.Guard(LiveUpdate))
    elseif Finding() then
        view:SetScript("OnUpdate", ns.Guard(DungeonUpdate))
    else
        view:SetScript("OnUpdate", nil)
        if you then you:Hide() end
    end
end

ns.On("AREA_POIS_UPDATED", function()
    TrackObjectives()
    if LiveMap() then UpdatePOIs() end
end)
ns.On("PLAYER_ENTERING_WORLD", TrackObjectives)

-- for /zmap check: what the live layer shows (nil: no battleground's map shown)
function D.Live()
    if not LiveMap() then return end
    local pois, flags, timers, carriers = 0, 0, {}, {}
    for _, pin in ipairs(poiPins) do
        if pin:IsShown() then
            pois = pois + 1
            if pin.label:IsShown() then timers[#timers + 1] = pin.name .. " " .. pin.label:GetText() end
        end
    end
    for _, pin in ipairs(flagPins) do
        if pin:IsShown() then
            flags = flags + 1
            if pin.label:IsShown() then carriers[#carriers + 1] = pin.label:GetText() end
        end
    end
    return { units = units and units:IsShown() or false, pois = pois, flags = flags, timers = timers, carriers = carriers }
end

--------------------------------------------------------------------------------------------------------------

local function Create(viewport)
    view = CreateFrame("Frame", nil, viewport)
    view:SetAllPoints(viewport)
    view:SetFrameLevel(viewport:GetFrameLevel() + 250)   -- (over the layers panel too)
    view:EnableMouse(true)       -- (the world map under it does not take the clicks)
    view:EnableMouseWheel(true)
    view:SetScript("OnMouseWheel", function() end)
    view:SetScript("OnMouseUp", BackOnRightClick)
    view:SetScript("OnHide", StopYou)
    view:Hide()
    local bg = view:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.06, 1)
    art = CreateFrame("Frame", nil, view)
    art:SetPoint("CENTER", -LIST_W / 2, -14)
    title = view:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 10, -8)
    back = ns.Button(view, L.BACK_TO_WORLD, 130, function() D.Close() end)
    back:SetPoint("TOPRIGHT", -6, -6)
    view.journal = ns.Button(view, L.JOURNAL, 90, function()
        if current then ns.Journal.Open(D.JournalPage()) end
    end, L.JOURNAL_TIP)
    view.journal:SetPoint("RIGHT", back, "LEFT", -4, 0)
    view.journal:Hide()
    local hint = view:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMRIGHT", -8, 8)
    hint:SetText(L.DUNGEON_BACK_HINT)
    -- the bosses, down the right side
    list = CreateFrame("Frame", nil, view)
    list:SetPoint("TOPRIGHT", -8, -36)
    list:SetPoint("BOTTOMRIGHT", -8, 26)
    list:SetWidth(LIST_W)
    local head = list:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("TOPLEFT", 0, 0)
    head:SetText(L.BOSSES)
    list.head = head
    view:SetScript("OnSizeChanged", Layout)
end

-- to the floor where a boss stands (if its place is known)
function D.GoToBoss(i)
    local boss = current and Data(current.inst).bosses[i]
    if boss and boss[2] > 0 then ShowFloor(boss[2]) end
end

local function FillList()
    local bosses = Data(current.inst).bosses
    for _, row in ipairs(bossRows) do row:Hide() end
    for i, boss in ipairs(bosses) do
        local row = bossRows[i]
        if not row then
            row = CreateFrame("Button", nil, list)
            row:SetHeight(16)
            row:SetPoint("RIGHT", list, "RIGHT")
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text:SetAllPoints()
            row.text:SetJustifyH("LEFT")
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            bossRows[i] = row
        end
        row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -18 - (i - 1) * 16)
        row.text:SetText(("%d. %s"):format(i, ns.Name(boss[1])))
        row:SetScript("OnClick", function(_, button)
            if button == "RightButton" then D.Close() else D.GoToBoss(i) end
        end)
        row:Show()
    end
    list.head:SetShown(#bosses > 0)
end

-- open an instance's map (its instance map ID, as GetInstanceInfo gives it); name: what to call it
function D.Open(inst, name, floorIndex)
    local d = Data(inst)
    if not d or not ns.Map.Frame() then return false end
    ns.Fire("ZMAP_CLICK")   -- (as a click elsewhere: what hangs from a mark closes)
    if not view then Create(ns.Map.Frame().viewport) end
    current = { inst = inst, name = name or "" }
    current.journal = ns.Journal.Page(ns.Journal.EnglishName(inst), name)
    view.journal:SetShown(current.journal ~= nil)
    for _, b in ipairs(floorButtons) do b:Hide() end
    if #d.floors > 1 then
        local x = 10
        for i, floor in ipairs(d.floors) do
            local b = floorButtons[i]
            if not b then
                b = ns.Button(view, "", 80)
                floorButtons[i] = b
            end
            local label = ns.Name(floor[2])
            b:SetText(label ~= "" and label or tostring(i))
            b:SetWidth(math.min(170, (b:GetFontString() and b:GetFontString():GetStringWidth() or 60) + 24))
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", x, 6)
            x = x + b:GetWidth() + 4
            b:SetScript("OnClick", function()
                current.chosen = GetTime()   -- (your arrow does not take the map to its floor for a while)
                ShowFloor(i)
            end)
            b:Show()
        end
    end
    view:Show()
    FillList()
    ShowFloor(floorIndex and d.floors[floorIndex] and floorIndex or 1)
    StartLive()
    return true
end

function D.Close()
    if view then view:Hide() end
end

-- for the tests: the bosses listed, and the numbers on the floor shown
function D.Shown()
    local listed, placed = {}, {}
    for _, row in ipairs(bossRows) do if row:IsShown() then listed[#listed + 1] = row.text:GetText() end end
    for _, pin in ipairs(bossPins) do if pin:IsShown() then placed[#placed + 1] = pin.label:GetText() end end
    return listed, placed, current and current.floor
end

-- inside an instance, the map opens on it
ns.On("ZMAP_SHOW", function()
    if not IsInInstance() then
        D.Close()
        return
    end
    local name, _, _, _, _, _, _, inst = GetInstanceInfo()
    if inst and D.Has(inst) then D.Open(inst, name) end
end)
