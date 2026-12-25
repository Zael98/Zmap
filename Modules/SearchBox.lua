-- The search box in the window's top bar, and the results under it. Enter or a click goes there; an NPC gets a mark on
-- every place it stands.
local _, ns = ...
local L, Geo = ns.L, ns.Geo
local Search = ns.Search

local ROW = 30   -- a result's height: its name, and under it what it is and where
local FULL = { 0, 1, 0, 1 }
local box, list, buttons = nil, nil, {}

-- to a result
function Search.Go(c)
    if not c then return end
    if c.inst then   -- a dungeon with its map (over its entrance) or a battleground
        ns.Npcs.Show(nil)
        if not c.nowhere then ns.Map.Show(c.u, c.v, c.zoom or 7) end
        ns.Dungeon.Open(c.inst, c.text)
    elseif c.npc then
        local m, x, y = ns.Npcs.Nearest(c.npc)
        local u, v = Geo.ToWorld(m, x, y)
        ns.Map.Show(u, v, c.zoom or 10)
        ns.Npcs.Show(c.npc)
    elseif c.kind == "available" then   -- where it is given: the map there, and the arrow
        ns.Npcs.Show(nil)
        ns.Map.Show(c.u, c.v, c.zoom or 10)
        Search.Mark(c.u, c.v, true)
        ns.Waypoints.GoAt(c.u, c.v, c.text)
    else
        ns.Npcs.Show(nil)
        if c.mapID then
            ns.Map.GoToMap(c.mapID)
        else
            ns.Map.GoTo(c.u, c.v, c.zoom or 8)
        end
        Search.Mark(c.u, c.v, c.mapID == nil)
    end
    if box then
        box:ClearFocus()
        list:Hide()
    end
end

-- a ring where the search went, for a few seconds
local mark = ns.Pins.New("searchmark", { level = 95, size = 40, mouse = false })
local markUntil = 0
function Search.Mark(u, v, show)
    mark:ReleaseAll()
    if not show then return end
    local pin = mark:Acquire()
    pin.icon:SetTexture("Interface\\Minimap\\UI-Minimap-Ping-Expand")
    pin.icon:SetBlendMode("ADD")
    mark:Place(pin, u, v)
    markUntil = GetTime() + 4
end
ns.On("ZMAP_TICK", function()
    if markUntil > 0 and GetTime() > markUntil then
        markUntil = 0
        mark:ReleaseAll()
    end
end)

local function ShowResults()
    local found = Search.Find(box:GetText())
    for i = 1, Search.MAX do
        local b = buttons[i]
        local c = found[i]
        if c then
            local sub = c.zone and ((c.sub or "") .. " · " .. c.zone) or c.sub or ""
            b.text:SetText(c.text)
            b.sub:SetText(sub)
            -- the name over what it is (alone, in the middle), each on its own line and cut short with "..."
            local up = sub ~= "" and 6 or 0
            b.text:ClearAllPoints()
            b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, up)
            b.text:SetPoint("RIGHT", -4, up)
            local tc = c.coords or FULL
            b.icon:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
            if c.atlas then b.icon:SetAtlas(c.atlas) elseif c.icon then b.icon:SetTexture(c.icon) else b.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01") end
            b.result = c
            b:Show()
        else
            b:Hide()
        end
    end
    list:SetHeight(math.max(1, #found) * ROW + 8)
    list:SetShown(#found > 0 and box:HasFocus())
end

ns.On("ZMAP_CREATED", function(frame)
    box = CreateFrame("EditBox", nil, frame.header, "SearchBoxTemplate")
    box:SetSize(220, 20)
    box:SetPoint("LEFT", frame.header, "LEFT", 70, 0)
    box:SetAutoFocus(false)
    if box.Instructions then box.Instructions:SetText(L.SEARCH) end
    list = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -2)
    list:SetWidth(320)
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    ns.Dark(list, 0.97)
    list:Hide()
    for i = 1, Search.MAX do
        local b = CreateFrame("Button", nil, list)
        b:SetSize(310, ROW)
        b:SetPoint("TOPLEFT", 5, -4 - (i - 1) * ROW)
        ns.Lights(b)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(22, 22)
        b.icon:SetPoint("LEFT", 2, 0)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")   -- (placed by ShowResults)
        b.text:SetJustifyH("LEFT")
        b.text:SetWordWrap(false)
        b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        b.sub:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -2)
        b.sub:SetPoint("TOPRIGHT", b.text, "BOTTOMRIGHT", 0, -2)
        b.sub:SetJustifyH("LEFT")
        b.sub:SetWordWrap(false)
        b:SetScript("OnClick", function(self) Search.Go(self.result) end)
        buttons[i] = b
    end
    box:HookScript("OnTextChanged", ShowResults)
    box:HookScript("OnEditFocusGained", function()
        Search.StartIndex()
        ShowResults()
    end)
    box:HookScript("OnEditFocusLost", function() C_Timer.After(0.2, function() list:Hide() end) end)
    box:SetScript("OnEnterPressed", function() Search.Go(Search.results[1]) end)
    box:HookScript("OnEscapePressed", function() box:ClearFocus() list:Hide() end)
end)

ns.commands.buscar = function(text)
    ns.Map.Open()
    local found = Search.Find(text)
    if found[1] then Search.Go(found[1]) else ns.Print(L.NOTHING_FOUND:format(text)) end
end
ns.commands.search = ns.commands.buscar
