-- Zmap's own right-click menus: ns.ContextMenu(owner, function(owner, root) ... end), filled like the game's
-- (root:CreateTitle, CreateButton, CreateRadio, CreateCheckbox, CreateDivider; an entry's own entries are its
-- submenu). Not the game's (MenuUtil): all of those share a few frames, each made when it is first needed. One made for
-- an addon's menu stays that addon's to the game, and the game's own menus in that frame may then do no more than an
-- addon. When a menu of Zmap's was the first since login, setting a target marker from a unit's menu failed: "Zmap
-- forbidden from using SetRaidTarget()".
local _, ns = ...

local ROW, LINE, EDGE = 20, 9, 7        -- heights of an entry and of a divider; the frame's edge
local LEFT, MARKED, RIGHT = 4, 24, 18   -- where an entry's text starts, where beside a mark; the room for its arrow
local WIDEST = 420
local DELAY = 0.2                       -- how long the mouse rests on an entry until its submenu opens
local MARKS = {                         -- the game's, as in its own menus: empty, chosen (and how far off its middle)
    radio = { "common-dropdown-tickradial", "common-dropdown-icon-radialtick-yellow", 0, 0 },
    check = { "common-dropdown-ticksquare", "common-dropdown-icon-checkmark-yellow", 2, 1 },
}
local ARROW = "Interface\\ChatFrame\\ChatFrameExpandArrow"

local levels = {}                       -- the menu's frame and those of its submenus, made once
local owner                             -- what it was opened on: it closes when that is hidden
local rested, since                     -- the entry under the mouse, and since when

--------------------------------------------------------------------------------------------------------------
-- The entries
--------------------------------------------------------------------------------------------------------------

local Entry = {}
Entry.__index = Entry
local function New(kind, text, fn, isOn)
    return setmetatable({ kind = kind, text = text, fn = fn, isOn = isOn, items = {} }, Entry)
end
local function Add(self, ...)
    local e = New(...)
    self.items[#self.items + 1] = e
    return e
end
function Entry:CreateTitle(text) return Add(self, "title", text) end
function Entry:CreateButton(text, fn) return Add(self, "button", text, fn) end
function Entry:CreateRadio(text, isOn, fn) return Add(self, "radio", text, fn, isOn) end
function Entry:CreateCheckbox(text, isOn, fn) return Add(self, "check", text, fn, isOn) end
function Entry:CreateDivider() return Add(self, "divider") end
function Entry:SetEnabled(on) self.disabled = not on end

--------------------------------------------------------------------------------------------------------------
-- Drawing them
--------------------------------------------------------------------------------------------------------------

local Follow, Click

local function Row(f, i)
    local row = f.rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, f)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.mark = row:CreateTexture(nil, "ARTWORK")
    row.mark:SetPoint("CENTER", row, "LEFT", 11, 0)
    row.on = row:CreateTexture(nil, "OVERLAY")
    row.arrow = row:CreateTexture(nil, "ARTWORK")
    row.arrow:SetTexture(ARROW)
    row.arrow:SetSize(16, 16)
    row.arrow:SetPoint("RIGHT")
    row.line = row:CreateTexture(nil, "ARTWORK")
    row.line:SetTexture("Interface\\Common\\UI-TooltipDivider-Transparent")
    row.line:SetPoint("LEFT")
    row.line:SetPoint("RIGHT")
    row.line:SetHeight(8)
    row:SetScript("OnEnter", function() rested, since = row, GetTime() end)
    row:SetScript("OnLeave", function() if rested == row then rested = nil end end)
    row:SetScript("OnClick", function() Click(row) end)
    f.rows[i] = row
    return row
end

-- the entries from f.first on, as many as there is room for
local function Fill(f)
    local items, y = f.entry.items, EDGE
    for i = 1, f.count do
        local e, row = items[f.first + i], Row(f, i)
        local mark, sub = MARKS[e.kind], #e.items > 0
        local height = e.kind == "divider" and LINE or ROW
        row.entry = e
        row:SetSize(f.width, height)
        row:SetPoint("TOPLEFT", EDGE, -y)
        row:SetEnabled(not e.disabled and (sub or e.fn ~= nil))
        row.text:SetFontObject(e.kind == "title" and "GameFontNormal" or e.disabled and "GameFontDisable"
            or "GameFontHighlight")
        row.text:SetPoint("LEFT", mark and MARKED or LEFT, 0)
        row.text:SetWidth(f.width - (mark and MARKED or LEFT) - (sub and RIGHT or LEFT))
        row.text:SetText(e.text or "")
        row.mark:SetShown(mark ~= nil)
        row.on:SetShown(mark ~= nil and e.isOn() == true)
        if mark then
            row.mark:SetAtlas(mark[1], true)
            row.on:SetAtlas(mark[2], true)
            row.on:SetPoint("CENTER", row.mark, "CENTER", mark[3], mark[4])
        end
        row.arrow:SetShown(sub)
        row.line:SetShown(e.kind == "divider")
        row:Show()
        y = y + height
    end
    for i = f.count + 1, #f.rows do f.rows[i]:Hide() end
    f:SetSize(f.width + 2 * EDGE, y + EDGE)
    f.up:SetShown(f.first > 0)
    f.down:SetShown(f.first + f.count < #items)
end

local function CloseFrom(i)
    for j = #levels, i, -1 do levels[j]:Hide() end
end

local function Level(i)
    local f = levels[i]
    if f then return f end
    f = CreateFrame("Frame", i == 1 and "ZmapMenu" or nil, levels[1] or UIParent, "BackdropTemplate")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(100 + 20 * i)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.05, 0.05, 0.06, 0.97)
    f:SetBackdropBorderColor(0.62, 0.55, 0.38, 1)
    f.level, f.rows = i, {}
    -- more entries than fit: the wheel goes through them, and small arrows say where the rest is
    for _, key in ipairs({ "up", "down" }) do
        local up = key == "up"
        f[key] = f:CreateTexture(nil, "OVERLAY")
        f[key]:SetTexture(ARROW)
        f[key]:SetRotation(up and math.pi / 2 or -math.pi / 2)
        f[key]:SetSize(14, 14)
        f[key]:SetPoint(up and "TOP" or "BOTTOM", 0, up and 4 or -4)
    end
    f:SetScript("OnMouseWheel", function(_, delta)
        local first = math.max(0, math.min(#f.entry.items - f.count, f.first - delta))
        if first == f.first then return end
        f.first = first
        CloseFrom(i + 1)
        Fill(f)
    end)
    f:Hide()
    levels[i] = f
    return f
end

-- entry's entries in frame i: the menu at the cursor, or a submenu beside the row it belongs to
local function Open(i, entry, row)
    local f = Level(i)
    f.entry, f.first, f.width = entry, 0, 80
    f.count = math.min(#entry.items, math.floor(UIParent:GetHeight() * 0.8 / ROW))
    f:Show()
    local text = Row(f, 1).text
    text:SetWidth(0)   -- (its own width, to measure)
    text:SetFontObject("GameFontHighlight")
    for _, e in ipairs(entry.items) do
        text:SetText(e.text or "")
        f.width = math.max(f.width, (text:GetStringWidth() or 0) + 2 + (MARKS[e.kind] and MARKED or LEFT)
            + (#e.items > 0 and RIGHT or LEFT))
    end
    f.width = math.min(f.width, WIDEST)
    Fill(f)
    f:ClearAllPoints()
    if not row then
        local scale, x, y = UIParent:GetEffectiveScale(), GetCursorPosition()
        x, y = x / scale, y / scale
        local point = y < f:GetHeight() and "BOTTOMLEFT" or "TOPLEFT"   -- (no room below the cursor: up from it)
        f:SetPoint(point, UIParent, "BOTTOMLEFT", x, y)
    elseif (row:GetRight() or 0) + f:GetWidth() > UIParent:GetWidth() then
        f:SetPoint("TOPRIGHT", row, "TOPLEFT", 4 - EDGE, EDGE)
    else
        f:SetPoint("TOPLEFT", row, "TOPRIGHT", EDGE - 4, EDGE)
    end
end

--------------------------------------------------------------------------------------------------------------
-- The mouse, Escape
--------------------------------------------------------------------------------------------------------------

-- an entry's submenu opens, any other beside it closes
function Follow(row)
    local i, e = row:GetParent().level + 1, row.entry
    if levels[i] and levels[i]:IsShown() and levels[i].entry == e then return end
    CloseFrom(i)
    if #e.items > 0 then Open(i, e, row) end
end

function Click(row)
    local e = row.entry
    rested = nil
    Follow(row)
    if not e.fn then return end
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    if e.kind ~= "check" then CloseFrom(1) end
    ns.Safe(e.fn)
    if e.kind == "check" then Fill(row:GetParent()) end   -- (it stays open, with its new state)
end

-- Escape hides all that UISpecialFrames lists, at once. So that it closes the menu alone, the map is off that list
-- while the menu is open: the menu stands in its place.
local swapped = false
local function Swap(from, to)
    for i, name in ipairs(UISpecialFrames) do
        if name == from then
            UISpecialFrames[i] = to
            return true
        end
    end
    return false
end

local function OnUpdate()
    if not owner:IsVisible() then return CloseFrom(1) end
    if rested and GetTime() - since >= DELAY then
        local row = rested
        rested = nil
        Follow(row)
    end
end

-- a click anywhere else closes it, as with the game's menus
local function OnMouseDown(_, _, button)
    if button ~= "LeftButton" and button ~= "RightButton" then return end
    for _, f in ipairs(levels) do
        if f:IsShown() and f:IsMouseOver() then return end
    end
    CloseFrom(1)
end

local function OnHide(f)
    f:Hide()   -- (also when the whole interface was hidden, so that it does not come back with it)
    rested = nil
    f:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    CloseFrom(2)
    C_Timer.After(0, function()   -- (not at once: Escape may be going through the list)
        if swapped and not f:IsShown() then swapped = not Swap("ZmapMenu", "ZmapFrame") end
    end)
end

function ns.ContextMenu(by, fill)
    CloseFrom(1)
    local root = New("root")
    fill(by, root)
    if #root.items == 0 then return end
    if not levels[1] then
        local f = Level(1)
        f:SetScript("OnUpdate", OnUpdate)
        f:SetScript("OnEvent", OnMouseDown)
        f:SetScript("OnHide", OnHide)
        tinsert(UISpecialFrames, "ZmapMenu")
    end
    owner = by
    Open(1, root)
    levels[1]:RegisterEvent("GLOBAL_MOUSE_DOWN")
    swapped = swapped or Swap("ZmapFrame", "ZmapMenu")
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    return root
end
