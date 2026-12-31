-- Felwood's plants: corrupted, until someone cleanses one with Cenarion Plant Salve. Kept by hand: this file is not
-- generated. QuestieDB only has them roughly (one averaged place for each object), so the places are cMaNGOS' spawn points
-- (github.com/cmangos/classic-db, GPL-3.0); FelwoodGather (github.com/0ldi/FelwoodGather) has the same thirty.
local _, ns = ...

ns.PLANT_MAP = 1448      -- Felwood
ns.PLANT_SALVE = 11516   -- Cenarion Plant Salve

-- { the option that shows it (Options.lua), quest = one of its quests (all have the plant's name), salve = how many it
--   takes, what it gives: item, or spell and its icon, { x1, y1, x2, y2, ... } (percent of the zone's map) }
ns.PLANTS = {
    { "songflowers", quest = 2523, salve = 2, spell = 15366, icon = "Interface\\Icons\\Spell_Holy_MindVision",
        { 63.91, 6.09, 55.8, 10.44, 50.58, 13.92, 63.33, 22.61, 40.14, 44.35, 34.35, 52.17, 40.15, 56.52, 48.26, 75.65,
            45.94, 85.22, 52.9, 87.83 } },
    { "nightDragons", quest = 4119, salve = 4, item = 11952,
        { 42.46, 13.91, 50.58, 30.43, 35.11, 58.93, 40.72, 78.26 } },
    { "whipperRoots", quest = 4117, salve = 3, item = 11951,
        { 49.42, 12.17, 50.58, 18.26, 40.72, 19.13, 43.04, 46.96, 34.06, 60.23, 40.14, 85.22 } },
    { "windblossoms", quest = 4343, salve = 2, item = 11950,
        { 55.8, 6.96, 45.36, 18.26, 57.54, 20, 38.79, 21.95, 55.22, 23.48, 44.78, 41.74, 34.35, 48.7, 38.99, 59.13,
            36.56, 61.97, 50, 80 } },
}
