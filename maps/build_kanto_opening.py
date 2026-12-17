"""Builds, validates, renders, and exports Pallet Town <-> Route 1 <-> Viridian City."""
from __future__ import annotations

import os
import shutil
import sys

sys.path.insert(0, "/home/antigravity/pokemon-nv/engine")
sys.path.insert(0, "/home/antigravity/pokemon-nv/maps")

from builder import KantoMapBuilder
from gen_pallet_town import build_pallet_town
from godot_exporter import export_tmx_to_godot
from renderer import TmxRenderer
from validator import validate_tmx

TMX_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/Data/Tiled/Maps"
GFX_CHAR_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/graphics/characters"
GODOT_DIR = "/home/antigravity/pokemon-nv/godot_project"
RENDER_DIR = "/home/antigravity/pokemon-nv/renders"


def _add_rect(cells: set, x0: int, y0: int, w: int, h: int) -> None:
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            cells.add((x, y))


def build_route_1() -> KantoMapBuilder:
    # 36x44 classic winding Route 1 with one-way jump-down ledges and tall grass
    m = KantoMapBuilder(width=36, height=44, seed=101)
    m.fill_grass(0, 0, m.width, m.height, accent_chance=0.07)

    # Winding dirt road from South (Pallet) -> East -> Center -> West -> North (Viridian)
    paths = set()
    _add_rect(paths, 16, 36, 4, 8)   # South entrance from Pallet Town
    _add_rect(paths, 16, 35, 11, 3)  # East bend
    _add_rect(paths, 24, 24, 3, 13)  # East ascending lane
    _add_rect(paths, 11, 24, 16, 3)  # Central east-west connector
    _add_rect(paths, 11, 14, 3, 12)  # West ascending lane
    _add_rect(paths, 11, 13, 10, 3)  # Upper bend toward center
    _add_rect(paths, 16, 0, 4, 15)   # North exit to Viridian City
    m.paint_dirt_paths(paths)

    # Dense forest borders (open north x=15..20 and south x=15..20) + inner tree islands
    m.stamp_tree_forest(
        rect_x0=-1,
        rect_y0=-1,
        rect_w=m.width + 2,
        rect_h=m.height + 2,
        tree_id="tree_round",
        exclude_rects=[
            (5, 5, 26, 34),    # Inner route valley
            (15, 0, 6, 7),     # North exit to Viridian City
            (15, 38, 6, 7),    # South exit to Pallet Town
        ],
    )

    # Scenic interior tree clusters dividing route lanes
    m.stamp_prefab("tree_round", 17, 27)
    m.stamp_prefab("tree_round", 19, 27)
    m.stamp_prefab("tree_round", 22, 16)
    m.stamp_prefab("tree_round", 24, 16)
    m.stamp_prefab("tree_round", 7, 29)

    # Iconic Route 1 Tall Grass patches (Kanto + Johto + Hoenn early-route mons!)
    m.paint_tall_grass(6, 33, 8, 5)    # Southwest grass patch
    m.paint_tall_grass(21, 30, 8, 4)   # Southeast grass patch
    m.paint_tall_grass(14, 19, 8, 4)   # Central grass patch
    m.paint_tall_grass(21, 7, 8, 6)    # Northeast grass patch
    m.paint_tall_grass(6, 7, 8, 5)     # Northwest grass patch

    # Classic Kanto One-Way Jump-Down Ledges (shortcut returning south to Pallet!)
    m.paint_ledge_down(6, 26, 5)
    m.paint_ledge_down(15, 32, 6)
    m.paint_ledge_down(22, 22, 7)
    m.paint_ledge_down(15, 11, 6)

    # Flowers & wooden route signs
    m.paint_flowers(28, 35, 2, 2, style="tulip")
    m.paint_flowers(6, 19, 3, 2, style="white")
    m.paint_flowers(28, 14, 2, 2, style="tulip")
    m.paint_fence_h(10, 38, 5)
    m.stamp_prefab("sign_wood", 14, 36)  # "ROTA 1 - Cidade de Pallet <-> Cidade de Viridian"
    m.stamp_prefab("sign_wood", 21, 13)  # "Dica: Pule os degraus para voltar rapido!"

    m.apply_borders(margin=1)

    m.register_poi("south_pallet_entry", 17, 42)
    m.register_poi("north_viridian_exit", 17, 1)
    m.register_poi("mart_clerk_spot", 23, 28)
    m.register_poi("center_grass", 17, 21)
    return m


def build_viridian_city() -> KantoMapBuilder:
    # 44x40 classic FireRed Viridian City: Pokemon Center, Poke Mart, Gym, School, Pond!
    m = KantoMapBuilder(width=44, height=40, seed=102)
    m.fill_grass(0, 0, m.width, m.height, accent_chance=0.05)

    # Scenic Southwest Pond
    m.paint_water_rect(x0=6, y0=27, w=9, h=7, sea=False, shore_n=True, shore_w=True, shore_e=True)

    # City road network
    paths = set()
    _add_rect(paths, 20, 30, 4, 10)  # South entrance from Route 1
    _add_rect(paths, 15, 29, 17, 3)  # South boulevard (Pokemon Center)
    _add_rect(paths, 20, 14, 4, 18)  # Central North-South Avenue
    _add_rect(paths, 8, 19, 28, 3)   # Mid East-West Avenue (School -> Mart -> West Route 22)
    _add_rect(paths, 20, 0, 4, 16)   # North exit toward Route 2
    _add_rect(paths, 0, 19, 10, 3)   # West exit toward Route 22
    _add_rect(paths, 23, 14, 13, 3)  # Gym plaza approach (Northeast)
    m.paint_dirt_paths(paths)

    # Stone plazas in front of Pokemon Center, Poke Mart, and Viridian Gym
    m.paint_stone_plaza(17, 28, 9, 3)  # Pokemon Center plaza
    m.paint_stone_plaza(28, 20, 7, 3)  # Poke Mart plaza
    m.paint_stone_plaza(26, 13, 11, 3) # Viridian Gym plaza

    # Dense forest borders (open south to Route 1, north to Route 2, west to Route 22)
    m.stamp_tree_forest(
        rect_x0=-1,
        rect_y0=-1,
        rect_w=m.width + 2,
        rect_h=m.height + 2,
        tree_id="tree_round",
        exclude_rects=[
            (5, 5, 34, 30),    # Inner city
            (19, 34, 6, 7),    # South entrance from Route 1
            (19, 0, 6, 7),     # North exit (Route 2)
            (0, 18, 7, 5),     # West exit (Route 22)
        ],
    )

    # Core Viridian City Buildings
    m.stamp_prefab("pokecenter", 18, 22)     # Pokemon Center (center-south, 7x7)
    m.stamp_prefab("pokemart", 29, 15)       # Poke Mart (east, 5x6)
    m.stamp_prefab("bld_31", 27, 6)          # Viridian Gym (northeast, 9x7)
    m.stamp_prefab("house_large_red", 8, 12) # Trainer School (center-west, 9x7)
    m.stamp_prefab("house_teal", 8, 6)       # North-west cottage (6x6)

    # City details: flowers, fences, signs, streetlights
    m.paint_flowers(6, 24, 5, 2, style="tulip")
    m.paint_flowers(15, 24, 2, 2, style="white")
    m.paint_flowers(35, 19, 3, 2, style="tulip")
    m.paint_flowers(15, 8, 3, 2, style="white")

    m.paint_fence_h(6, 26, 9)
    m.paint_fence_h(26, 33, 8)

    m.stamp_prefab("sign_metal", 25, 32)   # "CIDADE DE VIRIDIAN - O Paraiso Eternamente Verde!"
    m.stamp_prefab("sign_wood", 25, 13)    # "GINASIO DE VIRIDIAN - Fechado no momento"
    m.stamp_prefab("sign_wood", 17, 18)    # "ESCOLA DE TREINADORES"
    m.stamp_prefab("lamp_wood_r", 18, 31)
    m.stamp_prefab("lamp_wood_l", 25, 22)
    m.stamp_prefab("lamp_wood_r", 18, 14)

    m.apply_borders(margin=1)

    m.register_poi("south_route1_entry", 21, 38)
    m.register_poi("pokecenter_front", 21, 29)
    m.register_poi("pokemart_front", 31, 21)
    m.register_poi("gym_front", 31, 14)
    m.register_poi("school_front", 12, 20)
    m.register_poi("north_route2_exit", 21, 2)
    m.register_poi("west_route22_exit", 2, 20)
    return m


def main() -> None:
    os.makedirs(RENDER_DIR, exist_ok=True)
    sprites_out = os.path.join(GODOT_DIR, "assets", "sprites")
    os.makedirs(sprites_out, exist_ok=True)
    for fn in ["npc_clerk.png", "npc_nurse-01.png", "npc_boy.png", "npc_lass-01.png"]:
        src = os.path.join(GFX_CHAR_DIR, fn)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(sprites_out, fn))

    # Encounter tables (Kanto + Johto + Hoenn early-route Pokemon!)
    pallet_encounters = [
        {"id": "pidgey", "min_lv": 2, "max_lv": 4, "weight": 20},
        {"id": "rattata", "min_lv": 2, "max_lv": 4, "weight": 15},
        {"id": "sentret", "min_lv": 2, "max_lv": 4, "weight": 15},      # Johto
        {"id": "zigzagoon", "min_lv": 2, "max_lv": 4, "weight": 15},    # Hoenn
        {"id": "caterpie", "min_lv": 2, "max_lv": 4, "weight": 10},
        {"id": "wurmple", "min_lv": 2, "max_lv": 4, "weight": 10},      # Hoenn
        {"id": "pikachu", "min_lv": 3, "max_lv": 5, "weight": 8},
        {"id": "eevee", "min_lv": 4, "max_lv": 5, "weight": 7},
    ]

    route1_encounters = [
        {"id": "pidgey", "min_lv": 2, "max_lv": 5, "weight": 14},       # Kanto
        {"id": "rattata", "min_lv": 2, "max_lv": 5, "weight": 10},      # Kanto
        {"id": "sentret", "min_lv": 3, "max_lv": 5, "weight": 12},      # Johto
        {"id": "hoothoot", "min_lv": 3, "max_lv": 5, "weight": 10},     # Johto
        {"id": "ledyba", "min_lv": 3, "max_lv": 5, "weight": 8},        # Johto
        {"id": "spinarak", "min_lv": 3, "max_lv": 5, "weight": 7},      # Johto
        {"id": "mareep", "min_lv": 4, "max_lv": 5, "weight": 6},        # Johto
        {"id": "poochyena", "min_lv": 3, "max_lv": 5, "weight": 10},    # Hoenn
        {"id": "zigzagoon", "min_lv": 3, "max_lv": 5, "weight": 10},    # Hoenn
        {"id": "taillow", "min_lv": 3, "max_lv": 5, "weight": 8},       # Hoenn
        {"id": "shroomish", "min_lv": 4, "max_lv": 5, "weight": 6},     # Hoenn
        {"id": "ralts", "min_lv": 4, "max_lv": 5, "weight": 4},         # Hoenn (rare!)
        {"id": "pikachu", "min_lv": 4, "max_lv": 5, "weight": 5},       # Kanto (rare!)
    ]

    renderer = TmxRenderer()

    # 1. Pallet Town (with North warps to Route 1)
    pallet = build_pallet_town()
    pallet_tmx = os.path.join(TMX_DIR, "101 PalletTown.tmx")
    pallet.save(pallet_tmx)
    print("PALLET:", validate_tmx(pallet_tmx, pois=pallet.pois).summary())
    export_tmx_to_godot(
        tmx_path=pallet_tmx,
        out_dir=os.path.join(GODOT_DIR, "assets/maps/pallet_town"),
        map_id="pallet_town",
        display_name="Cidade de Pallet",
        spawn=[17, 14],
        encounters=pallet_encounters,
        warps=[
            {"x": x, "y": 0, "to_map": "route_1", "to_x": x, "to_y": 42, "to_dir": "up"}
            for x in range(16, 20)
        ],
        interactables=[
            {"x": 14, "y": 11, "lines": ["Casa de Red"]},
            {"x": 21, "y": 11, "lines": ["Casa de Blue"]},
            {"x": 16, "y": 16, "lines": ["CIDADE DE PALLET", "As cores da sua jornada aguardam!"]},
            {"x": 18, "y": 22, "lines": ["LABORATORIO POKEMON DO PROF. CARVALHO"]},
            {"x": 10, "y": 12, "lines": ["Casa de Red. (Interiores na proxima fase!)"]},
            {"x": 24, "y": 12, "lines": ["Casa de Blue. (Interiores na proxima fase!)"]},
            {"x": 23, "y": 21, "lines": ["Laboratorio do Prof. Carvalho. (Interiores na proxima fase!)"]},
        ],
        npcs=[
            {
                "id": "prof_oak",
                "name": "Prof. Carvalho",
                "sprite": "res://assets/sprites/npc_prof-oak.png",
                "x": 23,
                "y": 23,
                "dir": "down",
                "lines": [
                    "Prof. Carvalho: Ola! Siga para o norte pela Rota 1 ate a Cidade de Viridian!",
                    "Dizem que Pokemon de Johto e Hoenn tambem apareceram por la recentemente!",
                ],
            },
            {
                "id": "rival_blue",
                "name": "Blue",
                "sprite": "res://assets/sprites/npc_blue.png",
                "x": 24,
                "y": 14,
                "dir": "left",
                "lines": [
                    "Blue: Ei! Ja capturou algum Pokemon de Johto ou Hoenn na Rota 1?",
                    "Estou indo para a Cidade de Viridian treinar meu time!",
                ],
            },
        ],
    )

    # 2. Route 1 (South -> Pallet Town, North -> Viridian City)
    r1 = build_route_1()
    r1_tmx = os.path.join(TMX_DIR, "102 Route1.tmx")
    r1.save(r1_tmx)
    print("ROUTE 1:", validate_tmx(r1_tmx, pois=r1.pois).summary())
    renderer.render(r1_tmx, os.path.join(RENDER_DIR, "102_route1.png"))
    export_tmx_to_godot(
        tmx_path=r1_tmx,
        out_dir=os.path.join(GODOT_DIR, "assets/maps/route_1"),
        map_id="route_1",
        display_name="Rota 1",
        spawn=[17, 41],
        encounters=route1_encounters,
        warps=(
            [{"x": x, "y": 43, "to_map": "pallet_town", "to_x": x, "to_y": 1, "to_dir": "down"} for x in range(16, 20)]
            + [{"x": x, "y": 0, "to_map": "viridian_city", "to_x": x + 4, "to_y": 38, "to_dir": "up"} for x in range(16, 20)]
        ),
        interactables=[
            {"x": 14, "y": 36, "lines": ["ROTA 1", "Sul: Cidade de Pallet | Norte: Cidade de Viridian"]},
            {"x": 21, "y": 13, "lines": ["Dica de Treinador: Voce pode pular os degraus de cima para baixo!"]},
        ],
        npcs=[
            {
                "id": "route1_clerk",
                "name": "Atendente do Poke Mart",
                "sprite": "res://assets/sprites/npc_clerk.png",
                "x": 24,
                "y": 29,
                "dir": "left",
                "lines": [
                    "Atendente: Ola! Trabalho no Poke Mart da Cidade de Viridian.",
                    "Aqui na Rota 1 vivem Pokemon de Kanto, Johto e Hoenn — ate Ralts e Mareep!",
                    "Tome cuidado com o HP do seu time e visite o Centro Pokemon ao norte!",
                ],
            },
            {
                "id": "route1_boy",
                "name": "Jovem",
                "sprite": "res://assets/sprites/npc_boy.png",
                "x": 13,
                "y": 24,
                "dir": "down",
                "lines": [
                    "Jovem: Sabia que voce pode pular aqueles degraus de terra para voltar mais rapido para Pallet?",
                    "Acabei de ver um Zigzagoon e um Sentret correndo pela grama alta!",
                ],
            },
        ],
    )

    # 3. Viridian City (South -> Route 1)
    vc = build_viridian_city()
    vc_tmx = os.path.join(TMX_DIR, "103 ViridianCity.tmx")
    vc.save(vc_tmx)
    print("VIRIDIAN:", validate_tmx(vc_tmx, pois=vc.pois).summary())
    renderer.render(vc_tmx, os.path.join(RENDER_DIR, "103_viridian_city.png"))
    export_tmx_to_godot(
        tmx_path=vc_tmx,
        out_dir=os.path.join(GODOT_DIR, "assets/maps/viridian_city"),
        map_id="viridian_city",
        display_name="Cidade de Viridian",
        spawn=[21, 37],
        encounters=route1_encounters,
        warps=[
            {"x": x, "y": 39, "to_map": "route_1", "to_x": x - 4, "to_y": 1, "to_dir": "down"}
            for x in range(20, 24)
        ],
        interactables=[
            {"x": 25, "y": 32, "lines": ["CIDADE DE VIRIDIAN", "O Paraiso Eternamente Verde!"]},
            {"x": 25, "y": 13, "lines": ["GINASIO POKEMON DE VIRIDIAN", "As portas estao trancadas... O Lider parece ausente."]},
            {"x": 17, "y": 18, "lines": ["ESCOLA DE TREINADORES DE VIRIDIAN", "Dica: Consulte o Sumario para ver a Nature, Habilidade e IVs dos seus Pokemon!"]},
        ],
        npcs=[
            {
                "id": "nurse_joy",
                "name": "Enfermeira Joy",
                "sprite": "res://assets/sprites/npc_nurse-01.png",
                "x": 21,
                "y": 29,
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
                "y": 21,
                "dir": "right",
                "lines": [
                    "Garota: Ao norte fica a Rota 2 e a Floresta de Viridian, e a oeste a Rota 22!",
                    "Os proximos mapas de Kanto serao liberados em breve!",
                ],
            },
            {
                "id": "viridian_clerk",
                "name": "Vendedor",
                "sprite": "res://assets/sprites/npc_clerk.png",
                "x": 31,
                "y": 21,
                "dir": "down",
                "lines": [
                    "Vendedor: O Poke Mart de Viridian tem tudo para sua jornada!",
                    "Dica: Enfraqueca o Pokemon selvagem e aplique Sono ou Paralisia para aumentar muito a chance de captura!",
                ],
            },
        ],
    )
    print("All 3 maps built, validated, and exported to Godot!")


if __name__ == "__main__":
    main()
