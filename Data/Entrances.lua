-- Entrances the client's tables (Places.lua) lack in WoW Forever, or have in the wrong place. Kept by hand: this file is
-- not generated. Places are shares of a zone's map in percent, from QuestieDB's Forever database (github.com/Questie/
-- QuestieDB, GPL-3.0); those of Forever's own dungeons and raids agree with OpenMap's (github.com/openmap-world/openmap).
-- Names in ten languages: enUS, esES, esMX, deDE, frFR, ptBR, itIT, ruRU, koKR, zhCN, zhTW (nil: as in English).
local _, ns = ...

-- { instance map, uiMapID, x, y, raid, level, { names }, back = a second way in }. One the client has too is replaced by
-- the one here (without names or a level, it keeps the client's).
ns.ENTRANCES = {
    -- Forever's dungeons
    { 3065, 1455, 27.63, 47.83, false, 13, { "The Hall of Thanes", "El Salón de los Feudales", "El Salón de Señores Feudales", "Die Halle der Thanen", "La salle des Thanes", "Salão dos Thanes", nil, "Чертоги танов", "영주의 전당", "领主大厅", "族長之廳" } },
    { 2999, 1458, 72.41, 11.37, false, 15, { "Ruins of Lordaeron", "Ruinas de Lordaeron", "Ruinas de Lordaeron", "Die Ruinen von Lordaeron", "Ruines de Lordaeron", "Ruínas de Lordaeron", nil, "Руины Лордерона", "로데론의 폐허", "洛丹伦废墟", "羅德隆廢墟" } },
    { 2998, 1437, 47.79, 56.16, false, 26, { "Excavation Site: Wetlands", "Excavación: Los Humedales", "Sitio de Excavación: Los Humedales", "Ausgrabungsstätte: Sumpfland", "Excavations : les Paluns", "Sítio de Escavação: Pantanal", nil, "Раскопки: Болотина", "발굴 현장: 저습지", "挖掘场：湿地", "挖掘場：濕地" } },
    { 2959, 1416, 8.46, 59.21, false, 28, { "City of Dalaran", "Ciudad de Dalaran", "Ciudad de Dalaran", "Dalaran", "Cité de Dalaran", "Dalaran", nil, "Даларан", "달라란", "达拉然城", "達拉然城" } },
    { 2970, 1434, 21.24, 27.81, false, 35, { "The Drowned City", "La Ciudad Sumergida", "La Ciudad Anegada", "Die Versunkene Stadt", "La cité Submergée", "A Cidade Afogada", nil, "Затонувший город", "가라앉은 도시", "沉没之城", "沉沒之城" } },
    { 3039, 2548, 37.45, 37.3, false, 40, { "Krol'dok Stronghold", "Bastión Krol'dok", "Bastión de Krol'dok", "Feste Krol'dok", "Bastion Krol’dok", "Fortaleza de Krol'Dok", nil, "Крепость Крол'док", "크롤도크 보루", "克罗多克要塞", "克羅多克要塞" } },
    { 2994, 1445, 75.27, 14.09, false, 48, { "Alcaz Prison", "Prisión de Alcaz", "Prisión de Alcaz", "Gefängnis von Alcaz", "Prison d’Alcaz", "Prisão de Alcaz", nil, "Тюрьма Алькац", "알카즈 감옥", "奥卡兹监狱", "奧卡茲監獄" } },
    { 2974, 1447, 38.58, 33.22, false, 55, { "Blackmaw Hold", "Bastión Faucenegra", "Bastión Faucenegra", "Die Schwarzschlundfeste", "Repaire des Noiregueules", "Gruta Bocanera", nil, "Крепость Черночревов", "검은아귀 요새", "黑喉要塞", "黑喉要塞" } },
    { 3001, 1449, 48, 6.03, false, 60, { "The Shaper's Terrace", "El Bancal del Creador", "El Bancal del Creador", "Die Terrasse des Formers", "La terrasse du Façonneur", "O Terraço do Moldador", nil, "Терраса Создателя", "구체자의 정원", "塑造者之台", "塑造者殿堂" } },
    -- its raids (the Barrow Deeps have a door in Hyjal and one in Winterspring)
    { 2981, 2482, 89.6, 32.7, true, 60, { "Hyjal Summit", "La Cima Hyjal", "La Cima Hyjal", "Hyjalgipfel", "Sommet d'Hyjal", "Pico Hyjal", nil, "Вершина Хиджала", "하이잘 정상", "海加尔峰", "海加爾山" } },
    { 3052, 2482, 68.7, 62.5, true, 60, { "The Barrow Deeps", "Cavernas del Túmulo", "Las Cavernas del Túmulo", "Die Tiefengrabhügel", "Les profondeurs des Saisons", "Profundezas Tumulares", nil, "Обитель", "지하굴", "深穴", "地深獸穴" } },
    { 3052, 1452, 49.9, 47.3, true, 60, { "The Barrow Deeps", "Cavernas del Túmulo", "Las Cavernas del Túmulo", "Die Tiefengrabhügel", "Les profondeurs des Saisons", "Profundezas Tumulares", nil, "Обитель", "지하굴", "深穴", "地深獸穴" } },
    -- the original game's: Naxxramas (over Plaguewood; not in the client's table), the Sunken Temple (the client's is 320
    -- yards away, on the lake's shore) and Uldaman's back door (QuestieDB only)
    { 533, 1423, 34.25, 19.45, true, 60, { "Naxxramas", nil, nil, nil, nil, nil, nil, "Наксрамас", "낙스라마스", "纳克萨玛斯", "納克薩瑪斯" } },
    { 109, 1435, 69.9, 53.5, false },
    { 70, 1418, 65.2, 43.5, false, back = true },
}
