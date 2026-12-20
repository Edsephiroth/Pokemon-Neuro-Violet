"""Builds HGSS/FireRed-inspired Kanto maps ONLY up to Viridian Forest:
  1. kanto_west (44x126 seamless): Pallet Town <-> Route 1 <-> Viridian City <-> Route 2 South
  2. viridian_forest (48x54 separate warp map): Larger, dense winding forest with dark canopy atmosphere!
"""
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

# Map 1: kanto_west (44 x 126 = 1408 x 4032 px -> WebGL2 Android safe!)
ROUTE2_Y = 0      # y =   0 ..  17 (18 tall)
VIRIDIAN_Y = 18   # y =  18 ..  53 (36 tall)
ROUTE1_Y = 54     # y =  54 ..  93 (40 tall)
PALLET_Y = 94     # y =  94 .. 125 (32 tall)


def _add_rect(cells: set, x0: int, y0: int, w: int, h: int) -> None:
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            cells.add((x, y))


def build_kanto_west() -> KantoMapBuilder:
    m = KantoMapBuilder(width=44, height=126, seed=151)
    m.fill_grass(0, 0, m.width, m.height, accent_chance=0.06)

    # ============================================================
    # WATER (HGSS/FireRed Pallet South Sea + Viridian Southwest Pond)
    # ============================================================
    m.paint_water_rect(x0=16, y0=PALLET_Y + 25, w=12, h=7, sea=True, shore_n=True, shore_w=True, shore_e=True)
    m.paint_water_rect(x0=6,  y0=VIRIDIAN_Y + 24, w=9, h=7, sea=False, shore_n=True, shore_w=True, shore_e=True)

    # ============================================================
    # HGSS / FIRERED KANTO ROAD NETWORK (Seamless Pallet -> Route 1 -> Viridian -> Route 2)
    # ============================================================
    paths = set()

    # --- Route 2 South (y = 0..17) ---
    _add_rect(paths, 20, ROUTE2_Y + 0,  4, 18)  # Main north road into Viridian Forest Gate (x=20..23)
    _add_rect(paths, 13, ROUTE2_Y + 8,  10, 3)  # West clearing approach
    _add_rect(paths, 23, ROUTE2_Y + 6,  9, 3)   # East meadow trail

    # --- Viridian City (y = 18..53) ---
    _add_rect(paths, 20, VIRIDIAN_Y + 0,  4, 36)  # Central North-South Avenue
    _add_rect(paths, 15, VIRIDIAN_Y + 26, 17, 3)  # South boulevard (Pokemon Center)
    _add_rect(paths, 8,  VIRIDIAN_Y + 17, 28, 3)  # Mid East-West Avenue (School -> Mart)
    _add_rect(paths, 23, VIRIDIAN_Y + 11, 13, 3)  # Northeast Gym approach

    # --- Route 1 (y = 54..93, faithful FireRed winding valley!) ---
    _add_rect(paths, 20, ROUTE1_Y + 0,  4, 10)  # North entrance from Viridian City
    _add_rect(paths, 13, ROUTE1_Y + 8,  11, 3)  # Upper west bend
    _add_rect(paths, 13, ROUTE1_Y + 9,  3, 12)  # West descending lane
    _add_rect(paths, 13, ROUTE1_Y + 19, 17, 3)  # Central east-west avenue
    _add_rect(paths, 27, ROUTE1_Y + 19, 3, 12)  # East descending lane
    _add_rect(paths, 20, ROUTE1_Y + 29, 10, 3)  # Lower east bend
    _add_rect(paths, 20, ROUTE1_Y + 30, 4, 10)  # South entrance to Pallet Town

    # --- Pallet Town (y = 94..125, faithful FireRed/HGSS layout!) ---
    _add_rect(paths, 20, PALLET_Y + 4,  4, 10)  # North exit (tall grass strip at PALLET_Y+0..3)
    _add_rect(paths, 11, PALLET_Y + 12, 22, 3)  # Main east-west boulevard
    _add_rect(paths, 13, PALLET_Y + 10, 3, 3)   # Red's house walkway
    _add_rect(paths, 27, PALLET_Y + 10, 3, 3)   # Blue's house walkway
    _add_rect(paths, 11, PALLET_Y + 12, 3, 11)  # West garden lane
    _add_rect(paths, 11, PALLET_Y + 21, 22, 3)  # South overlook lane
    _add_rect(paths, 25, PALLET_Y + 12, 4, 11)  # East lane to Prof. Oak's Lab
    _add_rect(paths, 19, PALLET_Y + 22, 4, 3)   # South coastal pier approach

    m.paint_dirt_paths(paths)

    # ============================================================
    # HGSS STONE PLAZAS
    # ============================================================
    m.paint_stone_plaza(19, ROUTE2_Y + 0,   6, 3)  # Viridian Forest Gate entrance plaza
    m.paint_stone_plaza(17, VIRIDIAN_Y + 25, 9, 3) # Viridian Pokemon Center plaza
    m.paint_stone_plaza(28, VIRIDIAN_Y + 18, 7, 3) # Viridian Poke Mart plaza
    m.paint_stone_plaza(26, VIRIDIAN_Y + 10, 11, 3)# Viridian Gym plaza
    m.paint_stone_plaza(23, PALLET_Y + 21,   9, 3) # Prof. Oak Lab plaza

    # ============================================================
    # DENSE HGSS FOREST BORDERS (Seamless corridors!)
    # ============================================================
    m.stamp_tree_forest(
        rect_x0=-1,
        rect_y0=-1,
        rect_w=m.width + 2,
        rect_h=m.height + 2,
        tree_id="tree_round",
        exclude_rects=[
            # Route 2 South clearing + North gate opening
            (6,  ROUTE2_Y + 2,   32, 14),
            (19, ROUTE2_Y + 0,   6, 6),
            (19, ROUTE2_Y + 13,  6, 9),   # Route 2 <-> Viridian
            # Viridian City clearing
            (5,  VIRIDIAN_Y + 3, 34, 29),
            (19, VIRIDIAN_Y + 30, 6, 9),  # Viridian <-> Route 1
            # Route 1 valley
            (7,  ROUTE1_Y + 3,   30, 34),
            (19, ROUTE1_Y + 34,  6, 11),  # Route 1 <-> Pallet Town
            # Pallet Town clearing + South Sea bay
            (7,  PALLET_Y + 4,   30, 21),
            (15, PALLET_Y + 24,  14, 9),
        ],
    )

    # Scenic HGSS interior tree clusters on Route 1 & Route 2
    for tx, ty in [
        (19, ROUTE1_Y + 23), (21, ROUTE1_Y + 23),
        (25, ROUTE1_Y + 12), (27, ROUTE1_Y + 12),
        (9,  ROUTE1_Y + 25), (32, ROUTE1_Y + 25),
        (10, ROUTE2_Y + 4),  (31, ROUTE2_Y + 11),
    ]:
        m.stamp_prefab("tree_round", tx, ty)

    # ============================================================
    # TALL GRASS PATCHES (ONLY KANTO POKEMON, tighter hitbox!)
    # ============================================================
    # Pallet Town north entrance
    m.paint_tall_grass(20, PALLET_Y + 0, 4, 4)
    # Route 1 patches
    m.paint_tall_grass(8,  ROUTE1_Y + 29, 8, 5)
    m.paint_tall_grass(25, ROUTE1_Y + 24, 8, 4)
    m.paint_tall_grass(17, ROUTE1_Y + 13, 8, 5)
    m.paint_tall_grass(25, ROUTE1_Y + 5,  8, 5)
    m.paint_tall_grass(8,  ROUTE1_Y + 5,  8, 5)
    # Route 2 South patches
    m.paint_tall_grass(8,  ROUTE2_Y + 9,  8, 6)
    m.paint_tall_grass(26, ROUTE2_Y + 8,  8, 5)

    # ============================================================
    # CLASSIC KANTO ONE-WAY JUMP-DOWN LEDGES (Route 1)
    # ============================================================
    m.paint_ledge_down(8,  ROUTE1_Y + 23, 5)
    m.paint_ledge_down(18, ROUTE1_Y + 28, 6)
    m.paint_ledge_down(25, ROUTE1_Y + 17, 7)
    m.paint_ledge_down(18, ROUTE1_Y + 10, 6)

    # ============================================================
    # ICONIC BUILDINGS (Viridian City & Pallet Town)
    # ============================================================
    # Viridian City
    m.stamp_prefab("pokecenter",      18, VIRIDIAN_Y + 19)
    m.stamp_prefab("pokemart",        29, VIRIDIAN_Y + 13)
    m.stamp_prefab("bld_31",          27, VIRIDIAN_Y + 4)
    m.stamp_prefab("house_large_red", 8,  VIRIDIAN_Y + 10)
    m.stamp_prefab("house_teal",      8,  VIRIDIAN_Y + 4)

    # Pallet Town
    m.stamp_prefab("house_red",  12, PALLET_Y + 6)
    m.stamp_prefab("house_blue", 26, PALLET_Y + 6)
    m.stamp_prefab("lab_oak",    24, PALLET_Y + 14)

    # ============================================================
    # HGSS DETAILS: FLOWERS, FENCES, SIGNS, LAMPS
    # ============================================================
    # Route 2
    m.paint_flowers(14, ROUTE2_Y + 4, 4, 2, style="white")
    m.paint_flowers(26, ROUTE2_Y + 4, 4, 2, style="tulip")
    m.stamp_prefab("sign_wood",   18, ROUTE2_Y + 3)
    m.stamp_prefab("lamp_wood_r", 19, ROUTE2_Y + 1)
    m.stamp_prefab("lamp_wood_l", 24, ROUTE2_Y + 1)

    # Viridian City
    m.paint_flowers(6,  VIRIDIAN_Y + 21, 5, 2, style="tulip")
    m.paint_flowers(15, VIRIDIAN_Y + 21, 2, 2, style="white")
    m.paint_flowers(35, VIRIDIAN_Y + 16, 3, 2, style="tulip")
    m.paint_flowers(15, VIRIDIAN_Y + 6,  3, 2, style="white")
    m.paint_fence_h(6,  VIRIDIAN_Y + 23, 9)
    m.paint_fence_h(26, VIRIDIAN_Y + 30, 8)
    m.stamp_prefab("sign_metal",  25, VIRIDIAN_Y + 29)
    m.stamp_prefab("sign_wood",   25, VIRIDIAN_Y + 10)
    m.stamp_prefab("sign_wood",   17, VIRIDIAN_Y + 16)
    m.stamp_prefab("lamp_wood_r", 18, VIRIDIAN_Y + 28)
    m.stamp_prefab("lamp_wood_l", 25, VIRIDIAN_Y + 19)
    m.stamp_prefab("lamp_wood_r", 18, VIRIDIAN_Y + 11)

    # Route 1
    m.paint_flowers(32, ROUTE1_Y + 31, 2, 2, style="tulip")
    m.paint_flowers(8,  ROUTE1_Y + 15, 3, 2, style="white")
    m.paint_flowers(32, ROUTE1_Y + 11, 2, 2, style="tulip")
    m.paint_fence_h(13, ROUTE1_Y + 34, 5)
    m.stamp_prefab("sign_wood", 18, ROUTE1_Y + 32)
    m.stamp_prefab("sign_wood", 24, ROUTE1_Y + 9)

    # Pallet Town
    m.paint_fence_h(14, PALLET_Y + 16, 6)
    m.paint_flowers(14, PALLET_Y + 17, 6, 2, style="tulip")
    m.paint_flowers(14, PALLET_Y + 19, 6, 1, style="white")
    m.paint_flowers(8,  PALLET_Y + 10, 2, 2, style="white")
    m.paint_flowers(32, PALLET_Y + 10, 2, 2, style="white")
    m.paint_flowers(32, PALLET_Y + 18, 2, 2, style="tulip")
    m.paint_fence_h(11, PALLET_Y + 24, 4)
    m.paint_fence_h(29, PALLET_Y + 24, 4)
    m.stamp_prefab("sign_wood",   18, PALLET_Y + 10)
    m.stamp_prefab("sign_wood",   25, PALLET_Y + 10)
    m.stamp_prefab("sign_metal",  20, PALLET_Y + 15)
    m.stamp_prefab("sign_wood",   22, PALLET_Y + 21)
    m.stamp_prefab("lamp_wood_r", 18, PALLET_Y + 12)
    m.stamp_prefab("lamp_wood_l", 24, PALLET_Y + 10)

    m.apply_borders(margin=1)

    m.register_poi("pallet_spawn",    21, PALLET_Y + 13)
    m.register_poi("oak_lab_front",   27, PALLET_Y + 23)
    m.register_poi("route1_mid",      21, ROUTE1_Y + 20)
    m.register_poi("viridian_center", 21, VIRIDIAN_Y + 26)
    m.register_poi("viridian_mart",   31, VIRIDIAN_Y + 19)
    m.register_poi("route2_forest_gate", 21, ROUTE2_Y + 1)
    return m


def build_viridian_forest() -> KantoMapBuilder:
    """Large, lush, dark-canopy Viridian Forest (48 x 54 tiles) as a separate Warp Point!"""
    m = KantoMapBuilder(width=48, height=54, seed=202)
    m.fill_grass(0, 0, m.width, m.height, accent_chance=0.09)

    paths = set()
    # South entrance from Route 2 (x=22..25, y=46..53)
    _add_rect(paths, 22, 46, 4, 8)
    # South split: West trail & East trail
    _add_rect(paths, 8,  45, 32, 3)
    # West ascending trail (classic FireRed long west loop!)
    _add_rect(paths, 8,  10, 3, 37)
    _add_rect(paths, 8,  10, 14, 3)
    # East ascending trail
    _add_rect(paths, 37, 16, 3, 31)
    _add_rect(paths, 24, 16, 16, 3)
    # Central winding clearing & crossroads
    _add_rect(paths, 16, 32, 18, 3)
    _add_rect(paths, 22, 20, 4, 27)
    _add_rect(paths, 16, 20, 14, 3)
    # North exit clearing (toward Route 2 North / Pewter City!)
    _add_rect(paths, 20, 6,  8, 16)
    _add_rect(paths, 22, 2,  4, 6)
    m.paint_dirt_paths(paths)

    # Stone welcome pad at south entrance
    m.paint_stone_plaza(21, 49, 6, 3)

    # Dense towering forest border & internal groves
    m.stamp_tree_forest(
        rect_x0=-1,
        rect_y0=-1,
        rect_w=m.width + 2,
        rect_h=m.height + 2,
        tree_id="tree_round",
        exclude_rects=[
            (5,  5,  38, 44),   # Large interior forest
            (21, 47, 6, 8),     # South warp entrance
            (21, 1,  6, 6),     # North clearing
        ],
    )

    # Interior Viridian Forest tree groves creating authentic winding corridors
    for tx, ty in [
        (13, 38), (15, 38), (17, 38), (13, 40), (15, 40),
        (30, 38), (32, 38), (34, 38), (30, 40), (32, 40),
        (13, 25), (15, 25), (17, 25), (13, 27), (15, 27),
        (30, 25), (32, 25), (34, 25), (30, 27), (32, 27),
        (13, 14), (15, 14), (32, 10), (34, 10), (36, 10),
    ]:
        m.stamp_prefab("tree_round", tx, ty)

    # Rich Viridian Forest Tall Grass clearings (Bugs + Pikachu!)
    m.paint_tall_grass(12, 41, 8, 4)
    m.paint_tall_grass(28, 41, 8, 4)
    m.paint_tall_grass(12, 28, 8, 4)
    m.paint_tall_grass(28, 28, 8, 4)
    m.paint_tall_grass(12, 16, 8, 4)
    m.paint_tall_grass(29, 19, 7, 5)
    m.paint_tall_grass(29, 8,  8, 6)
    m.paint_tall_grass(10, 6,  9, 4)

    # Forest flowers & wooden signs
    m.paint_flowers(20, 46, 2, 2, style="white")
    m.paint_flowers(26, 46, 2, 2, style="tulip")
    m.paint_flowers(18, 23, 3, 2, style="white")
    m.paint_flowers(27, 23, 3, 2, style="tulip")
    m.stamp_prefab("sign_wood", 20, 48)
    m.stamp_prefab("sign_wood", 21, 18)
    m.stamp_prefab("sign_wood", 20, 6)

    m.apply_borders(margin=1)
    m.register_poi("south_entry", 23, 51)
    m.register_poi("west_loop",   9,  25)
    m.register_poi("east_loop",   38, 25)
    m.register_poi("center_spot", 23, 33)
    m.register_poi("north_clear", 23, 7)
    return m


def main() -> None:
    sprites_out = os.path.join(GODOT_DIR, "assets", "sprites")
    os.makedirs(sprites_out, exist_ok=True)
    for fn in ["npc_clerk.png", "npc_nurse-01.png", "npc_boy.png", "npc_lass-01.png", "npc_prof-oak.png", "npc_blue.png"]:
        src = os.path.join(GFX_CHAR_DIR, fn)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(sprites_out, fn))

    pallet_enc = [
        {"id": "pidgey",    "min_lv": 2, "max_lv": 4, "weight": 32},
        {"id": "rattata",   "min_lv": 2, "max_lv": 4, "weight": 28},
        {"id": "caterpie",  "min_lv": 2, "max_lv": 4, "weight": 14},
        {"id": "weedle",    "min_lv": 2, "max_lv": 4, "weight": 12},
        {"id": "oddish",    "min_lv": 3, "max_lv": 4, "weight": 8},
        {"id": "pikachu",   "min_lv": 3, "max_lv": 5, "weight": 6},
    ]
    route1_enc = [
        {"id": "pidgey",    "min_lv": 2, "max_lv": 5, "weight": 44},
        {"id": "rattata",   "min_lv": 2, "max_lv": 5, "weight": 38},
        {"id": "spearow",   "min_lv": 3, "max_lv": 5, "weight": 10},
        {"id": "caterpie",  "min_lv": 2, "max_lv": 4, "weight": 4},
        {"id": "pikachu",   "min_lv": 3, "max_lv": 5, "weight": 4},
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

    # 1. Export kanto_west (Pallet Town <-> Route 1 <-> Viridian City <-> Route 2 South)
    kw = build_kanto_west()
    kw_tmx = os.path.join(TMX_DIR, "100 KantoWest.tmx")
    kw.save(kw_tmx)
    print("KANTO WEST:", validate_tmx(kw_tmx, pois=kw.pois).summary())
    export_tmx_to_godot(
        tmx_path=kw_tmx,
        out_dir=os.path.join(GODOT_DIR, "assets/maps/kanto_west"),
        map_id="kanto_west",
        display_name="Cidade de Pallet",
        spawn=[21, PALLET_Y + 13],
        encounters=route1_enc,
        zones=[
            {"id": "route_2",       "name": "Rota 2",             "bgm": "route_1",       "x_min": 0, "x_max": 43, "y_min": 0,  "y_max": 17,  "encounters": route2_enc},
            {"id": "viridian_city", "name": "Cidade de Viridian", "bgm": "viridian_city", "x_min": 0, "x_max": 43, "y_min": 18, "y_max": 53,  "encounters": route1_enc},
            {"id": "route_1",       "name": "Rota 1",             "bgm": "route_1",       "x_min": 0, "x_max": 43, "y_min": 54, "y_max": 93,  "encounters": route1_enc},
            {"id": "pallet_town",   "name": "Cidade de Pallet",   "bgm": "pallet_town",   "x_min": 0, "x_max": 43, "y_min": 94, "y_max": 125, "encounters": pallet_enc},
        ],
        hm_obstacles=[],
        warps=[
            {"x": x, "y": 0, "to_map": "viridian_forest", "to_x": 23, "to_y": 51, "to_dir": "up"}
            for x in range(20, 24)
        ] + [
            {"x": 21, "y": VIRIDIAN_Y + 24, "to_map": "viridian_pokecenter", "to_x": 8, "to_y": 11, "to_dir": "up"},
        ],
        interactables=[
            {"x": 18, "y": PALLET_Y + 10,   "lines": ["Casa de Red"]},
            {"x": 25, "y": PALLET_Y + 10,   "lines": ["Casa de Blue"]},
            {"x": 20, "y": PALLET_Y + 15,   "lines": ["CIDADE DE PALLET", "As cores da sua jornada aguardam!"]},
            {"x": 22, "y": PALLET_Y + 21,   "lines": ["LABORATORIO POKEMON DO PROF. CARVALHO"]},
            {"x": 18, "y": ROUTE1_Y + 32,   "lines": ["ROTA 1", "Sul: Pallet | Norte: Cidade de Viridian"]},
            {"x": 24, "y": ROUTE1_Y + 9,    "lines": ["Dica: Voce pode pular os degraus de cima para baixo!"]},
            {"x": 25, "y": VIRIDIAN_Y + 29, "lines": ["CIDADE DE VIRIDIAN", "O Paraiso Eternamente Verde!"]},
            {"x": 25, "y": VIRIDIAN_Y + 10, "lines": ["GINASIO DE VIRIDIAN", "As portas estao trancadas no momento."]},
            {"x": 17, "y": VIRIDIAN_Y + 16, "lines": ["ESCOLA DE TREINADORES DE VIRIDIAN"]},
            {"x": 18, "y": ROUTE2_Y + 3,    "lines": ["ENTRADA DA FLORESTA DE VIRIDIAN", "Siga para o norte para entrar na floresta!"]},
        ],
        npcs=[
            {
                "id": "prof_oak", "name": "Prof. Carvalho", "sprite": "res://assets/sprites/npc_prof-oak.png",
                "x": 27, "y": PALLET_Y + 22, "dir": "down",
                "lines": [
                    "Prof. Carvalho: Ola, Red! Sua jornada por Kanto comeca aqui!",
                    "Siga pela Rota 1 ate Viridian e entre na Floresta de Viridian ao norte da Rota 2!",
                ],
            },
            {
                "id": "rival_blue", "name": "Blue", "sprite": "res://assets/sprites/npc_blue.png",
                "x": 28, "y": PALLET_Y + 13, "dir": "left",
                "lines": [
                    "Blue: Ei! Ja conferiu seu Cartao de Treinador no Menu?",
                    "Estou indo treinar na Floresta de Viridian!",
                ],
            },
            {
                "id": "route1_clerk", "name": "Atendente", "sprite": "res://assets/sprites/npc_clerk.png",
                "x": 28, "y": ROUTE1_Y + 24, "dir": "left",
                "lines": [
                    "Atendente: Trabalho no Poke Mart de Viridian! Aqui na Rota 1 vivem Pidgey, Rattata e Spearow.",
                ],
            },
            {
                "id": "viridian_guide", "name": "Treinador", "sprite": "res://assets/sprites/npc_boy.png",
                "x": 24, "y": VIRIDIAN_Y + 25, "dir": "down",
                "lines": [
                    "Treinador: Entre pela porta do Centro Pokemon para curar seu time com a Enfermeira Joy e acessar o PC!",
                ],
            },
            {
                "id": "viridian_lass", "name": "Garota", "sprite": "res://assets/sprites/npc_lass-01.png",
                "x": 15, "y": VIRIDIAN_Y + 19, "dir": "right",
                "lines": [
                    "Garota: A Floresta de Viridian ao norte e grande e bem escura... leve Pokebolas para capturar um Pikachu!",
                ],
            },
        ],
    )

    # 2. Export viridian_forest (48x54 Separate Warp Map with Dark Canopy Atmosphere!)
    vf = build_viridian_forest()
    vf_tmx = os.path.join(TMX_DIR, "104 ViridianForest.tmx")
    vf.save(vf_tmx)
    print("VIRIDIAN FOREST:", validate_tmx(vf_tmx, pois=vf.pois).summary())
    vf_out = os.path.join(GODOT_DIR, "assets/maps/viridian_forest")
    export_tmx_to_godot(
        tmx_path=vf_tmx,
        out_dir=vf_out,
        map_id="viridian_forest",
        display_name="Floresta de Viridian",
        spawn=[23, 51],
        encounters=forest_enc,
        zones=[
            {"id": "viridian_forest", "name": "Floresta de Viridian", "bgm": "route_1", "x_min": 0, "x_max": 47, "y_min": 0, "y_max": 53, "encounters": forest_enc, "dark_forest": True},
        ],
        hm_obstacles=[],
        warps=[
            {"x": x, "y": 53, "to_map": "kanto_west", "to_x": 21, "to_y": 2, "to_dir": "down"}
            for x in range(22, 26)
        ],
        interactables=[
            {"x": 20, "y": 48, "lines": ["FLORESTA DE VIRIDIAN", "Cuidado! As arvores altas deixam a floresta bem escura."]},
            {"x": 21, "y": 18, "lines": ["Dica de Treinador: Pikachus selvagens raros vivem nas clareiras desta floresta!"]},
            {"x": 20, "y": 6,  "lines": ["SAIDA NORTE DA FLORESTA DE VIRIDIAN", "Rumo a Cidade de Pewter (em breve)!"]},
        ],
        npcs=[
            {
                "id": "forest_bug_1", "name": "Cacador de Insetos", "sprite": "res://assets/sprites/npc_boy.png",
                "x": 10, "y": 35, "dir": "right",
                "lines": [
                    "Cacador de Insetos: A Floresta de Viridian e gigante! Adoro treinar meus Caterpie e Weedle aqui!",
                ],
            },
            {
                "id": "forest_bug_2", "name": "Explorador", "sprite": "res://assets/sprites/npc_boy.png",
                "x": 36, "y": 28, "dir": "left",
                "lines": [
                    "Explorador: Fique atento na grama alta — Metapod, Kakuna e Pikachu aparecem por toda a floresta!",
                ],
            },
            {
                "id": "forest_lass", "name": "Treinadora", "sprite": "res://assets/sprites/npc_lass-01.png",
                "x": 25, "y": 12, "dir": "down",
                "lines": [
                    "Treinadora: Voce chegou quase na saida norte da Floresta de Viridian!",
                    "Se precisar curar seu time, volte pelo sul para o Centro Pokemon de Viridian.",
                ],
            },
        ],
    )

    # 3. Export viridian_pokecenter (17x14 Interior using official pk_center.png tileset!)
    export_viridian_pokecenter()
    print("Exported kanto_west + separate dark Viridian Forest + Viridian Pokemon Center successfully!")


def export_viridian_pokecenter() -> None:
    """Builds the interior of the Viridian Pokémon Center using official pk_center.png tileset."""
    import json
    from PIL import Image

    ts_path = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/graphics/tilesets/pk_center.png"
    ts = Image.open(ts_path).convert("RGBA")

    W, H = 17, 14
    T = 32
    ground = Image.new("RGBA", (W * T, H * T), (10, 12, 18, 255))
    overhead = Image.new("RGBA", (W * T, H * T), (0, 0, 0, 0))
    passages = [[15 for _ in range(W)] for _ in range(H)]
    systemtags = [[0 for _ in range(W)] for _ in range(H)]

    def tile(col: int, row: int) -> Image.Image:
        return ts.crop((col * T, row * T, (col + 1) * T, (row + 1) * T))

    def paste_g(gx: int, gy: int, col: int, row: int, walkable: bool | None = None) -> None:
        t = tile(col, row)
        ground.alpha_composite(t, (gx * T, gy * T))
        if walkable is not None:
            passages[gy][gx] = 0 if walkable else 15

    def paste_rect(gx: int, gy: int, col0: int, row0: int, rw: int, rh: int, walkable: bool = False) -> None:
        for dy in range(rh):
            for dx in range(rw):
                paste_g(gx + dx, gy + dy, col0 + dx, row0 + dy, walkable)

    # 1. Floor (x=1..15, y=3..12)
    for y in range(3, 13):
        for x in range(1, 16):
            # Subtle checkered beige floor
            c = 1 if (x + y) % 2 == 0 else 2
            paste_g(x, y, c, 0, walkable=True)

    # Giant 4x4 Poké Ball inlay in the center of the lobby (x=6..9, y=7..10)
    paste_rect(6, 7, 1, 0, 4, 4, walkable=True)
    # Clean bottom-right corner of Poké Ball inlay (tile (4,3) had a small flower on it)
    paste_g(9, 10, 2, 0, walkable=True)

    # 2. Back wall (x=1..15, y=1..2)
    for x in range(1, 16):
        paste_g(x, 1, 5, 0, walkable=False)
        paste_g(x, 2, 5, 1, walkable=False)

    # Bookshelf (left wall: x=2..3, y=1..2)
    paste_rect(2, 1, 6, 5, 2, 2, walkable=False)
    # Kanto World Map on wall (x=11..12, y=2)
    paste_rect(11, 2, 4, 12, 2, 1, walkable=False)

    # 3. Healing Counter & Machine (x=6..10, y=2..5) — 100% symmetrical!
    # Healing machine behind Nurse Joy (x=7..8, y=2..3)
    paste_rect(7, 2, 2, 5, 2, 2, walkable=False)
    # Left vertical side
    paste_g(6, 3, 1, 7, walkable=False)
    paste_g(6, 4, 1, 7, walkable=False)
    # Right vertical side (mirrored left side for clean symmetry!)
    right_side = tile(1, 7).transpose(Image.FLIP_LEFT_RIGHT)
    ground.alpha_composite(right_side, (10 * T, 3 * T))
    ground.alpha_composite(right_side, (10 * T, 4 * T))
    passages[3][10] = 15
    passages[4][10] = 15
    # Counter front bar (y=5, x=6..10) — middle tile (8,5) has the white reception pad!
    paste_g(6, 5, 1, 8, walkable=False)
    paste_g(7, 5, 2, 8, walkable=False)
    paste_g(8, 5, 3, 8, walkable=False)
    paste_g(9, 5, 2, 8, walkable=False)
    right_corner = tile(1, 8).transpose(Image.FLIP_LEFT_RIGHT)
    ground.alpha_composite(right_corner, (10 * T, 5 * T))
    passages[5][10] = 15
    # Block behind counter so player cannot walk behind Nurse Joy
    for cx in range(7, 10):
        passages[3][cx] = 15
        passages[4][cx] = 15

    # 4. Official PC Terminal (top-right: x=13, y=2..3)
    paste_g(13, 2, 7, 0, walkable=False)
    paste_g(13, 3, 7, 1, walkable=False)

    # 5. Potted Plants cleanly on the floor in all 4 corners
    paste_rect(1, 3, 6, 0, 1, 2, walkable=False)
    paste_rect(15, 3, 6, 0, 1, 2, walkable=False)
    paste_rect(1, 11, 6, 0, 1, 2, walkable=False)
    paste_rect(15, 11, 6, 0, 1, 2, walkable=False)

    # 6. Cozy Lounge: Blue Sofa on left (x=2, y=7..8) + Glass Table & Stools on right (x=12..14, y=8..9)
    paste_rect(2, 7, 0, 7, 1, 2, walkable=False)
    paste_rect(13, 8, 6, 3, 2, 2, walkable=False)
    paste_g(12, 8, 0, 20, walkable=False)
    paste_g(12, 9, 0, 21, walkable=False)

    # 7. Clean 2-tile Red Exit Mat at bottom center (x=7..8, y=12)
    paste_g(7, 12, 1, 12, walkable=True)
    paste_g(8, 12, 2, 12, walkable=True)

    out_dir = os.path.join(GODOT_DIR, "assets/maps/viridian_pokecenter")
    os.makedirs(out_dir, exist_ok=True)
    ground.save(os.path.join(out_dir, "ground.png"))
    overhead.save(os.path.join(out_dir, "overhead.png"))

    map_data = {
        "id": "viridian_pokecenter",
        "name": "Centro Pokemon de Viridian",
        "width": W,
        "height": H,
        "tile_size": T,
        "spawn": [8, 11],
        "anim_frames": 0,
        "passages": passages,
        "systemtags": systemtags,
        "encounters": [],
        "zones": [
            {
                "id": "viridian_pokecenter",
                "name": "Centro Pokemon de Viridian",
                "bgm": "pokemon_center",
                "x_min": 0,
                "x_max": W - 1,
                "y_min": 0,
                "y_max": H - 1,
                "encounters": [],
            }
        ],
        "hm_obstacles": [],
        "warps": [
            {"x": x, "y": 12, "to_map": "kanto_west", "to_x": 21, "to_y": VIRIDIAN_Y + 25, "to_dir": "down"}
            for x in range(7, 9)
        ],
        "interactables": [
            {"x": 8, "y": 5, "action": "heal_center", "lines": []},
            {"x": 13, "y": 3, "action": "open_pc", "lines": []},
            {"x": 2, "y": 2, "lines": ["Estante do Centro Pokemon: Guias sobre cuidados, status e evolucoes!"]},
            {"x": 3, "y": 2, "lines": ["Estante do Centro Pokemon: Guias sobre cuidados, status e evolucoes!"]},
            {"x": 11, "y": 2, "lines": ["Mapa de Kanto: Voce esta na Cidade de Viridian!"]},
            {"x": 12, "y": 2, "lines": ["Mapa de Kanto: Voce esta na Cidade de Viridian!"]},
        ],
        "npcs": [
            {
                "id": "nurse_joy_center",
                "name": "Enfermeira Joy",
                "sprite": "res://assets/sprites/npc_nurse-01.png",
                "x": 8,
                "y": 4,
                "dir": "down",
                "lines": [],
            },
            {
                "id": "center_lass",
                "name": "Treinadora",
                "sprite": "res://assets/sprites/npc_lass-01.png",
                "x": 4,
                "y": 8,
                "dir": "right",
                "lines": [
                    "Treinadora: Aquele PC no canto direito guarda tanto seus Pokemon nas Boxes quanto seus itens extras!",
                    "E sempre que seu time cansar, fale com a Enfermeira Joy no balcao!",
                ],
            },
        ],
    }
    with open(os.path.join(out_dir, "map_data.json"), "w", encoding="utf-8") as f:
        json.dump(map_data, f, ensure_ascii=False)


if __name__ == "__main__":
    main()

