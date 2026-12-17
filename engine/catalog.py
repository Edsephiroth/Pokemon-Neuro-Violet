"""Prefab and tile catalog extractor for Pokemon Neuro Violet Tiled automapping rules."""
from __future__ import annotations

import json
import os
import xml.etree.ElementTree as ET
from collections import deque
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Tuple
from PIL import Image, ImageDraw

from renderer import TmxRenderer, GID_MASK

MAPS_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/Data/Tiled/Maps"
TILESETS_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/Data/Tiled/Tilesets"


@dataclass
class Prefab:
    id: str
    source_file: str
    width: int
    height: int
    # layer_name -> list of (dx, dy, tileset_basename, local_id, flip_bits)
    layers: Dict[str, List[Tuple[int, int, str, int, int]]] = field(default_factory=dict)
    # Bounding box inside the rule map (x0, y0, x1, y1)
    bbox: Tuple[int, int, int, int] = (0, 0, 0, 0)

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "source_file": self.source_file,
            "width": self.width,
            "height": self.height,
            "bbox": list(self.bbox),
            "layers": {
                k: [[dx, dy, ts, lid, fl] for (dx, dy, ts, lid, fl) in v]
                for k, v in self.layers.items()
            },
        }


def _parse_sparse_layer(layer_el: ET.Element, width: int, height: int) -> Dict[Tuple[int, int], int]:
    data_el = layer_el.find("data")
    if data_el is None or data_el.attrib.get("encoding") != "csv":
        return {}
    cells: Dict[Tuple[int, int], int] = {}
    chunks = data_el.findall("chunk")
    if chunks:
        for ch in chunks:
            cx0 = int(ch.attrib["x"])
            cy0 = int(ch.attrib["y"])
            cw = int(ch.attrib["width"])
            vals = [int(v.strip()) for v in (ch.text or "").replace("\n", ",").split(",") if v.strip()]
            for idx, val in enumerate(vals):
                if val != 0:
                    cells[(cx0 + idx % cw, cy0 + idx // cw)] = val
    else:
        vals = [int(v.strip()) for v in (data_el.text or "").replace("\n", ",").split(",") if v.strip()]
        for idx, val in enumerate(vals):
            if val != 0:
                cells[(idx % width, idx // width)] = val
    return cells


def extract_prefabs_from_rules(rule_tmx_path: str, prefix: str) -> List[Prefab]:
    root = ET.parse(rule_tmx_path).getroot()
    w = int(root.attrib["width"])
    h = int(root.attrib["height"])

    ts_list = []
    for ts_el in root.findall("tileset"):
        fg = int(ts_el.attrib["firstgid"])
        src = os.path.basename(ts_el.attrib.get("source", ts_el.attrib.get("name", "")))
        ts_list.append((fg, src))
    ts_list.sort()

    def resolve_gid(raw_gid: int) -> Tuple[str, int, int]:
        flip_bits = raw_gid & ~GID_MASK
        gid = raw_gid & GID_MASK
        chosen = ts_list[0]
        for fg, src in ts_list:
            if fg <= gid:
                chosen = (fg, src)
            else:
                break
        return chosen[1], gid - chosen[0], flip_bits

    layers_by_name: Dict[str, Dict[Tuple[int, int], int]] = {}
    for layer_el in root.findall("layer"):
        lname = layer_el.attrib["name"]
        layers_by_name[lname] = _parse_sparse_layer(layer_el, w, h)

    # Build occupied coordinate set from regions_output (or union of all output_* layers)
    occ: set[Tuple[int, int]] = set()
    if "regions_output" in layers_by_name and layers_by_name["regions_output"]:
        occ.update(layers_by_name["regions_output"].keys())
    else:
        for lname, grid in layers_by_name.items():
            if lname.startswith("output_"):
                occ.update(grid.keys())

    # Connected components (4-connected)
    visited: set[Tuple[int, int]] = set()
    components: List[Tuple[int, int, int, int, List[Tuple[int, int]]]] = []
    for pos in sorted(occ, key=lambda p: (p[1], p[0])):
        if pos in visited:
            continue
        q = deque([pos])
        visited.add(pos)
        cells = []
        x0 = x1 = pos[0]
        y0 = y1 = pos[1]
        while q:
            cx, cy = q.popleft()
            cells.append((cx, cy))
            if cx < x0: x0 = cx
            if cx > x1: x1 = cx
            if cy < y0: y0 = cy
            if cy > y1: y1 = cy
            for nxt in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                if nxt in occ and nxt not in visited:
                    visited.add(nxt)
                    q.append(nxt)
        components.append((x0, y0, x1, y1, cells))

    components.sort(key=lambda c: (c[1], c[0]))

    prefabs: List[Prefab] = []
    output_layer_names = [n for n in layers_by_name if n.startswith("output_")]
    input_layer_names = [n for n in layers_by_name if n.startswith("input_") and n != "input_▬_Bld_input"]
    for idx, (x0, y0, x1, y1, cells) in enumerate(components):
        cell_set = set(cells)
        pf = Prefab(
            id=f"{prefix}_{idx:02d}",
            source_file=os.path.basename(rule_tmx_path),
            width=x1 - x0 + 1,
            height=y1 - y0 + 1,
            bbox=(x0, y0, x1, y1),
        )
        has_visual = False
        # First populate from input_* layers (base tiles kept by Tiled automapping)
        merged: Dict[str, Dict[Tuple[int, int], Tuple[str, int, int]]] = {}
        for lname in input_layer_names:
            target_layer = lname[len("input_") :]
            grid = layers_by_name[lname]
            for (cx, cy) in cell_set:
                raw_gid = grid.get((cx, cy), 0)
                if raw_gid != 0:
                    merged.setdefault(target_layer, {})[(cx - x0, cy - y0)] = resolve_gid(raw_gid)
                    has_visual = True
        # Then overlay output_* layers
        for lname in output_layer_names:
            target_layer = lname[len("output_") :]
            grid = layers_by_name[lname]
            for (cx, cy) in cell_set:
                raw_gid = grid.get((cx, cy), 0)
                if raw_gid != 0:
                    merged.setdefault(target_layer, {})[(cx - x0, cy - y0)] = resolve_gid(raw_gid)
                    if target_layer != "passages":
                        has_visual = True
        for target_layer, tile_map in merged.items():
            pf.layers[target_layer] = [
                (dx, dy, ts_name, lid, fl)
                for (dx, dy), (ts_name, lid, fl) in sorted(tile_map.items(), key=lambda it: (it[0][1], it[0][0]))
            ]
        if has_visual:
            prefabs.append(pf)
    return prefabs


def render_prefab_sheet(
    prefabs: List[Prefab],
    out_path: str,
    renderer: Optional[TmxRenderer] = None,
    cols: int = 5,
    pad: int = 16,
    bg_color: Tuple[int, int, int, int] = (92, 168, 128, 255),
) -> None:
    if not prefabs:
        return
    if renderer is None:
        renderer = TmxRenderer()

    ts_cache: Dict[str, object] = {}
    from renderer import TilesetInfo

    def get_ts(ts_basename: str) -> TilesetInfo:
        if ts_basename not in ts_cache:
            tsx_path = os.path.join(TILESETS_DIR, ts_basename)
            name, tw, th, tc, tcols, img_src, trans = renderer._load_tsx(tsx_path)
            ts_cache[ts_basename] = TilesetInfo(1, name, tw, th, tc, tcols, img_src, trans)
        return ts_cache[ts_basename]

    thumbs: List[Tuple[str, Image.Image]] = []

    def layer_sort_key(lname: str) -> Tuple[int, str]:
        if "shdw" in lname or "shadow" in lname or "Shadow" in lname:
            return (0, lname)
        if "doors" in lname:
            return (1, lname)
        if "trunk" in lname:
            return (2, lname)
        if lname.endswith("_1"):
            return (3, lname)
        if lname.endswith("_2"):
            return (4, lname)
        if lname.endswith("_3"):
            return (5, lname)
        if lname.endswith("_4"):
            return (6, lname)
        if lname.endswith("_5"):
            return (7, lname)
        return (8, lname)

    for pf in prefabs:
        im = Image.new("RGBA", (pf.width * 32, pf.height * 32), bg_color)
        for lname in sorted(pf.layers.keys(), key=layer_sort_key):
            if lname == "passages":
                continue
            for dx, dy, ts_name, lid, fl in pf.layers[lname]:
                ts = get_ts(ts_name)
                tile = renderer._get_tile_image(ts, (1 + lid) | fl)
                if tile is not None:
                    im.alpha_composite(tile, (dx * 32, dy * 32))
        thumbs.append((f"{pf.id} ({pf.width}x{pf.height})", im))

    rows = [thumbs[i : i + cols] for i in range(0, len(thumbs), cols)]
    row_widths = [sum(max(im.width, 110) for _, im in r) + pad * (len(r) + 1) for r in rows]
    row_heights = [max(im.height for _, im in r) + 28 for r in rows]
    total_w = max(row_widths)
    total_h = sum(row_heights) + pad * (len(rows) + 1)

    sheet = Image.new("RGBA", (total_w, total_h), (30, 34, 42, 255))
    draw = ImageDraw.Draw(sheet)
    cy = pad
    for r, rh in zip(rows, row_heights):
        cx = pad
        for label, im in r:
            box_w = max(im.width, 110)
            draw.rectangle([cx - 2, cy - 2, cx + box_w + 2, cy + im.height + 22], outline=(180, 190, 210, 255))
            sheet.alpha_composite(im, (cx, cy + 20))
            draw.text((cx + 4, cy + 3), label, fill=(255, 255, 140, 255))
            cx += box_w + pad
        cy += rh + pad

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    sheet.save(out_path)


def build_all_catalogs(out_dir: str) -> Dict[str, List[Prefab]]:
    os.makedirs(out_dir, exist_ok=True)
    renderer = TmxRenderer()
    all_prefabs: Dict[str, List[Prefab]] = {}
    for prefix, fname, cols, page_size in [
        ("bld", "rules_TECH_buildings.tmx", 5, 35),
        ("tree", "rules_TECH_trees.tmx", 6, 50),
        ("nat", "rules_TECH_nature.tmx", 6, 50),
        ("asset", "rules_TECH_assets.tmx", 7, 50),
    ]:
        path = os.path.join(MAPS_DIR, fname)
        pfs = extract_prefabs_from_rules(path, prefix)
        all_prefabs[prefix] = pfs
        if len(pfs) > page_size:
            for pi, start in enumerate(range(0, len(pfs), page_size)):
                sheet_path = os.path.join(out_dir, f"sheet_{prefix}_p{pi}.png")
                render_prefab_sheet(pfs[start : start + page_size], sheet_path, renderer=renderer, cols=cols)
            print(f"Extracted {len(pfs):3d} prefabs from {fname} -> {prefix}_p0..p{pi}.png")
        else:
            sheet_path = os.path.join(out_dir, f"sheet_{prefix}.png")
            render_prefab_sheet(pfs, sheet_path, renderer=renderer, cols=cols)
            print(f"Extracted {len(pfs):3d} prefabs from {fname} -> {sheet_path}")

    json_path = os.path.join(out_dir, "prefabs.json")
    with open(json_path, "w", encoding="utf-8") as f:
        json.dump(
            {k: [p.to_dict() for p in v] for k, v in all_prefabs.items()},
            f,
            indent=2,
            ensure_ascii=False,
        )
    print(f"Saved catalog JSON to {json_path}")
    return all_prefabs


if __name__ == "__main__":
    build_all_catalogs("/home/antigravity/pokemon-nv/engine/catalog")
