-- A new character is asked once, in a window, how Hardcore help should be: auto, always on or off
C_GameRules = { IsHardcoreActive = function() return false end }
START()   -- (no ZmapCharDB yet: the first time Zmap runs for this character)
local H = ZNS.Hardcore
local function Ask() return _G.ZmapHardcoreAsk end
OUT(("at login: window %s"):format(tostring(Ask() ~= nil and Ask():IsShown())))
FRAMES(16, 0.25)
local ask = Ask()
local names, pictures = {}, 0
for i, card in ipairs(ask.cards) do
    names[i] = card.name:GetText() .. " (" .. card.tip:GetText() .. ")"
    for _, region in ipairs(card.regions or {}) do if type(region.file) == "number" then pictures = pictures + 1 end end
end
OUT(("3 s on: shown %s, title %s, cards %s"):format(tostring(ask:IsShown()), ask.title:GetText(), table.concat(names, " / ")))
OUT(("map pictures %d, icons %s / %s / %s"):format(pictures, ask.cards[1].icon.file, ask.cards[2].icon.file, ask.cards[3].icon.atlas))
ask.cards[1].scripts.OnEnter(ask.cards[1])
OUT(("hovered card lit: %s"):format(tostring(ask.cards[1].dim.color and ask.cards[1].dim.color[4] == 0)))
-- a /reload before answering: asked again
ZNS.charNew = false
EVENT("PLAYER_LOGIN")
ask:Hide()
FRAMES(16, 0.25)
OUT(("after a reload: asked again %s"):format(tostring(ask:IsShown())))
ask.cards[1]:Click()
OUT(("always on: shown %s, active %s, saved %s"):format(tostring(ask:IsShown()), tostring(H.Active()),
    tostring(ZmapCharDB.hardcore)))
EVENT("PLAYER_LOGIN")
FRAMES(16, 0.25)
OUT(("next login: asked %s"):format(tostring(ask:IsShown())))
H.Ask().cards[2]:Click()
OUT(("off: active %s, saved %s"):format(tostring(H.Active()), tostring(ZmapCharDB.hardcore)))
H.Ask().cards[3]:Click()
OUT(("auto: active %s, saved %s"):format(tostring(H.Active()), tostring(ZmapCharDB.hardcore)))
