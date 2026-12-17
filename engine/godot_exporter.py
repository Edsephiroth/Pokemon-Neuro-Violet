"""Exports Pokemon Neuro Violet TMX maps to lightweight Godot 4 Web-ready map bundles."""
from __future__ import annotations

import json
import os
import xml.etree.ElementTree as ET
from typing import Any, Dict, List, Optional
from PIL import Image

from renderer import TmxRenderer, GID_MASK, HIDDEN_SYSTEM_LAYERS


def export_tmx_to_godot(
    tmx_path: str,
    out_dir: str,
    map_id: str,
    display_name: str,
    spawn: List[int],
    interactables: Optional[List[Dict[str, Any]]] = None,
    warps: Optional[List[Dict[str, Any]]] = None,
    npcs: Optional[List[Dict[str, Any]]] = None,
    encounters: Optional[List[Dict[str, Any]]] = None,
) -> Dict[str, str]:
    """
    Bakes a TMX map into:
      - ground.png   (Z=0 and Z=1 layers, rendered below player/NPCs)
      - overhead.png (Z=2, Z=3, Z=4 layers, rendered above player/NPCs)
      - map_data.json (passages, systemtags, spawn, interactables, npcs, warps)
    """
    os.makedirs(out_dir, exist_ok=True)
    root = ET.parse(tmx_path).getroot()
    width = int(root.attrib["width"])
    height = int(root.attrib["height"])
    tw = int(root.attrib["tilewidth"])
    th = int(root.attrib["tileheight"])

    renderer = TmxRenderer()
    tilesets = renderer._resolve_tilesets(tmx_path, root)
    tile_cache: Dict[int, Optional[Image.Image]] = {}

    ground_img = Image.new("RGBA", (width * tw, height * th), (0, 0, 0, 255))
    overhead_img = Image.new("RGBA", (width * tw, height * th), (0, 0, 0, 0))

    # Track whether we have passed the Z=1 group marker
    in_overhead = False

    def composite_layer(layer_el: ET.Element, target: Image.Image) -> None:
        data_el = layer_el.find("data")
        if data_el is None or data_el.attrib.get("encoding") != "csv":
            return
        vals = [int(v.strip()) for v in data_el.text.replace("\n", ",").split(",") if v.strip()]
        for idx, raw_gid in enumerate(vals):
            if raw_gid == 0:
                continue
            if raw_gid not in tile_cache:
                gid = raw_gid & GID_MASK
                ts = renderer._find_tileset(tilesets, gid)
                tile_cache[raw_gid] = renderer._get_tile_image(ts, raw_gid) if ts else None
            tile = tile_cache[raw_gid]
            if tile is not None:
                target.alpha_composite(tile, ((idx % width) * tw, (idx // width) * th))

    for child in root:
        if child.tag == "group":
            gname = child.attrib.get("name", "")
            if gname == "Z=1":
                in_overhead = True
        elif child.tag == "layer":
            lname = child.attrib.get("name", "")
            visible = child.attrib.get("visible", "1") != "0"
            if lname in HIDDEN_SYSTEM_LAYERS or not visible:
                continue
            composite_layer(child, overhead_img if in_overhead else ground_img)

    # Extract passages and systemtags grids
    ts_list = sorted((ts.firstgid, f"{ts.name}.tsx") for ts in tilesets)

    def local_id(raw_gid: int, expected_name: str) -> int:
        if raw_gid == 0:
            return 0
        gid = raw_gid & GID_MASK
        chosen = None
        for ts in tilesets:
            if ts.firstgid <= gid:
                chosen = ts
            else:
                break
        if chosen and chosen.name == expected_name:
            return gid - chosen.firstgid
        return 0

    def read_grid(layer_name: str, ts_name: str) -> List[List[int]]:
        for l in root.findall("layer"):
            if l.attrib.get("name") == layer_name:
                vals = [int(v.strip()) for v in l.find("data").text.replace("\n", ",").split(",") if v.strip()]
                return [
                    [local_id(vals[y * width + x], ts_name) for x in range(width)]
                    for y in range(height)
                ]
        return [[0] * width for _ in range(height)]

    passages = read_grid("passages", "passages")
    systemtags = read_grid("systemtags", "systemtags")

    ground_path = os.path.join(out_dir, "ground.png")
    overhead_path = os.path.join(out_dir, "overhead.png")
    data_path = os.path.join(out_dir, "map_data.json")

    ground_img.save(ground_path, optimize=True)
    overhead_img.save(overhead_path, optimize=True)

    payload = {
        "id": map_id,
        "name": display_name,
        "width": width,
        "height": height,
        "tile_size": tw,
        "spawn": spawn,
        "passages": passages,
        "systemtags": systemtags,
        "interactables": interactables or [],
        "npcs": npcs or [],
        "warps": warps or [],
        "encounters": encounters or [],
    }
    with open(data_path, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, separators=(",", ":"))

    return {
        "ground": ground_path,
        "overhead": overhead_path,
        "data": data_path,
    }


if __name__ == "__main__":
    # Export Pallet Town demo into Godot project
    out = export_tmx_to_godot(
        tmx_path="/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/Data/Tiled/Maps/101 PalletTown.tmx",
        out_dir="/home/antigravity/pokemon-nv/godot_project/assets/maps/pallet_town",
        map_id="pallet_town",
        display_name="Cidade de Pallet",
        spawn=[17, 14],
        interactables=[
            {"x": 14, "y": 11, "lines": ["Casa de Red"]},
            {"x": 21, "y": 11, "lines": ["Casa de Blue"]},
            {"x": 16, "y": 16, "lines": ["CIDADE DE PALLET", "As cores da sua jornada aguardam!"]},
            {"x": 18, "y": 22, "lines": ["LABORATÓRIO POKÉMON DO PROF. CARVALHO"]},
            {"x": 10, "y": 12, "lines": ["A porta está destrancada. (Interiores serão adicionados na Fase 3!)"]},
            {"x": 24, "y": 12, "lines": ["Casa do seu rival Blue. (Interiores serão adicionados na Fase 3!)"]},
            {"x": 23, "y": 21, "lines": ["Entrada do Laboratório do Prof. Carvalho. (Interiores na Fase 3!)"]},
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
                    "Prof. Carvalho: Olá! Bem-vindo ao mundo de Pokémon Neuro Violet!",
                    "Estamos reconstruindo toda a região de Kanto em Godot 4!",
                    "Experimente andar pela cidade, testar a grama alta ao norte ou olhar o mar ao sul."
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
                    "Blue: Ei! Finalmente chegou!",
                    "Meu avô está esperando perto do Laboratório ao sul.",
                    "Quando os outros mapas de Kanto estiverem prontos, vou ser o primeiro a vencer todos os Ginásios!"
                ],
            },
        ],
    )
    print("Exported Pallet Town to Godot:", out)
