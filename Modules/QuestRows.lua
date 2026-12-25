-- What the quest log's panel is written with: rows laid out down its page (y going down), kept to be used again. The
-- texts and the lines you click are here; the list and the details add their own kinds.
local _, ns = ...
local Rows = {}
ns.QuestRows = Rows

Rows.WIDTH, Rows.PAD = 300, 8   -- (the panel's width, and the room left at its sides)
local WIDTH, PAD = Rows.WIDTH, Rows.PAD
local WHITE = { 1, 1, 1 }

local page                   -- the frame they are on
local pools, used = {}, {}   -- [kind] = its rows; how many of them are in use

function Rows.On(frame) page = frame end

function Rows.Height(fs) return fs:GetStringHeight() or 12 end

-- the next free row of a kind (make(page): one more of them), at y, `left` pixels in (right: up to as many from the
-- page's right side)
function Rows.Take(kind, make, y, left, right)
    pools[kind] = pools[kind] or {}
    used[kind] = (used[kind] or 0) + 1
    local row = pools[kind][used[kind]]
    if not row then
        row = make(page)
        pools[kind][used[kind]] = row
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", page, "TOPLEFT", left, -y)
    if right then row:SetPoint("RIGHT", page, "RIGHT", -right, 0) end
    row.y = y
    row:Show()
    return row
end

function Rows.ReleaseAll()
    for kind, pool in pairs(pools) do
        for _, row in ipairs(pool) do row:Hide() end
        used[kind] = 0
    end
end

local function TextRow(on)
    local fs = on:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    return fs
end

-- a text down the page: font, colour, indent; the y below it
function Rows.Text(y, text, font, color, indent, gap)
    local fs = Rows.Take("text", TextRow, y, PAD + (indent or 0))
    fs:SetFontObject(font or "GameFontHighlight")
    fs:SetWidth(WIDTH - 2 * PAD - (indent or 0) - 8)
    fs:SetText(text)
    color = color or WHITE
    fs:SetTextColor(color[1], color[2], color[3])
    return y + Rows.Height(fs) + (gap or 4)
end

-- a line you click (who takes the quest: the arrow there)
local function LinkRow(on)
    local b = CreateFrame("Button", nil, on)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.text:SetPoint("TOPLEFT", 0, 0)
    b.text:SetWidth(WIDTH - 2 * PAD - 8)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(true)
    ns.Lights(b)
    b:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
    return b
end

function Rows.Link(y, text, onClick)
    local b = Rows.Take("link", LinkRow, y, PAD, PAD)
    b.text:SetText(text)
    b.text:SetTextColor(0.55, 0.85, 1)
    local h = Rows.Height(b.text)
    b:SetHeight(h)
    b.onClick = onClick
    return y + h + 6
end

-- the texts shown, from the top down (for the tests)
function Rows.Texts()
    local out, items = {}, {}
    for _, kind in ipairs({ "header", "quest", "text", "reward", "link" }) do
        for i = 1, used[kind] or 0 do
            local row = pools[kind][i]
            local fs = kind == "text" and row or kind == "reward" and row.name or row.text
            items[#items + 1] = { row.y, fs:GetText() }
        end
    end
    table.sort(items, function(a, b) return a[1] < b[1] end)
    for _, item in ipairs(items) do out[#out + 1] = item[2] end
    return out
end
