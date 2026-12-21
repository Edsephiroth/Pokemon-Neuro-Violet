"""Autonomous TMX Map Builder for Pokemon Neuro Violet (PSDK + Tiled)."""
from __future__ import annotations

import json
import os
import random
import xml.etree.ElementTree as ET
from typing import Dict, List, Optional, Set, Tuple

MAPS_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/Data/Tiled/Maps"
TEMPLATE_TMX = os.path.join(MAPS_DIR, "000 Blank_Template.tmx")
PREFABS_JSON = "/home/antigravity/pokemon-nv/engine/catalog/prefabs.json"

# Standard PSDK tileset table matching 019 Exterior.tmx / 000 Blank_Template.tmx
STANDARD_TILESETS: List[Tuple[int, str]] = [
    (1, "../Tilesets/TECH-borders.tsx"),
    (361, "../Tilesets/TECH-Assets.tsx"),
    (8041, "../Tilesets/systemtags.tsx"),
    (8169, "../Tilesets/TECH-Nature.tsx"),
    (11289, "../Tilesets/passages.tsx"),
    (11433, "../Tilesets/TECH-Buildings.tsx"),
    (36009, "../Tilesets/TECH-Mounts.tsx"),
    (47049, "../Tilesets/TECH-Misc..tsx"),
    (48073, "../Tilesets/TECH-Animations.tsx"),
]

TILESET_FIRSTGID: Dict[str, int] = {
    os.path.basename(src): fg for fg, src in STANDARD_TILESETS
}

# Semantic aliases for commonly used prefabs (verified visually from contact sheets)
PREFAB_ALIASES: Dict[str, str] = {
    # Houses & Cottages
    "house_red": "bld_05",        # 6x6 cozy red/pink roof house (Player house)
    "house_blue": "bld_07",       # 6x6 cozy slate-blue roof house (Rival house)
    "house_teal": "bld_03",       # 6x6 teal roof cottage
    "house_brown": "bld_04",      # 6x6 brown roof cottage
    "house_green": "bld_29",      # 6x6 bright green roof cottage
    "house_lavender": "bld_90",   # 5x6 lavender roof house
    "house_small_red": "bld_88",  # 5x6 small red roof house
    "house_cabin": "bld_00",      # 7x8 blue cabin
    "house_large_red": "bld_34",  # 9x7 L-shaped red roof house
    # Core Pokemon Buildings
    "pokecenter": "bld_08",       # 7x7 classic orange/red Pokemon Center
    "pokemart": "bld_11",         # 5x6 classic blue Poke Mart
    "lab_oak": "bld_78",          # 7x9 Prof. Oak Lab (orange roof + Pokeball emblem)
    "lab_modern": "bld_22",       # 9x8 modern glass research lab
    "museum": "bld_15",           # 17x9 Pewter Museum of Science
    "game_corner": "bld_69",      # 8x6 Game Corner
    "power_plant": "bld_91",      # 13x9 Power Plant / Cinnabar Lab
    "silph_co": "bld_64",         # 11x17 Tall skyscraper
    "dept_store": "bld_98",       # 12x14 Modern high-rise
    "league_stadium": "bld_81",   # 18x16 Indigo Plateau Stadium
    "gate_arch": "bld_41",        # 7x6 Route Gate Arch
    "shrine": "bld_14",           # 8x13 Purple pagoda/tower
    # Trees
    "tree_round": "tree_04",      # 4x4 classic Kanto round green tree
    "tree_pine": "tree_03",       # 4x4 pine tree
    "tree_oak": "tree_05",        # 4x4 leafy oak tree
    "tree_snow": "tree_07",       # 4x4 snowy pine
    # Assets / Props
    "sign_wood": "asset_00",      # Wooden sign
    "sign_red": "asset_01",       # Red mailbox / sign
    "sign_metal": "asset_03",     # Metal town sign
    "lamp_wood_r": "asset_15",    # Wooden street lamp
    "lamp_wood_l": "asset_16",    # Wooden street lamp
    "pokeball_statue": "asset_26",
}

# PSDK systemtag local IDs (systemtags.tsx)
SYSTAG_GRASS = 5
SYSTAG_TALL_GRASS = 6
SYSTAG_POND = 15
SYSTAG_SEA = 21
SYSTAG_JUMP_DOWN = 24
SYSTAG_STAIR_UP = 34
SYSTAG_ROAD = 47

# PSDK passages local IDs (passages.tsx)
PASSAGE_OPEN = 0
PASSAGE_BLOCK_DOWN = 1
PASSAGE_BLOCK_LEFT = 2
PASSAGE_BLOCK_RIGHT = 4
PASSAGE_BLOCK_UP = 8
PASSAGE_BLOCKED = 15


def load_prefabs(json_path: str = PREFABS_JSON) -> Dict[str, dict]:
    with open(json_path, "r", encoding="utf-8") as f:
        raw = json.load(f)
    by_id: Dict[str, dict] = {}
    for group_list in raw.values():
        for pf in group_list:
            by_id[pf["id"]] = pf
    return by_id


class KantoMapBuilder:
    """Builds PSDK-compatible Tiled (.tmx) maps using Pokemon Neuro Violet's TECH-* assets."""

    def __init__(self, width: int, height: int, seed: int = 42, template_tmx: str = TEMPLATE_TMX) -> None:
        self.width = width
        self.height = height
        self.rng = random.Random(seed)
        self.prefabs = load_prefabs()

        # Load exact layer & group order from 000 Blank_Template.tmx
        tpl_root = ET.parse(template_tmx).getroot()
        self.element_order: List[Tuple[str, dict]] = []
        self.layers: Dict[str, List[List[int]]] = {}
        for child in tpl_root:
            if child.tag == "layer":
                name = child.attrib["name"]
                attrs = dict(child.attrib)
                attrs["width"] = str(width)
                attrs["height"] = str(height)
                # Ensure unique layer keys if template has duplicate names
                if name not in self.layers:
                    self.layers[name] = [[0] * width for _ in range(height)]
                    self.element_order.append(("layer", attrs))
            elif child.tag == "group":
                self.element_order.append(("group", dict(child.attrib)))

        self.pois: Dict[str, Tuple[int, int]] = {}

    def gid(self, tileset_basename: str, local_id: int, flip_bits: int = 0) -> int:
        return (TILESET_FIRSTGID[tileset_basename] + local_id) | flip_bits

    def in_bounds(self, x: int, y: int) -> bool:
        return 0 <= x < self.width and 0 <= y < self.height

    def set_tile(self, layer_name: str, x: int, y: int, raw_gid: int) -> None:
        if self.in_bounds(x, y) and layer_name in self.layers:
            self.layers[layer_name][y][x] = raw_gid

    def get_tile(self, layer_name: str, x: int, y: int) -> int:
        if self.in_bounds(x, y) and layer_name in self.layers:
            return self.layers[layer_name][y][x]
        return 0

    def set_passage(self, x: int, y: int, mask: int) -> None:
        if not self.in_bounds(x, y):
            return
        if mask == 0:
            self.layers["passages"][y][x] = 0
        else:
            self.layers["passages"][y][x] = self.gid("passages.tsx", mask)

    def set_systemtag(self, x: int, y: int, tag_id: int) -> None:
        if not self.in_bounds(x, y):
            return
        if tag_id == 0:
            self.layers["systemtags"][y][x] = 0
        else:
            self.layers["systemtags"][y][x] = self.gid("systemtags.tsx", tag_id)

    def register_poi(self, name: str, x: int, y: int) -> None:
        self.pois[name] = (x, y)

    # ------------------------------------------------------------------
    # Terrain painting primitives
    # ------------------------------------------------------------------
    def fill_grass(
        self,
        x0: int = 0,
        y0: int = 0,
        w: Optional[int] = None,
        h: Optional[int] = None,
        accent_chance: float = 0.05,
    ) -> None:
        w = self.width if w is None else w
        h = self.height if h is None else h
        # 2x2 seamless base grass pattern from TECH-Nature.tsx (verified from 020 Route.tmx)
        base_2x2 = ((50, 51), (98, 99))
        accents = (52, 53, 54, 55, 100, 101, 102, 103)
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                if not self.in_bounds(x, y):
                    continue
                if accent_chance > 0 and self.rng.random() < accent_chance:
                    lid = self.rng.choice(accents)
                else:
                    lid = base_2x2[y % 2][x % 2]
                self.set_tile("Grass_1", x, y, self.gid("TECH-Nature.tsx", lid))

    def paint_dirt_paths(self, cells: Set[Tuple[int, int]]) -> None:
        """Autotile a set of dirt path coordinates onto Path_A_1 using TECH-Nature.tsx."""
        centers = (629, 630, 677, 678)
        for (x, y) in cells:
            if not self.in_bounds(x, y):
                continue
            n = (x, y - 1) in cells
            s = (x, y + 1) in cells
            w = (x - 1, y) in cells
            e = (x + 1, y) in cells
            nw = (x - 1, y - 1) in cells
            ne = (x + 1, y - 1) in cells
            sw = (x - 1, y + 1) in cells
            se = (x + 1, y + 1) in cells

            if not n and not w:
                lid = 625
            elif not n and not e:
                lid = 628
            elif not s and not w:
                lid = 769
            elif not s and not e:
                lid = 772
            elif not n:
                lid = 626 if (x % 2 == 0) else 627
            elif not s:
                lid = 770 if (x % 2 == 0) else 771
            elif not w:
                lid = 673 if (y % 2 == 0) else 721
            elif not e:
                lid = 676 if (y % 2 == 0) else 724
            elif not se:
                lid = 674
            elif not sw:
                lid = 675
            elif not ne:
                lid = 722
            elif not nw:
                lid = 723
            else:
                lid = self.rng.choice(centers)
            self.set_tile("Path_A_1", x, y, self.gid("TECH-Nature.tsx", lid))

    def paint_tall_grass(self, x0: int, y0: int, w: int, h: int) -> None:
        """Paint official PSDK tall grass patches (TECH-Nature 115/116/117, 163/164/165 + top tips 67/68/69)."""
        for dy in range(h):
            for dx in range(w):
                x, y = x0 + dx, y0 + dy
                if not self.in_bounds(x, y):
                    continue
                if dy == h - 1:
                    lid = 163 if dx == 0 else (165 if dx == w - 1 else 164)
                else:
                    lid = 115 if dx == 0 else (117 if dx == w - 1 else 116)
                self.set_tile("Tall_grass_A_1", x, y, self.gid("TECH-Nature.tsx", lid))
                self.set_systemtag(x, y, SYSTAG_GRASS)
        # Upper grass overhang tips on Tall_grass_2 directly north of top row (matching 020 Route.tmx)
        if y0 - 1 >= 0:
            for dx in range(w):
                x = x0 + dx
                if not self.in_bounds(x, y0 - 1):
                    continue
                tlid = 67 if dx == 0 else (69 if dx == w - 1 else 68)
                self.set_tile("Tall_grass_2", x, y0 - 1, self.gid("TECH-Nature.tsx", tlid))

    def paint_flowers(self, x0: int, y0: int, w: int, h: int, style: str = "tulip") -> None:
        """Paint complete, unclipped 4-frame animated swaying flower patches onto Plant_A_1."""
        for dy in range(h):
            for dx in range(w):
                x, y = x0 + dx, y0 + dy
                if not self.in_bounds(x, y):
                    continue
                if style == "white" or style == "anim_white" or h < 2:
                    # 5391 is a complete, self-contained 1x1 animated white flower tile
                    self.set_tile("Plant_A_1", x, y, self.gid("TECH-Animations.tsx", 5391))
                else:
                    # Tulip beds in TECH-Animations are stacked top (5208/5203) -> mid (5306/5301) -> bottom (5404/5399)
                    col_a = (dx % 2 == 0)
                    if dy == 0:
                        lid = 5208 if col_a else 5203
                    elif dy == h - 1:
                        lid = 5404 if col_a else 5399
                    else:
                        lid = 5306 if col_a else 5301
                    self.set_tile("Plant_A_1", x, y, self.gid("TECH-Animations.tsx", lid))

    def paint_water_rect(
        self,
        x0: int,
        y0: int,
        w: int,
        h: int,
        sea: bool = True,
        shore_n: bool = True,
        shore_w: bool = True,
        shore_e: bool = True,
    ) -> None:
        """Paint animated 2x2 water with shoreline banks and Surf systemtag."""
        water_2x2 = ((3235, 3236), (3333, 3334))
        tag = SYSTAG_SEA if sea else SYSTAG_POND
        for dy in range(h):
            for dx in range(w):
                x, y = x0 + dx, y0 + dy
                if not self.in_bounds(x, y):
                    continue
                wlid = water_2x2[y % 2][x % 2]
                self.set_tile("Water_1", x, y, self.gid("TECH-Animations.tsx", wlid))
                self.set_tile("Grass_1", x, y, 0)
                self.set_passage(x, y, PASSAGE_BLOCKED)
                self.set_systemtag(x, y, tag)

                # Shoreline bank on north/west/east inner edges
                if shore_n and dy == 0:
                    if shore_w and dx == 0:
                        slid = 470
                    elif shore_e and dx == w - 1:
                        slid = 472
                    else:
                        slid = 471
                    self.set_tile("River_shore_1", x, y, self.gid("TECH-Nature.tsx", slid))
                elif shore_w and dx == 0:
                    self.set_tile("River_shore_1", x, y, self.gid("TECH-Nature.tsx", 518))
                elif shore_e and dx == w - 1:
                    self.set_tile("River_shore_1", x, y, self.gid("TECH-Nature.tsx", 520))

        # Top grass overhang lip directly north of water
        if shore_n and y0 - 1 >= 0:
            for dx in range(w):
                x = x0 + dx
                if not self.in_bounds(x, y0 - 1):
                    continue
                if shore_w and dx == 0:
                    lip = 422
                elif shore_e and dx == w - 1:
                    lip = 424
                else:
                    lip = 423
                self.set_tile("River_shore_1", x, y0 - 1, self.gid("TECH-Nature.tsx", lip))

    def paint_fence_h(self, x0: int, y: int, length: int) -> None:
        """Paint a clean horizontal wooden rail fence using TECH-Assets.tsx."""
        for dx in range(length):
            x = x0 + dx
            if not self.in_bounds(x, y):
                continue
            self.set_tile("Furniture_A_1", x, y, self.gid("TECH-Assets.tsx", 215))
            self.set_passage(x, y, PASSAGE_BLOCKED)

    def paint_ledge_down(self, x0: int, y: int, length: int) -> None:
        """Paint a classic Kanto one-way jump-down ledge (TECH-Nature 133/134/135 + SYSTAG_JUMP_DOWN)."""
        for dx in range(length):
            x = x0 + dx
            if not self.in_bounds(x, y):
                continue
            lid = 133 if dx == 0 else (135 if dx == length - 1 else 134)
            self.set_tile("♦_Mnt_A_1", x, y, self.gid("TECH-Nature.tsx", lid))
            self.set_systemtag(x, y, SYSTAG_JUMP_DOWN)
            # Block walking onto ledge from south/left/right; Godot handles jumping over from north!
            self.set_passage(x, y, PASSAGE_BLOCKED)

    def paint_stone_plaza(self, x0: int, y0: int, w: int, h: int) -> None:
        """Paint a neat stone plaza from TECH-Assets.tsx (tiles 106..397)."""
        for dy in range(h):
            for dx in range(w):
                x, y = x0 + dx, y0 + dy
                if not self.in_bounds(x, y):
                    continue
                if dy == 0 and dx == 0:
                    lid = 106
                elif dy == 0 and dx == w - 1:
                    lid = 109
                elif dy == h - 1 and dx == 0:
                    lid = 394
                elif dy == h - 1 and dx == w - 1:
                    lid = 397
                elif dy == 0:
                    lid = 107 if dx % 2 == 1 else 108
                elif dy == h - 1:
                    lid = 395 if dx % 2 == 1 else 396
                elif dx == 0:
                    lid = 202 if dy % 2 == 1 else 298
                elif dx == w - 1:
                    lid = 205 if dy % 2 == 1 else 301
                else:
                    lid = 110 if (dx + dy) % 2 == 0 else 111
                self.set_tile("Path_B_1", x, y, self.gid("TECH-Assets.tsx", lid))

    # ------------------------------------------------------------------
    # Prefab stamping (buildings, trees, signs, lamps, rocks)
    # ------------------------------------------------------------------
    def resolve_prefab_id(self, name_or_id: str) -> str:
        return PREFAB_ALIASES.get(name_or_id, name_or_id)

    def stamp_prefab(self, name_or_id: str, x0: int, y0: int, set_passages: bool = True) -> dict:
        pid = self.resolve_prefab_id(name_or_id)
        pf = self.prefabs[pid]
        for lname, entries in pf["layers"].items():
            if lname == "passages" and not set_passages:
                continue
            if lname not in self.layers:
                continue
            for dx, dy, ts_name, lid, fl in entries:
                tx, ty = x0 + dx, y0 + dy
                if not self.in_bounds(tx, ty):
                    continue
                # Preserve existing passages when stamping non-blocking shadow tiles
                if lname == "passages":
                    if lid != 0:
                        self.set_tile(lname, tx, ty, self.gid(ts_name, lid, fl))
                else:
                    self.set_tile(lname, tx, ty, self.gid(ts_name, lid, fl))
        return pf

    def stamp_tree_forest(
        self,
        rect_x0: int,
        rect_y0: int,
        rect_w: int,
        rect_h: int,
        tree_id: str = "tree_round",
        exclude_rects: Optional[List[Tuple[int, int, int, int]]] = None,
    ) -> None:
        """Stamp dense overlapping Pokemon forest trees on a 2x2 grid."""
        exclude_rects = exclude_rects or []
        pid = self.resolve_prefab_id(tree_id)
        pf = self.prefabs[pid]

        def is_excluded(tx: int, ty: int) -> bool:
            # Tree trunk occupies (tx+1..tx+2, ty+2..ty+3) for a 4x4 tree
            for ex, ey, ew, eh in exclude_rects:
                if tx + 2 >= ex and tx + 1 < ex + ew and ty + 3 >= ey and ty + 2 < ey + eh:
                    return True
            return False

        # Stamp top-to-bottom so southern canopies cleanly overlap northern trunks
        for ty in range(rect_y0, rect_y0 + rect_h, 2):
            for tx in range(rect_x0, rect_x0 + rect_w, 2):
                if is_excluded(tx, ty):
                    continue
                self.stamp_prefab(pid, tx, ty, set_passages=True)

    def apply_borders(self, margin: int = 1) -> None:
        """Apply PSDK map Borders layer around the map perimeter."""
        for y in range(self.height):
            for x in range(self.width):
                if x < margin or x >= self.width - margin or y < margin or y >= self.height - margin:
                    if x == 0 and y == 0:
                        lid = 0
                    elif x == self.width - 1 and y == 0:
                        lid = 2
                    elif x == 0 and y == self.height - 1:
                        lid = 40
                    elif x == self.width - 1 and y == self.height - 1:
                        lid = 42
                    elif y == 0:
                        lid = 1
                    elif y == self.height - 1:
                        lid = 41
                    elif x == 0:
                        lid = 20
                    elif x == self.width - 1:
                        lid = 22
                    else:
                        lid = 21
                    self.set_tile("Borders", x, y, self.gid("TECH-borders.tsx", lid))

    # ------------------------------------------------------------------
    # Serialization to Tiled .tmx
    # ------------------------------------------------------------------
    def save(self, out_tmx_path: str) -> None:
        os.makedirs(os.path.dirname(os.path.abspath(out_tmx_path)), exist_ok=True)
        lines: List[str] = [
            '<?xml version="1.0" encoding="UTF-8"?>',
            f'<map version="1.10" tiledversion="1.11.0" orientation="orthogonal" renderorder="right-down" '
            f'compressionlevel="0" width="{self.width}" height="{self.height}" tilewidth="32" tileheight="32" '
            f'infinite="0" nextlayerid="300" nextobjectid="1">',
        ]
        for fg, src in STANDARD_TILESETS:
            lines.append(f' <tileset firstgid="{fg}" source="{src}"/>')

        for kind, attrs in self.element_order:
            if kind == "group":
                attr_str = " ".join(f'{k}="{v}"' for k, v in attrs.items())
                lines.append(f" <group {attr_str}/>")
            else:
                name = attrs["name"]
                grid = self.layers[name]
                attr_str = " ".join(f'{k}="{v}"' for k, v in attrs.items())
                lines.append(f" <layer {attr_str}>")
                lines.append('  <data encoding="csv">')
                for r_idx, row in enumerate(grid):
                    row_str = ",".join(str(v) for v in row)
                    if r_idx < self.height - 1:
                        row_str += ","
                    lines.append(row_str)
                lines.append("</data>")
                lines.append(" </layer>")

        lines.append("</map>")
        with open(out_tmx_path, "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")
