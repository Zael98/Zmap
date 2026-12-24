-- Sharing a point of the map or a pin: a link in the chat (and those clicked there), a pin to your group, your guild or
-- one player, and whom a whisper offers
local _, ns = ...
local L, Geo, WP = ns.L, ns.Geo, ns.Waypoints
local Pin = WP.Pin

local function InsertInChat(text)
    local insert = ChatFrameUtil and ChatFrameUtil.InsertLink or ChatEdit_InsertLink
    local open = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
    if not (insert and insert(text)) and open then open(text) end
end

-- the game's map link for a point (the one its "share location" makes: everyone can click it, with or without
-- Zmap); nil where the game sets no waypoint. Your own waypoint is put back as it was.
local function MapLink(mapID, x, y)
    if not (C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(mapID) and UiMapPoint) then return end
    local previous = C_Map.GetUserWaypoint()
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x, y))
    local link = C_Map.GetUserWaypointHyperlink()
    if previous then C_Map.SetUserWaypoint(previous) else C_Map.ClearUserWaypoint() end
    return link
end

-- that link in the chat box, to send it where you like
function WP.LinkMapPoint(mapID, x, y)
    local link = MapLink(mapID, x, y)
    if link then
        InsertInChat(link)
        PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_CHAT_SHARE)
        return
    end
    InsertInChat(("%s (%s)"):format(Geo.Name(mapID), ns.Coords(x, y)))
end

function WP.LinkAt(u, v)
    local mapID, x, y = Geo.ZoneAt(u, v)
    if mapID then WP.LinkMapPoint(mapID, x, y) end
end

-- a map link clicked in chat (the game's own, "worldmap:mapID:x:y", x and y in ten-thousandths): while Zmap
-- takes M's place, Zmap opens on that point with a pin there for the session, instead of Blizzard's map (it
-- has opened it already: closed again)
function WP.OpenMapLink(link)
    local mapID, x, y = tostring(link):match("^worldmap:(%d+):(%d+):(%d+)")
    mapID, x, y = tonumber(mapID), tonumber(x), tonumber(y)
    if not (mapID and Geo.Kind(mapID) and ns.Opt("replaceMap")) then return end
    x, y = x / 10000, y / 10000
    if WorldMapFrame and WorldMapFrame:IsShown() and not InCombatLockdown() then HideUIPanel(WorldMapFrame) end
    local id
    for pid, p in pairs(ns.db.pins) do
        if p.m == mapID and math.abs(p.x - x) < 0.0005 and math.abs(p.y - y) < 0.0005 then id = pid end
    end
    id = id or WP.Add(mapID, x, y, nil, { temp = true, color = 2 })
    ns.Map.Open()
    local u, v = Geo.ToWorld(mapID, x, y)
    ns.Map.GoTo(u, v, ns.Map.ZoomFor(mapID) * (Geo.Kind(mapID) == "zone" and 2 or 1))
    return id
end
if SetItemRef then hooksecurefunc("SetItemRef", function(link) WP.OpenMapLink(link) end) end

-- A pin to your group, guild or one player (a whisper): the game's own map link said in that chat, just as its
-- "share location" does (they see it and can click it), and, for those with Zmap, the pin itself with its name and
-- note (a hidden add-on message: it lands on their map).
local function CanSay(channel, target)
    if channel == "GUILD" then return IsInGuild() end
    if channel == "WHISPER" or channel == "BN_WHISPER" then return target ~= nil and target ~= "" end
    return IsInGroup()
end

function WP.Share(id, channel, target)
    local p = Pin(id)
    if not p then return end
    if channel ~= "WHISPER" and channel ~= "BN_WHISPER" then target = nil end
    local said = false
    local link = CanSay(channel, target) and MapLink(p.m, p.x, p.y)
    if link then
        if channel == "BN_WHISPER" then   -- (a Battle.net friend: the account id)
            local send = BNSendWhisper or (C_BattleNet and C_BattleNet.SendWhisper)
            said = send ~= nil and pcall(send, target, link)
        else
            local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
            said = send ~= nil and pcall(send, link, channel, nil, target)
        end
        if said then PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_CHAT_SHARE) end
    end
    local sent = channel ~= "BN_WHISPER" and (channel ~= "WHISPER" or target) and
        ns.Comm.Send("W", channel, target, p.m, ("%.4f"):format(p.x), ("%.4f"):format(p.y), p.name or "", p.note or "")
    if said or sent then
        ns.Print(L.PIN_SHARED:format(p.name))
    else
        ns.Print(L.CANNOT_SHARE)
    end
end

-- Whispering a pin: the people you whispered or who whispered you lately (newest first, kept between sessions),
-- in game ("Name-Surname") or on Battle.net ("bn:" .. BattleTag), with your target on top, as the menu offers
-- them; "Other..." asks for a name.
local RECENT = 8

local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end

local function Clean(name)
    if not name or Secret(name) then return end
    name = tostring(name):gsub("%s", "")
    if name == "" or ns.IsMe(name) then return end
    return name
end

local function Remember(who)
    if not (who and ns.db) then return end
    local list = ns.db.whispers or {}
    for i = #list, 1, -1 do if list[i]:lower() == who:lower() then table.remove(list, i) end end
    table.insert(list, 1, who)
    while #list > RECENT do table.remove(list) end
    ns.db.whispers = list
end

-- a Battle.net friend by BattleTag (their account id changes between sessions; the tag does not)
local function BNFriend(tag)
    if not (BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo) then return end
    for i = 1, (BNGetNumFriends()) or 0 do
        local info = C_BattleNet.GetFriendAccountInfo(i)
        if info and info.battleTag == tag then return info end
    end
end

-- "bn:BattleTag" for a Battle.net friend, by account id or else by the name the chat shows
local function BNKey(accountID, name)
    if not (C_BattleNet and C_BattleNet.GetAccountInfoByID) then return end
    if (not accountID or Secret(accountID)) and name and not Secret(name) and BNet_GetBNetIDAccount then
        accountID = BNet_GetBNetIDAccount(name)
    end
    if not accountID or Secret(accountID) then return end
    local info = C_BattleNet.GetAccountInfoByID(accountID)
    local tag = info and info.battleTag
    if tag and not Secret(tag) and tag ~= "" then return "bn:" .. tag end
end

ns.On("CHAT_MSG_WHISPER", function(_, sender) Remember(Clean(sender)) end)
ns.On("CHAT_MSG_WHISPER_INFORM", function(_, target) Remember(Clean(target)) end)
ns.On("CHAT_MSG_BN_WHISPER", function(_, name, ...) Remember(BNKey((select(11, ...)), name)) end)
ns.On("CHAT_MSG_BN_WHISPER_INFORM", function(_, name, ...) Remember(BNKey((select(11, ...)), name)) end)

-- the game's own list of whom you whispered lately (the one Tab walks when you reply), newest first
local function GameTells()
    local out = {}
    local U = ChatFrameUtil
    if not (U and U.GetNextTellTarget) then return out end
    local function Add(target, kind)
        if not target or Secret(target) or Secret(kind) or target == "" then return end
        if kind == "BN_WHISPER" then out[#out + 1] = BNKey(nil, target) or false
        else out[#out + 1] = Clean(target) or false end
    end
    if U.GetLastToldTarget then Add(U.GetLastToldTarget()) end
    local seen, target, kind = {}, nil, nil
    for _ = 1, 20 do
        local ok, t, k = pcall(U.GetNextTellTarget, target, kind)
        if not ok or not t or t == "" or Secret(t) or Secret(k) then break end
        local key = tostring(k) .. ":" .. t:upper()
        if seen[key] then break end
        seen[key] = true
        Add(t, k)
        target, kind = t, k
    end
    return out
end

-- the player you have targeted, as a whisper goes ("Name-Surname" on Forever); nil if it is not another player
local function TargetName()
    if not (UnitExists("target") and UnitIsPlayer("target")) or UnitIsUnit("target", "player") then return end
    local name, realm = UnitName("target")
    if not name or Secret(name) or Secret(realm) then return end
    return Clean((realm and realm ~= "") and (name .. "-" .. realm) or name)
end

local function BNOnline(info) return info and info.gameAccountInfo and info.gameAccountInfo.isOnline end
-- playing this same version of WoW (Forever), where the map link works
local function BNHere(info)
    local game = info and info.gameAccountInfo
    if not (game and game.isOnline and game.clientProgram == (BNET_CLIENT_WOW or "WoW")) then return false end
    if WOW_PROJECT_ID and game.wowProjectID then return game.wowProjectID == WOW_PROJECT_ID end
    return true
end
local function BNLabel(info, tag)
    local name = info and info.accountName
    if not name or Secret(name) or name == "" then name = tag:gsub("#%d+$", "") end
    return name .. " |cff82c5ff(Battle.net)|r"
end

-- whom the menu offers: { who = what WP.Whisper takes, label = what it shows, recent = true for your target and
-- whom you whispered lately (newest first: the game's list, then Zmap's), even Battle.net friends who look offline
-- (they may play invisible) }, then your friends playing this same version of WoW, by name (in-game friends always are)
function WP.WhisperNames()
    local out, seen = {}, {}
    local function Add(who, recent)
        if not who or seen[who:lower()] then return end
        local tag = who:match("^bn:(.+)$")
        local entry = { who = who, label = Ambiguate(who, "short"), recent = recent }
        if tag then
            local info = BNFriend(tag)
            if not info then return end   -- (no longer a friend)
            entry.label = BNLabel(info, tag)
            entry.offline = not BNOnline(info)   -- (kept among the recent ones: they may play invisible)
            if entry.offline and not recent then return end
        end
        seen[who:lower()] = true
        out[#out + 1] = entry
    end
    Add(TargetName(), true)
    for _, who in ipairs(GameTells()) do if who then Add(who, true) end end
    for _, who in ipairs(ns.db.whispers or {}) do Add(who, true) end
    local first = #out
    if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
        for i = 1, (BNGetNumFriends()) or 0 do
            local info = C_BattleNet.GetFriendAccountInfo(i)
            local tag = info and info.battleTag
            if tag and not Secret(tag) and BNHere(info) then Add("bn:" .. tag) end
        end
    end
    if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
        for i = 1, (C_FriendList.GetNumFriends()) or 0 do
            local info = C_FriendList.GetFriendInfoByIndex(i)
            if info and info.connected then
                Add(Clean(info.name))
            end
        end
    end
    local friends = {}
    for i = first + 1, #out do friends[#friends + 1] = out[i] out[i] = nil end
    table.sort(friends, function(x, y)
        return x.label:lower() < y.label:lower()
    end)
    for i = 1, math.min(#friends, 25) do out[#out + 1] = friends[i] end
    return out
end

-- whispers the pin to who ("Name-Surname" or "bn:BattleTag"); without who, asks for a name
function WP.Whisper(id, who)
    if not Pin(id) then return end
    local tag = who and who:match("^bn:(.+)$")
    if tag then
        -- (sent even when they look offline: someone who plays invisible gets it; if they are really gone, the game
        -- says so itself)
        local info = BNFriend(tag)
        if info then
            WP.Share(id, "BN_WHISPER", info.bnetAccountID)
            Remember(who)
        else
            ns.Print(L.CANNOT_SHARE)
        end
        return
    end
    who = Clean(who)
    if who then
        WP.Share(id, "WHISPER", who)
        Remember(who)
        return
    end
    ns.Prompt(L.WHISPER_TO, "", function(text) WP.Whisper(id, text ~= "" and text or nil) end)
end

ns.Comm.On("W", function(sender, channel, m, x, y, name, note)
    m, x, y = tonumber(m), tonumber(x), tonumber(y)
    if not (m and x and y and Geo.Kind(m)) then return end
    local who = Ambiguate(sender, "short")
    WP.Add(m, x, y, name ~= "" and name or nil, { note = note ~= "" and note or nil, by = who, color = 2 })
    ns.Print(L.PIN_RECEIVED:format(who, name or "", Geo.Name(m), ns.Coords(x, y)))
end)
