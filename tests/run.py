"""Zmap tests: loads the addon in Lua 5.1 (lupa) with stubs of the WoW API (tests/stubs.lua) and runs each
scenario in tests/scenarios, checking what it reports with OUT(...). Scenarios marked "all" run in
English and Spanish. python tests/run.py [scenario ...]   (pip install lupa)
Exit code 1 when anything fails.

A scenario may also write OUT("ART <name>", DUMP_ART()): the art drawn for that view goes to
tests/out/<name>.txt, and tools/preview.py renders it to a PNG to look at."""
import re
import sys
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent
TESTS = Path(__file__).resolve().parent
OUT_DIR = TESTS / "out"

# scenario -> (runs in both languages?, [patterns each must match some line of its output])
CHECKS = {
    "load": (True, [r"^files ok$", r"^errors 0$", r"^opened true", r"^zone at start: 1429$",
                    r"^first open: zoom (9|1\d)\.\d, on the player true$",
                    r"^labels \d\d+$", r"^unexplored dimmed [1-9]\d*$", r"^after wheel: zoom up true, point held true$",
                    r"^after drag: moved true, following false$", r"^double click: zoom up true$",
                    r"^zoomed out and dragged away: map fills the window true, zoom 1\.00$",
                    r"^closed: saved view true$", r"^reopen on player: zone 1429$", r"^zone zoom kept: true, browsing elsewhere not taken: true$"]),
    "art": (False, [r"^world: world shown true, zones shown 0, isle shown 2$", r"^continent: zones built [1-9]\d*, all of them in view true$",
                    r"^zone: halo masks \d+ core masks \d+, every tile masked true$", r"^tiles inside rects: true$",
                    r"^close: terrain tiles [1-9]\d*, alpha 1\.00$", r"^terrain never visited: hide 0 shown, dim [1-9]\d* dimmed, show [1-9]\d* shown$", r"^city: stormwind alpha [0-9.]+ shown true$", r"^city never visited: hidden [1-9]\d*; explored: shown [1-9]\d*, hidden 0$", r"^inside a capital: by its zone's rectangle (?!1411)\S+, as the city unseen$", r"^inside a capital, the client naming its zone unseen, nothing unseen$", r"^ironforge on dun morogh: seen$",
                    r"^unexplored hide: hidden [1-9]\d*$", r"^never visited: hidden [1-9]\d*, shown 0$", r"^highlighted: never visited marked [1-9]\d*, hidden 0$", r"^zone base: never visited shown 0, explored in part shown [1-9]\d*$", r"^cave: inside 38, zoom \d+, tiles 12$", r"^cave zoomed out: shown false$", r"^cave floors: Mina Abisal, Minas Inferiores; lower shown 12, first hidden true$", r"^no zone from the client: nil, by rectangle unseen$", r"^exact exploration: outside the area's land unseen, inside seen, positions made 1$", r"^unexplored show: dimmed 0$", r"^errors 0$"]),
    "pins": (True, [r"^ctrl click: pins 1, prompt true$", r"^named: Mi herbolario$",
                    r"^navigate: target true, blizzard waypoint 1429, supertracked true$",
                    r"^arrow north: rotation -?0\.00, distance 100 (yd|m)$", r"^arrow behind: rotation 3\.14$",
                    r"^arrived: active nil, arrow hidden true, temp pin gone true$",
                    r"^share guild: W\t1429\t", r"^said in guild: \|cffffff00\|Hworldmap:1429:\d+:\d+\|h\[Map Pin Location\]\|h\|r, channel GUILD$",
                    r"^whisper names: Thrall, Lyra-Brisa, Korra-Nube$",
                    r"^whispered: \|cffffff00\|Hworldmap:1429:\d+:\d+\|h\[Map Pin Location\]\|h\|r, channel WHISPER, to Lyra-Brisa; add-on WHISPER to Lyra-Brisa$",
                    r"^whisper names with bnet: Thrall, Off \(Battle\.net\), Ana \(Battle\.net\), Lyra, Korra$",
                    r"^bnet whispered: \|cffffff00\|Hworldmap:1429:\d+:\d+\|h\[Map Pin Location\]\|h\|r, channel BN_WHISPER, to 7; add-on messages 0$",
                    r"^bnet invisible: channel BN_WHISPER, to 9$",
                    r"^whisper names from the game: Thrall, Varian-Rey, Garrosh-Grito, bn:Bea#77, Jaina-Mar, bn:Ana#2101, Anduin-Luz$",
                    r"^whisper menu: (Recientes|Recent) \| Thrall \| Varian \| Garrosh \| Bea \(Battle\.net\) \| Jaina \| (Amigos conectados|Friends online) \| Ana \(Battle\.net\) \| Anduin \| (Otro nombre|Other name)\.\.\.$",
                    r"^received: pins 2, by Lyra$",
                    r"^menu: .*(Ir hasta allí|Go there).*", r"^link in chat: \|cffffff00\|Hworldmap:1429",
                    r"^way command: pin true, navigating true$", r"^delete all: pins 0$",
                    r"^chat link: zmap true, blizzard false, pins 1, on the point true$",
                    r"^chat link, M not replaced: blizzard true, pins 1$",
                    r"^tomtom: pins \+1, arrow Questie: Lobos, valid true, exists true$", r"^tomtom removed: pins \+0, valid false, unknown map nil$",
                    r"^errors 0$"]),
    "menu": (False, [r"^arrow: Lejos \| [^|]+ \| [^|]+; lock false, clicked true, open true, again false; escape: true, open false$",
                     r"^map: rows (\d+) of \1, inside true, at the cursor true, title clickable false$",
                     r"^escape: closed true, menu false, map true; again: closed true, map false; listed ZmapFrame,ZmapMenu$",
                     r"^click on it: open true; side button: true; elsewhere: false; map closed: false; listed ZmapFrame,ZmapMenu$",
                     r"^submenus: passing false, resting true, a third true, beside it closed true; colour now 1 of [2-9]$",
                     r"^colour chosen: 3, open false, submenu false$",
                     r"^clicked: submenu true, open true; another menu: submenu false, first row .+ \d+\.\d, \d+\.\d$",
                     r"^in the corner: up true, submenu left true$",
                     r"^long: fewer rows than entries true, fits true, arrows false/true; wheel: last true, arrows true/false; back: first true$",
                     r"^listed at the end: ZmapFrame,ZmapMenu$", r"^errors 0$"]),
    "hcask": (False, [r"^at login: window false$",
                      r"^3 s on: shown true, title Zmap . Modo Hardcore, cards Hardcore \(Peligros y avisos en todos los reinos\) / Normal \(Sin peligros ni avisos\) / Autom.tico \(Solo en reinos Hardcore \(recomendado\)\)$",
                      r"^map pictures 12, icons Interface\\TargetingFrame\\UI-RaidTargetingIcon_8 / Interface\\Icons\\INV_Misc_Map_01 / mechagon-projects$",
                      r"^hovered card lit: true$",
                      r"^after a reload: asked again true$",
                      r"^always on: shown false, active true, saved true$",
                      r"^next login: asked false$",
                      r"^off: active false, saved false$",
                      r"^auto: active false, saved nil$"]),
    "hcaskold": (False, [r"^known character: window false, active false$", r"^/zmap hardcore ask: window true$"]),
    "hardcore": (False, [r"^off a hardcore realm: active false, layers offered 0, pins 0, warnings 0, looked through 0, on the minimap 0$",
                         r"^on a hardcore realm: active true, layers offered 3, told true$",
                         r"^spider: elite, Interface\\TargetingFrame\\UI-TargetingFrame-Skull; miner at level 5: none$",
                         r"^tooltip: [^/]+ / Nivel 7-9  .lite / .lite: mortal en solitario / Bosque de Elwynn  \d+\.\d, \d+\.\d / Donde lo sit.an los datos",
                         r"^near the spiders: warnings 1, sounds made true$",
                         r"^still there 10 s on: warnings 1; 35 s on: true; in combat elsewhere: true$",
                         r"^minimap: looked through true, dots true$", r"^level 4: miner high$", r"^level 12: spider elite, miner none$",
                         r"^layer off: pins 0$", r"^forced off: active false, layers 0, pins 0, warnings 0$",
                         r"^auto again: active true, pins true, warned again true$", r"^forced on: active true, pins true$",
                         r"^auto off the realm: active false, pins 0$", r"^dangers at level 5: true; in capitals 0, of your side 0$"]),
    "gossip": (False, [r"^none: 0$", r"^shown: 1, on the spot true$", r"^tooltip: Banco de Ventormenta / Ir hasta aquí \(flecha\)$",
                       r"^its layer off: 0; on: 1$", r"^click: arrow to Banco de Ventormenta$", r"^gone: 0$"]),
    "gamepin": (False, [r"^none: blizzard's 0, zmap's 0$", r"^list without any: Mis pines \| Aún no hay pines",
                        r"^put on blizzard's map: blizzard's 1, zmap's 0, on the spot true, Waypoint-MapPin-Untracked$",
                        r"^tooltip: Pin del mapa de Blizzard / .*42\.0, 62\.0 / Clic: seguirlo ",
                        r"^its layer off: blizzard's 0, zmap's 0; on: blizzard's 1, zmap's 0$",
                        r"^moved while zmap was closed: 0\.40 0\.60$",
                        r"^click: 1429 0\.40 0\.60 tracked, Waypoint-MapPin-Tracked; again: 1429 0\.40 0\.60$",
                        r"^shift click: \|cffffff00\|Hworldmap:1429:4000:6000\|h",
                        r"^ctrl click: none, blizzard's 0, zmap's 0$",
                        r"^put: 1429 0\.42 0\.62; moved: 1429 0\.45 0\.65, blizzard's 1, zmap's 0; tracking touched 0 times$",
                        r"^map menu: .* \| Poner un pin de Zmap aquí \| Poner aquí el pin de Blizzard \| ",
                        r"^offered without its layer: false$",
                        r"^menu: Pin del mapa de Blizzard \| Seguirlo \| Convertir en un pin de Zmap \| Enlace en el chat \| Eliminar$",
                        r"^list: Mis pines \| Pin del mapa de Blizzard \([^|]*\)$",
                        r"^tracked from the list: 1429 0\.45 0\.65 tracked; turned into zmap's: none, Guardado at 0\.45 0\.65, blizzard's 0, zmap's 1$",
                        r"^arrow: 1429 0\.45 0\.65 tracked, blizzard's 0, zmap's 1; stopped: 1429 0\.42 0\.62 tracked, blizzard's 1, zmap's 1$",
                        r"^from one to another: 1429 0\.50 0\.70 tracked; that one deleted: 1429 0\.42 0\.62$",
                        r"^moved on blizzard's map while the arrow leads: 1429 0\.30 0\.50$",
                        r"^deleted by the game on arrival: 1429 0\.30 0\.50$", r"^none before: none$",
                        r"^same place: blizzard's 0, zmap's 1; zmap's off: blizzard's 1, zmap's 0$",
                        r"^chat link: 1429 0\.42 0\.65, blizzard's 0, zmap's 1; deleted: none, blizzard's 0, zmap's 0$",
                        r"^all deleted: none, pins 0$",
                        r"^on the continent's map: true; on a cave's: true; on one nobody knows: blizzard's 0, zmap's 0$",
                        r"^deleted in a fight: none; with blizzard's map open: 1429 0\.42 0\.62, after it: none; refused 0$",
                        r"^rows: Blizzard: pin del mapa \| Zmap: pines; Blizzard: pin del mapa / .*El juego solo tiene uno",
                        r"^errors 0$"]),
    "flights": (False, [r"^nodes shown \d+ \(alliance and neutral only: true\)$",
                        r"^undiscovered icon: TaxiNode_Undiscovered$",
                        r"^route Stormwind->Ironforge: \d+:\d\d, hops 1$",
                        r"^tooltip: .*Desde .*~\d+:\d\d", r"^hover lines: [1-9]\d*$",
                        r"^origin chosen: true, tooltip from it: true$",
                        r"^timer: bar shown true, text .*Volando a .*$", r"^landed: recorded 9\d\.?\d* s, bar hidden true$",
                        r"^speed learned: true$", r"^game route: timer (\d+) s, through Sentinel Hill true, zmap's quickest (?!\1 )\d+ s$", r"^advice: fly to 6, text Para Forjaz, vuela a .*, button true$", r"^advice goldshire: A Villadorada se llega antes por tierra desde aquí$", r"^errors 0$"]),
    "social": (False, [r"^broadcast on login: P\t1429\t", r"^no broadcast in instance: true$", r"^told openmap: L1\t1429\t0\.\d{4}\t0\.\d{4}\t[A-Z]+\t\d+ GUILD$", r"^openmap told it stops: L0 GUILD$", r"^openmap guildmate: .*Nivel 20.*$", r"^openmap stopped: guild pins 1$",
                       r"^guildmate shown: Lyra$", r"^guildmate tooltip: .*Nivel 33.*$",
                       r"^you are not a guildmate: Domi-Otro, Lyra$", r"^roster without you: Korra-Nube$", r"^expired: 0$",
                       r"^group shown: Thrall$", r"^query answered: true$", r"^errors 0$"]),
    "finds": (False, [r"^herb recorded: 1, sent N\therb\t", r"^same herb again: nodes 1, times 2$",
                      r"^received ore: nodes 2, by Lyra$", r"^herb pins at zoom 6: [1-9]\d*$", r"^pool learned: true, Floating Wreckage, ahead true, sent yes$", r"^open water: nodes true$", r"^pool on the map: Floating Wreckage / (Banco de pesca|Fishing pool)", r"^handynotes: nodes 2, tooltip 1429:42(00|50)6(0|1)00, clicks RightButtontrue,RightButtonfalse, plugin off 0$",
                      r"^vendor met: Gregor \(Herrero\) repair, sent T\trepair\t",
                      r"^innkeeper by gossip: true$",
                      r"^transmogrifiers: learned true; from the data (Ciudad de Ventormenta|Bosque de Elwynn) and Montañas de Alterac, type transmog, Transfiguración$",
                      r"^mailbox: true$", r"^received folk: Aldric$",
                      r"^folk pins: [1-9]\d*$", r"^errors 0$"]),
    "search": (False, [r"^ventorm: Ciudad de Ventormenta", r"^villadorada: Villadorada \(Bosque de Elwynn\)$",
                       r"^minas: Minas de la Muerte", r"^herb search: Flor de paz$", r"^go: glided to Goldshire true$",
                       r"^a herb of the data: nearest true, in Bosque de Elwynn; kinds looked up 1; titles asked for true, again 0$",
                       r"^accents: true$", r"^quest to pick up: found true, true, arrow true$", r"^quest by its english title: true$", r"^battleground: Garganta Grito de Guerra \(Campo de batalla\), map shown true$",
                       r"^dungeon: (Las )?Minas de la Muerte, map shown true, bosses [1-9]\d*$",
                       r"^rows: [1-9]\d*, name over what it is true$", r"^errors 0$"]),
    "misc": (False, [r"^blizzard map in combat: blocked nil, zmap shown true, told true$",
                     r"^blizzard map: shown true, toggled nil, zmap shown false$", r"^binding: M -> ZmapToggleButton$", r"^binding off: none$", r"^binding in combat: deferred, then M$",
                     r"^options panel: checks \d+, replace checked true$",
                     r"^options layout: scrolls true, after the grid true, all inside true$", r"^layers panel: open true, .*Maestros de vuelo.*$", r"^unexplored icons row: shown true, Ocultar iconos donde no has estado, off true, on after click true$",
                     r"^row off: alpha 0\.45$",
                     r"^layer off: flights hidden true$", r"^corpse: arrow to corpse true$", r"^alive: arrow cleared true$",
                     r"^corpse known later: at release false; a second after: arrow true, on the map 1, tombstone true$",
                     r"^alive again: arrow cleared true, map clear true, stopped asking true$",
                     r"^quests: 2 pins, turn-in true$", r"^quest click: zmap 101, blizzard nil$",
                     r"^dungeons: \d+ entrances, forever one true, level text .*16.*$",
                     r"^transports: lines [1-9]\d*, docks [1-9]\d*$", r"^levels: Riverglades 25-32$",
                     r"^welcome once: true$", r"^questie: minimap false, plates false, tooltips kept true, said 1, later login keeps your choice true$",
                     r"^questie after 1\.7\.13: minimap false, plates false, tooltips false; low-level quests still true, labels still true$", r"^errors 0$"]),
    "stress": (False, [r"^widgets after one tour \d+, after five \d+, grew false$", r"^errors 0$"]),
    "npcs": (False, [r"^farley: Innkeeper Farley \| Tabernero \| Bosque de Elwynn$", r"^learned: Tabernera Farley$",
                     r"^spanish name: Tabernera Farley", r"^english still: Tabernera Farley",
                     r"^tabernero nearest: Tabernera Farley", r"^grosk searchable: Innkeeper Grosk",
                     r"^go farley: marks [1-9]\d*, view near true$", r"^navigating to: Tabernera Farley$",
                     r"^townsfolk from data: [1-9]\d*, farley tooltip: .*Tabernero.*$", r"^horde only shown: false$",
                     r"^rares in data: [1-9]\d*$", r"^api name: Araña del bosque$", r"^asked in background: true, learned: Nombre de prueba$",
                     r"^not cached, asked again: Respuesta del servidor$",
                     r"^seen: remembered true, sent S\t999001$", r"^seen searchable: Vigía Torvo \| Explorador",
                     r"^far away not remembered: true$",
                     r"^a player's: totem remembered false, companion remembered false, sent 0$",
                     r"^in combat: blocked nil, friend remembered false, enemy remembered true$", r"^from guild: Guardia Kerr", r"^errors 0$"]),
    "rareloot": (False, [r"^data: [1-9]\d* items, of what is no rare on the map 0$", r"^hint: .+ / Clic: botín exclusivo \(2\)$",
                         r"^not loaded: Morgaine the Sly \| Nivel 10  Poco común \| Botín exclusivo \| \.\.\. \(Dagas\) \| \.\.\. \(Pies, Tela\)$",
                         r"^loaded: .+ \| Objeto 1917 \(Dagas\) \| Objeto 6201 \(Pies, Tela\)$", r"^linked: \|Hitem:1917\|h",
                         r"^hangs from its mark: true$",
                         r"^closes: by its mark closed, by the map closed, out of view closed, rares off closed, map closed closed, a dungeon's map closed$",
                         r"^ctrl\+click: window closed, arrow to Morgaine the Sly$", r"^nothing known:  No se conoce botín exclusivo\.; hint false$",
                         r"^seen: Morgaine la Taimada \| .+ \| Objeto 6201", r"^errors 0$"]),
    "extras": (False, [r"^givers: [1-9]\d*, dughan .*", r"^quest text in your language: true$", r"^shift details: hint true, levels true, text true, turn in true, back without true$", r"^shift on your quest: game text true$", r"^unexplored icons: givers 0 \(of [1-9]\d*\), my pin 1, explored: givers [1-9]\d*, city undiscovered false$", r"^completed gone: true$", r"^above level offered: 0$",
                       r"^objectives: wolves [1-9]\d*, turn-in true, tooltip .*(?:Wolves Across the Border|Los lobos cruzan la frontera).*",
                       r"^objective areas: [1-9]\d* areas, outline true, bands true; off: [1-9]\d* dots, outline 0$",
                       r"^no profession: herbs 0, ore 0, offered herbs false, ore false$",
                       r"^herbalism 50: off 0; on: herbs [1-9]\d*, above skill 0, ore 0, offered herbs true, ore false; chosen above: greyed true$",
                       r"^one kind: others shown 0$",
                       r"^with mining: ore true$",
                       r"^quest rules: herbalism quest without it false, with it true; hidden on the map [1-9]\d*, offered false; without a level 0$",
                       r"^quest rules: breadcrumb true, with its quest carried false; standing below false, reached true$",
                       r"^low level at 60: up to 54, the rest from 55; colours 54 0\.6 0\.6 0\.6, 55 0\.2 0\.8 0\.2, 56 1\.0 0\.8 0\.0$",
                       r"^call of water: objective 1436, turn-in 1436, next giver 1436; horde's still 1421$",
                       r"^utilities: mailbox true, anvil true, tooltip .+", r"^guild without zmap: 2, tooltip .*Sin Zmap.*",
                       r"^apart: true$", r"^minimap pins: [1-9]\d*$",
                       r"^minimap standing still: worked out 0, after moving true; givers looked at true$", r"^minimap herbs and ore: 0$",
                       r"^inside deadmines: shown true$",
                       r"^back to the world: true$", r"^dungeonnav: started 1, arrow at 0\.50, 0\.50 on floor 1, turned 1$", r"^dungeonnav elsewhere: floor (\d+), expected \1$", r"^dungeonnav after closing: running false, stops 1$", r"^journal: button true, opened Blackrock Depths/boss, shown 1; wing Scarlet Monastery: Graveyard; your language Hall of Thanes; none nil$", r"^wings: Cementerio, Biblioteca, Arsenal, Catedral; journal on the library Scarlet Monastery: Library/boss$", r"^journal without DungeonJournal: button false$", r"^wing doors: monastery 4, library Monasterio Escarlata: Biblioteca at 85\.2 31\.9, opens floor 2; stratholme gates 2$", r"^deadmines bosses: 8, 1\. Rhahk'Zor, .*Cocinitas, 8\. Edwin VanCleef$", r"^brd: to floor 2, numbered on it true$",
                       r"^hall of thanes: shown true, bosses 4 \(1\. Faldrim Yunquemar\), placed 0, minimap tiles 6 of 6, its shape true$",
                       r"^a dungeon with its own map after it: tiles 12, its shape true, minimap tiles left 0$", r"^outside: dungeon map shown false$", r"^tinted: true$",
                       r"^diag: shown true, lines \d\d, quests line true$", r"^layers fold: folded true, open again true$", r"^folk types: rows 21, food true -> 0, innkeepers kept true, row alpha 0.45$", r"^only mine: classes 1 \(warrior true\), all [2-9]; profession trainers shown without professions true$", r"^food back: true$",
                       r"^all off then one: none true, only profession trainers true, all row alpha 0.45$",
                       r"^layer off then one: alone true; all again: true$", r"^rares: warned 3, sent 1, marks 3, last .*Golpeador.*Lyra.*$", r"^rare death: dead true, Muerto hace 0:00 / Aún no se sabe cuánto tarda en volver; learned 3600; again: Muerto hace 0:00 / Vuelve en unos 1:00:00$", r"^check: Zmap check: \d+ failed of \d+, ok 1\d, failed: ((zone art|quest titles in your language)(, )?)*$", r"^quests to reach and buy: fargodeep offered true, places [1-9]\d*, sellers [1-9]\d*$",
                       r"^both factions: quest found true, alliance by the horde's goes to the alliance's true, horde by the alliance's to the horde's true$", r"^objectives one by one: trappers/smugglers true/true, trappers done false/true, go to 95, trappers still needed false, unmatched true/true$", r"^specialties: enchanting Trade_Engraving, cooking INV_Misc_Food_15, warrior UI-Classes-Circles, weaponsmith INV_Sword_04, food INV_Drink_05, tailoring Trade_Tailoring, cook trainer INV_Misc_Food_15, enchanter Trade_Engraving$", r"^errors 0$"]),
    "gamequests": (False, [r"^rows: Blizzard: marcas de misión \| Blizzard: zonas de misión \| Blizzard: seguir: no \| Zmap: objetivos: zonas \|   Solo lo que falta en Blizzard \| Solo misiones seguidas$",
                           r"^rows without the game's marks: gaps offered false; without the data's: false; with both: true$",
                           r"^its tooltip: Zmap: objetivos / Las criaturas .*Questie.*$",
                           r"^clicks: dots Zmap: objetivos: puntos lit \| off Zmap: objetivos: no grey \| areas Zmap: objetivos: zonas lit$",
                           r"^from 1\.7\.13: areas dots off; kept as it is dots$",
                           r"^at first: marks 33 102, one for 33 true; areas none; data 7 33 102$",
                           r"^levels at 60: 33 is 38 0\.60 0\.60 0\.60, then 63 1\.00 0\.50 0\.25; 102 \(the data's 14\) is 14 0\.60 0\.60 0\.60, unknown \.\.\. 1\.00 0\.82 0\.00; says \[38\] Los lobos cruzan la frontera .*\(Élite\)",
                           r"^a click: details 33, tracked 0, watched nil$",
                           r"^no such frame: areas none, no error true$",
                           r"^areas: faint 33@1429 102@1429, strong none; its row: faint 102@1429, strong 33@1429, others dim true; its mark: strong 33@1429; left: strong none$",
                           r"^over the zone: true, under the marks true$",
                           r"^in an area: strong 33@1429, says \[2\] Los lobos cruzan la frontera / Lobo matado: 3/8; out of it: strong none, gone true$",
                           r"^led to 33: strong 33@1429, golden true; zoomed: drawn again true; details of 102: strong 33@1429 102@1429; back: strong 33@1429$",
                           r"^marks off: marks none, areas still 33 102, data's hand-in true; on again: data's hand-in false$",
                           r"^only what blizzard lacks: 33@1426 7@1429; all: 33@1426 33@1429 7@1429$",
                           r"^only tracked: marks 102, areas 102, data none; the quest led to as well: marks 33 102$",
                           r"^click to track: hint true, tracked 33, watched true, details 33, golden on the map and in the log true/true; again: tracked 0, watched true, details nil, golden false/false$",
                           r"^list full: said true, watched nil, led there 7$",
                           r"^in a fight: tracked 102, watched nil; after it: watched true$",
                           r"^minimap: placed by the game 0, not placed 1, with its pins off 1, none tracked 0$",
                           r"^go there: data shown -> data, only the game's -> the game's; search \d+ -> 1$",
                           r"^only what it lacks: in Elwynn -> the game's, in Dun Morogh -> data there; search fewer true$",
                           r"^the game learns of 7: data 102@1436 33@1426$",
                           r"^areas counted: 2 of 3$",
                           r"^errors 0$"]),
    "nearest": (False, [r"^off: none; on click: none; nearest: A at once, then B; put on the list 0$",
                        r"^in the middle: changed 0 times; a little closer to B: A; clearly: B$",
                        r"^side by side, a few steps to B: A$",
                        r"^in A's area, closer to B's mark: A; out of it: B$",
                        r"^by the data's place: D, marked on the minimap 1$",
                        r"^in a fight, in flight, in an instance, then after it: A->B A->B A->B$",
                        r"^clicked B, standing at A: B; clicked again: A$",
                        r"^clicked A as it led there, then at B: A; clicked again: B$",
                        r"^A from Blizzard's interface: A; let go: B$",
                        r"^your waypoint: none; reached: B$",
                        r"^your waypoint beside its quest, at A: B; reached: A$",
                        r"^only tracked quests, at A: B; all: A$",
                        r"^B just taken, at A: A; B chosen before logging out: A$",
                        r"^at the border in Elwynn: B; zone only: A at once, right beside it A; in Westfall B, in A's area A; in Redridge none$",
                        r"^taken in Redridge: B, then none; chosen: B; let go, back in Elwynn: A$",
                        r"^by the data alone: A, its mark in 1429; in the other zone: A, in 1426$",
                        r"^handed in and B taken at once, at A: A$",
                        r"^turned off: none; after taking over B: none; your own B: B$",
                        r"^put on the list: 1, by the clicks alone$",
                        r"^errors 0$"]),
    "switches": (False, [r"^combinations: 96, shown wrong 0$", r"^switches that change nothing: none$", r"^errors 0$"]),
    "questpanel": (False, [r"^list: shown true; Bosque de Elwynn \| \[\d+\] (?:Wolves Across the Border|Los lobos cruzan la frontera) \| - Lobo matado: 3/8 \| Guerrero \| \[\d+\] El collar de Fargodeep \| - Lista para entregar$",
                           r"^tracked true, mark true; folded: Bosque de Elwynn \| \[\d+\] (?:Wolves Across the Border|Los lobos cruzan la frontera) \| - Lobo matado: 3/8 \| Guerrero$",
                           r"^details of 33: \[\d+\] (?:Wolves Across the Border|Los lobos cruzan la frontera) \| Objetivo de la misión \| - Lobo matado: 3/8 \| Se entrega a: .+ \(Bosque de Elwynn\) \| Description \| Texto de la misión 33 \| Rewards \| You will receive: \| Espada vieja \| 150 cobre; map moved true$",
                           r"^go there: arrow true$", r"^share alone: enabled false, shared nil$", r"^share not shareable: enabled false, shared nil$", r"^menu share not shareable: disabled true$", r"^menu wowhead: ZMAP_COPY_URL https://www\.wowhead\.com/(es/)?forever/quest=33$", r"^share: index 2; abandon: 33 ABANDON_QUEST, asked (?:Wolves Across the Border|Los lobos cruzan la frontera)$",
                           r"^back: details nil$", r"^map click: details 33, blizzard nil$", r"^reopened: shown true; folded: shown false, tab true, after reopening false; tab click: shown true$", r"^not offered: still marked false; after another's turn-in false, after its giver's true; after a level up true$", r"^single quest: other marked false; picked from the list true$",
                           r"^tracked only: 102 [1-9]\d* -> 0, 33 ([1-9]\d*) -> \1, shown 102 false$", r"^tracked it: 102 [1-9]\d*$",
                           r"^binding: L -> ZmapQuestsButton$", r"^L: map true, log true; again: map false$",
                           r"^L given back: nil, M ZmapToggleButton$",
                           r"^size: panel 1\.5, tab 1\.5, width 450(\.0)?$",
                           r"^errors 0$"]),
    "questlog": (False, [r"^title: \|cffff9933Misiones 2/3\|r$",
                         r"^colour of 33: 0\.60 0\.60 0\.60; 102: \[\d+\] El collar de Fargodeep \|cff9fd0ff\(Élite\)\|r$",
                         r"^search collar: Guerrero \| \[\d+\] El collar de Fargodeep .*\|r \| - Lista para entregar$",
                         r"^search none: Ninguna misión coincide$",
                         r"^by level: \[2\] (?:Wolves Across the Border|Los lobos cruzan la frontera) \| - Lobo matado: 3/8 \| \[\d+\] El collar",
                         r"^nearest: \[2\] (?:Wolves Across the Border|Los lobos cruzan la frontera) \|cff999999\d+ m\|r .+ \|cff999999\d+ m\|r", r"^nearest, scrolling: marks looked for 0$",
                         r"^all folded: Bosque de Elwynn \| Guerrero$", r"^all open: Bosque de Elwynn \| \[2\] (?:Wolves|Los lobos)",
                         r"^highlight: 33 bright true, others dim true; after leaving dim 0$",
                         r"^shift-click: \|Hquest:102\|h\[102\]\|h, details nil$",
                         r"^zone menu: tracked true, untracked true$",
                         r"^group: row \[2\] (?:Wolves Across the Border|Los lobos cruzan la frontera) \|cff66ccff\[\+1\]\|r; asked true$",
                         r"^details: .*Se entrega a: .+ \| Tu grupo \| Lyra: 1/2 objetivos \| Description",
                         r"^turn-in click: arrow true; reward tooltip: reward 1 33$",
                         r"^auto: tracked on taking true, untracked when ready true$",
                         r"^left: (TOP|BOTTOM)LEFT x>6 true; width for the route 0$",
                         r"^unit tooltip: (?:Wolves Across the Border|Los lobos cruzan la frontera) /   - Lobo matado: 3/8; plates: needed true, other false$",
                         r"^secret unit: no error true, lines from its guid true; without a guid true, lines 0$", r"^plates off: false$",
                         r"^errors 0$"]),
    "inactive": (False, [r"^groups: .*Invasión de la Plaga \| Núcleo de Magma.*$", r"^at first: on none; attunement false, war effort false$",
                         r"^layer: row alpha 0\.45, unfolded into all and [1-9]\d* more, tooltip Misiones aún no activas / .+$",
                         r"^molten core on: mc; attunement true, war effort false; rows 1\.00 1\.00 0\.45$", r"^off again: none, attunement false$",
                         r"^all: true, war effort true$", r"^none: none, war effort false$",
                         r"^offered: mc, attunement true, said .*Núcleo de Magma\.$", r"^carried: invasion,mc$", r"^errors 0$"]),
    "gatherroute": (False, [r"^route: true, stops [1-9]\d*, each once true, arrow Siguiente nodo \(1/\d+\)$",
                            r"^said: .*Ruta de recolección: \d+ paradas en Bosque de Elwynn, unos [\d:]+ por vuelta$",
                            r"^after the first: Siguiente nodo \(2/\d+\)$", r"^another way: route false$",
                            r"^no profession: false, .*Aquí no hay hierbas ni minerales",
                            r"^route menu: [3-9] entries, first Todo lo que puedo recoger$",
                            r"^one kind: .+, \d+ stops; bar Ruta de recolección: .+ · parada 1/\d+ · ~[\d:]+ por vuelta$",
                            r"^closed: route false, bar false$", r"^errors 0$"]),
    "sailings": (False, [r"^data: without a line 0, wrong 0$", r"^the whole world: dots 0$",
                         r"^alliance: dots [1-9]\d+, other lines 0$", r"^layers off: dots 0$",
                         r"^north of kalimdor: dots true, on another 0; across ashenvale: 0$",
                         r"^from dock to dock: missing 0$", r"^menethil to southshore: round the coast true$",
                         r"^gaps: true, moved 0, of another size 0, at the closest dots true$",
                         r"^no line known: dots true, one in the middle true$",
                         r"^horde: orgrimmar - undercity true, menethil - theramore false$",
                         r"^stormwind to auberdine: boat,walk, round kalimdor true, straight across false$",
                         r"^between docks: there true, back true; menethil to southshore true, and back, the other way round: false$",
                         r"^errors 0$"]),
    "memory": (False, [r"^logged in: (1\d|2[0-4])\.\d MB$", r"^search index: [0-2]\.\d MB$", r"^map closed, walking: \d{1,3} KB in 10 s$",
                       r"^map open, walking: \d{1,3} KB in 10 s$", r"^map open, panning: \d{1,3} KB in 10 s$",
                       r"^map open, zooming: (\d{1,3}|[1-3]\d{3}) KB a minute$", r"^errors 0$"]),
    "battleground": (False, [r"^alterac: shown true, overlays 8, objectives 2, group frame true on 1459, updated true$",
                             r"^alterac bosses listed: 0$", r"^alterac objectives after update: 3$",
                             r"^warsong: overlays 0, objectives 0, flags 1, group frame on 1460$",
                             r"^warsong flags after a pick up: 2$",
                             r"^warsong carriers: Grommash, Lyra$", r"^arathi timers: Establos (1:00|0:59)$",
                             r"^arathi timers later: Establos 0:[23]\d$",
                             r"^deadmines: live nil, group frame shown false, flags shown 0$", r"^errors 0$"]),
    "isle": (False, [r"^position: zone 2521, on the isle true$", r"^zone at the player: 2521$", r"^opened on the isle: true$",
                     r"^quest givers on the isle: [1-9]\d*$", r"^airships: 2, docks on the isle 2$",
                     r"^route to orgrimmar: walk,airship,.*walk$", r"^corpse on the isle: true$", r"^errors 0$"]),
    "route": (False, [r"^goldshire: walk$", r"^ironforge: walk,tram,walk, arrow Ve a Tranvía Subterráneo$",
                      r"^darnassus: .*boat.*, \d+:\d\d$", r"^step after reaching the first: 2, panel rows \d+$",
                      r"^cleared: true$", r"^southshore to auberdine: (walk,)?boat(,walk)?, boat from -1100,-550$", r"^stormwind harbor to auberdine: (walk,)?boat(,walk)?, boat from -8650,1350$", r"^no flights known: (walk,)?tram,walk$",
                      r"^home: (1437|1455)$", r"^hearthstone: hearth(,walk)?; Usa la piedra de hogar: Forjaz$",
                      r"^hearthstone on cooldown: walk,tram,walk$", r"^teleport: teleport(,walk)?; Lanza Teletransporte: Forjaz$",
                      r"^after the teleport: step 2$", r"^errors 0$"]),
    "transports": (False, [r"^saved by 1\.7\.13 as off: boats false, zeppelins false, airships false, tram false, portals false; the old one nil$",
                           r"^Alliance, untouched: true false true; boat 15, zeppelin 0, airship 2, tram 2, portal 2$",
                           r"^Alliance, every combination: wrong 0; all: boat 15, zeppelin 6, airship 4, tram 2, portal 2$",
                           r"^Horde, untouched: false true true; boat 4, zeppelin 6, airship 2, tram 0, portal 0$",
                           r"^Horde, every combination: wrong 0; all: boat 15, zeppelin 6, airship 4, tram 2, portal 2$",
                           r"^airships: A Dalaran - Valanaar Skydocks, H Mulgore - Valanaar Skydocks$",
                           r"^the choice is the character's: account true, character true true true$",
                           r"^each switch: wrong 0$", r"^lines: zeppelins on true, off 0, of others left true$",
                           r"^zeppelins on the map: Grom'gol - Orgrimmar, Orgrimmar - Undercity, Undercity - Grom'gol$",
                           r"^tooltips: zeppelin .* / Zepelín / Horda / .*; boat: other's false$",
                           r"^the way never takes the other faction's: true$",
                           r"^skyborne portal, high order: there true, offered true, without portals false false, turned off false, can take 2; .* / Alianza / Solo cielonatos .*$",
                           r"^skyborne portal, human: there false, offered true, without portals false false, turned off false, can take 1; .* / Solo cielonatos .*$",
                           r"^skyborne portal, orc: there false, offered false, without portals false false, turned off false, can take 0; .* / Solo cielonatos .*$",
                           r"^groups: LAYER_GROUP_MAP LAYER_GROUP_PINS LAYER_GROUP_FLIGHTS LAYER_GROUP_TRANSPORT LAYER_GROUP_SIDES LAYER_GROUP_QUESTS .*, each once true$",
                           r"^flights: flights druidFlights otherFlights; transport: boats zeppelins airships tram portals racePortal; whose: alliance horde neutral$",
                           r"^pins: gamePin pins minimapPins handynotes; dungeons in LAYER_GROUP_MAP$", r"^errors 0$"]),
    "flightmasters": (False, [r"^Alliance WARRIOR: nighthaven's untouched false false, every combination: wrong 0$",
                              r"^Alliance DRUID: nighthaven's untouched true false, every combination: wrong 0$",
                              r"^Horde WARRIOR: nighthaven's untouched false false, every combination: wrong 0$",
                              r"^Horde DRUID: nighthaven's untouched false true, every combination: wrong 0$",
                              r"^own: [^/]* / Solo druidas / Vuela de .* a Aldea Rut'theran.*$", r"^own: [^/]* / Solo druidas / Vuela de .* a Cima del Trueno.*$",
                              r"^theirs: .* / Solo la Horda / Solo druidas / .* a Cima del Trueno.*$", r"^theirs: .* / Solo la Alianza / Solo druidas / .* a Aldea Rut'theran.*$",
                              r"^where it goes: drawn true, planned from false$",
                              r"^orgrimmar's: TaxiNode_Horde, .* / Solo la Horda / Ctrl[^/]*$", r"^planned from orgrimmar: false$",
                              r"^DRUID to darnassus: first flight from Amparo de la Noche.*, nearest 49$",
                              r"^WARRIOR to darnassus: first flight from Claro de la Luna, nearest 49$", r"^errors 0$"]),
    "travel": (False, [r"^human: boats 15, zeppelins 0, airships 2, tram 2, portals 2$",
                       r"^tram: Tranvía Subterráneo / Tranvía / Alianza / Ctrl\+clic: ir hasta allí$", r"^ctrl\+click on it: arrow Tranvía Subterráneo$",
                       r"^steamwheedle port to riverglades: (walk,)?boat,walk$",
                       r"^rut'theran to darnassus: (walk,)?portal,walk; Ve a Portal .*$", r"^darnassus to rut'theran: (walk,)?portal(,walk)?$",
                       r"^dalaran to stormwind, a human: portal false$", r"^dalaran to stormwind, a high order skyborne: (walk,)?portal,walk$",
                       r"^high order skyborne: .* portals 3$", r"^orc: boats 4, zeppelins 6, airships 2, tram 0, portals 0$", r"^errors 0$"]),
    "places": (False, [r"^data: townsfolk twice in a place 0; one listed side by side: spawns (\d+), places (\d+)$",
                       r"^great forge: utilities [1-9]\d*, the same kind twice in a place 0$",
                       r"^elwynn nodes: [1-9]\d*, the same kind twice within 8 yd 0$",
                       r"^elwynn rares: [1-9]\d*, a rare on top of itself 0$", r"^errors 0$"]),
    "entrances": (False, [r"^dungeons of forever: El Salón de los Feudales 13, Ruinas de Lordaeron 15, Excavación: Los Humedales 26, Ciudad de Dalaran 28, La Ciudad Sumergida 35, Bastión Krol'dok 40, Prisión de Alcaz 48, Bastión Faucenegra 55, El Bancal del Creador 60$",
                          r"^in english, for DungeonJournal: Krol'dok Stronghold, Sunken Temple$",
                          r"^raids: hyjal 1, barrow deeps 2, naxxramas 1; raid mark true$",
                          r"^the game's list: excavation site 1, its description Nueva en Forever, others 0$",
                          r"^dire maul: La Masacre: .+, La Masacre: .+, La Masacre: .+$",
                          r"^stratholme: gates 2, the main one where the client has it true$",
                          r"^sunken temple: 1, off the client's place true; uldaman: Uldaman, Uldaman: entrada trasera$",
                          r"^zone levels: 1-12, 40-45, 55-60, 1-10$", r"^hovered true, clicked true$", r"^errors 0$"]),
    "tram": (False, [r"^map position: nil$", r"^halfway: pin shown true, between the doors true$",
                     r"^opened on the ride: both doors in view true; chat 0; below true$", r"^arrow along the line: true$",
                     r"^at the ironforge end: true$", r"^center: true, chat 0$",
                     r"^in an instance: opening chat 0; center false, chat 1$", r"^errors 0$"]),
    "locales": (False, [r"^languages: DE EN ES FR IT KO PT RU TW ZH$", r"^DE: missing none; format mismatch none$", r"^EN: missing none; format mismatch none$", r"^ES: missing none; format mismatch none$", r"^FR: missing none; format mismatch none$", r"^IT: missing none; format mismatch none$", r"^KO: missing none; format mismatch none$", r"^PT: missing none; format mismatch none$", r"^RU: missing none; format mismatch none$", r"^TW: missing none; format mismatch none$", r"^ZH: missing none; format mismatch none$"]),
}


def read(path):
    return Path(path).read_text(encoding="utf-8")


def addon_files(locale):
    """The TOC's files, those for another language's client left out ("file.lua [AllowLoadTextLocale deDE]")."""
    files = []
    for line in read(ROOT / "Zmap.toc").splitlines():
        m = re.match(r"([^#\[]+\.lua)\s*(?:\[AllowLoadTextLocale (\w+)\])?\s*$", line)
        if m and m[2] in (None, locale):
            files.append(m[1].replace("\\", "/"))
    return files


def runtime(locale, out):
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    L.globals().LOCALE = locale
    L.globals().OUT = lambda *a: out.append(" ".join("nil" if v is None else str(v) for v in a))
    L.execute(read(TESTS / "stubs.lua"))
    ns = L.eval("{}")
    load = L.eval("function(src, name, ns) local f, e = loadstring(src, '@' .. name); if not f then error(e) end f('Zmap', ns) end")
    for name in addon_files(locale):
        load(read(ROOT / name), name, ns)
    L.globals().ZNS = ns
    L.globals().FILES = L.table_from(addon_files(locale))
    # (the code's own files: the data's are big and no scenario reads their text)
    L.globals().SOURCES = L.table_from({name: read(ROOT / name) for name in addon_files(locale) if not name.startswith("Data/")})
    L.execute(read(TESTS / "helpers.lua"))
    return L


def run(name, locale):
    out = []
    L = runtime(locale, out)
    try:
        L.execute(read(TESTS / "scenarios" / f"{name}.lua"))
    except Exception as e:  # a Lua error: report it as the scenario's output
        out.append(f"LUA ERROR: {e}")
    errors = list(L.globals().STATE.errors.values())
    if errors:
        out.append("ADDON ERRORS: " + " || ".join(str(e) for e in errors))
    return out


def main():
    names = sys.argv[1:] or list(CHECKS)
    failed = 0
    OUT_DIR.mkdir(exist_ok=True)
    for name in names:
        both, patterns = CHECKS[name]
        for locale in (["esES", "enUS"] if both else ["esES"]):
            out = run(name, locale)
            arts = [line for line in out if line.startswith("ART ")]
            for art in arts:
                _, art_name, dump = art.split(" ", 2)   # "ART <name> <view line, then a line per texture>"
                (OUT_DIR / f"{art_name}.txt").write_text(dump, encoding="utf-8")
            lines = [line for line in out if not line.startswith("ART ")]
            missing = [p for p in patterns if not any(re.search(p, line) for line in lines)]
            bad = [line for line in lines if line.startswith(("LUA ERROR", "ADDON ERRORS"))]
            ok = not missing and not bad
            failed += not ok
            print(f"{'ok  ' if ok else 'FAIL'} {name} ({locale})")
            if not ok:
                for line in lines:
                    print("     |", line)
                for p in missing:
                    print("     missing:", p)
    print("all passed" if not failed else f"{failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
