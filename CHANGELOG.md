# Zmap

## 1.7.17 — Hardcore mode

- **Hardcore mode**: on a Hardcore realm, Zmap shows what can kill you at your level. On the map (layer "Dangers"): elites up to 3 levels below you or above (golden skull), enemies 5 levels or more above you (red skull) and 3 or 4 above (red dot), with their level and why on hover. A warning and a sound when you get within 60 yards of an elite or of an enemy 5 levels above you (not in combat, not on a flight, at most one every 30 seconds, and the same enemy not twice in 5 minutes). The same dangers as dots on the minimap. Each with its own switch, in a new "Hardcore" group of the layers panel.
- Off a Hardcore realm nothing of it is shown, offered or looked for.
- A new character is asked once, in a window, how it wants it: **Hardcore** (on every realm), **Normal** (off) or **Automatic** (only on Hardcore realms, recommended). `/zmap hardcore ask` opens that window again; `/zmap hardcore on | off | auto` sets it directly.

## 1.7.16 — Guards' directions

- **Guards' directions**: the place a guard shows you is on Zmap too, with its name, in the layer of Blizzard's map pin. A click sends Zmap's arrow there; right-click to keep a Zmap pin there instead.

## 1.7.15 — Zmap's own menus, fixes

Contributed by DomDashSix (boktai1000 on GitHub). Thank you!

- Fixed: after one of Zmap's right-click menus, target markers and Set Focus in a unit's menu could be blocked ("Zmap forbidden from using SetRaidTarget()"). Zmap's menus are its own now: Escape, a click elsewhere or closing the map closes them, and the mouse wheel scrolls a long list.
- Fixed: the minimap quest marks could cause an error when the minimap rotates.
- Fixed: "Only my class and professions" missed some of your professions.
- Quest links in the chat use the game's current chat function, and a quest that needs a spell counts only spells you know.
- The code is split into short files with one job each; nothing else changes in game.
- Data from Questie bundle v12.23.0+v1.1.18.

## 1.7.14 — Forever's new places, Blizzard's quests and map pin, the layers split up

Most of this release was contributed by DomDashSix (boktai1000 on GitHub). Thank you!

- **Entrances of Forever's dungeons and raids**, Naxxramas, Uldaman's back entrance and a door for each wing of Dire Maul. The Sunken Temple and Stratholme's gates are where they belong. Zephras Isle, Riverglades, Shen'dralas and Mount Hyjal show their levels.
- **The boat between Tanaris and Riverglades**, the Deeprun Tram's doors and the portals to Darnassus and (High Order Skyborne) Stormwind are on the map and in the route planner. Ctrl+click on one goes there.
- **Boats, zeppelins and airships** have the red dotted lines of the game's loading screens, from dock to dock and round the coasts, not over the land. The route planner's line goes the same way.
- **The layers are split up**: flights, transport and whose transport are groups of their own, and druid flights and the Skyborne portal have their own switches.
- **Transmogrifiers** are a type of townsfolk with their own icon, and the search finds them.
- **Click a rare** to see its exclusive loot, with the game's tooltips. Shift+click links an item, Ctrl+click tries it on.
- **Quests that are not active yet** (Ahn'Qiraj war effort, Scourge Invasion, Attunement to the Core...) are off the map until they open. The new layer "Quests not active yet" shows them, group by group.
- **Blizzard's quest locations** (new layer, off by default): quests the game places itself show its mark and its shaded area instead of the data's marks. A click on a quest's mark tracks it, on the minimap too.
- **Blizzard's map pin** has its own layer next to Zmap's pins: put, move, track and delete it on Zmap, and Zmap's arrow gives it back when it is done.
- The search answers about ten times faster, and Zmap loads only the quest texts in your language.
- Low-level quests and level colours follow the game's own range (5 levels at level 60, not 8).
- Fixed: with Questie installed, Zmap's own quest marks on the minimap, on nameplates and in tooltips never turned off, so quests showed twice.
- Fixed: the "Blizzard map" button in combat closed Zmap and opened nothing. The game does not let addons open its map in combat: the button now says so and leaves Zmap open.
- Fixed: the daily data update stopped with Questie 12.19 and later, and it could take the classic beta's 1.60 builds for Forever's.
- Data from Forever build 1.60.1.71619 and Questie bundle v12.22.0+v1.1.16.

## 1.7.13 — You inside dungeons, Forever's boats, OpenMap guildmates, highlighted unexplored areas

- **Your arrow inside dungeons** with **Dungeon Maps Navigation (DungeonNav)** installed: the dungeon's map shows where DungeonNav works out you are, and goes to the floor that holds you (a floor you pick stays for a while). Without DungeonNav nothing changes; its own option to locate you is followed.
- **Forever's boats**: the Menethil Harbor boat sails one way round Menethil Harbor, Southshore and Auberdine, and Southshore now has its dock on the map. The new Stormwind Harbor boat to Auberdine is on the map too, and the route planner uses both.
- **OpenMap users in your guild** are on your map, and they see you on theirs (only with "Share my position with my guild" on, never in instances or combat).
- **Unexplored areas: highlighted**: a fourth choice draws each area you still have to discover in amber, in its own shape, to find what is left for exploration and Legacy points.
- **Wowhead link** in the quest log's right-click menu: the quest's WoW Forever page on Wowhead, in a box to copy.
- Fixed: after using the "Blizzard map" button, clicking a quest in Blizzard's quest list during combat was blocked ("Zmap blocked from using Button:SetPassThroughButtons()").
- The minimap's quest marks cost much less: they are only drawn again when you move, turn or zoom, and only your continent's are looked at.
- Data from Forever build 1.60.1.71619 and Questie bundle v12.18.0+v1.1.10.

## 1.7.12 — Search quests to pick up

- **The search finds the quests you can pick up** (those the map marks with a "!": for your level, race and class, not done yet), as "Quest to pick up · <who gives it>". Choosing one takes the map to the nearest place it is given, marks it and points the arrow there. The quests in your log are found as before, at their nearest objective.
- Quests are found by their title in your language and in English.
- Quest titles are in your game's language before you have picked the quest up (from Questie's translations), on the map, in the search and in the quest log.

## 1.7.11 — Dungeon wings and DungeonJournal

- **A mark for each wing's door**: Scarlet Monastery's Graveyard, Library, Armory and Cathedral each have their own mark at their door in the Grand Vestibule, and Stratholme its main gate and its service gate. A click opens the dungeon's map on that wing. The game only gives one entrance for the whole dungeon, so the Monastery's doors were measured in game.
- **DungeonJournal**: with the DungeonJournal addon installed, a "Journal" button on a dungeon's map, and Shift+click on a dungeon's mark, open DungeonJournal on that dungeon (on the wing shown, where it has wings), with its bosses, loot and quests. Zmap uses DungeonJournal's own functions and includes nothing of it.
- A dungeon's tooltip lists its maps (wings or floors).

## 1.7.10 — Smoother quest log, zoom per zone

- **The map opens at the zoom you like in each zone**: the zoom you leave in a zone is remembered, so after zooming in once in the Barrens the map opens there at that zoom instead of fitting the whole zone (too far out to read the roads). Zones you have not adjusted still open showing the whole zone.
- **Scrolling the quest log is smooth**: scrolling no longer rebuilds the whole list, and with "Nearest" each quest's distance is only worked out again once you have moved, not on every scroll step (it caused a hitch).

## 1.7.9 — Fishing pools and HandyNotes

- **Fishing pools** layer (shown when you have Fishing). The game's data only knows a few pools, so Zmap learns them as you fish: each pool you fish from is saved where your line landed (about 16 yards ahead of you) and shared with your guild's Zmap users, like herbs and ore. Pools from Questie's data are shown too. Fishing in open water is not a pool.
- **HandyNotes**: with HandyNotes installed, the nodes of all your HandyNotes plugins (treasures, rares, notes...) show on Zmap's map with their own icons, tooltips and clicks, following which plugins you have enabled in HandyNotes. A "HandyNotes" layer turns them on or off.
- Fixed: Fishing and Cooking were never seen as your professions (the game lists them after an empty slot).
- Fixed: with the herbs or ore layer on, the nodes you and your guild found could be left out when the data's filled the map; they are drawn first now.
- Data from Forever build 1.60.1.70959 and Questie bundle v12.11.1+v1.1.3.

## 1.7.8 — Quest details with Shift

- **Hold Shift over a quest mark** on the map (a "!", an objective or a turn-in) to see each quest's details, as Questie shows them: its level, required level and ID, what it asks you to do, and who to turn it in to. Press or let go of Shift with the cursor already on it and the tooltip changes at once.
- The text is in your game's language: the game's own for the quests in your log, and Questie's translations for the rest (German, Spanish, French, Korean, Portuguese, Russian and Chinese; English where Questie has no translation).
- Data from Questie bundle v12.11.0+v1.1.3.

## 1.7.7 — Capital cities

- **Capital cities follow "Unexplored areas" and "Hide icons where you have not been"** in the game too. In Forever a city's map hangs from the continent and has no exploration of its own, so Zmap now reads its spot on its zone's map: Stormwind on Elwynn's, Orgrimmar on Durotar's, Ironforge on Dun Morogh's, Thunder Bluff on Mulgore's, Undercity on Tirisfal's, Darnassus on Teldrassil's. Everything inside the city follows it, so its mailboxes, trainers and other icons are hidden with it.
- Before, a city you had never been to could still show, and icons near a city's edge followed whatever zone lay under them (a mailbox in Orgrimmar went by Azshara).
- Data from Questie bundle v12.10.0+v1.1.2.

## 1.7.6 — Unexplored means unexplored

- **A zone you have never been to is hidden whole** with "Unexplored areas: hide them" (dimmed with "dimmed"): its parchment and mountains too, not only the explored pieces drawn on them. Zones you have explored in part keep their base.
- **The terrain up close follows exactly what you have explored**: Zmap now asks the game whether each spot is explored, by the real shape of the areas. Before, an explored area's rectangle (much bigger than its land) let the terrain show over unexplored land round it, and parts of a zone where the game names no zone were never hidden. With "hide them" the terrain is not shown where you have not been; with "dimmed" it is dimmed. A tile that touches explored land stays.
- **Quests of both factions send you to your side**: the turn-in, the givers and "Go" use the NPCs friendly to you. Before, Zmap took the nearest of either faction, so an Alliance player near a Horde camp was sent there.
- `/zmap diag` says what Zmap knows of the spot under the cursor (zone and exploration), for bug reports.

## 1.7.5 — Questie, cities and terrain

- **With Questie**: Questie already shows quests on the minimap, over the nameplates and in tooltips, so the first time Zmap sees it installed it turns its own off (each one you never set yourself) and says so in chat. They can be turned back on in Options > Quest log, where "Quests on the minimap" is new.
- **Capital cities follow "Unexplored areas"** too: Stormwind, Ironforge and the others are dimmed or hidden until you have explored their place on the zone map. Before, they always showed whole.
- **The terrain up close follows "Unexplored areas"**: dimmed or hidden in the parts you have not discovered.
- **Zmap's own round icon** in the addon list and the addon menu, instead of a square game icon with dark corners. The coin of "buy it here" on the map lost its frame too.

## 1.7.4 — Flight times

- **The flight timer counts the route the game really flies**, with its stops. Before, Zmap worked out the quickest route it knew, and the game often flies another one, so the time left could be far off (a flight through Theramore shown minutes too short). A trip you have flown before still uses the time it took.
- The flight speed Zmap learns now comes from the route really flown.

## 1.7.3 — Places you have not been

- **Zones you have never been to now look unexplored**: dimmed or hidden, as "Unexplored areas" is set. The game gives no exploration data at all for such a zone, and Zmap took that as everything explored, so those zones showed whole.
- **New option: "Hide icons where you have not been"** (in the Layers panel, under "Unexplored areas", and in Options; off by default). Quest givers, townsfolk, flight masters, dungeons, transports, rares, herbs and ore are left off the parts of a zone you have not discovered yet; in a zone where you have explored nothing, off the whole zone. Your own pins, your quests' objectives, your group and guild, your corpse and search results always stay.

## 1.7.2 — Quests with several places

- **Finished objectives leave the map**: in a quest with two or more objectives (kill these here, those there, collect that), the places of the ones you have finished are no longer shown, nor their areas or the marks over those mobs, and "Go" leads to an objective you still have to do. Before, all of them stayed until the quest was done, and "Go" could send you back to a place you had finished. A mob or object that another unfinished objective still needs stays.

## 1.7.1 — Sharing quests only when you can

- **Share in the quest log** (the details button and the right-click menu) now follows the game's own rule: it is only available when you are in a group, the quest can be shared and it is not disabled for this session. Before, Zmap offered to share quests the game does not let you share, and the right-click menu offered it always. When it cannot be shared it shows greyed out, as in Blizzard's quest log.

## 1.7.0 — Share a pin with anyone

- **Share by whisper**: right-click a pin → Share → By whisper. The menu lists, newest first, your target and the people you whispered or who whispered you lately, Battle.net friends included (even those who play invisible), then your friends online who are playing this same version of WoW, and "Other name..." to type one. They get the game's own map link, the same one its "share location" sends, and anyone can click it with or without Zmap. Players with Zmap also get the pin with its name and note on their map (not over Battle.net).
- **Sharing with your group or guild now says the map link in that chat**, so everyone sees it and can click it, not only Zmap users. Only the link is said, as the game does; the pin's name and note still reach Zmap users on their map.

## 1.6.3 — Fix for the "addons causing problems" warning

- **Quest lines on NPC tooltips no longer cause Lua errors.** In some places the game hands the tooltip's unit to addons as a secret value, which the unit functions refuse. Zmap raised an error every time you hovered such a unit, and after enough of them the game warned that your addons were causing problems. The NPC is now read from the tooltip's own data, so the quest lines still show and nothing fails.

## 1.6.2 — Only the quests you can really take

- **Quest givers check what Questie checks**: a "!" is no longer shown for a quest whose follow-up you already did or carry, a breadcrumb to a quest you already did or carry, a quest that needs a reputation you don't have, one that only appears while another quest is in your log, or one Questie itself hides on the map.
- **Profession quests** are now shown when you have that profession at the skill they ask for (before, they were never shown), and quests that need a spell when you know it.
- **Quests with no required level** in the data no longer show up at every level: their own level is used, as Questie does.
- **Givers that don't offer a quest**: when you talk to an NPC and it doesn't offer a quest the data says it gives, that "!" stays off until you level up or turn in a quest related to that NPC. Before, any turn-in brought it back. NPCs that open their only quest straight away count too.
- Data from Questie bundle v12.9.0+v1.1.1.

## 1.6.1 — Call of Water for the Alliance

- **Call of Water (Alliance shamans)**: the steps at the Forgotten Shrine now point to Stendel's Pond in Westfall. Before, the map and "Go" sent you to the Horde's spot in Silverpine Forest, because Forever reuses Classic's water spirits there. The Horde's version still points to Silverpine.

## 1.6.0 — Your quests on the NPCs

- **Your quests on the NPCs themselves**: hovering an NPC says which quest of your log it is for, with what is left of it, and which quests it gives or takes. A mark over the nameplates of the NPCs your quests need (to kill, or for what they drop), and of those who take a quest you finished. Both can be turned off in the options (Quest log). In some places the game hides who a unit is during combat; there they show nothing.
- **NPC names in your language from the start**: names now come from Blizzard's API in every language (631 NPCs so far: the API is still filling in), so the search finds them in your language before you have seen them. The others are still learned in game as before.

- Data from Forever build 1.60.1.70938 and Questie bundle v12.8.0+v1.0.16.

## 1.5.0 — A fuller quest log

- **How hard each quest is**: titles take the level's colour, as on the map (grey too low, green, yellow, orange, red), with their tags in the game's words (elite, group, dungeon…).
- **How full your log is**: "Quests 18/25" on top, orange when it is nearly full and red when it is full.
- **Search**: a box on top keeps only the quests whose name or objectives match (folded zones open for it).
- **Order**: by zone, by level, or nearest first (with how far each one is).
- **Fold or unfold every zone** at once, and a right-click on a zone tracks or untracks all its quests.
- **Hovering a quest** makes its marks and areas stand out on the map; the others fade.
- **Shift-click** a quest to link it in the chat (also in its right-click menu).
- **Who takes it**: the details say who you turn the quest in to and where; a click puts the arrow there ("Go to turn it in" in the right-click menu too).
- **Reward tooltips**: hovering a reward shows the item's tooltip, compared with what you wear.
- **Your group's quests**: with Zmap, your party or raid share their quests. The list shows how many of them have each one ([+2]), and the details show how far each one is or whether it is ready to turn in.
- **Tracking by itself** (options, off by default): track the quests you take, and stop tracking the ones ready to turn in.
- **Side and background** (options): the log on the map's right or left side (beside the layers panel), and how see-through its background is.

## 1.4.7 — Quest log size

- **Quest log size** (Options, under the icon size): makes Zmap's quest log bigger or smaller, from 80% to 200%. Its text, icons and buttons grow together, which makes it easier to read on big screens such as 4K.
- Data from Forever build 1.60.1.70888 and Questie bundle v12.6.5+v1.0.13.

## 1.4.6 — Only the tracked quests, and L opens Zmap's quest log

- **Only tracked quests** (a new layer, under Quests): turned on, the map and the minimap mark only the quests you track — their objectives, objective areas and where to hand them in — so a zone full of quests is no longer full of marks. The quest givers ("!") keep their own layer.
- **L opens Zmap's quest log**: the quest log's key opens Zmap with its quest log shown (even when you had folded it away); pressed again, it closes. An option gives L back to Blizzard's map, and the key bindings (AddOns) have a key of its own for it.

## 1.4.5 — Forever's new dungeons on the map

- **Forever's new dungeons have their map**: the Hall of Thanes, the Ruins of Lordaeron, the City of Dalaran and the Excavation Site in the Wetlands have no map in any game, so inside them the map stayed on the world. Now it opens on the dungeon, drawn from the game's own minimap of it and cut to the dungeon itself (its own areas, not the land around it), with its bosses beside it. Zul'Gurub too.
- Inside a dungeon there is still no arrow for you on these: the game tells addons nowhere where you are in an instance.

## 1.4.4 — On the Deeprun Tram

- **The Deeprun Tram has you on the map**: the tram is a world of its own with no map, so the game gives no place on any map there, and Zmap said so in the chat each time the map opened. Now it puts you on the line between its Stormwind and Ironforge doors, as far along it as you are, your arrow turned the way you face and the tram's name below. The map opens on the whole ride, and Center works there too.
- **Nothing in the chat when the map opens where the game gives no position** (in an instance...): the map's bottom bar says it. Only Center, when you ask for it, says why in the chat.

## 1.4.3 — You are no longer your own guildmate

- **Your own dot is gone from the map**: what Zmap sends your guild comes back to you, and on WoW Forever a name carries its surname where the realm used to go ("Name-Surname"), so Zmap did not know it was you and drew you as one more guildmate. It compares the whole name now: someone with your first name and another surname still shows. The guild roster leaves you out the same way.

## 1.4.2 — One icon for each thing, your corpse found, fixes from the game

- **One icon for one thing in one place**: the data lists some vendors, trainers, quest givers and rares at many points side by side (a patrol, the same spot seen again), a smithy's anvils one by one, and some mailboxes and herbs under both their old and their Forever IDs, so they were drawn again and again on top of each other. Each is drawn once for a place now (40 yards; a herb or vein of the same kind, 8). A rare's icons that would still overlap at the zoom you look at become one, and part again as you zoom in.
- **Your corpse is marked**: Zmap asked for it only the moment you released, before the game knows where it is, so it was often never marked. It now asks every second while you are dead or a ghost, and marks it with the game's own tombstone.
- **The minimap leaves herbs and ore to the game**: Zmap drew every place one can grow, most of them empty at any time. The game's own tracking (Find Herbs, Find Minerals) shows the ones there to gather now. The map still shows every place.
- **The search** shows a result's name and, under it, what it is and where, each on its own line (long ones ran into each other).
- **The options scroll** inside the game's settings window (the last ones were outside it), and what comes after the layers' grid moves down with it.
- Data from the client's build 1.60.1.70755 (Questie bundle v12.4.0).

## 1.4.1 — The quest log on the map, new buttons, a smooth arrow, quests reviewed

- **The quest log is part of the map**: a panel down its right side from the moment it opens, in the layers panel's style, folding away to a tab. Its zones' + / - fold their quests (they did nothing).
- **New buttons**: Zmap's own, dark with a thin gold edge, brighter under the mouse (the top bar, the quest log, dungeon and cave floors).
- **Go there always finds the quest**: when Zmap has no mark of it, the game's own mark of it, or who takes it in the data. A finished quest's hand-in is marked unless the game marks that very hand-in.
- **Your arrow glides**: it follows you and turns every frame (it jumped ten times a second), the view with it.
- **The quests reviewed**: those Questie itself never shows on Forever (2,394 on its list: duplicates, not in the game...) and those Forever's client no longer has are left out (356 that Zmap marked). **Repeatable quests** (lost items such as the saptas, reputation turn-ins) only with their new layer on (off).
- **Quests you cannot take are no longer marked** once you talk to their giver: what it really offers is learned (until you level up or hand in a quest). On the minimap too.
- Less garbage from the game's own lists: an NPC's tooltip is read once, Blizzard's quest marks are asked for only for the zones in view, and the cursor's zone only when it moves.

## 1.4.0 — Battlegrounds, quest log, routes and less memory

- **Battleground maps**: Alterac Valley, Warsong Gulch, Arathi Basin and Forever's new Darkspear Islands. Open the map inside one and it shows it (Forever's own pictures, Alterac Valley's drawn whole), with **your group** (drawn by the game's own frame, as Blizzard's map does: class colours, your arrow), **the objectives** (bases, towers, graveyards, mines, in their owner's colours, with their names on hover) and **the flags** where they are or who carries them. Right-click to go back to the world.
- **Capture countdowns** in Arathi Basin and Alterac Valley: an assaulted base, tower or graveyard counts down under its icon, in the colour of who assaults it (Zmap follows them with the map closed too). And **who carries each flag** in Warsong Gulch, under it.
- **The search opens any map**: a battleground's, and a dungeon's (over its entrance).
- **How to get there** also takes your **hearthstone** (or Astral Recall; waiting for it if it is on cooldown), the **teleports** you can cast (mages, druids) and the **Deeprun Tram**.
- **Quest objectives as areas**: a quest's mobs and objects drawn as the area round each group of them, in the quest's colour, with one mark in the middle (an option, on; off, a dot for each spawn as before).
- **Your quest log, on the map** (the top bar's Quests button), as Blizzard's map has it: the quests under their zone (headers fold), each with its icon, its colour on Zmap's map, a box to track it and what is left of it. A click shows its **details** (what it is about, what it asks, its rewards) with Back, Go there (the arrow), Track, Share and Abandon. **A click on a quest on the map opens it there too, not in Blizzard's map** (Ctrl+click: the arrow).
- **Herbs and ore: you choose what the map shows.** In the layers panel each unfolds into its kinds (the skill each needs); by default those you can gather. Off until you turn them on.
- **Gathering route** (right-click the map): a loop round the zone's herbs and ore, of everything you can gather or of one kind (the most there first), drawn on the map, the arrow from stop to stop, and a bar at the top with where you are in it and a button to stop it.
- **Rares**: their deaths are kept (and shared with your guild); Zmap learns how long each takes to come back and its tooltip says when it is back. Dead ones are greyed on the map.
- **TomTom's API** while TomTom is not installed: Questie's and guides' waypoints become Zmap's pins and arrow.
- **Translations** use the game's own words where they name the same thing (minimap tracking, legend...).
- **Less memory**: the layers that show what is in view no longer rebuild on every move (walking with the map open made 25 times more garbage), the townsfolk layer only builds what is in view, and the search keeps a third of the memory and only once used; zooming makes a fifteenth of the garbage it did (the herbs and townsfolk layers no longer make a table for everything in view). `/zmap check` shows memory after a collection too.
- Data from the client's build 1.60.1.70450 (names fixed in some languages, three capitals' new art).

## 1.3.0 — Zephras Isle

- **Zephras Isle**, the Windshaper Skyborne's starting zone (an instance of its own, in no map of Azeroth), is on the map in the northern sea between the continents: your position on it, its quests, NPCs, gathering and exploration, like any zone. It shows from the world's zoom on.
- **The airships to Zephras Isle** (from Dalaran in the Alterac Mountains and from Mulgore) on the map with the boats and zeppelins, and in the way to get there.
- **Map links in chat** open Zmap on that point with a pin there (instead of Blizzard's map), while Zmap takes M's place.

## 1.2.0 — Caves and mines

- **Caves, mines and ways into dungeons** (Fargodeep Mine, Skull Rock, Blackrock Mountain, Wailing Caverns, Maraudon...) on the map at their real place: zoom right in on one and its own map surfaces, the land above dimmed; zoom back out and it sinks. Open the map inside one and it shows it. A layer to turn them off.
- **Floors**: caves with more than one (Fargodeep Mine's lower mines, Blackrock Mountain's Spire and Depths, Maraudon, the Caverns of Time, Tiragarde Keep, Ban'ethil Barrow Den) get a button for each floor at the bottom of the map.
- Zoom goes twice as far in (a small cave can fill the window).

## 1.1.0 — How to get there, rare warnings and ten languages

### 🧭 How to get there
- Right-click the map > **How to get here**: the quickest way from where you are, on foot, by the flights you know and by your faction's boats and zeppelins. Drawn leg by leg, listed with times, and the arrow leads you through each leg.
- Only the flights your character knows are used: Zmap learns them each time you open a flight master's map (the game does not say which ones you have not discovered).
- **At a flight master**: where to fly for your destination (or the nearest quest to turn in), with a button to take that flight — or "quicker by land".

### ⚠️ Rares
- A rare on a nameplate, under the mouse or targeted: an on-screen warning and a sound, a mark on the map for 15 minutes, and word to your guild's Zmap users.

### ❗ Quests
- Quests done by **reaching a place** (explore, escort) mark that place — and are offered again (they were hidden by mistake).
- Items a quest asks for that are **bought**: their sellers are marked.
- Holiday quests are left out outside their holiday.

### 👥 Townsfolk
- **Only my class and professions** (on by default): class trainers of your class only, profession trainers of your professions (all of them while you have fewer than two).

### 🌍 Ten languages
- English, Spanish, German, French, Portuguese, Italian, Russian, Korean and Chinese (simplified and traditional). Zone, dungeon, boss and flight names come from the game in each language.

### ⚙️ And more
- `/zmap check`: every feature tried in game, OK or FAIL each, ready to copy.
- Uses about half the memory (herbs and ore are worked out per zone, only for your professions).

## 1.0.0 — First release

### 🗺️ One seamless world map
- Replaces the game map (M): every zone stitched into a single map, from the whole world down to the minimap's own terrain up close, and each capital's city map.
- Unexplored areas shown, dimmed or hidden; zone names and level ranges coloured against your level.
- Dungeon and raid maps, floor by floor, with every boss in order (numbered on the map where its place is known): inside an instance, or with a click on its entrance. Right-click to go back.

### 📍 Getting around
- Pins with name, note and colour; share them with your group, your guild or as a chat link. `/zway x y name` (and `/way` without TomTom).
- An on-screen arrow to the destination, with distance and time; to your corpse when you die.
- Flight masters of your faction, routes and times from the nearest one, and a flight timer that learns real flight times.
- Boats and zeppelins with their routes.
- Pins on the minimap: the destination (at its edge when far), your pins, quests and nearby herbs and ore.

### ❗ Quests, Questie-style
- Exclamation marks where the quests you can take are (your level, race, class and the quests you have done).
- For the quests in your log: their objectives (a colour per quest) and, once done, where to turn them in.

### 👥 People
- **Townsfolk** of your faction with an icon for what they sell or teach, by type: innkeepers, bankers, auctioneers, class and profession trainers, weapons, armour, food, supplies, mailboxes, anvils and forges... each type on or off in the layers panel.
- **Rares** from the data.
- Your **group** on the map, and your **guild**: exact positions for Zmap users, the zone for the rest.
- **NPC search** by name, title or service ("innkeeper"), nearest first; the map goes there and marks every place it stands. ~8,400 NPCs; names are learned in your game language.

### 🌿 Gathering
- Herbs and ore from the data (~25,000 nodes) for your Herbalism and Mining, greyed when above your skill; only shown if you have the profession.
- The nodes you gather are remembered and shared with your guild's Zmap users.

### ⚙️ And more
- A layers panel down the map's side, grouped, one click per layer; folds away to a tab.
- Search box for zones, subzones, flight masters, dungeons, NPCs, pins and herbs.
- English and Spanish. `/zmap diag` gives a report to copy when something looks wrong.
