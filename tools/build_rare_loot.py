"""Generates Data/RareLoot.lua: the items that only rares drop (Modules/RareLoot.lua shows them on a click).

Sources:
  * AllTheThings (github.com/ATTWoWAddon/AllTheThings, MIT): what is worth having from each rare of Forever, listed by
    hand (.contrib/.db/forever).
  * QuestieDB's Forever database (tools/build_npcs.py): who drops each item.

Of what AllTheThings lists for a rare of Data/Npcs.lua, the items that no common creature drops too, as far as QuestieDB
knows; and from QuestieDB, the items that only rares drop: Forever's own, or any for a rare AllTheThings has nothing for.

    python tools/build_rare_loot.py            (AllTheThings: cloned into tools/cache/att, needs git)
    python tools/build_rare_loot.py <folder>   (your own clone of it)

To be run after tools/build_npcs.py adds rares, or when AllTheThings learns more of them."""
import re
import subprocess
import sys
from pathlib import Path

from lupa import lua51

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_data  # noqa: E402
import build_npcs  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
FOREVER_ITEMS = 240000       # item IDs from here on are Forever's own (190000 to here: those of other seasons)
CLASSIC_ITEMS = 190000
WORTH = {1, 2, 4, 9, 15}     # item classes worth showing: bags, weapons, armour, recipes, the rest (mounts, pets, toys)
STRAY = 7                    # a creature this many levels below the rare is a stray in the drop data

# AllTheThings' files are Lua: each runs where every name is an inert object, and leaves its tables behind. Those of
# creatures under n(RARES, ...) are its rares; i(...) under them, their items.
READER = """
    local inert, call = {}, {}
    local function Name(name) return setmetatable({ name = name }, inert) end
    local function Same() return Name("?") end
    inert.__index = function(_, key) return key ~= "args" and Name(key) or nil end
    inert.__newindex = function() end
    inert.__call = function(t, ...) return setmetatable({ name = rawget(t, "name"), args = { ... } }, call) end
    call.__call = Same
    for _, op in ipairs({ "add", "sub", "mul", "div", "mod", "unm", "concat" }) do inert["__" .. op], call["__" .. op] = Same, Same end
    local lua = { ipairs = ipairs, pairs = pairs, type = type, tonumber = tonumber, table = table, unpack = unpack }

    local function Items(node, add)
        if type(node) ~= "table" or getmetatable(node) == inert then return end
        if getmetatable(node) == call then
            if node.name == "i" then add(node.args[1]) elseif node.name ~= "q" then Items(node.args, add) end   -- (q: a quest's)
            return
        end
        for key, value in pairs(node) do
            if key ~= "cost" and key ~= "provider" and key ~= "providers" then Items(value, add) end
        end
    end
    local function Walk(node, rares, add)
        if type(node) ~= "table" or getmetatable(node) == inert then return end
        if getmetatable(node) == call then
            local who = node.args[1]
            if node.name == "n" and getmetatable(who) == inert and rawget(who, "name") == "RARES" then
                rares = true
            elseif node.name == "n" and rares and type(who) == "number" then
                return Items(node.args[2], function(item) if type(item) == "number" then add(who, item) end end)
            end
            node = node.args
        end
        for _, value in pairs(node) do Walk(value, rares, add) end
    end
    return function(source, path, add)
        local fn = assert(loadstring(source, "@" .. path))
        local function Root(...) Walk({ ... }, false, add) end   -- (root(...), maproot(...): what a file is all in)
        setfenv(fn, setmetatable({}, { __index = function(_, key) return key:find("root$") and Root or lua[key] or Name(key) end }))
        fn()
    end
"""


def att_folder():
    if len(sys.argv) > 1:
        return Path(sys.argv[1])
    folder = build_npcs.CACHE / "att"
    if not folder.exists():
        subprocess.run(["git", "clone", "--depth", "1", "--filter=blob:none", "--sparse",
                        "https://github.com/ATTWoWAddon/AllTheThings", str(folder)], check=True)
        subprocess.run(["git", "-C", str(folder), "sparse-checkout", "set", "--no-cone", "/.contrib/.db/forever/", "/LICENSE"], check=True)
    return folder


def for_forever(source):
    """The lines AllTheThings keeps for Forever, of those between its "-- #if ..." and "-- #endif"."""
    out, stack, keep = [], [], True
    for line in source.splitlines():
        m = re.match(r"\s*--\s*#(if|ifn|else|endif)\b\s*(.*)", line)
        if not m:
            out.append(line if keep else "")
            continue
        out.append("")
        word, when = m.groups()
        if word in ("if", "ifn"):
            stack.append(keep)
            classic = re.search(r"\b1\.\d+", when) is not None   # (Forever is later than Classic's patches, before TBC's)
            if "SEASON_OF" in when:
                keep = False
            elif when.startswith("AFTER"):
                keep = keep and (classic or "FOREVER" in when)
            elif when.startswith("BEFORE"):
                keep = keep and not classic
        elif word == "else":
            keep = (not stack or stack[-1]) and not keep
        else:
            keep = stack.pop() if stack else True
    return "\n".join(out)


def att_rares(folder):
    """{npcID: {itemID}} of the rares AllTheThings has for Forever (none listed: an empty set)."""
    read = lua51.LuaRuntime(register_eval=False, register_builtins=False).execute(READER)
    rares = {}
    db = folder / ".contrib" / ".db" / "forever"
    for path in sorted(db.rglob("*.lua")):
        if not {".config", ".nyi"} & set(path.relative_to(db).parts):   # (its settings; what is not in the game)
            read(for_forever(path.read_text(encoding="utf-8-sig")), path.name, lambda npc, item: rares.setdefault(npc, set()).add(item))
    return rares


def npcs():
    """{npcID: (English name, highest level, rare)}, from Data/Npcs.lua"""
    text = (ROOT / "Data" / "Npcs.lua").read_text(encoding="utf-8")
    row = r'^\s*\[(\d+)\] = \{ "((?:[^"\\]|\\.)*)", "(?:[^"\\]|\\.)*", \d+, "\w*", "(?:(?:\d+-)?(\d+))?", (\d+),'
    return {int(i): (name, int(level or 0), int(rank) & 1 == 1) for i, name, level, rank in re.findall(row, text, re.M)}


def main():
    folder = att_folder()
    known, listed, items = npcs(), att_rares(folder), build_npcs.entities("Item")
    in_client = {int(r["ID"]): int(r["ClassID"]) for r in build_data.table("Item")}
    quality = {int(r["ID"]): int(r["OverallQualityID"]) for r in build_data.table("ItemSearchName")}
    rares = {npc for npc, (_, _, rare) in known.items() if rare}

    def droppers(item):
        return [n for n in build_npcs.as_list(items.get(item, {}).get(2)) if isinstance(n, int)]

    def common(item, rare=None):
        """Does a creature that is no rare drop it? (far below that rare's level: a stray)"""
        level = known[rare][1] if rare else 0
        return any(n not in rares and n not in listed and not (level and 0 < known.get(n, ("", 0))[1] < level - STRAY)
                   for n in droppers(item))

    loot = {npc: {i for i in listed.get(npc, ()) if i in in_client and not common(i, npc)} for npc in rares}
    nothing = {npc for npc in rares if not loot[npc]}
    for item in items:
        if in_client.get(item) in WORTH and not common(item):
            by = droppers(item)
            for npc in by:
                if npc in rares and (item >= FOREVER_ITEMS or npc in nothing and by == [npc] and item < CLASSIC_ITEMS):
                    loot[npc].add(item)

    commit = subprocess.run(["git", "-C", str(folder), "log", "-1", "--format=%h, %cs"], capture_output=True, text=True).stdout.strip()
    notice = (folder / "LICENSE").read_text(encoding="utf-8").strip().splitlines()
    lines = ["-- Generated by tools/build_rare_loot.py from AllTheThings (github.com/ATTWoWAddon/AllTheThings: " + commit + ")",
             f"-- and QuestieDB's Forever database (Questie {build_npcs.questie_release()['tag_name']}, GPL-3.0). Regenerate rather than edit.",
             "--", "-- AllTheThings is under this license:", "--", *(f"--   {line}".rstrip() for line in notice), "",
             "local _, ns = ...", "",
             "-- what only the rares drop, the best first: [npcID] = { itemID, ... }", "ns.RARE_LOOT = {"]
    count = 0
    for npc in sorted(npc for npc in rares if loot[npc]):
        names, best = set(), []
        for item in sorted(loot[npc], key=lambda i: (-quality.get(i, 2), i)):
            name = items.get(item, {}).get(1) or item
            if name not in names:   # (one of two with the same name: a quest's item for each side)
                names.add(name)
                best.append(item)
        count += len(best)
        lines.append(f"    [{npc}] = {{ {', '.join(map(str, best))} }},   -- {known[npc][0]}")
    lines.append("}")
    (ROOT / "Data" / "RareLoot.lua").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{sum(1 for npc in rares if loot[npc])} of {len(rares)} rares, {count} items")


if __name__ == "__main__":
    sys.exit(main())
