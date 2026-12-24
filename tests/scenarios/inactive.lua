-- Quests of raids and events that Forever has not opened yet: off the map until their group is turned on in the layers
-- panel, or until the game shows that it is open (a giver offers one, or you carry one).
START()
STATE.player.level, STATE.completed, STATE.log = 60, {}, {}
EVENT("PLAYER_LEVEL_UP")
ADVANCE(1)
local QC = ZNS.QuestContent
local function Marked(id)
    ADVANCE(1)
    for _, m in ipairs(ZNS.QuestMap.Givers()) do
        for _, q in ipairs(m.quests) do if q == id then return true end end
    end
    return false
end
local function On()
    local out = {}
    for _, g in ipairs(ZNS.QUEST_CONTENT) do if QC.IsShown(g.key) then out[#out + 1] = g.key end end
    return #out > 0 and table.concat(out, ",") or "none"
end
local ATTUNEMENT, EFFORT, INVASION = 7848, 8492, 9153   -- (Molten Core's, a bandage or a bar for the war effort, the Scourge's)
local names = {}
for _, g in ipairs(ZNS.QUEST_CONTENT) do names[#names + 1] = QC.Name(g) end
OUT("groups: " .. table.concat(names, " | "))
OUT(("at first: on %s; attunement %s, war effort %s"):format(On(), tostring(Marked(ATTUNEMENT)), tostring(Marked(EFFORT))))

-- the layers panel: the row unfolds into them, "all" and each by itself
OPEN()
local side = ZmapFrame.layersPanel
local row
for _, b in ipairs(side.rows) do if b.layer.content then row = b end end
row.scripts.OnClick(row)
local function Sub(key) for _, b in ipairs(side.contentSubs) do if b.content == key then return b end end end
local shown = 0
for _, b in ipairs(side.contentSubs) do if b:IsShown() then shown = shown + 1 end end
OUT(("layer: row alpha %.2f, unfolded into all and %d more, tooltip %s"):format(row.icon:GetAlpha(), shown - 1, HOVER(row)))
Sub("mc").scripts.OnClick(Sub("mc"))
OUT(("molten core on: %s; attunement %s, war effort %s; rows %.2f %.2f %.2f"):format(On(), tostring(Marked(ATTUNEMENT)), tostring(Marked(EFFORT)),
    row.icon:GetAlpha(), Sub("mc").icon:GetAlpha(), Sub(true).icon:GetAlpha()))
Sub("mc").scripts.OnClick(Sub("mc"))
OUT(("off again: %s, attunement %s"):format(On(), tostring(Marked(ATTUNEMENT))))
Sub(true).scripts.OnClick(Sub(true))
local all = 0
for _, g in ipairs(ZNS.QUEST_CONTENT) do if QC.IsShown(g.key) then all = all + 1 end end
OUT(("all: %s, war effort %s"):format(tostring(all == #ZNS.QUEST_CONTENT), tostring(Marked(EFFORT))))
Sub(true).scripts.OnClick(Sub(true))
OUT(("none: %s, war effort %s"):format(On(), tostring(Marked(EFFORT))))

-- its giver offers it: the group is on, and Zmap says so; the same for one in your log
STATE.npc, STATE.offered = { id = ZNS.QUESTS[ATTUNEMENT][6][1], name = "Dador" }, { ATTUNEMENT }
EVENT("GOSSIP_SHOW")
STATE.npc, STATE.offered = nil, nil
OUT(("offered: %s, attunement %s, said %s"):format(On(), tostring(Marked(ATTUNEMENT)), LAST_PRINT()))
STATE.log = { INVASION }
EVENT("QUEST_LOG_UPDATE")
ADVANCE(1)
OUT(("carried: %s"):format(On()))
OUT("errors " .. #STATE.errors)
