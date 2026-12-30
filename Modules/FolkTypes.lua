-- The types of townsfolk: which one each is (by the service it gives, and by its title what it sells or teaches), its
-- icon, and which of them you turned off in the layers panel.
local _, ns = ...
local Folk = {}
ns.Folk = Folk

local ICONS = {
    vendor = "Interface\\Minimap\\Tracking\\Food",
    repair = "Interface\\Minimap\\Tracking\\Repair",
    trainer = "Interface\\Minimap\\Tracking\\Class",
    profession = "Interface\\Minimap\\Tracking\\Profession",
    innkeeper = "Interface\\Minimap\\Tracking\\Innkeeper",
    banker = "Interface\\Minimap\\Tracking\\Banker",
    auctioneer = "Interface\\Minimap\\Tracking\\Auctioneer",
    stable = "Interface\\Minimap\\Tracking\\StableMaster",
    transmog = "Interface\\Minimap\\Tracking\\Transmogrifier",
    spirit = "Interface\\RaidFrame\\Raid-Icon-Rez",
    mailbox = "Interface\\Minimap\\Tracking\\Mailbox",
    stone = "Interface\\Icons\\INV_Misc_StoneTablet_05",
}
local ATLASES = { anvil = "worldquest-icon-blacksmithing", forge = "worldquest-icon-blacksmithing" }
ICONS.anvil, ICONS.forge = "", ""   -- (drawn from ATLASES)
-- the icon of the window a transmogrifier opens, where the client has it
if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("transmog-icon-ui") then ATLASES.transmog = "transmog-icon-ui" end

-- Vendors and trainers by what they sell or teach, from their title: the data's (English) or the one learned
-- in game (the client's language, folded). The first match wins; no match keeps the service's icon.
local I = "Interface\\Icons\\"
-- Each also says which type it is (cat: what the layers panel turns on and off; "profession" is a profession
-- trainer, or as a vendor its supplies).
local SPECIALTIES = {
    { I .. "Spell_Holy_SealOfSacrifice", "first aid", "auxilios", cat = "profession", skill = 129 },
    { I .. "Trade_Alchemy", "alchem", "alquim", cat = "profession", skill = 171 },
    { I .. "Trade_BlackSmithing", "blacksmith", "herrer", cat = "profession", skill = 164 },
    { I .. "Trade_Engraving", "enchant", "encant", cat = "profession", skill = 333 },
    { I .. "Trade_Engineering", "engineer", "ingenier", cat = "profession", skill = 202 },
    { I .. "Trade_Herbalism", "herbalis", "herbor", cat = "profession", skill = 182 },
    { I .. "Trade_LeatherWorking", "leatherwork", "peleter", cat = "profession", skill = 165 },
    { I .. "Trade_Mining", "mining", "miner", cat = "profession", skill = 186 },
    { I .. "INV_Misc_Pelt_Wolf_01", "skinn", "desoll", cat = "profession", skill = 393 },
    { I .. "Trade_Tailoring", "tailor", "sastr", cat = "profession", skill = 197 },
    { I .. "Trade_Fishing", "fish", "pesca", cat = "profession", skill = 356 },
    { I .. "INV_Misc_Food_15", "cook", "chef", "cocin", cat = "profession", skill = 185 },
    { I .. "Ability_Hunter_BeastTaming", "pet trainer", "mascota", cat = "trainer", class = "HUNTER" },
    { I .. "Spell_Arcane_PortalIronForge", "portal", cat = "trainer", class = "MAGE" },
    { I .. "Trade_BrewPoison", "poison", "veneno", cat = "reagents" },
    { I .. "INV_Misc_Dust_02", "reagent", "componente", "reactivo", cat = "reagents" },
    { I .. "INV_Weapon_Bow_05", "bowyer", "arquer", "arco", cat = "weapons" },
    { I .. "INV_Weapon_Rifle_01", "gunsmith", "gun ", "arma de fuego", cat = "weapons" },
    { I .. "INV_Ammo_Arrow_02", "ammo", "arrow", "munici", "flecha", cat = "weapons" },
    { I .. "INV_Sword_04", "weapon", "blade", "staff", "sword", "axe", "mace", "armas", "espada", "hacha", "baston", cat = "weapons" },
    { I .. "INV_Chest_Cloth_04", "cloth armor", "clothier", "robe", "tela", "tunica", cat = "armor" },
    { I .. "INV_Chest_Leather_01", "leather armor", "light armor", "cuero", cat = "armor" },
    { I .. "INV_Chest_Plate01", "armor", "shield", "cloak", "armadura", "escudo", "capa", cat = "armor" },
    { I .. "INV_Drink_05", "food", "drink", "bartender", "baker", "butcher", "fruit", "meat", "bread", "wine", "brew",
        "barmaid", "mushroom", "comida", "bebida", "panader", "carnicer", "fruta", "vino", "cervez", "camarer", "seta",
        cat = "food" },
    { I .. "INV_Misc_Bag_07", "bag", "bolsa", cat = "goods" },
    { I .. "INV_Shirt_GuildTabard_01", "tabard", "tabardo", cat = "othervendor" },
    { I .. "INV_Crate_02", "trade goods", "trade supplies", "comercio", cat = "supplies" },
    { I .. "INV_Misc_Bag_08", "general", "provision", "tradesman", "tools", "specialty goods", "odds and ends", "herramienta",
        cat = "goods" },
}
local VENDOR_ICON = I .. "INV_Misc_Coin_01"   -- (a vendor whose title says nothing of what they sell)

-- The types, in the layers panel's order: { cat, its icon (texture, or atlas = true), coords }
local TYPES = {
    { "innkeeper", ICONS.innkeeper }, { "banker", ICONS.banker }, { "auctioneer", ICONS.auctioneer },
    { "stable", ICONS.stable }, { "transmog", ATLASES.transmog or ICONS.transmog, atlas = ATLASES.transmog ~= nil },
    { "spirit", ICONS.spirit }, { "repair", ICONS.repair },
    { "trainer", ICONS.trainer }, { "proftrainer", ICONS.profession },
    { "weapons", I .. "INV_Sword_04" }, { "armor", I .. "INV_Chest_Plate01" }, { "food", I .. "INV_Drink_05" },
    { "supplies", I .. "INV_Crate_02" }, { "reagents", I .. "INV_Misc_Dust_02" }, { "goods", I .. "INV_Misc_Bag_08" },
    { "othervendor", VENDOR_ICON },
    { "mailbox", ICONS.mailbox }, { "smith", "worldquest-icon-blacksmithing", atlas = true }, { "stone", ICONS.stone },
}

-- class trainers: the class's round icon
local CLASS_WORDS = {
    WARRIOR = { "warrior", "guerrer" }, HUNTER = { "hunter", "cazador" }, PRIEST = { "priest", "sacerdot" },
    MAGE = { "mage", "mago" }, ROGUE = { "rogue", "picaro" }, WARLOCK = { "warlock", "brujo" },
    DRUID = { "druid", "druida" }, SHAMAN = { "shaman", "chaman" }, PALADIN = { "paladin" },
}
local CLASS_COORDS = {
    WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.5, 0, 0.25 }, ROGUE = { 0.5, 0.75, 0, 0.25 },
    DRUID = { 0.75, 1, 0, 0.25 }, HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.5, 0.25, 0.5 },
    PRIEST = { 0.5, 0.75, 0.25, 0.5 }, WARLOCK = { 0.75, 1, 0.25, 0.5 }, PALADIN = { 0, 0.25, 0.5, 0.75 },
}
local CLASS_TEXTURE = "Interface\\TargetingFrame\\UI-Classes-Circles"

local FULL, CROPPED = { 0, 1, 0, 1 }, { 0.08, 0.92, 0.08, 0.92 }   -- (item icons lose their frame)
local looks = {}   -- [kind .. title] = { texture or atlas, coords, atlas?, cat = its type }, worked out once
local TRAINS = { trainer = true, profession = true }

-- how to draw one of the townsfolk, and its type: kind (the service) and title
function Folk.Look(kind, title)
    local key = kind .. "|" .. (title or "")
    local look = looks[key]
    if look then return look end
    if ATLASES[kind] then
        look = { ATLASES[kind], FULL, true, cat = kind == "transmog" and "transmog" or "smith" }
    elseif (TRAINS[kind] or kind == "repair" or kind == "vendor") and title and title ~= "" then
        local t = ns.Fold(title)
        if kind == "trainer" then
            for class, words in pairs(CLASS_WORDS) do
                for _, w in ipairs(words) do
                    if t:find(w, 1, true) then
                        look = { CLASS_TEXTURE, (CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]) or CLASS_COORDS[class], cat = "trainer",
                            class = class }
                    end
                end
            end
        end
        for _, s in ipairs(SPECIALTIES) do
            if look then break end
            for i = 2, #s do
                if t:find(s[i], 1, true) then
                    local cat = s.cat
                    if TRAINS[kind] then
                        cat = (cat == "profession" or kind == "profession") and "proftrainer" or "trainer"
                    elseif cat == "profession" or cat == "trainer" then
                        cat = "supplies"
                    end
                    look = { s[1], CROPPED, cat = cat, skill = s.skill, class = TRAINS[kind] and s.class or nil }
                    break
                end
            end
        end
    end
    if not look then
        if kind == "vendor" then
            look = { VENDOR_ICON, CROPPED, cat = "othervendor" }
        else
            look = { ICONS[kind], FULL, cat = kind == "profession" and "proftrainer" or kind }
        end
    end
    looks[key] = look
    return look
end

-- "only mine": trainers of your class and of the professions you have or can still learn
function Folk.NotMine(look)
    if not ns.Opt("folkMine") then return false end
    if look.class then return look.class ~= ns.You.Class() end
    return look.cat == "proftrainer" and look.skill ~= nil and not ns.You.CanUse(look.skill)
end

-- the types the player turned off in the layers panel (saved): [cat] = true
local function Hidden() return ns.db.folkHidden or {} end
Folk.Hidden = Hidden
function ns.FolkTypes() return TYPES end
function ns.FolkTypeShown(cat) return not Hidden()[cat] end
function ns.SetFolkTypeShown(cat, on)
    ns.db.folkHidden = ns.db.folkHidden or {}
    ns.db.folkHidden[cat] = not on or nil
    ns.Fire("ZMAP_OPTION", "folkTypes")
end
-- every type shown?
function ns.AllFolkTypesShown()
    for _, t in ipairs(TYPES) do
        if Hidden()[t[1]] then return false end
    end
    return true
end
-- every type on, or every type off
function ns.SetAllFolkTypes(on)
    ns.db.folkHidden = {}
    if not on then
        for _, t in ipairs(TYPES) do ns.db.folkHidden[t[1]] = true end
    end
    ns.Fire("ZMAP_OPTION", "folkTypes")
end

-- its icon on a texture
function Folk.Draw(icon, look)
    if look[3] then icon:SetAtlas(look[1]) else icon:SetTexture(look[1]) end
    local c = look[2]
    icon:SetTexCoord(c[1], c[2], c[3], c[4])
end
-- for the search: the icon of an NPC of the data
function ns.FolkLook(id)
    local kind = ns.Npcs.Kind(id)
    return kind and Folk.Look(kind, ns.NPCS[id][2])
end

ns.FOLK_ICONS, ns.FOLK_ATLASES = ICONS, ATLASES
