-- The Zmap window: the map in the middle (Map.lua moves it), the bar of buttons over it and the coordinates under it. A
-- click on the map, a right-click, a double click (closer in); opening and closing it.
local _, ns = ...
local L, Geo, Map = ns.L, ns.Geo, ns.Map

local W, H = Geo.W, Geo.H
local HEADER, FOOTER = 34, 22
local SEA = { 0.31, 0.31, 0.27 }   -- under the art: a muted parchment sea where nothing is drawn

local frame, viewport, grip

function Map.IsShown() return frame ~= nil and frame:IsShown() end
function Map.Frame() return frame end

--------------------------------------------------------------------------------------------------------------
-- Every frame
--------------------------------------------------------------------------------------------------------------

local cursorText, playerText

local lastU, lastV   -- (the cursor where the text was last worked out: the zone under it is asked only on a move)
local function UpdateCursorText()
    if not viewport:IsMouseOver() then
        cursorText:SetText("")
        lastU = nil
        return
    end
    local u, v = Map.CursorUV()
    if u == lastU and v == lastV then return end
    lastU, lastV = u, v
    local mapID, x, y = Geo.ZoneAt(u, v)
    if mapID then
        cursorText:SetText(L.CURSOR:format(Geo.Name(mapID), ns.Coords(x, y)))
    else
        cursorText:SetText("")
    end
end

function Map.SetPlayerText(text) if playerText then playerText:SetText(text or "") end end

local function UpdateFade()
    local a = 1
    if ns.Opt("fadeMoving") and not ns.db.window.full and IsPlayerMoving and IsPlayerMoving() and not frame:IsMouseOver() then
        a = ns.Opt("fadeAlpha")
    end
    if math.abs(frame:GetAlpha() - a) > 0.01 then frame:SetAlpha(a) end
end

local sinceTick = 0
local function OnUpdate(_, elapsed)
    Map.Move(elapsed)
    sinceTick = sinceTick + elapsed
    if sinceTick > 0.1 then
        ns.Fire("ZMAP_TICK", sinceTick)
        sinceTick = 0
        UpdateCursorText()
        UpdateFade()
    end
end

--------------------------------------------------------------------------------------------------------------
-- The mouse on the map
--------------------------------------------------------------------------------------------------------------

local function ContextMenu(u, v)
    local mapID, x, y = Geo.ZoneAt(u, v)
    ns.ContextMenu(viewport, function(_, root)
        if mapID then
            root:CreateTitle(Geo.Where(mapID, x, y))
            root:CreateButton(L.MENU_PIN_HERE, function() ns.Waypoints.AddAt(u, v, { ask = true }) end)
            if ns.Opt("gamePin") then root:CreateButton(L.MENU_GAME_PIN_HERE, function() ns.GamePin.PutAt(u, v) end) end
            root:CreateButton(L.MENU_GO_HERE, function() ns.Waypoints.AddAt(u, v, { navigate = true, temp = true }) end)
            root:CreateButton(L.MENU_LINK_HERE, function() ns.Waypoints.LinkAt(u, v) end)
        end
        ns.Fire("ZMAP_MENU", root, u, v, mapID)
        root:CreateDivider()
        root:CreateButton(L.MENU_ZOOM_OUT, function() Map.ZoomAt(u * W, v * H, Map.Zoom() / 2.5) end)
        root:CreateButton(L.MENU_CENTER_ME, function() Map.CenterOnPlayer(false) end)
    end)
end

local lastClick = 0
local function OnMouseUp(_, button)
    if Map.LetGo() then return end
    local px, py, x, y = Map.Cursor()
    local u, v = x / W, y / H
    if button == "RightButton" then
        ContextMenu(u, v)
    elseif button == "LeftButton" then
        if IsControlKeyDown() then
            ns.Waypoints.AddAt(u, v, { ask = true })
        elseif IsShiftKeyDown() then
            ns.Waypoints.LinkAt(u, v)
        else
            ns.Fire("ZMAP_CLICK")   -- (what hangs from a mark closes)
            local now = GetTime()
            if now - lastClick < 0.35 then
                lastClick = 0
                Map.StopFollowing()
                Map.ZoomAt(x, y, Map.Zoom() * 2.5, px, py)
            else
                lastClick = now
            end
        end
    end
end

--------------------------------------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------------------------------------

local function SaveWindow()
    if ns.db.window.full then return end
    local point, _, rel, x, y = frame:GetPoint(1)
    local win = ns.db.window
    win.point, win.rel, win.x, win.y = point, rel, x, y
    win.w, win.h = frame:GetSize()
end

local function PlaceWindow()
    local win = ns.db.window
    frame:ClearAllPoints()
    if win.full then
        frame:SetAllPoints(UIParent)
        frame:SetFrameStrata("FULLSCREEN")
        grip:Hide()
    else
        local uw, uh = UIParent:GetSize()
        frame:SetSize(win.w or math.floor(uw * 0.72), win.h or math.floor(uh * 0.78))
        frame:SetPoint(win.point or "CENTER", UIParent, win.rel or "CENTER", win.x or 0, win.y or 0)
        frame:SetFrameStrata("HIGH")
        grip:Show()
    end
end

function Map.SetFullscreen(on)
    if not on then frame:SetAlpha(1) end
    ns.db.window.full = on and true or nil
    PlaceWindow()
    if frame.fullButton then frame.fullButton:SetText(on and L.WINDOWED or L.FULLSCREEN) end
end

local function Create()
    frame = CreateFrame("Frame", "ZmapFrame", UIParent, "BackdropTemplate")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetResizeBounds(780, 420)   -- (narrower, the top bar's buttons would cover the search box)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    ns.Dark(frame, 0.96, 1, 0.06)
    frame:Hide()
    tinsert(UISpecialFrames, "ZmapFrame")   -- Escape closes it

    -- the bar on top: drag it to move the window
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 6, -5)
    header:SetPoint("TOPRIGHT", -6, -5)
    header:SetHeight(HEADER - 6)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() if not ns.db.window.full then frame:StartMoving() end end)
    header:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); SaveWindow() end)
    frame.header = header

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", 4, 0)
    title:SetText("|cff4fc3f7Z|rmap")

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    -- above everything on the map (its icons stack well over a hundred levels up)
    header:SetFrameLevel(frame:GetFrameLevel() + 300)
    close:SetFrameLevel(frame:GetFrameLevel() + 301)

    -- right to left: the window's buttons
    local at = -30
    local function Right(text, width, onClick, tooltip)
        local b = ns.Button(header, text, width, onClick, tooltip)
        b:SetPoint("RIGHT", header, "RIGHT", at, 0)
        at = at - width - 4
        return b
    end
    frame.fullButton = Right(ns.db.window.full and L.WINDOWED or L.FULLSCREEN, 96, function()
        Map.SetFullscreen(not ns.db.window.full)
    end)
    Right(L.BLIZZARD_MAP, 96, function() Map.OpenBlizzard() end, L.BLIZZARD_MAP_TIP)
    Right(L.CENTER, 70, function() Map.CenterOnPlayer(false) end, L.CENTER_TIP)
    frame.pinsButton = Right(L.PINS, 70, function(self) ns.Waypoints.Menu(self) end, L.PINS_TIP)
    -- (the layers: a panel down the map's left side, LayersPanel.lua)

    -- the map itself
    viewport = CreateFrame("Frame", nil, frame)
    viewport:SetPoint("TOPLEFT", 6, -HEADER)
    viewport:SetPoint("BOTTOMRIGHT", -6, FOOTER)
    viewport:SetClipsChildren(true)
    viewport:EnableMouse(true)
    viewport:EnableMouseWheel(true)
    local sea = viewport:CreateTexture(nil, "BACKGROUND", nil, -8)
    sea:SetAllPoints()
    sea:SetColorTexture(SEA[1], SEA[2], SEA[3], 1)
    frame.viewport = viewport

    local canvas = CreateFrame("Frame", nil, viewport)
    canvas:SetSize(W, H)
    canvas:SetPoint("TOPLEFT")

    Map.Init(viewport, canvas, 12, HEADER + FOOTER)
    viewport:SetScript("OnMouseWheel", function(_, delta) Map.Wheel(delta) end)
    viewport:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then Map.Grab() end end)
    viewport:SetScript("OnMouseUp", OnMouseUp)
    viewport:SetScript("OnSizeChanged", Map.LayoutView)

    -- the bar at the bottom: the player's and the cursor's coordinates
    playerText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    playerText:SetPoint("BOTTOMLEFT", 10, 6)
    cursorText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cursorText:SetPoint("BOTTOMRIGHT", -24, 6)

    grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() frame:StopMovingOrSizing(); SaveWindow() end)

    PlaceWindow()
    ns.Art.Init(canvas)
    ns.Pins.Init(canvas)

    frame:SetScript("OnShow", function()
        PlaySound(SOUNDKIT.IG_QUEST_LOG_OPEN)
        frame:SetScript("OnUpdate", ns.Guard(OnUpdate))
        Map.StartView()
        ns.Fire("ZMAP_SHOW")
        ns.Fire("ZMAP_VIEW")
        C_Timer.After(0, Map.LayoutView)   -- (once the game has laid the window out)
    end)
    frame:SetScript("OnHide", function()
        PlaySound(SOUNDKIT.IG_QUEST_LOG_CLOSE)
        frame:SetScript("OnUpdate", nil)
        Map.KeepView()
        ns.Fire("ZMAP_HIDE")
    end)
    ns.Fire("ZMAP_CREATED", frame)
end

function Map.Open()
    if not frame then Create() end
    frame:Show()
    frame:Raise()
end

function Map.Close()
    if frame then frame:Hide() end
end

function Map.Toggle()
    if Map.IsShown() then Map.Close() else Map.Open() end
end

-- L: the map with its quest log; again, or with the map open on the log, closed
function Map.ToggleQuests()
    if Map.IsShown() and ns.QuestPanel.Shown() then return Map.Close() end
    Map.Open()
    ns.QuestPanel.Toggle(true)
end

-- Blizzard's own map (and its quest log). C_Map.OpenWorldMap, not ToggleWorldMap: called from an addon,
-- ToggleWorldMap taints Blizzard's quest list, and clicking a quest there in combat is then blocked
-- (SetPassThroughButtons). The game refuses both to addons in combat: say so, and leave Zmap open.
function Map.OpenBlizzard()
    if InCombatLockdown() then return ns.Print(ERR_NOT_IN_COMBAT) end
    Map.Close()
    if C_Map.OpenWorldMap then
        C_Map.OpenWorldMap()
    elseif ToggleWorldMap then
        ToggleWorldMap()
    end
end

ns.commands.reset = function()
    ns.db.window = {}
    ns.db.view = nil
    if frame then PlaceWindow() end
    ns.Print(L.RESET_DONE)
end
