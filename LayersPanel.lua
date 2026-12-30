-- The layers panel, down the map's left side: a click on a layer (Options.lua lists them) turns it on or off, or
-- unfolds it; folded away, it is a tab.
local _, ns = ...
local L = ns.L

local I = "Interface\\Icons\\"
local WIDTH, ROW, HEAD, INDENT = 196, 20, 18, 16
local side
local Layout

local function Turn(option) ns.SetOpt(option, not ns.Opt(option)) end

-- a row of it: icon (atlas: it is one), text, isOn() (nil: no switch), what a click does
local function Row(icon, atlas, text, isOn, onClick)
    local b = CreateFrame("Button", nil, side.list)
    b:SetHeight(ROW)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", 6, 0)
    if atlas then b.icon:SetAtlas(icon) elseif icon then b.icon:SetTexture(icon) end
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.text:SetPoint("RIGHT", -4, 0)
    b.text:SetJustifyH("LEFT")
    if text then b.text:SetText(text) end
    ns.Lights(b)
    b.isOn = isOn
    b:SetScript("OnClick", onClick)
    return b
end

-- a row as its option stands: on in full colour, off greyed
local function Paint(b)
    if not b.isOn then return end
    local on = b.isOn()
    on = on and on ~= "off"   -- (a layer with choices)
    b.icon:SetDesaturated(not on)
    b.icon:SetAlpha(on and 1 or 0.45)
    local c = on and b.layer and b.layer.color
    if c then b.icon:SetVertexColor(c[1], c[2], c[3]) else b.icon:SetVertexColor(1, 1, 1) end
    if on then b.text:SetTextColor(1, 1, 1) else b.text:SetTextColor(0.5, 0.5, 0.5) end
end

-- a click on one of the kinds a layer unfolds into. With the layer off every kind looks off: it asks for this one alone
local function TurnKind(option, shown, set, setAll)
    if ns.Opt(option) then return set(not shown) end
    setAll(false)
    set(true)
    ns.SetOpt(option, true)
end

-- the townsfolk's types: "all" (every type on, or every type off), only yours, then one row each
local function FolkRows()
    local function AllShown() return ns.Opt("townsfolk") and ns.AllFolkTypesShown() end
    local rows = {
        Row(I .. "INV_Misc_Coin_01", false, L.FOLK_ALL, AllShown, function()
            local on = not AllShown()
            ns.SetAllFolkTypes(on)
            if on and not ns.Opt("townsfolk") then ns.SetOpt("townsfolk", true) end
        end),
        Row("Interface\\Minimap\\Tracking\\Class", false, L.FOLK_MINE, function() return ns.Opt("folkMine") end, function() Turn("folkMine") end),
    }
    rows[1].isAll = true
    for _, t in ipairs(ns.FolkTypes()) do
        local cat = t[1]
        local b = Row(t[2], t.atlas, L["FOLK_TYPE_" .. cat], function() return ns.Opt("townsfolk") and ns.FolkTypeShown(cat) end, function()
            TurnKind("townsfolk", ns.FolkTypeShown(cat), function(on) ns.SetFolkTypeShown(cat, on) end, ns.SetAllFolkTypes)
        end)
        b.cat = cat
        rows[#rows + 1] = b
    end
    return rows
end

-- the raids and events that are not open yet: all of them, then one row each
local function ContentRows()
    local QC, rows = ns.QuestContent, {}
    local function Add(key, text, isOn, onClick)
        local b = Row(I .. "INV_Misc_PocketWatch_01", false, text, isOn, onClick)
        b.content = key
        rows[#rows + 1] = b
    end
    local function AllShown() return (select(2, QC.Shown())) end
    Add(true, L.FOLK_ALL, AllShown, function() QC.SetAllShown(not AllShown()) end)
    for _, g in ipairs(ns.QUEST_CONTENT) do
        Add(g.key, QC.Name(g), function() return QC.IsShown(g.key) end, function() QC.SetShown(g.key, not QC.IsShown(g.key)) end)
    end
    return rows
end

-- a profession's kinds of herb or ore: "all" (those you can gather, or the layer off), then one row each (its item, the
-- skill it needs)
local NODE_OPTION = { herb = "herbs", ore = "ore" }
local function NodeRows(kind)
    local option, types = NODE_OPTION[kind], ns.GatherTypes(kind)
    local rows = side.nodeSubs[kind]
    if not rows then
        local function AllShown()
            if not ns.Opt(option) then return false end
            for _, t in ipairs(types) do
                if (ns.GatherSkill(kind) or -1) >= t.skill and not ns.GatherTypeShown(t) then return false end
            end
            return true
        end
        local function SetAll(on) ns.SetGatherTypeShown({ kind = kind }, on) end
        rows = { Row(ns.NODE_ICONS[kind], false, L.FOLK_ALL, AllShown, function()
            if AllShown() then return ns.SetOpt(option, false) end
            SetAll(nil)   -- (back to those you can gather)
            ns.SetOpt(option, true)
        end) }
        for i, t in ipairs(types) do
            rows[i + 1] = Row(nil, false, nil, function() return ns.Opt(option) and ns.GatherTypeShown(t) end, function()
                TurnKind(option, ns.GatherTypeShown(t), function(on) ns.SetGatherTypeShown(t, on) end, SetAll)
            end)
        end
        side.nodeSubs[kind] = rows
    end
    for i, t in ipairs(types) do   -- (their names and icons, as the game gets to know them)
        rows[i + 1].icon:SetTexture(ns.ItemIcon(t.item, kind))
        rows[i + 1].text:SetText(("%s |cff999999(%d)|r"):format(ns.ItemName(t.item, t.name), t.skill))
    end
    return rows
end

-- What a layer unfolds into: its rows, whether they are unfolded, and turning that round (kept in ns.db.window)
local function Subs(layer) return layer.types and side.subs or layer.content and side.contentSubs or NodeRows(layer.nodes) end
local function IsOpen(layer)
    local w = ns.db.window
    if layer.nodes then return w.nodesOpen and w.nodesOpen[layer.nodes] end
    return w[layer.types and "folkOpen" or "contentOpen"]
end
local function Unfold(layer)
    local w, key = ns.db.window, layer.nodes or layer.types and "folkOpen" or "contentOpen"
    if layer.nodes then
        w.nodesOpen = w.nodesOpen or {}
        w = w.nodesOpen
    end
    w[key] = not w[key]
    Layout()
end

-- the rows in place and as their options stand: some come and go (herbs and ore with the professions), some unfold
function Layout()
    if not side then return end
    local y = -4
    local function Put(b, indent)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", indent or 0, y)
        b:SetPoint("RIGHT", side.list, "RIGHT")
        b:Show()
        y = y - ROW
        Paint(b)
    end
    local lastGroup
    for _, h in pairs(side.heads) do h:Hide() end
    for _, rows in ipairs({ side.subs, side.contentSubs, side.nodeSubs.herb or {}, side.nodeSubs.ore or {} }) do
        for _, b in ipairs(rows) do b:Hide() end
    end
    for _, b in ipairs(side.rows) do
        local layer = b.layer
        local shown = ns.LayerOffered(layer) and (not layer.under or layer.under())
        b:SetShown(shown)
        if shown then
            if layer.group ~= lastGroup then
                if lastGroup == "LAYER_GROUP_MAP" then
                    Put(side.unexplored)
                    Put(side.unexploredIcons)
                end
                lastGroup = layer.group
                local h = side.heads[lastGroup]
                h:ClearAllPoints()
                h:SetPoint("TOPLEFT", 8, y - 4)
                h:Show()
                y = y - HEAD - 2
            end
            if layer.choices then b.text:SetText(L[layer[2]] .. ": " .. L[layer.names .. ns.Opt(layer[1])]) end
            Put(b, layer.under and INDENT)
            if b.fold then
                local open = IsOpen(layer)
                ns.FoldMark(b.fold, open)
                for _, sub in ipairs(open and Subs(layer) or {}) do Put(sub, INDENT) end
            end
        end
    end
    y = y - 6
    Put(side.more)
    side.unexplored.text:SetText(L.OPT_UNEXPLORED .. ": " .. L["UNEXPLORED_" .. ns.Opt("unexplored")])
    side.list:SetHeight(-y + 4)
end

local function SetOpen(open)
    ns.db.window.layers = open
    side:SetShown(open)
    side.tab:SetShown(not open)
    if open then Layout() end
    ns.Fire("ZMAP_PANELS")   -- (a quest log on the left side moves beside it)
end

local function LayerRow(layer)
    local option = layer[1]
    local b = Row(layer[3], layer.atlas, L[layer[2]], function() return ns.Opt(option) end, function() Turn(option) end)
    b.layer = layer
    if layer.tip then ns.Explain(b, L[layer[2]], L[layer.tip]) end
    if layer.content then b.isOn = function() return (ns.QuestContent.Shown()) end end
    if layer.choices then
        b:SetScript("OnClick", function() ns.SetOpt(option, ns.NextOf(layer.choices, ns.Opt(option))) end)
    elseif layer.types or layer.nodes or layer.content then   -- (a click unfolds it: each row turned on and off by itself)
        b.fold = b:CreateTexture(nil, "OVERLAY")
        b.fold:SetSize(14, 14)
        b.fold:SetPoint("RIGHT", -4, 0)
        b.text:SetPoint("RIGHT", b.fold, "LEFT", -2, 0)
        b:SetScript("OnClick", function() Unfold(layer) end)
    end
    return b
end

local function CreateSide(frame)
    side = ns.SidePanel(WIDTH, "Prev", 84, L.LAYERS, SetOpen)
    side:SetPoint("TOPLEFT", 6, -6)
    side:SetPoint("BOTTOMLEFT", 6, 6)
    side.title:SetText(L.LAYERS)
    side.tab:SetPoint("TOPLEFT", 6, -6)
    side.tab.icon:SetTexture(I .. "INV_Misc_Map_01")
    frame.layersPanel, frame.layersButton = side, side.tab

    -- the list scrolls with the wheel when the window is too short for it
    local scroll = CreateFrame("ScrollFrame", nil, side)
    scroll:SetPoint("TOPLEFT", 4, -30)
    scroll:SetPoint("BOTTOMRIGHT", -4, 6)
    local list = CreateFrame("Frame", nil, scroll)
    list:SetSize(WIDTH - 8, 10)
    scroll:SetScrollChild(list)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local most = math.max(0, list:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(most, self:GetVerticalScroll() - delta * ROW * 2)))
    end)
    side.list = list

    side.heads, side.rows, side.nodeSubs = {}, {}, {}
    for _, layer in ipairs(ns.LAYERS) do
        if not side.heads[layer.group] then
            local h = list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            h:SetText(L[layer.group])
            side.heads[layer.group] = h
        end
        side.rows[#side.rows + 1] = LayerRow(layer)
    end
    side.contentSubs = ContentRows()
    side.subs = FolkRows()
    side.unexplored = Row(I .. "INV_Misc_Map_01", false, nil, nil, function()
        ns.SetOpt("unexplored", ns.NextOf(ns.UNEXPLORED, ns.Opt("unexplored")))
    end)
    -- (the data's icons left off where you have not been)
    side.unexploredIcons = Row(I .. "INV_Misc_Spyglass_03", false, L.OPT_UNEXPLORED_ICONS,
        function() return ns.Opt("hideUnexploredIcons") end, function() Turn("hideUnexploredIcons") end)
    side.more = Row("Interface\\Buttons\\UI-OptionsButton", false, L.MORE_OPTIONS, nil, function() ns.OpenOptions() end)

    SetOpen(ns.db.window.layers ~= false)
end

ns.On("ZMAP_CREATED", CreateSide)
local function Refresh() if side and side:IsShown() then Layout() end end
ns.On("ZMAP_OPTION", Refresh)
ns.On("SKILL_LINES_CHANGED", Refresh)
ns.On("ZMAP_SHOW", Refresh)

-- for the tests: the texts of the layers the panel offers now
function ns.LayerTexts()
    local out = {}
    for _, b in ipairs(side and side.rows or {}) do
        if b:IsShown() then out[#out + 1] = b.text:GetText() end
    end
    return table.concat(out, " | ")
end
