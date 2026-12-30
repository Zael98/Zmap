-- How Zmap's windows look, in one place: the dark panels with their gold edge, those down the map's sides, buttons,
-- what is said under the mouse. The right-click menus are in Modules/Menu.lua.
local _, ns = ...

local WHITE = "Interface\\Buttons\\WHITE8X8"
local GOLD = { 0.62, 0.55, 0.38 }   -- (of every edge)

--------------------------------------------------------------------------------------------------------------
-- Panels
--------------------------------------------------------------------------------------------------------------

-- The dark ground and the gold edge (as solid as edgeAlpha says) of a frame made with "BackdropTemplate". shade: how
-- light a window of its own is, with a thicker edge than the panels on the map
function ns.Dark(frame, alpha, edgeAlpha, shade)
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = shade and 14 or 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    shade = shade or 0.05
    frame:SetBackdropColor(shade, shade, shade + 0.01, alpha)
    frame:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], edgeAlpha or 1)
end

-- A dark panel on the map, over its icons (they stack well over a hundred levels up)
function ns.MapPanel(alpha)
    local viewport = ns.Map.Frame().viewport
    local panel = CreateFrame("Frame", nil, viewport, "BackdropTemplate")
    panel:SetFrameLevel(viewport:GetFrameLevel() + 200)
    panel:EnableMouse(true)
    ns.Dark(panel, alpha, 0.9)
    return panel
end

-- A panel down one side of the map: its title, and the arrow ("Prev" or "Next" page) that folds it away to a tab with
-- its icon and text at the map's corner. toggle(open): opens it, or folds it. panel.title, panel.foldButton, panel.tab
function ns.SidePanel(width, arrow, tabWidth, tabText, toggle)
    local panel = ns.MapPanel(0.9)
    panel:SetWidth(width)
    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    panel.title:SetPoint("TOPLEFT", 10, -9)
    local fold = CreateFrame("Button", nil, panel)
    fold:SetSize(22, 22)
    fold:SetPoint("TOPRIGHT", -4, -4)
    fold:SetNormalTexture(("Interface\\Buttons\\UI-SpellbookIcon-%sPage-Up"):format(arrow))
    fold:SetPushedTexture(("Interface\\Buttons\\UI-SpellbookIcon-%sPage-Down"):format(arrow))
    fold:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    fold:SetScript("OnClick", function() toggle(false) end)
    panel.foldButton = fold

    local viewport = panel:GetParent()
    local tab = CreateFrame("Button", nil, viewport, "BackdropTemplate")
    tab:SetSize(tabWidth, 24)
    tab:SetFrameLevel(viewport:GetFrameLevel() + 200)
    ns.Dark(tab, 0.9, 0.9)
    tab.icon = tab:CreateTexture(nil, "ARTWORK")
    tab.icon:SetSize(16, 16)
    tab.icon:SetPoint("LEFT", 6, 0)
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tab.text:SetPoint("LEFT", tab.icon, "RIGHT", 5, 0)
    tab.text:SetText(tabText)
    ns.Lights(tab)
    tab:SetScript("OnClick", function() toggle(true) end)
    panel.tab = tab
    return panel
end

--------------------------------------------------------------------------------------------------------------
-- Buttons and rows
--------------------------------------------------------------------------------------------------------------

-- Zmap's buttons: dark, a thin gold edge, gold text; brighter under the mouse, dimmed when off. tooltip: shown
-- under the mouse
local HOVERED = { 1, 0.82, 0.25 }
local function Hover(b, on)
    local c = on and b:IsEnabled() and HOVERED or GOLD
    b:SetBackdropBorderColor(c[1], c[2], c[3], on and 1 or 0.75)
    b:SetBackdropColor(on and 0.17 or 0.09, on and 0.14 or 0.08, on and 0.09 or 0.07, 0.95)
end
function ns.Button(parent, text, width, onClick, tooltip)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width, 22)
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("CENTER")
    b:SetFontString(fs)
    b:SetNormalFontObject("GameFontNormalSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
    b:SetDisabledFontObject("GameFontDisableSmall")
    b:SetPushedTextOffset(1, -1)
    b:SetText(text)
    if onClick then b:SetScript("OnClick", onClick) end
    b:SetScript("OnEnter", function(self)
        Hover(self, true)
        if tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(tooltip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        Hover(self, false)
        if tooltip then GameTooltip:Hide() end
    end)
    Hover(b, false)
    return b
end

-- one of those as wide as its text, up to `most`
function ns.FitButton(b, most)
    local text = b:GetFontString()
    b:SetWidth(math.min(most, (text and text:GetStringWidth() or 60) + 24))
end

-- the small cross at a panel's top right corner
function ns.CloseButton(panel, onClick)
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", onClick)
    return close
end

-- a row or a tab that lights up under the mouse, as the game's own quest titles do
function ns.Lights(b) b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD") end

-- the + or - of a row that unfolds
function ns.FoldMark(texture, open)
    texture:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
end

--------------------------------------------------------------------------------------------------------------
-- Tooltips and colours
--------------------------------------------------------------------------------------------------------------

-- under the mouse, a widget says what it is (white) and what it does (gold)
function ns.Explain(widget, title, text)
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        GameTooltip:AddLine(text, 1, 0.82, 0, true)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", GameTooltip_Hide)
end

-- a grey line of a tooltip: where it is, what a click does
function ns.Hint(tip, text, wrap) tip:AddLine(text, 0.6, 0.6, 0.6, wrap) end

function ns.ClassColor(classFile)
    local c = classFile and C_ClassColor and C_ClassColor.GetClassColor(classFile)
    if c then return c.r, c.g, c.b end
    return 0.8, 0.8, 0.8
end
