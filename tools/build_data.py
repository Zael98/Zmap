"""Generates Zmap's data from the WoW Forever client's own tables (wago.tools exports of its DB2 files) and
the masks that stitch the zone maps into one map. Run it again when Forever patches its maps:

    python tools/build_data.py [--build 1.60.1.70374]

Writes Data/Maps.lua, Data/Flights.lua, Data/Minimap.lua and Media/Masks/*.tga. Downloads (tables, the
exploration overlays the masks are cut from, the continents' WDT files) are cached in tools/cache.

How the stitching works (Art.lua draws it): every zone map is the zone's painted art plus "overlays", the
pieces you reveal by exploring. The base art carries a parchment frame and the neighbours' names, so it
is drawn through two masks cut from the union of the zone's overlays: a wide soft "halo" (its mountains
and coasts, under every other zone's own land) and a tighter "core" (its land). The overlays go on top.
"""
import argparse
import csv
import io
import math
import re
import struct
import sys
import threading
import time
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
CACHE = Path(__file__).resolve().parent / "cache"
BUILD = "1.60.1.71309"
LOCALES = ["enUS", "esES", "esMX", "deDE", "frFR", "ptBR", "itIT", "ruRU", "koKR", "zhCN", "zhTW"]
WORLD = 947
CONTINENT_MAPS = {0: 1415, 1: 1414}       # instance map -> its continent uiMap
# instances that are a zone on their own, not on the continents nor in Azeroth's map art (Zephras Isle: the
# Windshaper Skyborne's start, in the sky): placed in an empty sea at the continents' scale, so their zone is a
# place like any other. instance map -> where its zone's top left lands on 947 (u, v)
ISLES = {2991: (0.405, 0.10)}
ART_W, ART_H, TILE = 1002, 668, 256       # every map art here: 1002x668 in 256 px tiles (UiMapArtStyleLayer 1)
HALO_SIZE, CORE_SIZE = 64, 128            # mask textures (stretched over the zone)
SPEED = 30                                # flights, yards a second (calibrated in game by Modules/Flights.lua)


# wago.tools throttles bursts (HTTP 429), and is slow for minutes right after a new build: every download waits while
# any of them has been told to, as long as the server asks (Retry-After) or longer each time
WAITS = (10, 30, 60, 120, 240, 300)
_calm_until = 0.0
_calm_lock = threading.Lock()


def fetch(url, path):
    global _calm_until
    if path.exists():
        return path.read_bytes()
    path.parent.mkdir(parents=True, exist_ok=True)
    for attempt in range(len(WAITS) + 1):
        with _calm_lock:
            pause = _calm_until - time.time()
        if pause > 0:
            time.sleep(pause)
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (Zmap build_data)"})
            data = urllib.request.urlopen(req, timeout=90).read()
            path.write_bytes(data)
            return data
        except Exception as e:
            if attempt == len(WAITS):
                raise RuntimeError(f"{url}: {e}") from e
            wait = WAITS[attempt]
            asked = getattr(e, "headers", None) and e.headers.get("Retry-After")
            if asked and str(asked).isdigit():
                wait = max(wait, int(asked))
            with _calm_lock:
                _calm_until = max(_calm_until, time.time() + wait)


def table(name, locale="enUS", build=None):
    build = build or BUILD
    data = fetch(f"https://wago.tools/db2/{name}/csv?build={build}&locale={locale}",
                 CACHE / build / f"{name}.{locale}.csv")
    rows = list(csv.DictReader(io.StringIO(data.decode("utf-8"))))
    if not rows:
        raise RuntimeError(f"{name}: empty table for build {build}")
    return rows


def casc(fdid):
    return fetch(f"https://wago.tools/api/casc/{fdid}?version={BUILD}", CACHE / "casc" / f"{fdid}.bin")


def texture(fdid):
    png = CACHE / "tex" / f"{fdid}.png"
    if not png.exists():
        img = Image.open(io.BytesIO(casc(fdid)))
        img.load()
        png.parent.mkdir(parents=True, exist_ok=True)
        img.convert("RGBA").save(png)
    return Image.open(png)


def num(v):
    """A Lua number literal, short."""
    f = float(v)
    if f == int(f):
        return str(int(f))
    return f"{f:.5f}".rstrip("0")


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def names_by_locale(name, key="Name_lang", id_key="ID"):
    out = {}
    for loc in LOCALES:
        for r in table(name, loc):
            out.setdefault(r[id_key], {})[loc] = r[key]
    return out


def loc_names(entry):
    """{enUS, esES, esMX, deDE, frFR, ptBR, itIT, ruRU, koKR, zhCN, zhTW} -> Lua table, dropping translations equal to English."""
    en = entry.get("enUS", "")
    parts = [lua_str(en)]
    for loc in LOCALES[1:]:
        v = entry.get(loc) or en
        parts.append(lua_str(v) if v != en else "nil")
    while parts[-1] == "nil":
        parts.pop()
    return "{ " + ", ".join(parts) + " }"


# --------------------------------------------------------------------------------------------------------------
# Maps
# --------------------------------------------------------------------------------------------------------------

_map_art = None


def map_art():
    """uiMap -> (its picture's tile file IDs, row by row; its overlays: [{w, h, x, y, areas, fdids}]), as Forever's
    tables draw it (phase 0)."""
    global _map_art
    if _map_art is None:
        xart = {r["UiMapID"]: r["UiMapArtID"] for r in table("UiMapXMapArt") if r["PhaseID"] == "0"}
        tiles, overlays, otiles = {}, {}, {}
        for r in table("UiMapArtTile"):
            if r["LayerIndex"] == "0":
                tiles.setdefault(r["UiMapArtID"], []).append(r)
        for r in table("WorldMapOverlay"):
            overlays.setdefault(r["UiMapArtID"], []).append(r)
        for r in table("WorldMapOverlayTile"):
            if r["LayerIndex"] == "0":
                otiles.setdefault(r["WorldMapOverlayID"], []).append(r)
        _map_art = {}
        for m, art in xart.items():
            rows = sorted(tiles.get(art, []), key=lambda r: (int(r["RowIndex"]), int(r["ColIndex"])))
            ovs = []
            for o in sorted(overlays.get(art, []), key=lambda o: int(o["ID"])):
                ts = sorted(otiles.get(o["ID"], []), key=lambda t: (int(t["RowIndex"]), int(t["ColIndex"])))
                if ts:
                    ovs.append({"w": int(o["TextureWidth"]), "h": int(o["TextureHeight"]), "x": int(o["OffsetX"]),
                                "y": int(o["OffsetY"]), "areas": [int(o[f"AreaID_{i}"]) for i in range(4) if o[f"AreaID_{i}"] != "0"],
                                "fdids": [int(t["FileDataID"]) for t in ts]})
            _map_art[m] = ([int(r["FileDataID"]) for r in rows], ovs)
    return _map_art


def build_maps():
    uimap = {r["ID"]: r for r in table("UiMap")}
    names = names_by_locale("UiMap")
    assign = {}
    world_assign = {}
    for r in sorted(table("UiMapAssignment"), key=lambda r: int(r["OrderIndex"])):
        if r["UiMapID"] == str(WORLD):
            world_assign[int(r["MapID"])] = r
        else:
            assign.setdefault(r["UiMapID"], r)

    # instance map -> 947 placement: u = a + b * worldY, v = c + d * worldX (the continents' affine maps)
    transforms = {}
    for inst, r in world_assign.items():
        min_x, min_y, max_x, max_y = (float(r[k]) for k in ("Region_0", "Region_1", "Region_3", "Region_4"))
        u0, v0, u1, v1 = (float(r[k]) for k in ("UiMin_0", "UiMin_1", "UiMax_0", "UiMax_1"))
        b = -(u1 - u0) / (max_y - min_y)
        d = -(v1 - v0) / (max_x - min_x)
        transforms[inst] = (u0 - b * max_y, b, v0 - d * max_x, d)
    _, b, _, d = transforms[1]
    for inst, (u0, v0) in ISLES.items():
        zone = next(m for m, r in assign.items() if r["MapID"] == str(inst) and uimap[m]["ParentUiMapID"] == str(WORLD))
        max_x, max_y = (float(assign[zone][k]) for k in ("Region_3", "Region_4"))
        transforms[inst] = (u0 - b * max_y, b, v0 - d * max_x, d)

    def rect_on_world(m):
        a = assign[m]
        inst = int(a["MapID"])
        if inst not in transforms:
            return None
        ta, tb, tc, td = transforms[inst]
        min_x, min_y, max_x, max_y = (float(a[k]) for k in ("Region_0", "Region_1", "Region_3", "Region_4"))
        return ta + tb * max_y, ta + tb * min_y, tc + td * max_x, tc + td * min_x   # l, r, t, b

    def art_tiles(m):
        return map_art().get(m, ([], []))[0]

    maps = {}
    world_rows = art_tiles(str(WORLD))
    maps[WORLD] = {"kind": "world", "rect": (0, 1, 0, 1), "art": world_rows, "parent": 0, "inst": -1}
    for inst, m in CONTINENT_MAPS.items():
        maps[m] = {"kind": "continent", "rect": rect_on_world(str(m)), "art": art_tiles(str(m)), "parent": WORLD, "inst": inst}
    area_ids = set()
    for m, r in uimap.items():
        if r["Type"] != "3" or m not in assign:
            continue
        inst = int(assign[m]["MapID"])
        if inst not in CONTINENT_MAPS and not (inst in ISLES and r["ParentUiMapID"] == str(WORLD)):
            continue   # another instance of its own (or an isle's copy the world map does not show)
        ovs = map_art().get(m, ([], []))[1]
        for o in ovs:
            area_ids.update(o["areas"])
        a = assign[m]
        maps[int(m)] = {
            "kind": "zone" if ovs else "city",
            "rect": rect_on_world(m),
            "parent": int(r["ParentUiMapID"]),
            "inst": inst,
            "world": tuple(float(a[k]) for k in ("Region_0", "Region_1", "Region_3", "Region_4")),
            "art": art_tiles(m),
            "overlays": ovs,
        }
    return maps, transforms, names, area_ids


def compose_overlays(zone):
    """The union of a zone's overlays, as an alpha image the size of its art."""
    img = Image.new("RGBA", (ART_W + TILE * 2, ART_H + TILE * 2))
    for o in zone["overlays"]:
        cols = math.ceil(o["w"] / TILE)
        for i, fdid in enumerate(o["fdids"]):
            row, col = divmod(i, cols)
            img.alpha_composite(texture(fdid), (o["x"] + col * TILE, o["y"] + row * TILE))
    return img.crop((0, 0, ART_W, ART_H)).getchannel("A")


def disk(r):
    y, x = np.mgrid[-r:r + 1, -r:r + 1]
    return np.hypot(x, y) <= r


def edge_ramp(w, h, inset=18, ramp=48):
    """1 inside, falling to 0 at the art's frame: no straight cut where the zone's rectangle ends."""
    xs = np.minimum(np.arange(w), np.arange(w)[::-1]).astype(float)
    ys = np.minimum(np.arange(h), np.arange(h)[::-1]).astype(float)
    return np.outer(np.clip((ys - inset) / ramp, 0, 1), np.clip((xs - inset) / ramp, 0, 1))


def save_mask(alpha, size, path):
    a = Image.fromarray(np.clip(alpha, 0, 255).astype(np.uint8)).resize((size, size), Image.LANCZOS)
    white = Image.new("L", a.size, 255)
    Image.merge("RGBA", (white, white, white, a)).save(path)


def rects_overlap(a, b):
    return a[0] < b[1] and a[1] > b[0] and a[2] < b[3] and a[3] > b[2]


def resample(mask, src_rect, dst_rect):
    """A mask over one zone's map, as it falls on another zone's map (both in their art's pixels)."""
    sl, sr, st, sb = src_rect
    dl, dr, dt, db = dst_rect
    a = (dr - dl) / (sr - sl)
    c = (dl - sl) / (sr - sl) * ART_W
    e = (db - dt) / (sb - st)
    f = (dt - st) / (sb - st) * ART_H
    img = Image.fromarray(mask.astype(np.uint8) * 255)
    out = img.transform((ART_W, ART_H), Image.AFFINE, (a, 0, c, 0, e, f), Image.BILINEAR, fillcolor=0)
    return np.array(out).astype(float) / 255


def edge_depth(rect, grid_rect):
    """How far inside `rect` each pixel of the map over `grid_rect` is (to its nearest edge, in world map
    pixels); 0 outside it."""
    gl, gr, gt, gb = grid_rect
    us = gl + (np.arange(ART_W) + 0.5) / ART_W * (gr - gl)
    vs = gt + (np.arange(ART_H) + 0.5) / ART_H * (gb - gt)
    l, r, t, b = rect
    dx = np.minimum(us - l, r - us) * ART_W
    dy = np.minimum(vs - t, b - vs) * ART_H
    return np.clip(np.minimum.outer(dy, dx), 0, None)


def land(zone):
    """The zone's land in its art's pixels: its overlays joined up (the gaps between them closed) and filled."""
    a = np.array(compose_overlays(zone)) > 40
    close = 30
    a = ndimage.binary_closing(np.pad(a, close), structure=disk(close))[close:-close, close:-close]
    return ndimage.binary_fill_holes(a)


def build_masks(maps, write=True):
    """Writes each zone's halo and core masks (and the shared city / frame masks); returns each zone's label
    point: the most inland spot of its land, as a share of its map (where its name goes)."""
    out = ROOT / "Media" / "Masks"
    out.mkdir(parents=True, exist_ok=True)
    from concurrent.futures import ThreadPoolExecutor
    wanted = {f for z in maps.values() for o in z.get("overlays", []) for f in o["fdids"]}
    with ThreadPoolExecutor(3) as pool:   # download them all first, a few at a time (wago.tools throttles bursts)
        list(pool.map(texture, sorted(wanted)))
    ramp = edge_ramp(ART_W, ART_H)
    zones = {m: z for m, z in sorted(maps.items()) if z["kind"] == "zone"}
    grounds = {m: land(z) for m, z in zones.items()}
    labels = {}
    for m, zone in zones.items():
        ground = grounds[m]
        dist = ndimage.distance_transform_edt(np.pad(ground, 1))[1:-1, 1:-1]   # (the frame counts as shore)
        y, x = np.unravel_index(np.argmax(dist), dist.shape)
        labels[m] = (x / ART_W, y / ART_H)
        if not write:
            continue
        # Neighbours: a zone's rectangle runs into theirs, and cut straight there it showed as a line. So its
        # core stops where their land begins, and where both claim the land (the strip their rectangles share)
        # each fades out towards its own edge: a cross-fade between the two paintings, deeper in wins.
        others = np.zeros((ART_H, ART_W))
        deep = edge_depth(zone["rect"], zone["rect"])
        rivals = np.zeros((ART_H, ART_W))
        for n, other in zones.items():
            if n != m and rects_overlap(zone["rect"], other["rect"]):
                theirs = resample(grounds[n], other["rect"], zone["rect"])
                others = np.maximum(others, theirs)
                rivals += edge_depth(other["rect"], zone["rect"]) * theirs
        others = np.array(Image.fromarray((others * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(6))).astype(float) / 255
        share = deep / (deep + rivals + 1e-6)
        for suffix, grow, blur, size in (("h", 55, 25, HALO_SIZE), ("c", 12, 8, CORE_SIZE)):
            g = ndimage.binary_dilation(ground, structure=disk(grow)).astype(np.uint8) * 255
            g = np.array(Image.fromarray(g).filter(ImageFilter.GaussianBlur(blur))).astype(float)
            if suffix == "c":
                g = g * np.maximum(1 - others, ground) * np.clip(share * 2, 0, 1)
            save_mask(g * ramp, size, out / f"{m}{suffix}.tga")
    if write:
        # cities: their map without its frame, faded round; continents: their art without the frame
        y, x = np.mgrid[0:ART_H, 0:ART_W]
        ell = np.hypot((x - ART_W / 2) / (ART_W * 0.47), (y - ART_H / 2) / (ART_H * 0.47))
        save_mask(np.clip((1 - ell) / 0.25, 0, 1) * 255, CORE_SIZE, out / "city.tga")
        save_mask(edge_ramp(ART_W, ART_H, inset=24, ramp=90) * 255, CORE_SIZE, out / "frame.tga")
    return labels


# --------------------------------------------------------------------------------------------------------------
# Minimap tiles (the close-up terrain): the continents' WDT lists each ADT tile's minimap texture
# --------------------------------------------------------------------------------------------------------------

def chunks(data):
    """A WDT's or an ADT's chunks: (tag, body)"""
    i = 0
    while i + 8 <= len(data):
        size = struct.unpack("<I", data[i + 4:i + 8])[0]
        yield data[i:i + 4][::-1], data[i + 8:i + 8 + size]
        i += 8 + size


def adt_files(wdt):
    """An instance's terrain tiles, from its WDT (the MAID chunk): [row * 64 + col] = (root ADT, minimap texture);
    empty for an instance that is only a building (no terrain)"""
    for tag, body in chunks(casc(wdt)):
        if tag == b"MAID":
            ids = struct.unpack(f"<{len(body) // 4}I", body)
            per = len(body) // (64 * 64 * 4)
            return {k: (ids[k * per], ids[k * per + 7]) for k in range(64 * 64) if ids[k * per + 7]}
    return {}


def build_minimap():
    wdt_of = {int(r["ID"]): int(r["WdtFileDataID"]) for r in table("Map")}
    out = {inst: {k: mini for k, (_, mini) in adt_files(wdt_of[inst]).items()} for inst in [*CONTINENT_MAPS, *ISLES]}
    for inst, tiles in out.items():
        if not tiles:
            raise RuntimeError(f"WDT {wdt_of[inst]} has no minimap tiles")
    return out


# --------------------------------------------------------------------------------------------------------------
# Flights
# --------------------------------------------------------------------------------------------------------------

def simplify(points, eps):
    """Ramer-Douglas-Peucker on [(x, y)]."""
    if len(points) < 3:
        return points
    (x1, y1), (x2, y2) = points[0], points[-1]
    dx, dy = x2 - x1, y2 - y1
    norm = math.hypot(dx, dy) or 1e-9
    best, idx = 0, 0
    for i in range(1, len(points) - 1):
        x, y = points[i]
        d = abs(dy * x - dx * y + x2 * y1 - y2 * x1) / norm
        if d > best:
            best, idx = d, i
    if best <= eps:
        return [points[0], points[-1]]
    return simplify(points[:idx + 1], eps)[:-1] + simplify(points[idx:], eps)


def build_flights():
    names = names_by_locale("TaxiNodes")
    nodes = {}
    for r in table("TaxiNodes"):
        inst, flags, name = int(r["ContinentID"]), int(r["Flags"]), r["Name_lang"]
        if inst not in CONTINENT_MAPS or not flags & 3:
            continue
        if name.startswith(("zzOLD", "Quest Path", "Transport", "Generic")):
            continue
        nodes[int(r["ID"])] = {"inst": inst, "x": float(r["Pos_0"]), "y": float(r["Pos_1"]),
                               "fac": {1: "A", 2: "H", 3: "N"}[flags & 3], "names": names[r["ID"]]}
    points = {}
    for r in table("TaxiPathNode"):
        points.setdefault(r["PathID"], []).append((int(r["NodeIndex"]), float(r["Loc_0"]), float(r["Loc_1"]), int(r["ContinentID"])))
    paths = []
    for r in table("TaxiPath"):
        a, b = int(r["FromTaxiNode"]), int(r["ToTaxiNode"])
        if a not in nodes or b not in nodes or nodes[a]["inst"] != nodes[b]["inst"]:
            continue
        pts = [(x, y) for _, x, y, c in sorted(points.get(r["ID"], [])) if c == nodes[a]["inst"]]
        if len(pts) < 2:
            continue
        length = sum(math.hypot(x2 - x1, y2 - y1) for (x1, y1), (x2, y2) in zip(pts, pts[1:]))
        paths.append({"from": a, "to": b, "len": length, "cost": int(r["Cost"]), "poly": simplify(pts, 40)})
    return nodes, paths


# Boats and zeppelins sail the "Transport" taxi paths: points per continent, docking where a point has a delay.
# The tables don't say which route a path is, so they are named here (by the docks their points reach).
TRANSPORTS = {   # path: kind, faction, name (the key), the areas of its stops in order (their names, in each language)
    241: ("boat", "N", "Booty Bay - Ratchet", (35, 392)),
    285: ("zeppelin", "H", "Grom'gol - Orgrimmar", (117, 1637)),
    292: ("boat", "A", "Menethil Harbor - Theramore", (150, 513)),
    293: ("boat", "A", "Rut'theran Village - Auberdine", (702, 442)),
    11391: ("boat", "N", "Steamwheedle Port - Powderfuse Port", (977, 16727)),
    # Forever's Menethil boat sails a one-way loop through Southshore (its old path 295 is unused)
    11167: ("boat", "A", "Menethil Harbor - Southshore - Auberdine", (150, 271, 442)),
    11616: ("boat", "A", "Stormwind Harbor - Auberdine", (17203, 442)),
    301: ("zeppelin", "H", "Undercity - Grom'gol", (1497, 117)),
    302: ("zeppelin", "H", "Orgrimmar - Undercity", (1637, 1497)),
    303: ("boat", "A", "Feathermoon Stronghold - Feralas", (1116, 357)),
    11398: ("airship", "A", "Dalaran - Valanaar Skydocks", (279, 16628)),
    11457: ("airship", "H", "Mulgore - Valanaar Skydocks", (215, 16628)),
}


# The line drawn of each, dock to dock, as on the game's loading screens (Azeroth's map with the way dotted on it):
# LoadingScreenTaxiSplines has the points in between, on that map (y up), for each leg of a path over the open sea; the
# leg that leaves the path's piece i is leg i. A line back and forth is drawn in one direction, the first:
BACK = {241, 301, 302}   # ... but these in the other: less of it is over the land
# The points (u, v on 947) of the legs the table has none for, or whose loading screen does not fit Azeroth's map (the
# routes Forever added: their splines end far from the docks), laid by hand clear of the coasts; the airships' go to
# the isle, which is where ISLES puts it. Auberdine's boats leave together.
AUBERDINE = ((0.176, 0.248), (0.202, 0.212), (0.286, 0.163), (0.335, 0.171))
SEA_WAYS = {
    (11167, 0): ((0.660, 0.398), (0.536, 0.301), (0.420, 0.212), *AUBERDINE[::-1]),
    (11167, 1): (*AUBERDINE, (0.400, 0.225), (0.460, 0.325), (0.530, 0.405), (0.605, 0.443), (0.686, 0.459)),
    (11616, 0): (*AUBERDINE, (0.385, 0.240), (0.425, 0.350), (0.500, 0.485), (0.605, 0.588)),
    (11391, 0): ((0.420, 0.785), (0.560, 0.845), (0.680, 0.882), (0.765, 0.862), (0.835, 0.775), (0.880, 0.680)),
    (11398, 0): ((0.645, 0.345), (0.565, 0.305), (0.507, 0.245)),
    (11457, 0): ((0.270, 0.572), (0.345, 0.545), (0.405, 0.455), (0.440, 0.345), (0.465, 0.255)),
}
ALONG = 700   # yards between the points of a way along the coast (no loading screen: as the vessel sails it, smoothed)


TRAM = (2173, 2175)   # the Deeprun Tram's doors (AreaTrigger): in Stormwind, in Ironforge
# the same doors from inside the tram, a world of its own (369) with no map of it: to Stormwind (its end where the
# Stormwind door lands you), to Ironforge
TRAM_INSIDE = (2171, 2166)
TRAM_AREA = 2257      # (its name)
# where the teleports land is the server's (spell_target_position), not in the client's tables: as classic servers
# have it (a leg of the way ends near enough to it). spell -> instance, x, y
TELEPORTS = {
    3561: (0, -9003.5, 870.0),     # Teleport: Stormwind
    3562: (0, -4613.6, -915.4),    # Teleport: Ironforge
    3563: (0, 1773.5, 61.1),       # Teleport: Undercity
    3565: (1, 9660.8, 2513.6),     # Teleport: Darnassus
    3566: (1, -965.0, 283.4),      # Teleport: Thunder Bluff
    3567: (1, 1469.9, -4221.5),    # Teleport: Orgrimmar
    18960: (1, 7991.9, -2679.8),   # Teleport: Moonglade
}


def build_tram():
    triggers = {int(r["ID"]): r for r in table("AreaTrigger")}
    def where(ids):
        return [(int(triggers[t]["ContinentID"]), float(triggers[t]["Pos_0"]), float(triggers[t]["Pos_1"])) for t in ids]
    return {"ends": where(TRAM), "inside": where(TRAM_INSIDE),
            "names": names_by_locale("AreaTable", "AreaName_lang")[str(TRAM_AREA)]}


def along(points, every):
    """The points of [(x, y)] at even distances (about `every`), without its ends."""
    far = [0]
    for p, q in zip(points, points[1:]):
        far.append(far[-1] + math.dist(p, q))
    n = max(1, round(far[-1] / every))
    return [(np.interp(far[-1] * k / n, far, [p[0] for p in points]), np.interp(far[-1] * k / n, far, [p[1] for p in points]))
            for k in range(1, n)]


def build_sailings(pid, pieces, docks, splines, transforms):
    """The line drawn of a transport: [(dock from, dock to, points in between: (u, v) on 947)] for each of its legs."""
    def on_map(inst, x, y):
        a, b, c, d = transforms[inst]
        return a + b * y, c + d * x

    def length(points):
        return sum(math.dist(p, q) for p, q in zip(points, points[1:]))
    piece = [next(i for i, (inst, pts) in enumerate(pieces) if inst == d[0] and d[1:] in pts) for d in docks]
    n = len(docks)
    legs = [(i, (i + 1) % n) for i in range(n)] if n > 2 else [(1, 0)] if pid in BACK else [(0, 1)]
    out = []
    for a, b in legs:
        if piece[a] != piece[b]:
            # (laid by hand first: the loading screens of Forever's own routes are not drawn on Azeroth's map)
            way = SEA_WAYS.get((pid, piece[a])) or splines.get((pid, piece[a]), ())
            # (the table's own ends are the docks)
            way = [p for p in way if all(math.dist(p, on_map(*docks[i])) > 0.012 for i in (a, b))]
        else:
            inst, pts = pieces[piece[a]]
            i, j = pts.index(docks[a][1:]), pts.index(docks[b][1:])
            there = pts[i:j + 1]
            if n == 2:   # (there or back, whichever is shorter)
                there = min(there, (pts[j:] + pts[:i + 1])[::-1], key=length)
            way = [on_map(inst, x, y) for x, y in along(there, ALONG)]
        out.append((a + 1, b + 1, way))
    return out


def build_transports(transforms):
    points, splines = {}, {}
    for r in table("TaxiPathNode"):
        points.setdefault(r["PathID"], []).append(r)
    for r in table("LoadingScreenTaxiSplines"):
        pts = [(float(r[f"Locx_{i}"]), float(r[f"Locy_{i}"])) for i in range(10)]
        splines[int(r["PathID"]), int(r["LegIndex"])] = [(x, 1 - y) for x, y in pts if x > 0 or y > 0]
    out = []
    areas = names_by_locale("AreaTable", "AreaName_lang")
    for pid, (kind, fac, name, ends) in sorted(TRANSPORTS.items()):
        pts = sorted(points.get(str(pid), []), key=lambda r: int(r["NodeIndex"]))
        if not pts:
            raise RuntimeError(f"transport path {pid} is gone: check TRANSPORTS against TaxiPath")
        pieces, docks = [], []
        for r in pts:
            inst, x, y = int(r["ContinentID"]), float(r["Loc_0"]), float(r["Loc_1"])
            if inst not in CONTINENT_MAPS and inst not in ISLES:
                continue
            # a new piece on another continent, or where the path jumps (the vessel is moved at sea)
            if not pieces or pieces[-1][0] != inst or math.dist(pieces[-1][1][-1], (x, y)) > 2000:
                pieces.append((inst, []))
            pieces[-1][1].append((x, y))
            if r["Delay"] != "0":
                docks.append((inst, x, y))
        # its docks in the order it calls there (a ferry's path comes back to the first: once each)
        docks = [d for i, d in enumerate(docks)
                 if not any(e[0] == d[0] and math.dist(e[1:], d[1:]) < 300 for e in docks[:i])]
        if len(docks) != len(ends):
            raise RuntimeError(f"transport path {pid}: {len(docks)} stops, {len(ends)} named")
        stops = [areas[str(e)] for e in ends]
        out.append({"kind": kind, "fac": fac, "name": name,
                    "names": {loc: " - ".join(a.get(loc) or a["enUS"] for a in stops) for loc in LOCALES},
                    "pieces": [(inst, simplify(p, 25)) for inst, p in pieces], "docks": docks,
                    "sailings": build_sailings(pid, pieces, docks, splines, transforms)})
    return out


def fold(text):
    """The search's form of a name (Core.lua's ns.Fold): lower case, no accents."""
    import unicodedata
    return "".join(c for c in unicodedata.normalize("NFD", text) if unicodedata.category(c) != "Mn").lower()


def build_dungeons():
    """Entrances (where a ghost returns to: Map.db2's corpse point) and the levels Forever tunes each
    dungeon to (its group finder entry's ContentTuning), matched by name."""
    tuning = {r["ID"]: int(r["MinLevelSquish"]) for r in table("ContentTuning")}
    lfg = names_by_locale("LFGDungeons")
    levels = {}
    for r in table("LFGDungeons"):
        level = tuning.get(r["ContentTuningID"], 0)
        if r["TypeID"] in ("0", "1", "2") and level:
            for name in set(lfg[r["ID"]].values()):
                levels[fold(name)] = level
    map_names = names_by_locale("Map", key="MapName_lang")
    entrances = []
    for r in table("Map"):
        inst = int(r["CorpseMapID"])
        x, y = float(r["Corpse_0"]), float(r["Corpse_1"])
        if r["InstanceType"] not in ("1", "2") or inst not in CONTINENT_MAPS or (x == 0 and y == 0):
            continue
        if r["MapName_lang"].startswith("<"):
            continue
        names = map_names[r["ID"]]
        # its level: the group finder's entry of the same name (or its wings: "Dire Maul - East")
        key = fold(names["enUS"])
        level = levels.get(key) or min((lv for k, lv in levels.items() if key in k or k in key), default=0)
        entrances.append({"map": int(r["ID"]), "inst": inst, "x": x, "y": y, "raid": r["InstanceType"] == "2",
                          "names": names, "level": level})
    return entrances, levels


# --------------------------------------------------------------------------------------------------------------
# Lua output
# --------------------------------------------------------------------------------------------------------------

HEADER = ("-- Generated by tools/build_data.py from the WoW Forever client's tables (build {build}).\n"
          "-- Regenerate rather than edit.\n")


def write_maps(maps, transforms, names, area_ids, labels):
    area_names = names_by_locale("AreaTable", key="AreaName_lang")
    L = [HEADER.format(build=BUILD), "local _, ns = ...", "", f'ns.DATA_BUILD = "{BUILD}"', ""]
    L.append("-- instance map -> where its world positions (yards) land on Azeroth's map (947, 0..1):")
    L.append("--   u = a + b * worldY, v = c + d * worldX")
    L.append("ns.WORLD_TRANSFORM = {")
    for inst, (a, b, c, d) in sorted(transforms.items()):
        L.append(f"    [{inst}] = {{ {a!r}, {b!r}, {c!r}, {d!r} }},")
    L.append("}")
    L.append("")
    L.append("-- [uiMapID] = { kind, parent, instance, { l, r, t, b on 947 }, { art tiles, row by row },")
    L.append("--               { names enUS, esES, esMX, deDE, frFR, ptBR, itIT, ruRU, koKR, zhCN, zhTW }, overlays = { { w, h, x, y, { areaIDs }, fileIDs... } } }")
    L.append("ns.MAPS = {")
    for m, z in sorted(maps.items()):
        rect = "{ " + ", ".join(repr(round(v, 7)) for v in z["rect"]) + " }"
        art = "{ " + ", ".join(str(f) for f in z["art"]) + " }"
        line = f'    [{m}] = {{ "{z["kind"]}", {z["parent"]}, {z["inst"]}, {rect}, {art}, {loc_names(names.get(str(m), {}))}'
        if z.get("overlays"):
            L.append(line + ", {")
            for o in z["overlays"]:
                areas = "{ " + ", ".join(str(a) for a in o["areas"]) + " }"
                L.append(f'        {{ {o["w"]}, {o["h"]}, {o["x"]}, {o["y"]}, {areas}, {", ".join(str(f) for f in o["fdids"])} }},')
            L.append("    } },")
        else:
            L.append(line + " },")
    L.append("}")
    L.append("")
    L.append("-- where each zone's name goes: [uiMapID] = { x, y } on its own map (the most inland spot of its land)")
    L.append("ns.LABELS = {")
    for m, (x, y) in sorted(labels.items()):
        L.append(f"    [{m}] = {{ {x:.3f}, {y:.3f} }},")
    L.append("}")
    L.append("")
    L.append("-- subzone names (the overlays' areas), for the search: [areaID] = { enUS, esES, esMX, deDE, frFR, ptBR, itIT, ruRU, koKR, zhCN, zhTW }")
    L.append("ns.AREAS = {")
    for a in sorted(area_ids):
        if str(a) in area_names:
            L.append(f"    [{a}] = {loc_names(area_names[str(a)])},")
    L.append("}")
    (ROOT / "Data" / "Maps.lua").write_text("\n".join(L) + "\n", encoding="utf-8")


def write_minimap(tiles):
    L = [HEADER.format(build=BUILD), "local _, ns = ...", "",
         "-- [instance map] = { [row * 64 + col] = minimap texture (fileID) }: each ADT tile's top-down terrain",
         "ns.MINIMAP = {"]
    for inst, t in sorted(tiles.items()):
        L.append(f"    [{inst}] = {{")
        items = [f"[{k}]={v}" for k, v in sorted(t.items())]
        for i in range(0, len(items), 8):
            L.append("        " + ", ".join(items[i:i + 8]) + ",")
        L.append("    },")
    L.append("}")
    (ROOT / "Data" / "Minimap.lua").write_text("\n".join(L) + "\n", encoding="utf-8")


def write_flights(nodes, paths):
    L = [HEADER.format(build=BUILD), "local _, ns = ...", "", f"ns.FLIGHT_SPEED = {SPEED}   -- yards a second, until flights measured in game refine it", "",
         "-- [nodeID] = { instance, worldX, worldY, faction (A, H or N), { names enUS, esES, esMX, deDE, frFR, ptBR, itIT, ruRU, koKR, zhCN, zhTW } }",
         "ns.TAXI_NODES = {"]
    for i, n in sorted(nodes.items()):
        L.append(f'    [{i}] = {{ {n["inst"]}, {num(round(n["x"], 1))}, {num(round(n["y"], 1))}, "{n["fac"]}", {loc_names(n["names"])} }},')
    L.append("}")
    L.append("")
    L.append("-- { from, to, length (yards), cost (copper), { x1, y1, x2, y2, ... } (world yards, simplified) }")
    L.append("ns.TAXI_PATHS = {")
    for p in sorted(paths, key=lambda p: (p["from"], p["to"])):
        poly = ", ".join(f"{num(round(x))}, {num(round(y))}" for x, y in p["poly"])
        L.append(f'    {{ {p["from"]}, {p["to"]}, {round(p["len"])}, {p["cost"]}, {{ {poly} }} }},')
    L.append("}")
    (ROOT / "Data" / "Flights.lua").write_text("\n".join(L) + "\n", encoding="utf-8")


def write_places(transports, entrances, levels, tram):
    L = [HEADER.format(build=BUILD), "local _, ns = ...", "",
         "-- boats and zeppelins: { kind, faction (A, H or N), route (its key), { { instance, { x1, y1, x2, y2, ... } },",
         "--   ... } (the way it sails, per continent, world yards), { { instance, x, y } at each stop } (its docks, in the",
         "--   order it calls there; with more than two it sails them one way round),",
         "--   { route names, one per language } }",
         "ns.TRANSPORTS = {"]
    for t in transports:
        pieces = ", ".join("{ %d, { %s } }" % (inst, ", ".join(f"{num(round(x))}, {num(round(y))}" for x, y in pts))
                           for inst, pts in t["pieces"])
        docks = ", ".join(f"{{ {inst}, {num(round(x))}, {num(round(y))} }}" for inst, x, y in t["docks"])
        L.append(f'    {{ "{t["kind"]}", "{t["fac"]}", {lua_str(t["name"])}, {{ {pieces} }}, {{ {docks} }}, {loc_names(t["names"])} }},')
    L.append("}")
    L.append("")
    L.append("-- the line drawn of each: [route] = { { dock it comes from, dock it goes to, { u1, v1, u2, v2, ... } }, ... } (points in")
    L.append("--   between on Azeroth's map: over the open sea as on the game's loading screens, along a coast as it sails)")
    L.append("ns.SAILINGS = {")
    for t in transports:
        legs = ", ".join("{ %d, %d, { %s } }" % (a, b, ", ".join(f"{u:.4f}, {v:.4f}" for u, v in way)) for a, b, way in t["sailings"])
        L.append(f"    [{lua_str(t['name'])}] = {{ {legs} }},")
    L.append("}")
    L.append("")
    L.append("-- the Deeprun Tram: its doors in Stormwind and in Ironforge ({ instance, x, y }), the same doors from inside")
    L.append("-- it (a world of its own with no map of it) and its name")

    def doors(ends):
        return ", ".join(f"{{ {inst}, {num(round(x))}, {num(round(y))} }}" for inst, x, y in ends)
    L.append(f"ns.TRAM = {{ {doors(tram['ends'])}, inside = {{ {doors(tram['inside'])} }}, "
             f"names = {loc_names(tram['names'])} }}")
    L.append("")
    L.append("-- where the teleports land: spell -> { instance, x, y } (the server's, as classic servers have it)")
    L.append("ns.TELEPORTS = {")
    for spell, (inst, x, y) in sorted(TELEPORTS.items()):
        L.append(f"    [{spell}] = {{ {inst}, {num(round(x))}, {num(round(y))} }},")
    L.append("}")
    L.append("")
    L.append("-- dungeon and raid entrances: { instance map, continent, worldX, worldY, raid, level, { names } }")
    L.append("ns.DUNGEONS = {")
    for e in sorted(entrances, key=lambda e: e["map"]):
        L.append(f'    {{ {e["map"]}, {e["inst"]}, {num(round(e["x"], 1))}, {num(round(e["y"], 1))}, {"true" if e["raid"] else "false"}, '
                 f'{e["level"]}, {loc_names(e["names"])} }},')
    L.append("}")
    L.append("")
    L.append("-- the level Forever tunes each dungeon to, by its name as the search folds it (any language)")
    L.append("ns.DUNGEON_LEVELS = {")
    for k, v in sorted(levels.items()):
        L.append(f"    [{lua_str(k)}] = {v},")
    L.append("}")
    (ROOT / "Data" / "Places.lua").write_text("\n".join(L) + "\n", encoding="utf-8")


# --------------------------------------------------------------------------------------------------------------
# Dungeon maps: Forever's tables have none, but its install has the pictures. Mists Classic's tables say which
# pictures make each instance's floors and where its bosses are. Left out: the dungeons Pandaria rebuilt
# (their maps are not Forever's), and bosses that are not NPCs of Forever (Cataclysm's, in the Deadmines).
# Forever's new dungeons have no map in any game: their picture is the game's minimap of them.
# --------------------------------------------------------------------------------------------------------------

MISTS = "5.5.4.70449"
REBUILT = {311, 316, 246}   # journal instances: Scarlet Halls, Scarlet Monastery, Scholomance (Pandaria's)
MINIMAP_PX = 512            # a minimap texture's side


def minimap_floor(wdt, areas):
    """A dungeon from its minimap: the minimap tiles of its terrain, cropped to the chunks of its own subzones
    (areas: their IDs; the land copied round it is in none; one spread over nearly all of it, as Zul'Gurub's own
    over old filler land, says nothing when there are others) and, for a hall in the void (tiles of one flat colour
    round it), to what is drawn of it. None if it has no terrain of its own."""
    files = adt_files(wdt)
    pictures, void = {}, None
    for k, (_, mini) in files.items():
        img = np.asarray(Image.open(io.BytesIO(casc(mini))).convert("RGB"), dtype=np.int16)
        if img.std() < 2:
            void = img[0, 0]
        else:
            pictures[k] = img
    area_at = {}   # (row, col) of each chunk (16 a tile) -> its area
    for k in pictures:
        root = files[k][0]
        for tag, body in chunks(casc(root)) if root else ():
            if tag == b"MCNK":
                col, row = struct.unpack("<II", body[4:12])
                area_at[k // 64 * 16 + row, k % 64 * 16 + col] = struct.unpack("<I", body[0x34:0x38])[0]
    count = {}
    for a in area_at.values():
        if a in areas:
            count[a] = count.get(a, 0) + 1
    shown = {a for a, n in count.items() if n <= len(area_at) / 2} if len(count) > 1 else set(count)
    where = [rc for rc, a in area_at.items() if a in shown]
    if not where:
        return None
    box = (min(r for r, _ in where), min(c for _, c in where), max(r for r, _ in where) + 1, max(c for _, c in where) + 1)
    top, left, bottom, right = (v / 16 for v in box)
    if void is not None:
        # in that box, what is drawn (not the void's colour)
        r0, c0 = int(top), int(left)
        drawn = np.zeros(((math.ceil(bottom) - r0) * MINIMAP_PX, (math.ceil(right) - c0) * MINIMAP_PX), bool)
        for k, img in pictures.items():
            y, x = (k // 64 - r0) * MINIMAP_PX, (k % 64 - c0) * MINIMAP_PX
            if 0 <= y < drawn.shape[0] and 0 <= x < drawn.shape[1]:
                drawn[y:y + MINIMAP_PX, x:x + MINIMAP_PX] = np.abs(img - void).sum(axis=2) > 12
        y0, x0 = round((top - r0) * MINIMAP_PX), round((left - c0) * MINIMAP_PX)
        ys, xs = np.nonzero(drawn[y0:round((bottom - r0) * MINIMAP_PX), x0:round((right - c0) * MINIMAP_PX)])
        if len(ys):
            top, bottom = r0 + (y0 + ys.min()) / MINIMAP_PX, r0 + (y0 + ys.max() + 1) / MINIMAP_PX
            left, right = c0 + (x0 + xs.min()) / MINIMAP_PX, c0 + (x0 + xs.max() + 1) / MINIMAP_PX
    pad = 1 / 32   # (within the terrain there is)
    rows, cols = [k // 64 for k in files], [k % 64 for k in files]
    top, left = max(top - pad, min(rows)), max(left - pad, min(cols))
    bottom, right = min(bottom + pad, max(rows) + 1), min(right + pad, max(cols) + 1)
    tiles = [files.get(r * 64 + c, (0, 0))[1] for r in range(math.floor(top), math.ceil(bottom))
             for c in range(math.floor(left), math.ceil(right))]
    return {"ui": None, "order": 0, "tiles": tiles, "names": {loc: "" for loc in LOCALES}, "crop": (top, left, bottom, right)}


def build_dungeon_maps():
    um = {r["ID"]: r for r in table("UiMap", build=MISTS)}
    inst_of = {}
    world = {}   # [uiMap] = (min x, min y, max x, max y): the instance's world yards its picture covers
    for r in table("UiMapAssignment", build=MISTS):
        if um.get(r["UiMapID"], {}).get("Type") == "4":
            inst_of.setdefault(r["UiMapID"], int(r["MapID"]))
            if (r["UiMin_0"], r["UiMin_1"], r["UiMax_0"], r["UiMax_1"]) == ("0", "0", "1", "1") \
                    and int(r["MapID"]) == inst_of[r["UiMapID"]]:
                x1, y1, x2, y2 = (float(r[f"Region_{i}"]) for i in (0, 1, 3, 4))
                if r["UiMapID"] in world:
                    a = world[r["UiMapID"]]
                    x1, y1, x2, y2 = min(x1, a[0]), min(y1, a[1]), max(x2, a[2]), max(y2, a[3])
                world[r["UiMapID"]] = (x1, y1, x2, y2)
    art = {r["UiMapID"]: r["UiMapArtID"] for r in table("UiMapXMapArt", build=MISTS) if r["PhaseID"] == "0"}
    tiles = {}
    for r in table("UiMapArtTile", build=MISTS):
        if r["LayerIndex"] == "0":
            tiles.setdefault(r["UiMapArtID"], []).append(r)
    floor_names = {loc: {r["UiMapID"]: r["Name_lang"] for r in table("UiMapGroupMember", loc, MISTS)} for loc in LOCALES}
    order = {r["UiMapID"]: int(r["FloorIndex"]) for r in table("UiMapGroupMember", build=MISTS)}
    journal = {r["ID"]: r for r in table("JournalInstance", build=MISTS)}
    out = {}
    for m, inst in inst_of.items():
        ts = sorted(tiles.get(art.get(m), []), key=lambda r: (int(r["RowIndex"]), int(r["ColIndex"])))
        if len(ts) != 12:
            continue   # (not the 4 x 3 classic picture)
        out.setdefault(inst, []).append({"ui": int(m), "order": order.get(m, 0), "tiles": [int(t["FileDataID"]) for t in ts],
                                         "names": {loc: floor_names[loc].get(m, "") for loc in LOCALES}, "bosses": [],
                                         "world": world.get(m)})
    rebuilt = {int(j["MapID"]) for jid, j in journal.items() if int(jid) in REBUILT}
    forever = {int(r["ID"]) for r in table("Map") if r["InstanceType"] in ("1", "2")}
    for inst in list(out):
        if inst in rebuilt or inst not in forever:
            del out[inst]
    for floors in out.values():
        floors.sort(key=lambda f: f["order"])
    # make sure the pictures are in Forever's install (the first tile of each floor)
    for inst in list(out):
        out[inst] = [f for f in out[inst] if casc(f["tiles"][0])]
        if not out[inst]:
            del out[inst]
    # The group finder's dungeons that no game has a map of (Forever's new ones: the Hall of Thanes, the Ruins of
    # Lordaeron...; Zul'Gurub's is not left either): their picture is the game's minimap of them. By name in the
    # finder, so no test or unused map comes in.
    def plain(name):
        return re.sub(r"^the", "", re.sub(r"[^a-z]", "", fold(name)))
    finder = {plain(r["Name_lang"]) for r in table("LFGDungeons") if r["TypeID"] == "0"}
    areas = {}
    for r in table("AreaTable"):
        areas.setdefault(int(r["ContinentID"]), set()).add(int(r["ID"]))
    for r in table("Map"):
        inst = int(r["ID"])
        if r["InstanceType"] in ("1", "2") and inst not in out and plain(r["MapName_lang"]) in finder:
            floor = minimap_floor(int(r["WdtFileDataID"]), areas.get(inst, set()))
            if floor:
                out[inst] = [floor]
            else:
                print(f"  {r['MapName_lang']} ({inst}): no map and no minimap of it, left out")
    # The bosses: Forever's own encounters (every one, in order, in each language). Where they stand, from Mists'
    # journal: by the encounter's ID, else by its English name; Mists has the Cataclysm versions of some dungeons
    # (the Deadmines, Shadowfang Keep, the Stockade...), so their bosses stay without a place.
    names = {loc: {r["ID"]: r["Name_lang"] for r in table("DungeonEncounter", loc)} for loc in LOCALES}
    encounters = {}
    for r in sorted(table("DungeonEncounter"), key=lambda r: (int(r["OrderIndex"]), int(r["ID"]))):
        inst = int(r["MapID"])
        if inst in out and all(e["names"]["enUS"] != r["Name_lang"] for e in encounters.get(inst, [])):
            encounters.setdefault(inst, []).append({"id": r["ID"], "names": {loc: names[loc].get(r["ID"], r["Name_lang"]) for loc in LOCALES}})
    journal_by_id, journal_by_name = {}, {}
    for r in table("JournalEncounter", build=MISTS):
        journal_by_id.setdefault(r["DungeonEncounterID"], r)
        journal_by_name.setdefault(r["Name_lang"], r)
    result = {}
    for inst, floors in out.items():
        index = {f["ui"]: i + 1 for i, f in enumerate(floors)}
        bosses = []
        for e in encounters.get(inst, []):
            j = journal_by_id.get(e["id"]) or journal_by_name.get(e["names"]["enUS"])
            floor = j and index.get(int(j["UiMapID"]))
            bosses.append({"names": e["names"], "floor": floor or 0,
                           "x": float(j["Map_0"]) if floor else 0, "y": float(j["Map_1"]) if floor else 0})
        result[inst] = {"floors": floors, "bosses": bosses}
    return result


# --------------------------------------------------------------------------------------------------------------
# Battleground maps: Forever's own (the uiMap of each battleground's instance), drawn whole with their overlays (a
# battleground's map is not explored). What moves on them (your group, the objectives, the flags), the game says.
# --------------------------------------------------------------------------------------------------------------

POI_ICONS = 136441   # Interface/Minimap/POIIcons: the objectives' icons, 14 a row, 256/14 px each
# seconds an assaulted objective takes to fall (the server's, as classic has them): Alterac Valley, Arathi Basin
CAPTURE = {30: 240, 529: 60}


def conflict_side(icon):
    """Who assaults an objective "In Conflict": its icon is half the assaulter's colour (blue A, red H), half grey."""
    img = np.asarray(texture(POI_ICONS).convert("RGBA")).astype(int)
    s = 256 / 14
    x0, y0 = int(round(icon % 14 * s)), int(round(icon // 14 * s))
    a = img[y0:y0 + int(s), x0:x0 + int(s)]
    blue = ((a[..., 2] > a[..., 0] + 40) & (a[..., 3] > 128)).sum()
    red = ((a[..., 0] > a[..., 2] + 40) & (a[..., 3] > 128)).sum()
    return "A" if blue > red else "H"


def build_battleground_maps():
    pvp = {r["ID"] for r in table("Map") if r["InstanceType"] in ("3", "4")}
    names = names_by_locale("UiMap")
    # each objective's state is a point of interest of its own: those "In Conflict", and who assaults
    conflicts = {}
    for r in table("AreaPOI"):
        if r["ContinentID"] in pvp and r["Description_lang"] == "In Conflict":
            conflicts.setdefault(int(r["ContinentID"]), {})[int(r["ID"])] = conflict_side(int(r["Icon"]))
    out = {}
    for r in sorted(table("UiMapAssignment"), key=lambda r: int(r["OrderIndex"])):
        m, inst = r["UiMapID"], r["MapID"]
        tiles, ovs = map_art().get(m, ([], []))
        if inst not in pvp or int(inst) in out or len(tiles) != 12:
            continue
        out[int(inst)] = {"map": int(m), "floors": [{"tiles": tiles, "names": names[m], "overlays": ovs}], "bosses": [],
                          "capture": CAPTURE.get(int(inst)), "conflicts": conflicts.get(int(inst), {})}
    return out


# --------------------------------------------------------------------------------------------------------------
# Caves and the ways into some dungeons: Blizzard's micro maps (Mists Classic's tables; their pictures are in
# Forever's install), placed at their world box. A cave with several floors (one map group) shows its first
# by itself and the others on demand; Blackrock Mountain's first is its Spire.
# --------------------------------------------------------------------------------------------------------------


CAVE_SKIP = {34}   # Blackrock Caverns: Cataclysm's dungeon, not in Forever


def build_caves():
    um = {r["ID"]: r for r in table("UiMap", build=MISTS)}
    names = {loc: {r["ID"]: r["Name_lang"] for r in table("UiMap", loc, MISTS)} for loc in LOCALES}
    boxes = {}
    for r in sorted(table("UiMapAssignment", build=MISTS), key=lambda r: int(r["OrderIndex"])):
        m = r["UiMapID"]
        if um.get(m, {}).get("Type") == "5" and int(r["MapID"]) in CONTINENT_MAPS and m not in boxes:
            boxes[m] = (int(r["MapID"]), float(r["Region_0"]), float(r["Region_1"]), float(r["Region_3"]), float(r["Region_4"]))
    art = {r["UiMapID"]: r["UiMapArtID"] for r in table("UiMapXMapArt", build=MISTS) if r["PhaseID"] == "0"}
    tiles = {}
    for r in table("UiMapArtTile", build=MISTS):
        if r["LayerIndex"] == "0":
            tiles.setdefault(r["UiMapArtID"], []).append(r)
    # floors: the map groups, in floor order, with each floor's name in each language
    group, order = {}, {}
    for r in table("UiMapGroupMember", build=MISTS):
        group[r["UiMapID"]], order[r["UiMapID"]] = r["UiMapGroupID"], int(r["FloorIndex"])
    floor_names = {loc: {r["UiMapID"]: r["Name_lang"] for r in table("UiMapGroupMember", loc, MISTS)} for loc in LOCALES}
    out = {}
    for m, box in sorted(boxes.items(), key=lambda kv: int(kv[0])):
        ts = sorted(tiles.get(art.get(m), []), key=lambda r: (int(r["RowIndex"]), int(r["ColIndex"])))
        if int(m) in CAVE_SKIP or len(ts) != 12 or not casc(int(ts[0]["FileDataID"])):
            continue
        name = names["enUS"].get(m, "")
        out[int(m)] = {"names": {loc: names[loc].get(m, name) for loc in LOCALES}, "box": box,
                       "tiles": [int(t["FileDataID"]) for t in ts], "group": group.get(m), "order": order.get(m, 0),
                       "floor": {loc: floor_names[loc].get(m, "") for loc in LOCALES} if m in group else None}
    # each cave's first floor stands for the place; the others hang from it
    firsts = {}
    for m, c in sorted(out.items(), key=lambda kv: kv[1]["order"]):
        if c["group"]:
            firsts.setdefault(c["group"], m)
    for m, c in out.items():
        c["first"] = firsts.get(c["group"], m) if c["group"] else m
    return out


def write_caves(caves):
    L = [HEADER.format(build=BUILD + " / Mists Classic " + MISTS), "local _, ns = ...", "",
         "-- caves and the ways into some dungeons: [micro map] = { { names enUS, esES, esMX, deDE, frFR, ptBR, itIT,",
         "--   ruRU, koKR, zhCN, zhTW }, instance, minX, minY, maxX, maxY (its picture's world box, yards),",
         "--   { 12 tile file IDs, row by row }, its place's first floor (itself, if it is one), floor order,",
         "--   { floor names } (nil: a single floor) }",
         "ns.CAVES = {"]
    for m, c in sorted(caves.items()):
        inst, x0, y0, x1, y1 = c["box"]
        floor = loc_names(c["floor"]) if c["floor"] else "nil"
        L.append(f"    [{m}] = {{ {loc_names(c['names'])}, {inst}, {num(x0)}, {num(y0)}, {num(x1)}, {num(y1)}, "
                 f"{{ {', '.join(str(t) for t in c['tiles'])} }}, {c['first']}, {c['order']}, {floor} }},")
    L.append("}")
    (ROOT / "Data" / "Caves.lua").write_text("\n".join(L) + "\n", encoding="utf-8")


def write_dungeon_maps(dmaps):
    L = [HEADER.format(build=BUILD + " / Mists Classic " + MISTS), "local _, ns = ...", "",
         "-- [instance map] = { floors = { { tiles (12 file IDs, row by row), { floor names enUS, esES, esMX, deDE, frFR, ptBR, itIT, ruRU, koKR, zhCN, zhTW },",
         "--   overlays (drawn whole) = { { w, h, x, y, fileIDs... }, ... } or nil }, ... },",
         "--   or a dungeon no game has a map of, its minimap: { { minimap tiles row by row (0: none) }, { names },",
         "--   crop = { top, left, bottom, right } } (the part of them shown, in tiles of the 64 x 64 terrain grid)",
         "--   world = { min x, min y, max x, max y }: the instance's world yards a picture covers (x north, y west)",
         "--   bosses = { { { names }, floor (0: its place is not known), x, y }, ... } } (floors and bosses in order)",
         "--   map: a battleground's uiMap (where the game places your group, its objectives and flags); capture: the",
         "--   seconds an assaulted objective takes to fall; conflicts: [the point of interest of an objective in",
         "--   conflict] = who assaults it (A, H)",
         "ns.DUNGEON_MAPS = {"]
    for inst, d in sorted(out_sorted(dmaps)):
        extra = ""
        if d.get("map"):
            extra += f"map = {d['map']}, "
        if d.get("capture"):
            extra += f"capture = {d['capture']}, "
        if d.get("conflicts"):
            extra += "conflicts = { " + ", ".join(f'[{k}] = "{v}"' for k, v in sorted(d["conflicts"].items())) + " }, "
        L.append(f"    [{inst}] = {{ {extra}floors = {{")
        for f in d["floors"]:
            ovs = ""
            if f.get("overlays"):
                ovs = ", { " + ", ".join(f"{{ {o['w']}, {o['h']}, {o['x']}, {o['y']}, {', '.join(str(x) for x in o['fdids'])} }}"
                                         for o in f["overlays"]) + " }"
            crop = f", crop = {{ {', '.join(f'{v:.4f}' for v in f['crop'])} }}" if f.get("crop") else ""
            if f.get("world"):
                crop += f", world = {{ {', '.join(f'{v:.1f}' for v in f['world'])} }}"
            L.append(f"        {{ {{ {', '.join(str(t) for t in f['tiles'])} }}, {loc_names(f['names'])}{ovs}{crop} }},")
        L.append("    }, bosses = {")
        for b in d["bosses"]:
            L.append(f"        {{ {loc_names(b['names'])}, {b['floor']}, {b['x']:.3f}, {b['y']:.3f} }},")
        L.append("    } },")
    L.append("}")
    (ROOT / "Data" / "DungeonMaps.lua").write_text("\n".join(L) + "\n", encoding="utf-8")


def out_sorted(d):
    return sorted(d.items())


# --------------------------------------------------------------------------------------------------------------
# Colour: each zone is painted in its own palette, and their borders show it. A tint per zone (vertex colour:
# it can only darken a channel) moves its land halfway towards the zones' common colour.
# --------------------------------------------------------------------------------------------------------------

def build_tints(maps):
    means = {}
    for m, zone in maps.items():
        if zone["kind"] != "zone":
            continue
        img = Image.new("RGBA", (ART_W + TILE * 2, ART_H + TILE * 2))
        for o in zone["overlays"]:
            cols = math.ceil(o["w"] / TILE)
            for i, fdid in enumerate(o["fdids"]):
                row, col = divmod(i, cols)
                img.alpha_composite(texture(fdid), (o["x"] + col * TILE, o["y"] + row * TILE))
        a = np.array(img.crop((0, 0, ART_W, ART_H))).astype(float)
        w = a[..., 3] / 255
        if w.sum() > 0:
            means[m] = np.array([(a[..., c] * w).sum() / w.sum() for c in range(3)])
    target = np.median(np.array(list(means.values())), axis=0)
    tints = {}
    for m, mean in means.items():
        f = np.clip(target / np.maximum(mean, 1), 0, 4)
        f = f / f.max()
        tints[m] = tuple(1 - 0.5 * (1 - f))
    return tints


def main():
    global BUILD
    ap = argparse.ArgumentParser()
    ap.add_argument("--build", default=BUILD)
    ap.add_argument("--no-masks", action="store_true")
    args = ap.parse_args()
    BUILD = args.build
    maps, transforms, names, area_ids = build_maps()
    zones = sum(1 for z in maps.values() if z["kind"] == "zone")
    print(f"maps: {len(maps)} ({zones} zones with overlays)")
    labels = build_masks(maps, write=not args.no_masks)
    print(f"masks: {len(labels)} zones")
    write_maps(maps, transforms, names, area_ids, labels)
    tiles = build_minimap()
    print("minimap tiles:", {k: len(v) for k, v in tiles.items()})
    write_minimap(tiles)
    nodes, paths = build_flights()
    print(f"flights: {len(nodes)} nodes, {len(paths)} paths")
    write_flights(nodes, paths)
    transports = build_transports(transforms)
    entrances, levels = build_dungeons()
    print(f"places: {len(transports)} transports, {len(entrances)} dungeon entrances, {len(levels)} dungeon levels")
    write_places(transports, entrances, levels, build_tram())
    dmaps = build_dungeon_maps()
    print(f"dungeon maps: {len(dmaps)} instances, {sum(len(d['floors']) for d in dmaps.values())} floors, "
          f"{sum(len(d['bosses']) for d in dmaps.values())} bosses, "
          f"{sum(1 for d in dmaps.values() for b in d['bosses'] if b['floor'])} placed")
    bgs = build_battleground_maps()
    print(f"battleground maps: {len(bgs)} ({', '.join(f['names']['enUS'] for d in bgs.values() for f in d['floors'])})")
    write_dungeon_maps({**dmaps, **bgs})
    caves = build_caves()
    print(f"caves: {len(caves)}")
    write_caves(caves)
    tints = build_tints(maps)
    with open(ROOT / "Data" / "Maps.lua", "a", encoding="utf-8") as f:
        f.write("\n-- each zone's tint towards the zones' common colour (its painting's own palette shows at its borders)\n")
        f.write("ns.TINTS = {\n")
        for m, (r, g, b) in sorted(tints.items()):
            f.write(f"    [{m}] = {{ {r:.3f}, {g:.3f}, {b:.3f} }},\n")
        f.write("}\n")
    print(f"tints: {len(tints)} zones")


if __name__ == "__main__":
    sys.exit(main())
