"""Demo map generator: Pallet Town (Kanto Remake) for Pokemon Neuro Violet."""
from __future__ import annotations

import os
import sys

sys.path.insert(0, "/home/antigravity/pokemon-nv/engine")

from builder import KantoMapBuilder
from renderer import TmxRenderer
from validator import validate_tmx

OUT_TMX = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/Data/Tiled/Maps/101 PalletTown.tmx"
OUT_PNG = "/home/antigravity/pokemon-nv/renders/101_pallet_town.png"
OUT_DBG = "/home/antigravity/pokemon-nv/renders/101_pallet_town_debug.png"


def build_pallet_town() -> KantoMapBuilder:
    # 36x34 tiles (32x32 px each) = spacious, faithful FireRed Pallet Town with Gen 4/5 polish
    m = KantoMapBuilder(width=36, height=34, seed=151)

    # 1. Base grass across entire map
    m.fill_grass(0, 0, m.width, m.height, accent_chance=0.06)

    # 2. Southern coastline -> Route 21 Sea (y=26..33, x=12..23)
    m.paint_water_rect(x0=12, y0=26, w=12, h=8, sea=True, shore_n=True, shore_w=True, shore_e=True)

    # 3. Dirt roads connecting Route 1 (north), houses, plaza, Lab, and south coast
    path_cells = set()

    def add_rect(x0: int, y0: int, w: int, h: int) -> None:
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                path_cells.add((x, y))

    # North exit to Route 1 (dirt stops cleanly at y=4 before tall grass)
    add_rect(16, 4, 4, 11)
    # Main east-west boulevard (y=13..15, x=7..28)
    add_rect(7, 13, 22, 3)
    # Front-door walkways up to Player's House and Rival's House
    add_rect(9, 11, 3, 3)
    add_rect(23, 11, 3, 3)
    # West lane down to flower garden & south path (x=7..9, y=13..24)
    add_rect(7, 13, 3, 12)
    # South lane connecting west side to coast & lab (y=22..24, x=7..28)
    add_rect(7, 22, 22, 3)
    # East lane down to Prof. Oak's Lab (x=21..24, y=13..24)
    add_rect(21, 13, 4, 12)
    # Connector to south water overlook (x=15..18, y=23..25)
    add_rect(15, 23, 4, 3)

    m.paint_dirt_paths(path_cells)

    # 4. Stone plaza in front of Prof. Oak's Lab (southeast)
    m.paint_stone_plaza(19, 22, 9, 3)

    # 5. Dense forest border around town (with Route 1 opening north & sea south)
    m.stamp_tree_forest(
        rect_x0=-1,
        rect_y0=-1,
        rect_w=m.width + 2,
        rect_h=m.height + 2,
        tree_id="tree_round",
        exclude_rects=[
            (5, 5, 26, 21),    # Inner town clearing
            (15, 0, 6, 7),     # North Route 1 exit
            (11, 25, 14, 10),  # South Route 21 sea bay
        ],
    )

    # 6. Tall grass patch at the Route 1 north entrance (on green grass, classic Oak warning spot!)
    m.paint_tall_grass(16, 0, 4, 4)

    # 7. Buildings (with automatic Z=0..4 layers, shadows, doors & passages!)
    m.stamp_prefab("house_red", 8, 7)
    m.stamp_prefab("house_blue", 22, 7)
    m.stamp_prefab("lab_oak", 20, 15)

    # 8. Iconic Pallet Town details: flower beds, wooden fences, signs & lamps
    m.paint_fence_h(10, 17, 6)
    m.paint_flowers(10, 18, 6, 2, style="tulip")
    m.paint_flowers(10, 20, 6, 1, style="white")

    # Small flower accents near houses & east side of lab
    m.paint_flowers(6, 11, 2, 2, style="white")
    m.paint_flowers(28, 11, 2, 2, style="white")
    m.paint_flowers(28, 19, 2, 2, style="tulip")

    # Wooden fence along south overlook flanking the sea bay
    m.paint_fence_h(7, 25, 4)
    m.paint_fence_h(25, 25, 4)

    # Town signs & mailboxes
    m.stamp_prefab("sign_wood", 14, 11)   # Player house mailbox/sign
    m.stamp_prefab("sign_wood", 21, 11)   # Rival house mailbox/sign
    m.stamp_prefab("sign_metal", 16, 16)  # "PALLET TOWN - Shades of your journey await!"
    m.stamp_prefab("sign_wood", 18, 22)   # "OAK POKEMON RESEARCH LAB"

    # Street lamps with clean clearance from roofs
    m.stamp_prefab("lamp_wood_r", 14, 13)
    m.stamp_prefab("lamp_wood_l", 20, 11)

    # 9. PSDK map Borders
    m.apply_borders(margin=1)

    # 10. Register POIs for automated BFS reachability QA
    m.register_poi("route1_north", 17, 1)
    m.register_poi("player_house_front", 10, 13)
    m.register_poi("rival_house_front", 24, 13)
    m.register_poi("oak_lab_front", 23, 24)
    m.register_poi("south_shore", 17, 24)
    m.register_poi("west_garden_walk", 8, 19)

    return m


if __name__ == "__main__":
    os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)
    builder = build_pallet_town()
    builder.save(OUT_TMX)
    print(f"Saved TMX: {OUT_TMX}")

    rep = validate_tmx(OUT_TMX, pois=builder.pois)
    print(rep.summary())

    r = TmxRenderer()
    r.render(OUT_TMX, OUT_PNG)
    r.render(OUT_TMX, OUT_DBG, show_passages=True, show_systemtags=True, show_grid=True)
    print(f"Rendered: {OUT_PNG}")
    print(f"Rendered debug: {OUT_DBG}")
