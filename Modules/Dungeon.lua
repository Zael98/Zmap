-- A dungeon's or a battleground's own map, over the world map: inside an instance when you open the map, or with
-- a click on a dungeon's entrance. The game's pictures of it a floor at a time (Data/DungeonMaps.lua: Forever's
-- tables have none of the dungeons', its install has the pictures; Forever's new dungeons, that no game has a map
-- of, by the game's minimap of them), a dungeon's bosses in order beside it (numbered on the map where their place
-- is known), and back to the world map (the button, or a right-click).
-- What moves on it is drawn by layers of their own: your arrow in a dungeon (DungeonYou.lua), and a battleground's
-- group, objectives and flags (Battleground.lua).
local _, ns = ...
local L = ns.L
local D = {}
ns.Dungeon = D
D.pins = { boss = {} }   -- the pins on the picture, by layer: { x, y } each (0..1 of it), placed again as it is resized
D.layers = {}            -- { Start = called as a map opens (what it returns runs every frame), Stop = as it closes }

local ART_W, ART_H, TILE = 1002, 668, 256
local MINIMAP = 512   -- a minimap tile's side
local LIST_W = 190
local view, art, title, back, list
local tiles, overlayTex, floorButtons, bossPins, bossRows = {}, {}, {}, D.pins.boss, {}
local cuts = {}       -- the floor shown's tiles: { x, y, w, h (on its picture), left, right, top, bottom (of the tile) }
local pictureW, pictureH = ART_W, ART_H
local current   -- { inst, floor, name, chosen (when you picked its floor yourself) }

local function Data(inst) return ns.DUNGEON_MAPS and ns.DUNGEON_MAPS[inst] end
D.Data = Data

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

-- what is shown ({ inst, floor, name, chosen }; nil: nothing yet), and the frame of its picture
function D.Current() return current end
function D.Art() return art end

-- a pin at its place on the picture (x, y: 0..1 of it)
local function Place(pin)
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", art, "TOPLEFT", pin.x * art:GetWidth(), -pin.y * art:GetHeight())
end
D.Place = Place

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
    for _, pins in pairs(D.pins) do
        for _, pin in ipairs(pins) do
            if pin:IsShown() then Place(pin) end
        end
    end
end

local function BackOnRightClick(_, button) if button == "RightButton" then D.Close() end end
D.BackOnRightClick = BackOnRightClick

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
D.ShowFloor = ShowFloor

local function Create(viewport)
    view = CreateFrame("Frame", nil, viewport)
    view:SetAllPoints(viewport)
    view:SetFrameLevel(viewport:GetFrameLevel() + 250)   -- (over the layers panel too)
    view:EnableMouse(true)       -- (the world map under it does not take the clicks)
    view:EnableMouseWheel(true)
    view:SetScript("OnMouseWheel", function() end)
    view:SetScript("OnMouseUp", BackOnRightClick)
    view:SetScript("OnHide", function()
        for _, layer in ipairs(D.layers) do if layer.Stop then layer.Stop() end end
    end)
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
    local update
    for _, layer in ipairs(D.layers) do update = layer.Start() or update end
    view:SetScript("OnUpdate", update and ns.Guard(update) or nil)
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
