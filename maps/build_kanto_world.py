"""Builds ONE unified seamless West Kanto map (72x128 tiles = 2304x4096 px):
Pallet Town <-> Route 1 <-> Viridian City <-> Route 22 (West)
                                          <-> Route 2 <-> Viridian Forest <-> Pewter City (North)
Includes HM field obstacles (Cut trees, Rock Smash rocks, Surf water) and Kanto-only tall grass!"""
from __future__ import annotations

import os
import shutil
import sys

sys.path.insert(0, "/home/antigravity/pokemon-nv/engine")

from builder import KantoMapBuilder
from godot_exporter import export_tmx_to_godot
from validator import validate_tmx

TMX_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/Data/Tiled/Maps"
GFX_CHAR_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/graphics/characters"
GODOT_DIR = "/home/antigravity/pokemon-nv/godot_project"

# Unified 72 x 128 grid (2304 x 4096 px -> 100% WebGL2 Android safe!):
#   East column (x = 28..71, width 44):
#     y =   0 ..  21 : Pewter City     (44 x 22)
#     y =  22 ..  41 : Viridian Forest (44 x 20)
#     y =  42 ..  55 : Route 2         (44 x 14)
#     y =  56 ..  85 : Viridian City   (44 x 30)
#     y =  86 .. 103 : Route 1         (44 x 18)
#     y = 104 .. 127 : Pallet Town     (44 x 24)
#   West wing (x = 0..27, width 28):
#     y =  60 ..  81 : Route 22        (28 x 22, directly connected to Viridian West exit!)
EX = 28  # X-offset of main Kanto north-south spine (x=28..71)
PEWTER_Y = 0
FOREST_Y = 22
ROUTE2_Y = 42
VIRIDIAN_Y = 56
ROUTE1_Y = 86
PALLET_Y = 104
ROUTE22_Y = 60


def _add_rect(cells: set, x0: int, y0: int, w: int, h: int) -> None:
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            cells.add((x, y))


def build_kanto_west() -> KantoMapBuilder:
    m = KantoMapBuilder(width=72, height=128, seed=151)
    m.fill_grass(0, 0, m.width, m.height, accent_chance=0.05)

    # ============================================================
    # WATER (Pallet South Sea, Viridian Pond, Route 22 Pond -> HM03 SURF!)
    # ============================================================
    m.paint_water_rect(x0=EX + 16, y0=PALLET_Y + 19, w=12, h=5, sea=True, shore_n=True, shore_w=True, shore_e=True)
    m.paint_water_rect(x0=EX + 6,  y0=VIRIDIAN_Y + 21, w=8, h=5, sea=False, shore_n=True, shore_w=True, shore_e=True)
    m.paint_water_rect(x0=10,      y0=ROUTE22_Y + 13, w=6, h=4, sea=False, shore_n=True, shore_w=True, shore_e=True)

    # ============================================================
    # CONTINUOUS DIRT ROAD NETWORK (Pallet -> Route 1 -> Viridian -> Route 22 / Route 2 -> Forest -> Pewter!)
    # ============================================================
    paths = set()

    # --- Pewter City (y=0..21) ---
    _add_rect(paths, EX + 20, PEWTER_Y + 14, 4, 8)   # South entrance from Viridian Forest (x=48..51)
    _add_rect(paths, EX + 8,  PEWTER_Y + 13, 28, 3)  # Main East-West Pewter Avenue
    _add_rect(paths, EX + 20, PEWTER_Y + 6,  4, 9)   # North Museum approach
    _add_rect(paths, EX + 32, PEWTER_Y + 13, 12, 3)  # East exit toward Route 3

    # --- Viridian Forest (y=22..41) ---
    _add_rect(paths, EX + 20, FOREST_Y + 0,  4, 5)   # North exit to Pewter City
    _add_rect(paths, EX + 12, FOREST_Y + 4,  12, 3)  # North bend
    _add_rect(paths, EX + 12, FOREST_Y + 5,  3, 10)  # West forest trail
    _add_rect(paths, EX + 12, FOREST_Y + 13, 18, 3)  # Mid forest clearing
    _add_rect(paths, EX + 27, FOREST_Y + 8,  3, 8)   # East forest loop
    _add_rect(paths, EX + 20, FOREST_Y + 15, 4, 5)   # South entrance from Route 2

    # --- Route 2 (y=42..55) ---
    _add_rect(paths, EX + 20, ROUTE2_Y + 0,  4, 14)  # Main straight north-south road (x=48..51)
    _add_rect(paths, EX + 23, ROUTE2_Y + 6,  11, 3)  # East Cut-tree shortcut lane!
    _add_rect(paths, EX + 31, ROUTE2_Y + 6,  3, 8)   # East side path down

    # --- Viridian City (y=56..85) ---
    _add_rect(paths, EX + 20, VIRIDIAN_Y + 0,  4, 30)  # Full North-South Central Avenue (x=48..51)
    _add_rect(paths, EX + 0,  VIRIDIAN_Y + 14, 36, 3)  # Mid East-West Avenue (connects directly to Route 22!)
    _add_rect(paths, EX + 15, VIRIDIAN_Y + 23, 17, 3)  # South Pokemon Center boulevard
    _add_rect(paths, EX + 23, VIRIDIAN_Y + 9,  12, 3)  # Gym plaza approach

    # --- Route 22 (West of Viridian, x=0..27, y=60..81) ---
    _add_rect(paths, 4,  ROUTE22_Y + 10, 24, 3)  # Main West road connecting into Viridian (y=70..72)
    _add_rect(paths, 4,  ROUTE22_Y + 4,  4, 9)   # North bend toward Indigo League Gate

    # --- Route 1 (y=86..103) ---
    _add_rect(paths, EX + 20, ROUTE1_Y + 0,  4, 6)   # North exit to Viridian City
    _add_rect(paths, EX + 13, ROUTE1_Y + 5,  11, 3)  # Upper bend
    _add_rect(paths, EX + 13, ROUTE1_Y + 6,  3, 7)   # West lane
    _add_rect(paths, EX + 13, ROUTE1_Y + 11, 15, 3)  # Lower east-west connector
    _add_rect(paths, EX + 20, ROUTE1_Y + 12, 4, 6)   # South entrance to Pallet Town

    # --- Pallet Town (y=104..127) ---
    _add_rect(paths, EX + 20, PALLET_Y + 4,  4, 9)   # North exit (tall grass strip at PALLET_Y+0..3)
    _add_rect(paths, EX + 10, PALLET_Y + 10, 24, 3)  # Main east-west boulevard
    _add_rect(paths, EX + 10, PALLET_Y + 11, 3, 7)   # West lane
    _add_rect(paths, EX + 10, PALLET_Y + 16, 24, 3)  # South lane
    _add_rect(paths, EX + 25, PALLET_Y + 11, 4, 7)   # East lane to Oak's Lab

    m.paint_dirt_paths(paths)

    # ============================================================
    # STONE PLAZAS
    # ============================================================
    m.paint_stone_plaza(EX + 11, PEWTER_Y + 12, 7, 3)    # Pewter Pokemon Center
    m.paint_stone_plaza(EX + 25, PEWTER_Y + 12, 9, 3)    # Pewter Gym plaza
    m.paint_stone_plaza(EX + 17, VIRIDIAN_Y + 22, 9, 3)  # Viridian Pokemon Center
    m.paint_stone_plaza(EX + 29, VIRIDIAN_Y + 15, 6, 3)  # Viridian Poke Mart
    m.paint_stone_plaza(EX + 26, VIRIDIAN_Y + 8,  10, 3) # Viridian Gym
    m.paint_stone_plaza(EX + 24, PALLET_Y + 16, 8, 3)    # Prof. Oak Lab plaza

    # ============================================================
    # UNIFIED FOREST BORDERS (Seamless open corridors!)
    # ============================================================
    m.stamp_tree_forest(
        rect_x0=-1,
        rect_y0=-1,
        rect_w=m.width + 2,
        rect_h=m.height + 2,
        tree_id="tree_round",
        exclude_rects=[
            # Pewter City clearing + corridors
            (EX + 5,  PEWTER_Y + 3,  34, 17),
            (EX + 19, PEWTER_Y + 18, 6, 8),   # Pewter <-> Viridian Forest
            (EX + 34, PEWTER_Y + 12, 10, 5),  # East Route 3 approach
            # Viridian Forest clearing + corridors
            (EX + 6,  FOREST_Y + 2,  32, 16),
            (EX + 19, FOREST_Y + 16, 6, 8),   # Viridian Forest <-> Route 2
            # Route 2 clearing + corridors
            (EX + 7,  ROUTE2_Y + 2,  30, 11),
            (EX + 19, ROUTE2_Y + 10, 6, 8),   # Route 2 <-> Viridian City
            # Viridian City clearing + corridors
            (EX + 5,  VIRIDIAN_Y + 3, 34, 24),
            (EX + 19, VIRIDIAN_Y + 25, 6, 8), # Viridian City <-> Route 1
            # Route 22 clearing + West corridor into Viridian City
            (3,       ROUTE22_Y + 3, 25, 16),
            (22,      VIRIDIAN_Y + 13, 12, 5),# Seamless Viridian <-> Route 22!
            # Route 1 clearing + corridors
            (EX + 7,  ROUTE1_Y + 2,  30, 14),
            (EX + 19, ROUTE1_Y + 13, 6, 10),  # Route 1 <-> Pallet Town
            # Pallet Town clearing + South Sea
            (EX + 7,  PALLET_Y + 4,  30, 15),
            (EX + 15, PALLET_Y + 18, 14, 7),
        ],
    )

    # Extra Viridian Forest interior tree clusters for authentic forest feel
    for tx, ty in [
        (EX + 16, FOREST_Y + 8), (EX + 18, FOREST_Y + 8),
        (EX + 22, FOREST_Y + 9), (EX + 24, FOREST_Y + 9),
        (EX + 8,  FOREST_Y + 11), (EX + 32, FOREST_Y + 11),
    ]:
        m.stamp_prefab("tree_round", tx, ty)

    # ============================================================
    # TALL GRASS PATCHES (ONLY KANTO POKEMON! Tighter hitbox!)
    # ============================================================
    # Pallet Town north entrance
    m.paint_tall_grass(EX + 20, PALLET_Y + 0, 4, 4)
    # Route 1
    m.paint_tall_grass(EX + 8,  ROUTE1_Y + 12, 5, 4)
    m.paint_tall_grass(EX + 25, ROUTE1_Y + 6,  7, 5)
    m.paint_tall_grass(EX + 8,  ROUTE1_Y + 3,  5, 4)
    # Route 22 (West of Viridian)
    m.paint_tall_grass(17, ROUTE22_Y + 4,  8, 5)
    m.paint_tall_grass(18, ROUTE22_Y + 13, 7, 5)
    # Route 2
    m.paint_tall_grass(EX + 9,  ROUTE2_Y + 4,  9, 6)
    m.paint_tall_grass(EX + 26, ROUTE2_Y + 3,  6, 4)
    # Viridian Forest (lush bug/Pikachu grass!)
    m.paint_tall_grass(EX + 7,  FOREST_Y + 3,  5, 6)
    m.paint_tall_grass(EX + 28, FOREST_Y + 3,  7, 5)
    m.paint_tall_grass(EX + 15, FOREST_Y + 11, 7, 3)
    m.paint_tall_grass(EX + 30, FOREST_Y + 13, 6, 4)

    # ============================================================
    # ROUTE 1 & ROUTE 22 ONE-WAY JUMP-DOWN LEDGES
    # ============================================================
    m.paint_ledge_down(EX + 15, ROUTE1_Y + 9, 5)
    m.paint_ledge_down(EX + 25, ROUTE1_Y + 13, 6)
    m.paint_ledge_down(9, ROUTE22_Y + 9, 6)

    # ============================================================
    # BUILDINGS (Pewter City, Viridian City, Pallet Town)
    # ============================================================
    # Pewter City
    m.stamp_prefab("pokecenter",      EX + 11, PEWTER_Y + 6)   # Pewter Pokemon Center
    m.stamp_prefab("bld_31",          EX + 25, PEWTER_Y + 5)   # Pewter Gym (Brock!)
    m.stamp_prefab("pokemart",        EX + 34, PEWTER_Y + 6)   # Pewter Poke Mart
    m.stamp_prefab("house_large_red", EX + 18, PEWTER_Y + 1)   # Pewter Science Museum (north)

    # Viridian City
    m.stamp_prefab("pokecenter",      EX + 18, VIRIDIAN_Y + 16)
    m.stamp_prefab("pokemart",        EX + 29, VIRIDIAN_Y + 10)
    m.stamp_prefab("bld_31",          EX + 27, VIRIDIAN_Y + 2)
    m.stamp_prefab("house_large_red", EX + 8,  VIRIDIAN_Y + 7)

    # Pallet Town
    m.stamp_prefab("house_red",  EX + 11, PALLET_Y + 5)
    m.stamp_prefab("house_blue", EX + 25, PALLET_Y + 5)
    m.stamp_prefab("lab_oak",    EX + 25, PALLET_Y + 11)

    # ============================================================
    # FLOWERS, FENCES & SIGNS
    # ============================================================
    m.paint_flowers(EX + 13, PALLET_Y + 13, 5, 2, style="tulip")
    m.paint_flowers(EX + 6,  VIRIDIAN_Y + 18, 5, 2, style="tulip")
    m.paint_flowers(EX + 7,  PEWTER_Y + 16, 4, 2, style="white")
    m.paint_fence_h(EX + 13, PALLET_Y + 12, 5)
    m.paint_fence_h(EX + 6,  VIRIDIAN_Y + 20, 8)
    m.stamp_prefab("sign_metal", EX + 19, PALLET_Y + 12)
    m.stamp_prefab("sign_wood",  EX + 19, ROUTE1_Y + 13)
    m.stamp_prefab("sign_metal", EX + 25, VIRIDIAN_Y + 25)
    m.stamp_prefab("sign_wood",  EX + 25, ROUTE2_Y + 9)
    m.stamp_prefab("sign_wood",  EX + 19, FOREST_Y + 16)
    m.stamp_prefab("sign_metal", EX + 25, PEWTER_Y + 16)
    m.stamp_prefab("sign_wood",  24,      ROUTE22_Y + 9)

    m.apply_borders(margin=1)

    # Register POIs for full end-to-end BFS validation across ALL 7 connected areas!
    m.register_poi("pallet_spawn",    EX + 21, PALLET_Y + 11)
    m.register_poi("route1_mid",      EX + 14, ROUTE1_Y + 10)
    m.register_poi("viridian_center", EX + 21, VIRIDIAN_Y + 23)
    m.register_poi("route22_west",    6,       ROUTE22_Y + 11)
    m.register_poi("route2_mid",      EX + 21, ROUTE2_Y + 7)
    m.register_poi("viridian_forest", EX + 13, FOREST_Y + 10)
    m.register_poi("pewter_center",   EX + 14, PEWTER_Y + 14)
    m.register_poi("pewter_gym",      EX + 29, PEWTER_Y + 14)
    return m


def main() -> None:
    sprites_out = os.path.join(GODOT_DIR, "assets", "sprites")
    os.makedirs(sprites_out, exist_ok=True)
    for fn in ["npc_clerk.png", "npc_nurse-01.png", "npc_boy.png", "npc_lass-01.png", "npc_prof-oak.png", "npc_blue.png"]:
        src = os.path.join(GFX_CHAR_DIR, fn)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(sprites_out, fn))

    # ONLY KANTO POKEMON in every single zone!
    pallet_enc = [
        {"id": "pidgey",    "min_lv": 2, "max_lv": 4, "weight": 32},
        {"id": "rattata",   "min_lv": 2, "max_lv": 4, "weight": 28},
        {"id": "caterpie",  "min_lv": 2, "max_lv": 4, "weight": 14},
        {"id": "weedle",    "min_lv": 2, "max_lv": 4, "weight": 12},
        {"id": "oddish",    "min_lv": 3, "max_lv": 4, "weight": 8},
        {"id": "pikachu",   "min_lv": 3, "max_lv": 5, "weight": 6},
    ]
    route1_enc = [
        {"id": "pidgey",    "min_lv": 2, "max_lv": 5, "weight": 42},
        {"id": "rattata",   "min_lv": 2, "max_lv": 5, "weight": 38},
        {"id": "spearow",   "min_lv": 3, "max_lv": 5, "weight": 10},
        {"id": "caterpie",  "min_lv": 2, "max_lv": 4, "weight": 5},
        {"id": "pikachu",   "min_lv": 3, "max_lv": 5, "weight": 5},
    ]
    route22_enc = [
        {"id": "rattata",   "min_lv": 3, "max_lv": 5, "weight": 25},
        {"id": "spearow",   "min_lv": 3, "max_lv": 5, "weight": 20},
        {"id": "nidoran_f", "min_lv": 3, "max_lv": 5, "weight": 20},
        {"id": "nidoran_m", "min_lv": 3, "max_lv": 5, "weight": 20},
        {"id": "mankey",    "min_lv": 3, "max_lv": 5, "weight": 15},
    ]
    route2_enc = [
        {"id": "pidgey",    "min_lv": 3, "max_lv": 6, "weight": 30},
        {"id": "rattata",   "min_lv": 3, "max_lv": 6, "weight": 25},
        {"id": "caterpie",  "min_lv": 3, "max_lv": 5, "weight": 18},
        {"id": "weedle",    "min_lv": 3, "max_lv": 5, "weight": 17},
        {"id": "oddish",    "min_lv": 4, "max_lv": 6, "weight": 10},
    ]
    forest_enc = [
        {"id": "caterpie",  "min_lv": 3, "max_lv": 6, "weight": 28},
        {"id": "weedle",    "min_lv": 3, "max_lv": 6, "weight": 28},
        {"id": "metapod",   "min_lv": 4, "max_lv": 6, "weight": 14},
        {"id": "kakuna",    "min_lv": 4, "max_lv": 6, "weight": 14},
        {"id": "pikachu",   "min_lv": 4, "max_lv": 6, "weight": 10},
        {"id": "pidgey",    "min_lv": 4, "max_lv": 6, "weight": 6},
    ]

    zones = [
        {"id": "pewter_city",     "name": "Cidade de Pewter",    "bgm": "viridian_city", "x_min": EX, "x_max": 71, "y_min": 0,  "y_max": 21,  "encounters": route2_enc},
        {"id": "viridian_forest", "name": "Floresta de Viridian","bgm": "route_1",       "x_min": EX, "x_max": 71, "y_min": 22, "y_max": 41,  "encounters": forest_enc},
        {"id": "route_2",         "name": "Rota 2",              "bgm": "route_1",       "x_min": EX, "x_max": 71, "y_min": 42, "y_max": 55,  "encounters": route2_enc},
        {"id": "route_22",        "name": "Rota 22",             "bgm": "route_1",       "x_min": 0,  "x_max": EX-1,"y_min": 56, "y_max": 85,  "encounters": route22_enc},
        {"id": "viridian_city",   "name": "Cidade de Viridian",  "bgm": "viridian_city", "x_min": EX, "x_max": 71, "y_min": 56, "y_max": 85,  "encounters": route1_enc},
        {"id": "route_1",         "name": "Rota 1",              "bgm": "route_1",       "x_min": EX, "x_max": 71, "y_min": 86, "y_max": 103, "encounters": route1_enc},
        {"id": "pallet_town",     "name": "Cidade de Pallet",    "bgm": "pallet_town",   "x_min": EX, "x_max": 71, "y_min": 104,"y_max": 127, "encounters": pallet_enc},
    ]

    # Interactive HM Field Obstacles (Cut trees + Rock Smash rocks; Surf uses water systemtags 15/21!)
    hm_obstacles = [
        {"id": "cut_route2_1",   "type": "cut",        "move": "cut",        "x": EX + 25, "y": ROUTE2_Y + 7},
        {"id": "cut_viridian_1", "type": "cut",        "move": "cut",        "x": EX + 15, "y": VIRIDIAN_Y + 19},
        {"id": "cut_forest_1",   "type": "cut",        "move": "cut",        "x": EX + 25, "y": FOREST_Y + 14},
        {"id": "rock_route22_1", "type": "rock_smash", "move": "rock_smash", "x": 15,      "y": ROUTE22_Y + 11},
        {"id": "rock_pewter_1",  "type": "rock_smash", "move": "rock_smash", "x": EX + 35, "y": PEWTER_Y + 14},
    ]

    world = build_kanto_west()
    tmx_path = os.path.join(TMX_DIR, "100 KantoWest.tmx")
    world.save(tmx_path)
    print("KANTO WEST EXPANDED:", validate_tmx(tmx_path, pois=world.pois).summary())

    export_tmx_to_godot(
        tmx_path=tmx_path,
        out_dir=os.path.join(GODOT_DIR, "assets/maps/kanto_west"),
        map_id="kanto_west",
        display_name="Cidade de Pallet",
        spawn=[EX + 21, PALLET_Y + 11],
        encounters=route1_enc,
        zones=zones,
        hm_obstacles=hm_obstacles,
        warps=[],
        interactables=[
            {"x": EX + 19, "y": PALLET_Y + 12,   "lines": ["CIDADE DE PALLET", "As cores da sua jornada aguardam!"]},
            {"x": EX + 19, "y": ROUTE1_Y + 13,   "lines": ["ROTA 1", "Sul: Pallet | Norte: Cidade de Viridian"]},
            {"x": EX + 25, "y": VIRIDIAN_Y + 25, "lines": ["CIDADE DE VIRIDIAN", "O Paraiso Eternamente Verde!"]},
            {"x": 24,      "y": ROUTE22_Y + 9,   "lines": ["ROTA 22", "Oeste rumo a Liga Pokemon! Lar de Nidoran e Mankey."]},
            {"x": EX + 25, "y": ROUTE2_Y + 9,    "lines": ["ROTA 2", "Norte: Floresta de Viridian e Cidade de Pewter! Dica: Arvores finas podem ser cortadas com HM01 Cut!"]},
            {"x": EX + 19, "y": FOREST_Y + 16,   "lines": ["FLORESTA DE VIRIDIAN", "Cuidado com Caterpie, Weedle e Pikachus selvagens!"]},
            {"x": EX + 25, "y": PEWTER_Y + 16,   "lines": ["CIDADE DE PEWTER", "Cidade de Pedra Cinza! Ginasio de Brock ao norte!"]},
        ],
        npcs=[
            {
                "id": "prof_oak", "name": "Prof. Carvalho", "sprite": "res://assets/sprites/npc_prof-oak.png",
                "x": EX + 27, "y": PALLET_Y + 17, "dir": "down",
                "lines": [
                    "Prof. Carvalho: Ola! Agora voce pode caminhar de Pallet ate a Cidade de Pewter sem nenhuma tela de loading!",
                    "Capture Pokemon de Kanto nas rotas e complete sua Pokedex oficial!",
                ],
            },
            {
                "id": "rival_blue", "name": "Blue", "sprite": "res://assets/sprites/npc_blue.png",
                "x": EX + 28, "y": PALLET_Y + 11, "dir": "left",
                "lines": [
                    "Blue: Ei! Ja explorou a Rota 22 a oeste de Viridian e a Floresta de Viridian ao norte?",
                    "Dizem que tem Pikachu selvagem na Floresta de Viridian!",
                ],
            },
            {
                "id": "nurse_joy", "name": "Enfermeira Joy", "sprite": "res://assets/sprites/npc_nurse-01.png",
                "x": EX + 21, "y": VIRIDIAN_Y + 23, "dir": "down",
                "lines": [
                    "Enfermeira Joy: Bem-vindo ao Centro Pokemon de Viridian!",
                    "Deixe-me cuidar dos seus Pokemon rapidinho...",
                ],
            },
            {
                "id": "route1_boy", "name": "Jovem", "sprite": "res://assets/sprites/npc_boy.png",
                "x": EX + 15, "y": ROUTE1_Y + 11, "dir": "down",
                "lines": [
                    "Jovem: Se um Pokemon seu aprender HM01 Cut ou HM03 Surf, fique de frente para a arvore ou agua e aperte A ou ative pelo Menu!",
                ],
            },
            {
                "id": "forest_catcher", "name": "Cacador de Insetos", "sprite": "res://assets/sprites/npc_boy.png",
                "x": EX + 14, "y": FOREST_Y + 14, "dir": "right",
                "lines": [
                    "Cacador de Insetos: A Floresta de Viridian e cheia de Caterpie, Metapod, Weedle, Kakuna e ate Pikachu!",
                ],
            },
            {
                "id": "pewter_nurse", "name": "Enfermeira Joy", "sprite": "res://assets/sprites/npc_nurse-01.png",
                "x": EX + 14, "y": PEWTER_Y + 13, "dir": "down",
                "lines": [
                    "Enfermeira Joy: Bem-vindo a Cidade de Pewter! Vou curar todo o seu time agora mesmo!",
                ],
            },
            {
                "id": "pewter_guide", "name": "Guia do Ginasio", "sprite": "res://assets/sprites/npc_clerk.png",
                "x": EX + 29, "y": PEWTER_Y + 13, "dir": "down",
                "lines": [
                    "Guia: Bem-vindo ao Ginasio de Pewter! Brock e especialista em Pokemon do tipo Pedra!",
                    "Dica: Bulbasaur e Squirtle tem grande vantagem aqui!",
                ],
            },
        ],
    )
    print("Expanded seamless West Kanto (Pallet -> Pewter + Route 22) exported!")


if __name__ == "__main__":
    main()
