-- You, as far as the map cares: faction, class, race, level, professions, spells, how fast you travel. And which names
-- are yours.
local _, ns = ...
local You = {}
ns.You = You

You.HIGH_ORDER, You.WINDSHAPER = 95, 96   -- (Forever's own races, the Skyborne of each faction: their IDs)

local LETTER = { Alliance = "A", Horde = "H" }

-- your faction as the data writes it, "A" or "H" ("N": neither yet)
function You.Faction() return LETTER[UnitFactionGroup("player")] or "N" end

-- whether something of a faction ("A", "H", or "N": of both) is for you
function You.Side(faction) return faction == "N" or faction == You.Faction() end

function You.Class() return (select(2, UnitClass("player"))) end
function You.Race() return (select(3, UnitRace("player"))) end   -- (its ID)
function You.Level() return UnitLevel("player") or 1 end

-- yards a second on the ground: on foot, or with a mount
function You.Speed() return You.Level() >= 40 and 11 or 7 end

function You.Knows(spell)
    if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(spell) end
    return IsSpellKnown and IsSpellKnown(spell) or false
end

-- Is a name yours (an addon message's sender, a guild roster entry)? Names come as "Name-Realm", or "Name" for
-- your own realm; on WoW Forever the surname stands where the realm does ("Name-Surname"), in UnitFullName too,
-- so the name is compared whole: someone else with your first name and another surname is not you.
function ns.IsMe(who)
    if type(who) ~= "string" or ns.IsSecret(who) then return false end
    local name, realm = (UnitFullName or UnitName)("player")
    if not name then return false end
    local first, rest = who:gsub(" ", "-"):match("^([^-]+)-(.+)$")
    if not first then return who == name end
    return first == name and (realm == nil or realm == "" or rest == (realm:gsub(" ", "")))
end

--------------------------------------------------------------------------------------------------------------
-- Professions, by skill line (asked again every few seconds, as you gain skill)
--------------------------------------------------------------------------------------------------------------

local SECONDARY = { [185] = true, [129] = true, [356] = true }   -- cooking, first aid, fishing: anyone's
local skills, primary, askedAt = {}, 0, -10

local function Skills()
    if GetTime() - askedAt > 5 then
        askedAt, primary = GetTime(), 0
        wipe(skills)
        -- (prof1, prof2, archaeology, fishing, cooking: a nil between them, so not ipairs)
        local list = { GetProfessions() }
        for i = 1, select("#", GetProfessions()) do
            if list[i] then
                local _, _, level, _, _, _, line = GetProfessionInfo(list[i])
                if line then
                    skills[line] = level
                    if not SECONDARY[line] then primary = primary + 1 end
                end
            end
        end
    end
    return skills
end
ns.On("SKILL_LINES_CHANGED", function() askedAt = -10 end)

-- your skill in a profession (nil: you do not have it)
function You.Skill(line) return Skills()[line] end

-- whether a profession is of use to you: yours, a secondary one, or any while you have fewer than two primary ones
function You.CanUse(line) return SECONDARY[line] or Skills()[line] ~= nil or primary < 2 end
