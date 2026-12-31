-- Hardcore: on a Hardcore realm, what can kill you. The data's enemies dangerous at your level are on the map
-- ("Hardcore: dangers") and on the minimap, and a warning comes when you get near one of the worst. Off a Hardcore
-- realm none of it is offered, drawn or looked for, unless you ask for it with /zmap hardcore on.
--   elite:  an elite at most 3 levels below you, or above
--   deadly: 5 levels or more above you
--   high:   3 or 4 levels above you (on the map and minimap only: they are everywhere at a zone's edge)
-- Enemies more than 12 levels above you are left out (their zone's level range says it), unless elite.
-- The data says where each one stands, not where it walks: patrols and runners go farther.
local _, ns = ...
local L, Geo, N = ns.L, ns.Geo, ns.Npcs
local H = {}
ns.Hardcore = H

local NPCS = ns.NPCS or {}
local ELITE_BELOW, HIGH, DEADLY = 3, 3, 5
local FAR = 12       -- levels: an enemy farther above is in a zone whose level range already says so (elites always count)
local NEAR = 60      -- yards: a warning this close
local AGAIN = 300    -- seconds before the same enemy warns again
local PAUSE = 30     -- seconds between two warnings (a mine full of elites warns once, not of each kind)
local CELL = 100     -- yards: the grid the minimap and the warning look in
local RANK = { elite = 3, deadly = 2, high = 1 }
local COLOR = { elite = { 1, 0.75, 0.15 }, deadly = { 1, 0.2, 0.2 }, high = { 1, 0.5, 0.2 } }

-- Hardcore for this character: the realm's ruleset, or what /zmap hardcore said (on, off; auto: the realm's)
function H.Active()
    local forced = ns.char and ns.char.hardcore
    if forced ~= nil then return forced end
    local rules = C_GameRules
    return rules and rules.IsHardcoreActive and rules.IsHardcoreActive() or false
end

-- one of Hardcore's options, on and in Hardcore
function H.On(option) return H.Active() and ns.Opt(option) and true or false end

-- the highest level an NPC of the data can have (nil: none known)
local function Top(id)
    local level = NPCS[id] and NPCS[id][5]
    return level and tonumber(level:match("(%d+)$"))
end

-- how dangerous an NPC is to you at a level: "elite", "deadly", "high" or nil
function H.Tier(id, level)
    local d = NPCS[id]
    local top = Top(id)
    if not top or d[3] ~= 0 or N.Friendly(id) then return end   -- (townsfolk and your side's never)
    if N.Elite(id) and top >= level - ELITE_BELOW then return "elite" end
    if top > level + FAR then return end
    if top >= level + DEADLY then return "deadly" end
    if top >= level + HIGH then return "high" end
end

--------------------------------------------------------------------------------------------------------------
-- The dangers at your level: built again when your level changes, the worst first
--------------------------------------------------------------------------------------------------------------

local list, listLevel, grid
local version = 0

local function Key(x, y) return math.floor(x / CELL) .. ":" .. math.floor(y / CELL) end

local function List()
    local level = UnitLevel("player") or 1
    if list and listLevel == level then return list end
    list, listLevel, grid, version = {}, level, {}, version + 1
    for id in pairs(NPCS) do
        local tier = H.Tier(id, level)
        if tier then
            for _, s in ipairs(N.Places(id)) do
                local kind = Geo.Kind(s[1])
                if kind and kind ~= "city" then   -- (the other side's capitals: their guards, all of them)
                    local u, v = Geo.ToWorld(s[1], s[2], s[3])
                    if u then list[#list + 1] = { id = id, tier = tier, m = s[1], x = s[2], y = s[3], u = u, v = v } end
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if RANK[a.tier] ~= RANK[b.tier] then return RANK[a.tier] > RANK[b.tier] end
        return a.id < b.id
    end)
    for _, d in ipairs(list) do
        local instance = Geo.Instance(d.m)
        d.wx, d.wy = Geo.ToYards(instance, d.u, d.v)
        if d.wx then
            grid[instance] = grid[instance] or {}
            local cells, key = grid[instance], Key(d.wx, d.wy)
            cells[key] = cells[key] or {}
            table.insert(cells[key], d)
        end
    end
    return list
end
H.List = List

function H.Version()
    List()
    return version
end

-- the dangers within `yards` of a point (yards) of a continent
function H.Around(instance, px, py, yards)
    List()
    local cells, out = grid[instance], {}
    if not cells then return out end
    local reach, x0, y0 = math.ceil(yards / CELL), math.floor(px / CELL), math.floor(py / CELL)
    for i = x0 - reach, x0 + reach do
        for j = y0 - reach, y0 + reach do
            for _, d in ipairs(cells[i .. ":" .. j] or {}) do
                if (d.wx - px) ^ 2 + (d.wy - py) ^ 2 <= yards * yards then out[#out + 1] = d end
            end
        end
    end
    return out
end

function H.Color(tier) return COLOR[tier] end

-- in words: "Level 24  Elite", and why it is a danger
local function Why(d)
    if d.tier == "elite" then return L.HC_ELITE end
    return L.HC_ABOVE:format((Top(d.id) or 0) - (UnitLevel("player") or 1))
end

--------------------------------------------------------------------------------------------------------------
-- On the map
--------------------------------------------------------------------------------------------------------------

local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local P = ns.Pins.New("hcDanger", { level = 33, size = 18, option = "hcDanger", minZoom = 2.6, cull = true })
local Shown = P.Shown
function P:Shown() return H.Active() and Shown(self) end

function P:Refresh()
    self:ReleaseAll()
    local u0, v0, u1, v1 = ns.Pins.ViewBox()
    -- one icon where several would lie on top of each other at this zoom (the worst: they come first)
    local apart = self.size * (ns.Opt("iconScale") or 1) / ns.Map.K()
    local taken = {}
    for _, d in ipairs(List()) do
        if d.u > u0 and d.u < u1 and d.v > v0 and d.v < v1 then
            local x, y = d.u * Geo.W, d.v * Geo.H
            local cx, cy = math.floor(x / apart), math.floor(y / apart)
            local free = true
            for i = cx - 1, cx + 1 do
                for j = cy - 1, cy + 1 do
                    local near = taken[i .. ":" .. j]
                    for k = 1, near and #near or 0, 2 do
                        if (near[k] - x) ^ 2 + (near[k + 1] - y) ^ 2 < apart * apart then free = false end
                    end
                end
            end
            if free then
                local key = cx .. ":" .. cy
                taken[key] = taken[key] or {}
                table.insert(taken[key], x)
                table.insert(taken[key], y)
                local pin = self:Acquire()
                if d.tier == "high" then
                    pin.icon:SetAtlas("WhiteCircle-RaidBlips")
                else
                    pin.icon:SetTexture(SKULL)
                    pin.icon:SetTexCoord(0, 1, 0, 1)
                end
                local c = COLOR[d.tier]
                pin.icon:SetVertexColor(c[1], c[2], c[3])
                pin.danger = d
                self:Place(pin, d.u, d.v)
            end
        end
    end
end

function P:Tooltip(pin, tip)
    local d, c = pin.danger, COLOR[pin.danger.tier]
    tip:SetText(N.Name(d.id), c[1], c[2], c[3])
    local level = N.LevelText(d.id)
    if level ~= "" then tip:AddLine(level, 0.8, 0.8, 0.8) end
    tip:AddLine(Why(d), 1, 0.35, 0.35)
    ns.Hint(tip, Geo.Where(d.m, d.x, d.y))
    ns.Hint(tip, L.HC_WANDER, true)
    ns.Hint(tip, L.CTRL_NAVIGATE)
end

function P:OnClick(pin, button)
    if button == "LeftButton" and IsControlKeyDown() then
        local d = pin.danger
        ns.Waypoints.Go(d.m, d.x, d.y, N.Name(d.id))
    end
end

--------------------------------------------------------------------------------------------------------------
-- The warning: near one of the worst (elite or deadly), out of combat and on your feet
--------------------------------------------------------------------------------------------------------------

local warned = {}   -- [npcID] = GetTime() of its last warning
local last          -- GetTime() of the last warning

local function Warn(d)
    local text = L.HC_NEAR:format(N.Name(d.id), N.LevelText(d.id))
    if RaidNotice_AddMessage and RaidWarningFrame then
        RaidNotice_AddMessage(RaidWarningFrame, text, ChatTypeInfo and ChatTypeInfo.RAID_WARNING or { r = 1, g = 0.3, b = 0.3 })
    end
    PlaySound(SOUNDKIT.RAID_WARNING)
    ns.Print(text)
end

function H.Look()
    if not H.On("hcAlert") or IsInInstance() or UnitIsDeadOrGhost("player") or InCombatLockdown()
        or UnitOnTaxi("player") then return end
    local px, py, instance = Geo.PlayerYards()
    if not px then return end
    local now, best, bd = GetTime(), nil, nil
    if last and now - last < PAUSE then return end
    for _, d in ipairs(H.Around(instance, px, py, NEAR)) do
        if d.tier ~= "high" and not (warned[d.id] and now - warned[d.id] < AGAIN) then
            local dist = (d.wx - px) ^ 2 + (d.wy - py) ^ 2
            if not bd or dist < bd then best, bd = d, dist end
        end
    end
    if best then
        warned[best.id], last = now, now
        Warn(best)
    end
end

-- looked for once a second, and only in Hardcore
local ticker
local function Watch()
    local on = H.Active()
    if on and not ticker then
        ticker = C_Timer.NewTicker(1, ns.Guard(H.Look))
    elseif not on and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

--------------------------------------------------------------------------------------------------------------
-- /zmap hardcore [on | off | auto | ask]
--------------------------------------------------------------------------------------------------------------

-- the mode for this character: "auto" (the realm's), true (on) or false (off); says which it is now
function H.Set(mode)
    if mode == "auto" then ns.char.hardcore = nil else ns.char.hardcore = mode end
    ns.char.hardcoreAsk = nil   -- (chosen: the question of a new character is answered)
    ns.char.hardcoreTold = true
    if mode == "auto" then ns.Print(L.HC_MODE_AUTO) end
    ns.Print(H.Active() and L.HC_MODE_ON or L.HC_MODE_OFF)
    Watch()
    ns.Fire("ZMAP_OPTION", "hardcore")
    P:Update()
    ns.MinimapPins.Update()
end

local WORDS = { on = true, si = true, yes = true, off = false, no = false }
ns.commands.hardcore = function(rest)
    local word = ns.Fold(rest or "")
    if word == "ask" or word == "elegir" then
        H.Ask()
    elseif word == "auto" then
        H.Set("auto")
    elseif WORDS[word] ~= nil then
        H.Set(WORDS[word])
    else   -- (no word: what it is now)
        if ns.char.hardcore == nil then ns.Print(L.HC_MODE_AUTO) end
        ns.Print(H.Active() and L.HC_MODE_ON or L.HC_MODE_OFF)
    end
end

--------------------------------------------------------------------------------------------------------------
-- A new character is asked once, in a window in the middle of the screen: three cards, Hardcore (always on), Normal
-- (off) and Auto (the realm's), each over a piece of a map of the game (Burning Steppes, Elwynn Forest, Azeroth)
--------------------------------------------------------------------------------------------------------------

local GOLD = { 1, 0.82, 0 }
local CARD_W, CARD_H, GAP = 176, 220, 12
local CARDS = {
    { mode = true, name = "HC_ASK_ON", tip = "HC_ASK_ON_TIP", map = 1428, tint = { 1, 0.55, 0.45 },
      cutout = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" },
    { mode = false, name = "HC_ASK_OFF", tip = "HC_ASK_OFF_TIP", map = 1429, tint = { 0.8, 1, 0.8 },
      icon = "Interface\\Icons\\INV_Misc_Map_01" },
    { mode = "auto", name = "HC_ASK_AUTO", tip = "HC_ASK_AUTO_TIP", map = 947, tint = { 0.75, 0.85, 1 },
      atlas = "mechagon-projects" },
}
local WHITE = "Interface\\Buttons\\WHITE8X8"

-- a card's picture: 2 x 2 tiles from the top middle of a map's art (rows 1-2, columns 2-3 of its 4 x 3), on a
-- square as tall as the card, its sides cut off
local function Picture(card, mapID, tint)
    local tiles = ns.MAPS and ns.MAPS[mapID] and ns.MAPS[mapID][5]
    if not tiles then return end
    local half, cut = CARD_H / 2, (CARD_H - CARD_W) / 2
    for i, index in ipairs({ 2, 3, 6, 7 }) do
        local t = card:CreateTexture(nil, "BACKGROUND")
        local right, bottom = i % 2 == 0, i > 2
        t:SetTexture(tiles[index])
        t:SetSize(half - cut, half)
        t:SetPoint("TOPLEFT", right and half - cut or 0, bottom and -half or 0)
        local c = cut / half
        if right then t:SetTexCoord(0, 1 - c, 0, 1) else t:SetTexCoord(c, 1, 0, 1) end
        t:SetVertexColor(tint[1], tint[2], tint[3])
    end
end

local function Card(parent, i, c)
    local card = CreateFrame("Button", nil, parent, "BackdropTemplate")
    card:SetSize(CARD_W, CARD_H)
    card:SetPoint("TOPLEFT", 16 + (i - 1) * (CARD_W + GAP), -90)
    Picture(card, c.map, c.tint)
    local shade = card:CreateTexture(nil, "BORDER")   -- (darker at the bottom, under the words)
    shade:SetTexture(WHITE)
    shade:SetPoint("BOTTOMLEFT")
    shade:SetPoint("BOTTOMRIGHT")
    shade:SetHeight(96)
    shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.92), CreateColor(0, 0, 0, 0))
    card.dim = card:CreateTexture(nil, "BORDER", nil, 1)
    card.dim:SetTexture(WHITE)
    card.dim:SetAllPoints()
    card.dim:SetVertexColor(0, 0, 0, 0.3)
    card:SetBackdrop({ edgeFile = WHITE, edgeSize = 2 })
    card:SetBackdropBorderColor(0.35, 0.33, 0.28, 1)
    -- the icon in the middle, alone (at about its own 64 px on screen: sharp)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetPoint("CENTER", 0, 8)
    if c.atlas then   -- (cut out, no ground of its own)
        card.icon:SetAtlas(c.atlas)
        card.icon:SetSize(64, 64)
    elseif c.cutout then
        card.icon:SetTexture(c.cutout)
        card.icon:SetSize(60, 60)
    else
        card.icon:SetTexture(c.icon)
        card.icon:SetSize(54, 54)
        card.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)   -- (without the icon's own frame)
    end
    card.name = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    card.name:SetPoint("BOTTOM", 0, 40)
    card.tip = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.tip:SetPoint("TOP", card.name, "BOTTOM", 0, -4)
    card.tip:SetWidth(CARD_W - 16)
    card.tip:SetJustifyH("CENTER")
    card.mode, card.c = c.mode, c
    card:SetScript("OnEnter", function()
        card:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
        card.dim:SetVertexColor(0, 0, 0, 0)
    end)
    card:SetScript("OnLeave", function()
        card:SetBackdropBorderColor(0.35, 0.33, 0.28, 1)
        card.dim:SetVertexColor(0, 0, 0, 0.3)
    end)
    card:SetScript("OnClick", function()
        parent:Hide()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        H.Set(card.mode)
    end)
    return card
end

local ask
function H.Ask()
    if not ask then
        ask = CreateFrame("Frame", "ZmapHardcoreAsk", UIParent, "BackdropTemplate")
        ask:SetSize(32 + 3 * CARD_W + 2 * GAP, 90 + CARD_H + 40)
        ask:SetPoint("CENTER", 0, 60)
        ask:SetFrameStrata("FULLSCREEN_DIALOG")
        ns.Dark(ask, 0.97, 1, 0.07)
        ask:EnableMouse(true)
        ask:SetMovable(true)
        ask:RegisterForDrag("LeftButton")
        ask:SetScript("OnDragStart", ask.StartMoving)
        ask:SetScript("OnDragStop", ask.StopMovingOrSizing)
        local logo = ask:CreateTexture(nil, "ARTWORK")
        logo:SetTexture(ns.MEDIA .. "Icon")
        logo:SetSize(26, 26)
        logo:SetPoint("TOPLEFT", 14, -10)
        ask.title = ask:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        ask.title:SetPoint("TOP", 0, -16)
        local close = CreateFrame("Button", nil, ask, "UIPanelCloseButton")   -- (asked again at the next login)
        close:SetPoint("TOPRIGHT", -4, -4)
        local line = ask:CreateTexture(nil, "ARTWORK")
        line:SetTexture(WHITE)
        line:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.35)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", 14, -42)
        line:SetPoint("TOPRIGHT", -14, -42)
        ask.text = ask:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        ask.text:SetPoint("TOP", 0, -52)
        ask.text:SetWidth(3 * CARD_W + 2 * GAP)
        ask.text:SetJustifyH("CENTER")
        ask.later = ask:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        ask.later:SetPoint("BOTTOM", 0, 15)
        ask.cards = {}
        for i, c in ipairs(CARDS) do ask.cards[i] = Card(ask, i, c) end
    end
    ask.title:SetText(L.HC_ASK_TITLE)
    ask.text:SetText(L.HC_ASK_TEXT)
    ask.later:SetText(L.HC_ASK_LATER)
    for _, card in ipairs(ask.cards) do
        card.name:SetText(L[card.c.name])
        card.tip:SetText(L[card.c.tip])
    end
    ask:Show()
    return ask
end

ns.On("PLAYER_LOGIN", function()
    Watch()
    if ns.charNew then ns.char.hardcoreAsk = true end   -- (asked until answered, even after a /reload)
    if ns.char.hardcoreAsk then
        C_Timer.After(3, ns.Guard(function()   -- (once the loading screen is gone)
            if ns.char.hardcoreAsk then H.Ask() end
        end))
    elseif H.Active() and not ns.char.hardcoreTold then   -- (once per character)
        ns.char.hardcoreTold = true
        ns.Print(L.HC_MODE_ON)
    end
end)

ns.On("PLAYER_LEVEL_UP", function()   -- (UnitLevel says the new one a moment later)
    C_Timer.After(1, function() P:Update() end)
end)
