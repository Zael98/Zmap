-- A quest's details in the quest log: what it asks and what it is about, who takes it, your group's progress on it, its
-- rewards with their tooltips; and its buttons: back, go there, track, share, abandon.
local _, ns = ...
local L, Geo, Log, Rows, G = ns.L, ns.Geo, ns.QuestLog, ns.QuestRows, ns.GameText
local Text, Link = Rows.Text, Rows.Link
local Details = {}
ns.QuestDetails = Details

local WIDTH, PAD = Rows.WIDTH, Rows.PAD
local GOLD, WHITE = { 1, 0.82, 0 }, { 1, 1, 1 }
local buttons

local function RewardRow(page)
    local f = CreateFrame("Frame", nil, page)
    f:SetSize(WIDTH - 2 * PAD - 8, 30)
    f:EnableMouse(true)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(28, 28)
    f.icon:SetPoint("LEFT")
    f.count = f:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    f.count:SetPoint("BOTTOMRIGHT", f.icon, "BOTTOMRIGHT", -1, 1)
    f.name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.name:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)
    f.name:SetPoint("RIGHT")
    f.name:SetJustifyH("LEFT")
    -- the item's tooltip (the game compares it with what you wear)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetQuestLogItem then
            GameTooltip:SetQuestLogItem(self.rewardKind, self.index, self.quest)
        else
            GameTooltip:SetText(self.name:GetText() or "")
        end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return f
end

local function Reward(y, r, kind, index, id)
    local f = Rows.Take("reward", RewardRow, y, PAD)
    f.icon:SetTexture(r[2])
    f.count:SetText(r[3] and r[3] > 1 and r[3] or "")
    f.name:SetText(r[1] or "")
    f.rewardKind, f.index, f.quest = kind, index, id
    return y + 32
end

-- the game's text of a quest of your log: { description, objectives, rewards, choices, money, xp }
local function QuestText(id)
    return Log.WhileSelected(id, function()
        local t = { rewards = {}, choices = {} }
        t.description, t.objectives = GetQuestLogQuestText()
        for i = 1, (GetNumQuestLogRewards and GetNumQuestLogRewards(id) or 0) do t.rewards[i] = { GetQuestLogRewardInfo(i, id) } end
        for i = 1, (GetNumQuestLogChoices and GetNumQuestLogChoices(id, true) or 0) do t.choices[i] = { GetQuestLogChoiceInfo(i) } end
        t.money = GetQuestLogRewardMoney and GetQuestLogRewardMoney(id) or 0
        t.xp = GetQuestLogRewardXP and GetQuestLogRewardXP(id) or 0
        return t
    end)
end

-- laid out: how high they are, and the panel's title
function Details.Draw(id)
    local t = QuestText(id)
    local description, objectives, rewards, choices, money, xp = t.description, t.objectives, t.rewards, t.choices, t.money, t.xp
    local line, c = Log.Line(id)
    local y = Text(4, line, "GameFontNormalLarge", c, 0, 10)
    if objectives and objectives ~= "" then y = Text(y, objectives, "GameFontHighlight", nil, 0, 8) end
    for _, o in ipairs(Log.Objectives(id)) do
        y = Text(y, "- " .. o.text, "GameFontHighlightSmall", o.finished and { 0.5, 0.5, 0.5 } or WHITE, 6, 2)
    end
    if C_QuestLog.IsComplete(id) then y = Text(y, G("QUEST_WATCH_QUEST_READY", L.QUEST_READY), "GameFontNormal", { 0.4, 1, 0.4 }) end
    -- who takes it (a click: the arrow there)
    local taker = ns.QuestMap.TurnIn(id)
    if taker then
        y = Link(y + 4, L.QUEST_TURN_IN_AT:format(taker.name or "?", Geo.Name(taker.m) or "?"), function()
            ns.QuestMap.GoToTurnIn(id)
        end)
    end
    -- your group's progress on it
    local mates = ns.QuestGroup.For(id)
    if #mates > 0 then
        y = Text(y + 4, L.QUEST_PARTY, "GameFontNormal", GOLD)
        for _, m in ipairs(mates) do
            if m.ready then
                y = Text(y, L.QUEST_PARTY_READY:format(m.name), "GameFontHighlightSmall", { 0.4, 1, 0.4 }, 6, 2)
            else
                y = Text(y, L.QUEST_PARTY_PROGRESS:format(m.name, m.done or 0, m.total or 0), "GameFontHighlightSmall", nil, 6, 2)
            end
        end
    end
    y = y + 8
    if description and description ~= "" then
        y = Text(y, G("QUEST_DESCRIPTION", "Description"), "GameFontNormal", GOLD)
        y = Text(y, description, "GameFontHighlight", nil, 0, 10)
    end
    if #rewards + #choices > 0 or money > 0 or xp > 0 then
        y = Text(y, G("REWARDS", "Rewards"), "GameFontNormal", GOLD)
        if #choices > 0 then
            y = Text(y, G("REWARD_CHOICES", "You will be able to choose one of these rewards:"), "GameFontHighlightSmall")
            for i, r in ipairs(choices) do y = Reward(y, r, "choice", i, id) end
        end
        if #rewards > 0 then
            y = Text(y, #choices > 0 and G("REWARD_ITEMS", "You will also receive:") or G("REWARD_ITEMS_ONLY", "You will receive:"), "GameFontHighlightSmall")
            for i, r in ipairs(rewards) do y = Reward(y, r, "reward", i, id) end
        end
        if money > 0 then y = Text(y, GetMoneyString and GetMoneyString(money) or tostring(money), "GameFontHighlight") end
        if xp > 0 then y = Text(y, G("EXPERIENCE_COLON", "Experience:") .. " " .. xp, "GameFontHighlight") end
    end
    buttons.track:SetText(Log.IsWatched(id) and G("UNTRACK_QUEST_ABBREV", "Untrack") or G("TRACK_QUEST_ABBREV", "Track"))
    buttons.share:SetEnabled(Log.CanShare(id))
    buttons.abandon:SetEnabled(not C_QuestLog.CanAbandonQuest or C_QuestLog.CanAbandonQuest(id))
    buttons.go:SetEnabled(ns.QuestMap.Next(id) ~= nil)
    return y, G("QUEST_LOG", "Quest Log")
end

function Details.CreateButtons(panel)
    local function Button(text, onClick)
        return ns.Button(panel, text, 50, function() onClick(ns.QuestPanel.Details()) end)
    end
    buttons = {
        back = Button(G("BACK", "Back"), function() ns.QuestPanel.Show(nil) end),
        go = Button(L.QUEST_GO, ns.QuestMap.GoTo),
        track = Button("", function(id) ns.QuestPanel.ToggleWatch(id) end),
        share = Button(G("SHARE_QUEST_ABBREV", "Share"), Log.Share),
        abandon = Button(G("ABANDON_QUEST_ABBREV", "Abandon"), Log.Abandon),
    }
    local x, w = 6, (WIDTH - 12 - 4 * 3) / 5
    for _, key in ipairs({ "back", "go", "track", "share", "abandon" }) do
        buttons[key]:SetWidth(w)
        buttons[key]:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", x, 8)
        x = x + w + 3
    end
end

function Details.ShowButtons(shown)
    for _, b in pairs(buttons) do b:SetShown(shown) end
end
