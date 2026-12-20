"""Builds ONE unified seamless Kanto West map: Pallet Town + Route 1 + Viridian City (zero loading screens, Kanto-only grass!)."""
from __future__ import annotations

import os
import shutil
import sys

sys.path.insert(0, "/home/antigravity/pokemon-nv/engine")
sys.path.insert(0, "/home/antigravity/pokemon-nv/maps")

from builder import KantoMapBuilder
from godot_exporter import export_tmx_to_godot
from validator import validate_tmx

TMX_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/Data/Tiled/Maps"
GFX_CHAR_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/graphics/characters"
GODOT_DIR = "/home/antigravity/pokemon-nv/godot_project"

# Unified map layout (44 wide x 118 tall):
#   y =   0 ..  39 : Viridian City (44 x 40)
#   y =  40 ..  83 : Route 1       (44 x 44, core centered at dx=+4)
#   y =  84 .. 117 : Pallet Town   (44 x 34, core centered at dx=+4)
VIRIDIAN_Y = 0
ROUTE1_Y = 40
PALLET_Y = 84
DX = 4


def _add_rect(cells: set, x0: int, y0: int, w: int, h: int) -> None:
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            cells.add((x, y))


def build_kanto_west() -> KantoMapBuilder:
    m = KantoMapBuilder(width=44, height=118, seed=151)
    m.fill_grass(0, 0, m.width, m.height, accent_chance=0.06)

    # ============================================================
    # WATER (Viridian Southwest Pond + Pallet Southern Sea)
    # ============================================================
    m.paint_water_rect(x0=6, y0=VIRIDIAN_Y + 27, w=9, h=7, sea=False, shore_n=True, shore_w=True, shore_e=True)
    m.paint_water_rect(x0=DX + 12, y0=PALLET_Y + 26, w=12, h=8, sea=True, shore_n=True, shore_w=True, shore_e=True)

    # ============================================================
    # UNIFIED DIRT ROAD NETWORK (Continuous from Pallet -> Route 1 -> Viridian!)
    # ============================================================
    paths = set()

    # --- Viridian City Roads (y=0..39) ---
    _add_rect(paths, 20, VIRIDIAN_Y + 30, 4, 10)  # South entrance seamlessly meeting Route 1
    _add_rect(paths, 15, VIRIDIAN_Y + 29, 17, 3)  # South boulevard (Pokemon Center)
    _add_rect(paths, 20, VIRIDIAN_Y + 14, 4, 18)  # Central North-South Avenue
    _add_rect(paths, 8,  VIRIDIAN_Y + 19, 28, 3)  # Mid East-West Avenue
    _add_rect(paths, 20, VIRIDIAN_Y + 0,  4, 16)  # North exit toward Route 2
    _add_rect(paths, 0,  VIRIDIAN_Y + 19, 10, 3)  # West exit toward Route 22
    _add_rect(paths, 23, VIRIDIAN_Y + 14, 13, 3)  # Gym plaza approach

    # --- Route 1 Winding Roads (y=40..83, shifted by DX=4) ---
    _add_rect(paths, DX + 16, ROUTE1_Y + 0,  4, 15)  # North exit seamlessly meeting Viridian (x=20..23)
    _add_rect(paths, DX + 11, ROUTE1_Y + 13, 10, 3)  # Upper bend
    _add_rect(paths, DX + 11, ROUTE1_Y + 14, 3, 12)  # West ascending lane
    _add_rect(paths, DX + 11, ROUTE1_Y + 24, 16, 3)  # Central east-west connector
    _add_rect(paths, DX + 24, ROUTE1_Y + 24, 3, 13)  # East ascending lane
    _add_rect(paths, DX + 16, ROUTE1_Y + 35, 11, 3)  # East bend
    _add_rect(paths, DX + 16, ROUTE1_Y + 36, 4, 8)   # South exit seamlessly meeting Pallet (x=20..23)

    # --- Pallet Town Roads (y=84..117, shifted by DX=4) ---
    _add_rect(paths, DX + 16, PALLET_Y + 4,  4, 11)  # North exit (tall grass strip at PALLET_Y+0..3)
    _add_rect(paths, DX + 7,  PALLET_Y + 13, 22, 3)  # Main east-west boulevard
    _add_rect(paths, DX + 9,  PALLET_Y + 11, 3, 3)   # Red house walkway
    _add_rect(paths, DX + 23, PALLET_Y + 11, 3, 3)   # Blue house walkway
    _add_rect(paths, DX + 7,  PALLET_Y + 13, 3, 12)  # West lane
    _add_rect(paths, DX + 7,  PALLET_Y + 22, 22, 3)  # South lane
    _add_rect(paths, DX + 21, PALLET_Y + 13, 4, 12)  # East lane
    _add_rect(paths, DX + 15, PALLET_Y + 23, 4, 3)   # South overlook

    m.paint_dirt_paths(paths)

    # ============================================================
    # STONE PLAZAS
    # ============================================================
    m.paint_stone_plaza(17, VIRIDIAN_Y + 28, 9, 3)    # Viridian Pokemon Center plaza
    m.paint_stone_plaza(28, VIRIDIAN_Y + 20, 7, 3)    # Viridian Poke Mart plaza
    m.paint_stone_plaza(26, VIRIDIAN_Y + 13, 11, 3)   # Viridian Gym plaza
    m.paint_stone_plaza(DX + 19, PALLET_Y + 22, 9, 3) # Prof. Oak Lab plaza

    # ============================================================
    # UNIFIED TREE FOREST BORDERS (Seamless open corridors!)
    # ============================================================
    m.stamp_tree_forest(
        rect_x0=-1,
        rect_y0=-1,
        rect_w=m.width + 2,
        rect_h=m.height + 2,
        tree_id="tree_round",
        exclude_rects=[
            # Viridian City inner clearing & exits
            (5, VIRIDIAN_Y + 5, 34, 30),
            (19, VIRIDIAN_Y + 0, 6, 7),      # North exit (Route 2)
            (0,  VIRIDIAN_Y + 18, 7, 5),     # West exit (Route 22)
            (19, VIRIDIAN_Y + 34, 6, 12),    # Seamless Viridian <-> Route 1 corridor!
            # Route 1 inner valley
            (DX + 5, ROUTE1_Y + 5, 26, 34),
            (19, ROUTE1_Y + 38, 6, 13),      # Seamless Route 1 <-> Pallet Town corridor!
            # Pallet Town inner clearing & sea bay
            (DX + 5, PALLET_Y + 5, 26, 21),
            (DX + 11, PALLET_Y + 25, 14, 10),
        ],
    )

    # Route 1 interior tree clusters
    m.stamp_prefab("tree_round", DX + 17, ROUTE1_Y + 27)
    m.stamp_prefab("tree_round", DX + 19, ROUTE1_Y + 27)
    m.stamp_prefab("tree_round", DX + 22, ROUTE1_Y + 16)
    m.stamp_prefab("tree_round", DX + 24, ROUTE1_Y + 16)
    m.stamp_prefab("tree_round", DX + 7,  ROUTE1_Y + 29)

    # ============================================================
    # TALL GRASS PATCHES (ONLY KANTO POKEMON!)
    # ============================================================
    # Pallet Town north entrance tall grass (seamless transition into Route 1!)
    m.paint_tall_grass(DX + 16, PALLET_Y + 0, 4, 4)
    # Route 1 tall grass patches
    m.paint_tall_grass(DX + 6,  ROUTE1_Y + 33, 8, 5)
    m.paint_tall_grass(DX + 21, ROUTE1_Y + 30, 8, 4)
    m.paint_tall_grass(DX + 14, ROUTE1_Y + 19, 8, 4)
    m.paint_tall_grass(DX + 21, ROUTE1_Y + 7,  8, 6)
    m.paint_tall_grass(DX + 6,  ROUTE1_Y + 7,  8, 5)

    # ============================================================
    # ROUTE 1 ONE-WAY JUMP-DOWN LEDGES
    # ============================================================
    m.paint_ledge_down(DX + 6,  ROUTE1_Y + 26, 5)
    m.paint_ledge_down(DX + 15, ROUTE1_Y + 32, 6)
    m.paint_ledge_down(DX + 22, ROUTE1_Y + 22, 7)
    m.paint_ledge_down(DX + 15, ROUTE1_Y + 11, 6)

    # ============================================================
    # BUILDINGS (Viridian City + Pallet Town)
    # ============================================================
    m.stamp_prefab("pokecenter",      18, VIRIDIAN_Y + 22)
    m.stamp_prefab("pokemart",        29, VIRIDIAN_Y + 15)
    m.stamp_prefab("bld_31",          27, VIRIDIAN_Y + 6)
    m.stamp_prefab("house_large_red",  8, VIRIDIAN_Y + 12)
    m.stamp_prefab("house_teal",       8, VIRIDIAN_Y + 6)

    m.stamp_prefab("house_red",  DX + 8,  PALLET_Y + 7)
    m.stamp_prefab("house_blue", DX + 22, PALLET_Y + 7)
    m.stamp_prefab("lab_oak",    DX + 20, PALLET_Y + 15)

    # ============================================================
    # FLOWERS, FENCES, SIGNS & STREET LAMPS
    # ============================================================
    # Viridian
    m.paint_flowers(6,  VIRIDIAN_Y + 24, 5, 2, style="tulip")
    m.paint_flowers(15, VIRIDIAN_Y + 24, 2, 2, style="white")
    m.paint_flowers(35, VIRIDIAN_Y + 19, 3, 2, style="tulip")
    m.paint_flowers(15, VIRIDIAN_Y + 8,  3, 2, style="white")
    m.paint_fence_h(6,  VIRIDIAN_Y + 26, 9)
    m.paint_fence_h(26, VIRIDIAN_Y + 33, 8)
    m.stamp_prefab("sign_metal",  25, VIRIDIAN_Y + 32)
    m.stamp_prefab("sign_wood",   25, VIRIDIAN_Y + 13)
    m.stamp_prefab("sign_wood",   17, VIRIDIAN_Y + 18)
    m.stamp_prefab("lamp_wood_r", 18, VIRIDIAN_Y + 31)
    m.stamp_prefab("lamp_wood_l", 25, VIRIDIAN_Y + 22)
    m.stamp_prefab("lamp_wood_r", 18, VIRIDIAN_Y + 14)

    # Route 1
    m.paint_flowers(DX + 28, ROUTE1_Y + 35, 2, 2, style="tulip")
    m.paint_flowers(DX + 6,  ROUTE1_Y + 19, 3, 2, style="white")
    m.paint_flowers(DX + 28, ROUTE1_Y + 14, 2, 2, style="tulip")
    m.paint_fence_h(DX + 10, ROUTE1_Y + 38, 5)
    m.stamp_prefab("sign_wood", DX + 14, ROUTE1_Y + 36)
    m.stamp_prefab("sign_wood", DX + 21, ROUTE1_Y + 13)

    # Pallet Town
    m.paint_fence_h(DX + 10, PALLET_Y + 17, 6)
    m.paint_flowers(DX + 10, PALLET_Y + 18, 6, 2, style="tulip")
    m.paint_flowers(DX + 10, PALLET_Y + 20, 6, 1, style="white")
    m.paint_flowers(DX + 6,  PALLET_Y + 11, 2, 2, style="white")
    m.paint_flowers(DX + 28, PALLET_Y + 11, 2, 2, style="white")
    m.paint_flowers(DX + 28, PALLET_Y + 19, 2, 2, style="tulip")
    m.paint_fence_h(DX + 7,  PALLET_Y + 25, 4)
    m.paint_fence_h(DX + 25, PALLET_Y + 25, 4)
    m.stamp_prefab("sign_wood",   DX + 14, PALLET_Y + 11)
    m.stamp_prefab("sign_wood",   DX + 21, PALLET_Y + 11)
    m.stamp_prefab("sign_metal",  DX + 16, PALLET_Y + 16)
    m.stamp_prefab("sign_wood",   DX + 18, PALLET_Y + 22)
    m.stamp_prefab("lamp_wood_r", DX + 14, PALLET_Y + 13)
    m.stamp_prefab("lamp_wood_l", DX + 20, PALLET_Y + 11)

    m.apply_borders(margin=1)

    # POIs for end-to-end BFS validation from Pallet Town to Viridian City!
    m.register_poi("pallet_spawn",    DX + 17, PALLET_Y + 14)
    m.register_poi("oak_lab_front",   DX + 23, PALLET_Y + 24)
    m.register_poi("route1_center",   DX + 17, ROUTE1_Y + 21)
    m.register_poi("viridian_center", 21, VIRIDIAN_Y + 29)
    m.register_poi("viridian_mart",   31, VIRIDIAN_Y + 21)
    m.register_poi("viridian_gym",    31, VIRIDIAN_Y + 14)
    return m


def main() -> None:
    sprites_out = os.path.join(GODOT_DIR, "assets", "sprites")
    os.makedirs(sprites_out, exist_ok=True)
    for fn in ["npc_clerk.png", "npc_nurse-01.png", "npc_boy.png", "npc_lass-01.png", "npc_prof-oak.png", "npc_blue.png"]:
        src = os.path.join(GFX_CHAR_DIR, fn)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(sprites_out, fn))

    # ONLY KANTO POKEMON in tall grass!
    pallet_kanto_encounters = [
        {"id": "pidgey",    "min_lv": 2, "max_lv": 4, "weight": 30},
        {"id": "rattata",   "min_lv": 2, "max_lv": 4, "weight": 26},
        {"id": "caterpie",  "min_lv": 2, "max_lv": 4, "weight": 14},
        {"id": "weedle",    "min_lv": 2, "max_lv": 4, "weight": 12},
        {"id": "oddish",    "min_lv": 3, "max_lv": 5, "weight": 8},
        {"id": "pikachu",   "min_lv": 3, "max_lv": 5, "weight": 6},
        {"id": "eevee",     "min_lv": 4, "max_lv": 5, "weight": 4},
    ]

    route1_kanto_encounters = [
        {"id": "pidgey",    "min_lv": 2, "max_lv": 5, "weight": 24},
        {"id": "rattata",   "min_lv": 2, "max_lv": 5, "weight": 22},
        {"id": "spearow",   "min_lv": 3, "max_lv": 5, "weight": 12},
        {"id": "caterpie",  "min_lv": 2, "max_lv": 4, "weight": 10},
        {"id": "weedle",    "min_lv": 2, "max_lv": 4, "weight": 8},
        {"id": "nidoran_f", "min_lv": 3, "max_lv": 5, "weight": 7},
        {"id": "nidoran_m", "min_lv": 3, "max_lv": 5, "weight": 7},
        {"id": "oddish",    "min_lv": 3, "max_lv": 5, "weight": 4},
        {"id": "mankey",    "min_lv": 4, "max_lv": 5, "weight": 3},
        {"id": "pikachu",   "min_lv": 4, "max_lv": 5, "weight": 3},
    ]

    zones = [
        {
            "id": "viridian_city",
            "name": "Cidade de Viridian",
            "bgm": "viridian_city",
            "y_min": 0,
            "y_max": 39,
            "encounters": route1_kanto_encounters,
        },
        {
            "id": "route_1",
            "name": "Rota 1",
            "bgm": "route_1",
            "y_min": 40,
            "y_max": 83,
            "encounters": route1_kanto_encounters,
        },
        {
            "id": "pallet_town",
            "name": "Cidade de Pallet",
            "bgm": "pallet_town",
            "y_min": 84,
            "y_max": 117,
            "encounters": pallet_kanto_encounters,
        },
    ]

    world = build_kanto_west()
    tmx_path = os.path.join(TMX_DIR, "100 KantoWest.tmx")
    world.save(tmx_path)
    print("KANTO WEST:", validate_tmx(tmx_path, pois=world.pois).summary())

    export_tmx_to_godot(
        tmx_path=tmx_path,
        out_dir=os.path.join(GODOT_DIR, "assets/maps/kanto_west"),
        map_id="kanto_west",
        display_name="Cidade de Pallet",
        spawn=[DX + 17, PALLET_Y + 14],
        encounters=route1_kanto_encounters,
        zones=zones,
        warps=[],
        interactables=[
            # Pallet Town
            {"x": DX + 14, "y": PALLET_Y + 11, "lines": ["Casa de Red"]},
            {"x": DX + 21, "y": PALLET_Y + 11, "lines": ["Casa de Blue"]},
            {"x": DX + 16, "y": PALLET_Y + 16, "lines": ["CIDADE DE PALLET", "As cores da sua jornada aguardam!"]},
            {"x": DX + 18, "y": PALLET_Y + 22, "lines": ["LABORATORIO POKEMON DO PROF. CARVALHO"]},
            {"x": DX + 10, "y": PALLET_Y + 12, "lines": ["Casa de Red. (Interiores na proxima fase!)"]},
            {"x": DX + 24, "y": PALLET_Y + 12, "lines": ["Casa de Blue. (Interiores na proxima fase!)"]},
            {"x": DX + 23, "y": PALLET_Y + 21, "lines": ["Laboratorio do Prof. Carvalho. (Interiores na proxima fase!)"]},
            # Route 1
            {"x": DX + 14, "y": ROUTE1_Y + 36, "lines": ["ROTA 1", "Sul: Cidade de Pallet | Norte: Cidade de Viridian"]},
            {"x": DX + 21, "y": ROUTE1_Y + 13, "lines": ["Dica de Treinador: Voce pode pular os degraus de cima para baixo!"]},
            # Viridian City
            {"x": 25, "y": VIRIDIAN_Y + 32, "lines": ["CIDADE DE VIRIDIAN", "O Paraiso Eternamente Verde!"]},
            {"x": 25, "y": VIRIDIAN_Y + 13, "lines": ["GINASIO POKEMON DE VIRIDIAN", "As portas estao trancadas... O Lider parece ausente."]},
            {"x": 17, "y": VIRIDIAN_Y + 18, "lines": ["ESCOLA DE TREINADORES DE VIRIDIAN", "Dica: Use a Bike (tecla C ou Bag) para explorar Kanto muito mais rapido!"]},
        ],
        npcs=[
            # Pallet Town
            {
                "id": "prof_oak",
                "name": "Prof. Carvalho",
                "sprite": "res://assets/sprites/npc_prof-oak.png",
                "x": DX + 23,
                "y": PALLET_Y + 23,
                "dir": "down",
                "lines": [
                    "Prof. Carvalho: Ola! Agora Pallet, a Rota 1 e Viridian estao conectadas sem tela de loading!",
                    "Capture Pokemon de Kanto na grama alta para preencher sua Pokedex oficial!",
                ],
            },
            {
                "id": "rival_blue",
                "name": "Blue",
                "sprite": "res://assets/sprites/npc_blue.png",
                "x": DX + 24,
                "y": PALLET_Y + 14,
                "dir": "left",
                "lines": [
                    "Blue: Ei! Ja testou a Bicicleta e o Exp. Share na sua Mochila?",
                    "Estou indo para o norte rumo a Cidade de Viridian!",
                ],
            },
            # Route 1
            {
                "id": "route1_clerk",
                "name": "Atendente do Poke Mart",
                "sprite": "res://assets/sprites/npc_clerk.png",
                "x": DX + 24,
                "y": ROUTE1_Y + 29,
                "dir": "left",
                "lines": [
                    "Atendente: Ola! Trabalho no Poke Mart da Cidade de Viridian.",
                    "Aqui na Rota 1 voce encontra Pokemon classicos de Kanto como Pidgey, Rattata, Nidoran e Pikachu!",
                ],
            },
            {
                "id": "route1_boy",
                "name": "Jovem",
                "sprite": "res://assets/sprites/npc_boy.png",
                "x": DX + 13,
                "y": ROUTE1_Y + 24,
                "dir": "down",
                "lines": [
                    "Jovem: Sabia que voce pode pular aqueles degraus de terra para voltar mais rapido para Pallet?",
                    "E se der uma Pedra Evolutiva pela Bag, alguns Pokemon evoluem na hora!",
                ],
            },
            # Viridian City
            {
                "id": "nurse_joy",
                "name": "Enfermeira Joy",
                "sprite": "res://assets/sprites/npc_nurse-01.png",
                "x": 21,
                "y": VIRIDIAN_Y + 29,
                "dir": "down",
                "lines": [
                    "Enfermeira Joy: Bem-vindo ao Centro Pokemon de Viridian!",
                    "Deixe-me cuidar dos seus Pokemon rapidinho...",
                ],
            },
            {
                "id": "viridian_lass",
                "name": "Garota",
                "sprite": "res://assets/sprites/npc_lass-01.png",
                "x": 15,
                "y": VIRIDIAN_Y + 21,
                "dir": "right",
                "lines": [
                    "Garota: Ao norte fica a Rota 2 e a Floresta de Viridian, e a oeste a Rota 22!",
                    "Os proximos mapas de Kanto serao conectados diretamente aqui!",
                ],
            },
            {
                "id": "viridian_clerk",
                "name": "Vendedor",
                "sprite": "res://assets/sprites/npc_clerk.png",
                "x": 31,
                "y": VIRIDIAN_Y + 21,
                "dir": "down",
                "lines": [
                    "Vendedor: O Poke Mart de Viridian tem tudo para sua jornada!",
                    "Dica: Equipe Held Items (Leftovers, Choice Band, Lucky Egg) nos seus Pokemon pela Bag!",
                ],
            },
        ],
    )
    print("Unified seamless Kanto West map exported!")


if __name__ == "__main__":
    main()
