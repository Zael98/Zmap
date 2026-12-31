-- A new character is asked once, in a window, how Hardcore help should be: auto, always on or off
C_GameRules = { IsHardcoreActive = function() return false end }
START()   -- (no ZmapCharDB yet: the first time Zmap runs for this character)
local H = ZNS.Hardcore
local function Ask() return _G.ZmapHardcoreAsk end
OUT(("at login: window %s"):format(tostring(Ask() ~= nil and Ask():IsShown())))
FRAMES(16, 0.25)
local ask = Ask()
OUT(("3 s on: shown %s, title %s, buttons %s / %s / %s"):format(tostring(ask:IsShown()), ask.title:GetText(),
    ask.buttons[1]:GetText(), ask.buttons[2]:GetText(), ask.buttons[3]:GetText()))
-- a /reload before answering: asked again
ZNS.charNew = false
EVENT("PLAYER_LOGIN")
ask:Hide()
FRAMES(16, 0.25)
OUT(("after a reload: asked again %s"):format(tostring(ask:IsShown())))
ask.buttons[2]:Click()
OUT(("always on: shown %s, active %s, saved %s"):format(tostring(ask:IsShown()), tostring(H.Active()),
    tostring(ZmapCharDB.hardcore)))
EVENT("PLAYER_LOGIN")
FRAMES(16, 0.25)
OUT(("next login: asked %s"):format(tostring(ask:IsShown())))
H.Ask().buttons[3]:Click()
OUT(("off: active %s, saved %s"):format(tostring(H.Active()), tostring(ZmapCharDB.hardcore)))
H.Ask().buttons[1]:Click()
OUT(("auto: active %s, saved %s"):format(tostring(H.Active()), tostring(ZmapCharDB.hardcore)))
