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
    zones: Optional[List[Dict[str, Any]]] = None,
    hm_obstacles: Optional[List[Dict[str, Any]]] = None,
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

    # Parse <animation> definitions from any referenced TSX tileset
    # Key: (tileset_name, base_local_id) -> list of frame local_ids
    anim_defs: Dict[tuple, List[int]] = {}
    tmx_dir = os.path.dirname(os.path.abspath(tmx_path))
    for ts_el in root.findall("tileset"):
        source = ts_el.attrib.get("source")
        if not source:
            continue
        tsx_path = os.path.normpath(os.path.join(tmx_dir, source))
        tsx_root = ET.parse(tsx_path).getroot()
        ts_name = tsx_root.attrib["name"]
        for t_el in tsx_root.findall("tile"):
            anim_el = t_el.find("animation")
            if anim_el is not None:
                frames = [int(fr.attrib["tileid"]) for fr in anim_el.findall("frame")]
                if len(frames) > 1:
                    anim_defs[(ts_name, int(t_el.attrib["id"]))] = frames

    NUM_ANIM_FRAMES = 8
    anim_imgs = [Image.new("RGBA", (width * tw, height * th), (0, 0, 0, 0)) for _ in range(NUM_ANIM_FRAMES)]
    has_anim_tiles = False

    # Track whether we have passed the Z=1 group marker
    in_overhead = False

    def composite_layer(layer_el: ET.Element, target: Image.Image) -> None:
        nonlocal has_anim_tiles
        data_el = layer_el.find("data")
        if data_el is None or data_el.attrib.get("encoding") != "csv":
            return
        vals = [int(v.strip()) for v in data_el.text.replace("\n", ",").split(",") if v.strip()]
        for idx, raw_gid in enumerate(vals):
            if raw_gid == 0:
                continue
            gid = raw_gid & GID_MASK
            flip_bits = raw_gid & ~GID_MASK
            ts = renderer._find_tileset(tilesets, gid)
            if ts is None:
                continue
            lid = gid - ts.firstgid
            px = (idx % width) * tw
            py = (idx // width) * th

            # Check if this tile has a multi-frame animation in its TSX
            anim_frames = anim_defs.get((ts.name, lid))
            if anim_frames and not in_overhead:
                has_anim_tiles = True
                n_src = len(anim_frames)
                for f_idx in range(NUM_ANIM_FRAMES):
                    src_lid = anim_frames[(f_idx * n_src) // NUM_ANIM_FRAMES]
                    f_gid = (ts.firstgid + src_lid) | flip_bits
                    if f_gid not in tile_cache:
                        tile_cache[f_gid] = renderer._get_tile_image(ts, f_gid)
                    ftile = tile_cache[f_gid]
                    if ftile is not None:
                        anim_imgs[f_idx].alpha_composite(ftile, (px, py))

            if raw_gid not in tile_cache:
                tile_cache[raw_gid] = renderer._get_tile_image(ts, raw_gid)
            tile = tile_cache[raw_gid]
            if tile is not None:
                target.alpha_composite(tile, (px, py))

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

    anim_frame_count = 0
    if has_anim_tiles:
        anim_frame_count = NUM_ANIM_FRAMES
        for f_idx, aim in enumerate(anim_imgs):
            aim.save(os.path.join(out_dir, f"anim_{f_idx}.png"), optimize=True)

    payload = {
        "id": map_id,
        "name": display_name,
        "width": width,
        "height": height,
        "tile_size": tw,
        "spawn": spawn,
        "anim_frames": anim_frame_count,
        "passages": passages,
        "systemtags": systemtags,
        "interactables": interactables or [],
        "npcs": npcs or [],
        "warps": warps or [],
        "encounters": encounters or [],
        "zones": zones or [],
        "hm_obstacles": hm_obstacles or [],
    }
    with open(data_path, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, separators=(",", ":"))

    return {
        "ground": ground_path,
        "overhead": overhead_path,
        "data": data_path,
        "anim_frames": str(anim_frame_count),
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
