-- Townsfolk: vendors, trainers, innkeepers, bankers, auctioneers, stable masters, transmogrifiers, spirit healers
-- and mailboxes. The NPC data (Modules/Npcs.lua) brings those friendly to you; besides, the ones you use are
-- remembered where you met them (and sent to your guild's Zmap users), so what the data lacks (Forever's
-- changes, mailboxes) is learned too. FolkTypes.lua says which type each is and how it looks.
local _, ns = ...
local L, Geo, Comm = ns.L, ns.Geo, ns.Comm
local ICONS, Folk = ns.FOLK_ICONS, ns.Folk
local Look, Draw = Folk.Look, Folk.Draw

local BINDER_ICON = 132052   -- the innkeeper's "make this inn your home" gossip option
local MAX_PINS = 600

-- the data's mailboxes, anvils, forges and meeting stones (Data/Objects.lua): { { kind, m, x, y }, ... }; one of
-- each kind for a place (Geo.PLACE): a smithy's anvils, a mailbox the data has under two IDs
local utilities
local function Utilities()
    if utilities then return utilities end
    local ids = {}
    for id, o in pairs(ns.OBJECTS or {}) do
        if ICONS[o[2]] then ids[#ids + 1] = id end
    end
    table.sort(ids)   -- (the same ones kept every time)
    local spots = {}
    for _, id in ipairs(ids) do
        for _, s in ipairs(ns.Npcs.ObjectSpawns(id)) do
            s.kind = ns.OBJECTS[id][2]
            spots[#spots + 1] = s
        end
    end
    utilities = {}
    for _, s in ipairs(Geo.Thin(spots, Geo.PLACE, function(s) return s.kind end)) do
        utilities[#utilities + 1] = { kind = s.kind, m = s[1], x = s[2], y = s[3] }
    end
    return utilities
end

local P = ns.Pins.New("townsfolk", { land = true, level = 25, size = 16, option = "townsfolk", minZoom = 6, cull = true,
    options = { "folkTypes", "folkMine" } })

-- a find: true if it is new
local function Record(kind, mapID, x, y, name, sub, npc, by)
    local key = npc and (kind .. ":" .. npc) or ("%s:%d:%d:%d"):format(kind, mapID, math.floor(x * 300), math.floor(y * 300))
    local old = ns.db.folk[key]
    if old and not (npc and old.m ~= mapID) then
        old.t = time()
        if not by then old.m, old.x, old.y = mapID, x, y end
        P:Update()
        return false
    end
    ns.db.folk[key] = { kind = kind, m = mapID, x = x, y = y, name = name, sub = sub, t = time(), by = by }
    P:Update()
    return true, key
end

local function Met(kind, unit)
    if IsInInstance() then return end
    local mapID, x, y = Geo.Here()
    if not mapID then return end
    local name, sub, npc
    if unit then
        name = UnitName(unit)
        if ns.IsSecret(name) or not name then return end
        sub = ns.Npcs.UnitTitle(unit)
        npc = ns.NpcID(UnitGUID(unit))
    end
    name = name or L["FOLK_" .. kind]
    if Record(kind, mapID, x, y, name, sub, npc) then Comm.ShareFind("T", kind, mapID, x, y, name, sub, npc) end
end

-- the window that opens says whom you talk to
local T = Enum.PlayerInteractionType
local KEEPERS = { [T.Banker] = "banker", [T.Binder] = "innkeeper", [T.Auctioneer] = "auctioneer", [T.StableMaster] = "stable",
    [T.Transmogrifier] = "transmog", [T.SpiritHealer] = "spirit" }
ns.On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(window)
    if window == T.Merchant then
        Met(CanMerchantRepair() and "repair" or "vendor", "npc")
    elseif window == T.Trainer then
        Met(IsTradeskillTrainer() and "profession" or "trainer", "npc")
    elseif window == T.MailInfo then
        Met("mailbox")
    elseif KEEPERS[window] then
        Met(KEEPERS[window], "npc")
    end
end)

-- innkeepers open their gossip first: their "make this inn your home" option gives them away
ns.On("GOSSIP_SHOW", function()
    if not (C_GossipInfo and C_GossipInfo.GetOptions) then return end
    for _, o in ipairs(C_GossipInfo.GetOptions() or {}) do
        if o.icon == BINDER_ICON then
            Met("innkeeper", "npc")
            return
        end
    end
end)

Comm.OnFind("T", function(who, kind, m, x, y, name, sub, npc)
    m, x, y = tonumber(m), tonumber(x), tonumber(y)
    if not ICONS[kind] or not (m and x and y and Geo.Kind(m)) then return end
    Record(kind, m, x, y, name ~= "" and name or L["FOLK_" .. kind], sub ~= "" and sub or nil, tonumber(npc), who)
end)

-- where a spot of the data is on the map, worked out once (f.u false: nowhere)
local function At(f)
    if f.u == nil then
        local u, v = Geo.ToWorld(f.m, f.x, f.y)
        f.u, f.v = u or false, v
    end
    return f.u, f.v
end

-- what is in view: the spots themselves (the data's, those met with their key, the mailboxes and anvils), kept
-- from one refresh to the next (the view zooms through thousands of them: no table is made for each)
local inView, inKey = {}, {}
local npcOf = setmetatable({}, { __mode = "k" })   -- [a find met] = the NPC of its key (false: none)

-- a spot to show: in view, a type shown, yours: its look
local function Wanted(kind, title, u, v, u0, v0, u1, v1, hidden)
    if not u or u < u0 or u > u1 or v < v0 or v > v1 or not ICONS[kind] then return end
    local look = Look(kind, title)
    if hidden[look.cat] or Folk.NotMine(look) then return end
    return look
end

function P:Refresh()
    self:ReleaseAll()
    local u0, v0, u1, v1 = ns.Pins.ViewBox()
    local hidden = Folk.Hidden()
    -- people first (the data's, then those met that it lacks), mailboxes and anvils after them
    local people = 0
    for _, f in ipairs(ns.Npcs.Townsfolk()) do
        local u, v = At(f)
        if Wanted(f.kind, ns.NPCS[f.id][2], u, v, u0, v0, u1, v1, hidden) then
            people = people + 1
            inView[people], inKey[people] = f, false
        end
    end
    for key, f in pairs(ns.db.folk) do
        if npcOf[f] == nil then npcOf[f] = tonumber(key:match(":(%d+)$")) or false end
        local npc = npcOf[f]
        if not (npc and ns.NPCS and ns.NPCS[npc]) then   -- (the data shows it already)
            local u, v = Geo.ToWorld(f.m, f.x, f.y)
            if Wanted(f.kind, f.sub, u, v, u0, v0, u1, v1, hidden) then
                people = people + 1
                inView[people], inKey[people] = f, key
            end
        end
    end
    local total = people
    for _, o in ipairs(Utilities()) do
        local u, v = At(o)
        if Wanted(o.kind, nil, u, v, u0, v0, u1, v1, hidden) then
            total = total + 1
            inView[total], inKey[total] = o, true
        end
    end
    -- at most MAX_PINS, every k-th of the people, then of the rest as many as there is room for (as Pins.Spread)
    local function Show(first, n, room)
        local step = n > room and n / room or 1
        for k = 1, math.min(n, room) do
            local s = inView[first + math.floor((k - 1) * step)]
            local key = inKey[first + math.floor((k - 1) * step)]
            local pin = self:Acquire()
            local u, v
            if key == true then   -- a mailbox, an anvil...
                u, v = At(s)
                Draw(pin.icon, Look(s.kind))
                pin.npc, pin.folk, pin.key, pin.object = nil, nil, nil, s.kind
            elseif key then       -- met
                u, v = Geo.ToWorld(s.m, s.x, s.y)
                Draw(pin.icon, Look(s.kind, s.sub))
                pin.npc, pin.folk, pin.key, pin.object = nil, s, key, nil
            else                  -- the data's
                u, v = At(s)
                Draw(pin.icon, Look(s.kind, ns.NPCS[s.id][2]))
                pin.npc, pin.folk, pin.key, pin.object = s.id, nil, nil, nil
            end
            pin.m, pin.x, pin.y = s.m, s.x, s.y
            self:Place(pin, u, v)
        end
        return math.min(n, room)
    end
    local shown = Show(1, people, MAX_PINS)
    Show(people + 1, total - people, MAX_PINS - shown)
    for k = total + 1, #inView do inView[k], inKey[k] = nil, nil end   -- (let go of the rest)
end

function P:Tooltip(pin, tip)
    if pin.npc then
        ns.Npcs.Tooltip(pin, tip)
        return
    end
    if pin.object then
        tip:SetText(L["FOLK_" .. pin.object], 1, 1, 1)
        ns.Hint(tip, Geo.Where(pin.m, pin.x, pin.y))
        ns.Hint(tip, L.CTRL_NAVIGATE)
        return
    end
    local f = pin.folk
    tip:SetText(f.name or "?", 1, 1, 1)
    if f.sub then tip:AddLine(f.sub, 1, 0.82, 0) end
    tip:AddLine(L["FOLK_" .. f.kind], 0.7, 0.7, 0.7)
    if f.by then tip:AddLine(L.FOUND_BY:format(f.by), 0.6, 0.8, 1) end
    ns.Hint(tip, L.NODE_HINT)
end

function P:OnClick(pin, button)
    if button == "RightButton" and IsShiftKeyDown() and pin.key then
        ns.db.folk[pin.key] = nil
        P:Update()
    elseif button == "LeftButton" and IsControlKeyDown() then
        local name = pin.npc and ns.Npcs.Name(pin.npc) or pin.object and L["FOLK_" .. pin.object] or pin.folk.name
        ns.Waypoints.Go(pin.m, pin.x, pin.y, name)
    end
end

ns.On("SKILL_LINES_CHANGED", function() P:Update() end)

-- for the search
function ns.FolkList() return ns.db.folk end
