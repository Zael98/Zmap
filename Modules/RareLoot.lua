-- What only a rare drops (Data/RareLoot.lua): a click on its mark on the map opens a small window beside it with those
-- items, each with the game's own tooltip; Shift+click links one in chat, Ctrl+click tries it on. It closes with a
-- second click on the mark, a click elsewhere on the map, or when the mark goes out of view.
local _, ns = ...
local L, Geo = ns.L, ns.Geo

local LOOT = ns.RARE_LOOT
local WIDTH, ROW, PAD = 264, 36, 10
local WEAPON = 2   -- (Enum.ItemClass.Weapon)

-- a ring round the mark of the rare shown. The window hangs from it, and so goes with the map as that moves and zooms.
local spot = ns.Pins.New("rareloot", { level = 31, size = 20, mouse = false })
local window
local shown   -- the rare shown: { npc, name, m, x, y, u, v }

function spot:OnCreate(pin)
    pin.ring = ns.Pins.Ring(pin, 44)
    pin.ring:SetVertexColor(1, 0.82, 0.25)
end

function spot:Refresh()
    self:ReleaseAll()
    if shown then self:Place(self:Acquire(), shown.u, shown.v) end
end

-- how many items only this rare drops, as far as is known
function ns.RareLootCount(npc) return LOOT[npc] and #LOOT[npc] or 0 end

-- does another rare drop it too? (no other creature does)
local dropped   -- [itemID] = how many rares drop it
local function Shared(item)
    if not dropped then
        dropped = {}
        for _, items in pairs(LOOT) do
            for _, id in ipairs(items) do dropped[id] = (dropped[id] or 0) + 1 end
        end
    end
    return dropped[item] > 1
end

--------------------------------------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------------------------------------

local function Close()
    shown = nil
    if window then window:Hide() end
    spot:Update()
end

local function ItemTooltip(row)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(row.item)
    GameTooltip:Show()
end

local function ItemClick(row)
    local _, link = C_Item.GetItemInfo(row.item)
    if not link or HandleModifiedItemClick(link) or not IsModifiedClick("CHATLINK") then return end
    ChatFrameUtil.OpenChat(link)   -- (no chat being written: a new one)
end

-- what an item is, in the game's words: "Head, Plate", "One-Handed Axes"
local function Kind(item)
    local _, class, subclass, slot, _, classID = C_Item.GetItemInfoInstant(item)
    if classID == WEAPON then return subclass end
    local worn = slot and slot ~= "" and not slot:find("NON_EQUIP") and _G[slot]   -- (INVTYPE_HEAD...)
    if worn and subclass and subclass ~= worn then return worn .. ", " .. subclass end
    return worn or subclass or class or ""
end

local function Text(parent, font, width)
    local fs = parent:CreateFontString(nil, "OVERLAY", font)
    fs:SetWidth(width)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function Row(i)
    local row = CreateFrame("Button", nil, window)
    row:SetSize(WIDTH - 2 * PAD + 8, ROW)
    ns.Lights(row)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(28, 28)
    row.icon:SetPoint("LEFT", 4, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.name = Text(row, "GameFontNormal", WIDTH - 2 * PAD - 36)
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
    row.kind = Text(row, "GameFontHighlightSmall", WIDTH - 2 * PAD - 36)
    row.kind:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
    row.kind:SetTextColor(0.7, 0.7, 0.7)
    row:SetScript("OnEnter", ItemTooltip)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:SetScript("OnClick", ItemClick)
    window.rows[i] = row
    return row
end

local function Create(frame)
    window = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    window:SetWidth(WIDTH)
    window:SetFrameLevel(frame.viewport:GetFrameLevel() + 220)   -- (over the side panels)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    ns.Dark(window, 0.95, 0.9)
    window.title = Text(window, "GameFontNormal", WIDTH - PAD - 28)
    window.title:SetPoint("TOPLEFT", PAD, -9)
    window.about = Text(window, "GameFontHighlightSmall", WIDTH - 2 * PAD)
    window.about:SetPoint("TOPLEFT", window.title, "BOTTOMLEFT", 0, -3)
    window.about:SetTextColor(0.8, 0.8, 0.8)
    window.head = Text(window, "GameFontNormalSmall", WIDTH - 2 * PAD)
    window.head:SetPoint("TOPLEFT", window.about, "BOTTOMLEFT", 0, -7)
    window.go = ns.Button(window, L.NAVIGATE, 90, function()
        ns.Waypoints.Go(shown.m, shown.x, shown.y, shown.name)
    end)
    ns.FitButton(window.go, WIDTH - 2 * PAD)
    window.go:SetPoint("BOTTOMLEFT", PAD - 2, 8)
    ns.CloseButton(window, Close)
    window.rows = {}
    window:Hide()
end

local function Fill()
    local items = LOOT[shown.npc] or {}
    window.title:SetText(shown.name)
    window.about:SetText(ns.Npcs.LevelText(shown.npc))
    window.head:SetText(#items > 0 and L.RARE_LOOT or L.RARE_NO_LOOT)
    local top = 62
    for i, item in ipairs(items) do
        local row = window.rows[i] or Row(i)
        local name, _, quality = C_Item.GetItemInfo(item)
        if not name then C_Item.RequestLoadItemDataByID(item) end   -- (its answer: ITEM_DATA_LOAD_RESULT)
        row.item = item
        row.icon:SetTexture(C_Item.GetItemIconByID(item))
        row.name:SetText(name or "...")
        local r, g, b = C_Item.GetItemQualityColor(quality or 1)
        row.name:SetTextColor(r, g, b)
        row.kind:SetText(Kind(item) .. (Shared(item) and (" (" .. L.RARE_LOOT_SHARED .. ")") or ""))
        row:SetPoint("TOPLEFT", PAD - 4, -top)
        row:Show()
        top = top + ROW
    end
    for i = #items + 1, #window.rows do window.rows[i]:Hide() end
    window:SetHeight(top + 38)
end

-- the loot of a rare, beside one of its places (that of the mark clicked); of the one shown already: closed
function ns.ShowRareLoot(npc, name, m, x, y)
    local frame = ns.Map.Frame()
    if not frame then return end
    if shown and shown.npc == npc and shown.m == m and shown.x == x and shown.y == y then return Close() end
    if not window then Create(frame) end
    local u, v = Geo.ToWorld(m, x, y)
    shown = { npc = npc, name = name, m = m, x = x, y = y, u = u, v = v }
    GameTooltip:Hide()   -- (the mark's own, in the window's place)
    spot:Update()
    Fill()
    window:ClearAllPoints()
    window:SetPoint("LEFT", spot.active[1], "RIGHT", 12, 0)
    window:Show()
end

--------------------------------------------------------------------------------------------------------------
-- As things change
--------------------------------------------------------------------------------------------------------------

-- the names, as the game loads the items
local later = ns.Debounce(0.1, function() if shown then Fill() end end)
ns.On("ITEM_DATA_LOAD_RESULT", function(item, success)
    for _, id in ipairs(success and shown and LOOT[shown.npc] or {}) do
        if id == item then later() end
    end
end)

-- its mark out of view, the rares turned off, a click elsewhere on the map, the map closed
ns.On("ZMAP_VIEW", function()
    if not shown then return end
    local left, top, right, bottom = ns.Map.ViewRect()
    local x, y = shown.u * Geo.W, shown.v * Geo.H
    if x < left or x > right or y < top or y > bottom then Close() end
end)
ns.On("ZMAP_OPTION", function(key) if shown and key == "rares" then Close() end end)
ns.On("ZMAP_CLICK", function() if shown then Close() end end)
ns.On("ZMAP_HIDE", function() if shown then Close() end end)

-- for the tests: the window (nil: not open)
function ns.RareLootWindow() return shown and window or nil end
