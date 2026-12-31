-- A character Zmap already knows is not asked about Hardcore
ZmapCharDB = { travel = {} }
START()
FRAMES(20, 0.25)
OUT(("known character: window %s, active %s"):format(tostring(_G.ZmapHardcoreAsk ~= nil and _G.ZmapHardcoreAsk:IsShown()),
    tostring(ZNS.Hardcore.Active())))
SlashCmdList.ZMAP("hardcore ask")
OUT(("/zmap hardcore ask: window %s"):format(tostring(_G.ZmapHardcoreAsk:IsShown())))
