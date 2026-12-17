"""Pixel-accurate Tiled (.tmx) to PNG renderer for Pokemon Neuro Violet (PSDK)."""
from __future__ import annotations

import os
import xml.etree.ElementTree as ET
from dataclasses import dataclass
from typing import Dict, List, Optional, Tuple
from PIL import Image, ImageDraw

FLIP_H = 0x80000000
FLIP_V = 0x40000000
FLIP_D = 0x20000000
GID_MASK = 0x1FFFFFFF

HIDDEN_SYSTEM_LAYERS = {"systemtags", "passages", "Borders", "▬_Bld_input"}


@dataclass
class TilesetInfo:
    firstgid: int
    name: str
    tilewidth: int
    tileheight: int
    tilecount: int
    columns: int
    image_path: str
    trans: Optional[str]
    _image: Optional[Image.Image] = None

    def get_image(self, cache: Dict[str, Image.Image]) -> Image.Image:
        if self._image is None:
            key = f"{self.image_path}|{self.trans or ''}"
            if key not in cache:
                cache[key] = _apply_trans_color(Image.open(self.image_path), self.trans)
            self._image = cache[key]
        return self._image


def _apply_trans_color(img: Image.Image, trans_hex: Optional[str]) -> Image.Image:
    rgba = img.convert("RGBA")
    if not trans_hex:
        return rgba
    trans_hex = trans_hex.lstrip("#")
    tr = int(trans_hex[0:2], 16)
    tg = int(trans_hex[2:4], 16)
    tb = int(trans_hex[4:6], 16)
    pixels = rgba.load()
    w, h = rgba.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = pixels[x, y]
            if r == tr and g == tg and b == tb:
                pixels[x, y] = (0, 0, 0, 0)
    return rgba


class TmxRenderer:
    def __init__(self) -> None:
        self._tsx_cache: Dict[str, Tuple[str, int, int, int, int, str, Optional[str]]] = {}
        self._image_cache: Dict[str, Image.Image] = {}

    def _load_tsx(self, tsx_path: str) -> Tuple[str, int, int, int, int, str, Optional[str]]:
        abs_path = os.path.abspath(tsx_path)
        if abs_path in self._tsx_cache:
            return self._tsx_cache[abs_path]

        root = ET.parse(abs_path).getroot()
        name = root.attrib["name"]
        tw = int(root.attrib["tilewidth"])
        th = int(root.attrib["tileheight"])
        tilecount = int(root.attrib["tilecount"])
        columns = int(root.attrib["columns"])

        img_el = root.find("image")
        if img_el is None:
            raise ValueError(f"Tileset {abs_path} has no <image> element")
        img_src = os.path.normpath(os.path.join(os.path.dirname(abs_path), img_el.attrib["source"]))
        trans = img_el.attrib.get("trans")

        entry = (name, tw, th, tilecount, columns, img_src, trans)
        self._tsx_cache[abs_path] = entry
        return entry

    def _resolve_tilesets(self, tmx_path: str, root: ET.Element) -> List[TilesetInfo]:
        tmx_dir = os.path.dirname(os.path.abspath(tmx_path))
        tilesets: List[TilesetInfo] = []
        for ts_el in root.findall("tileset"):
            firstgid = int(ts_el.attrib["firstgid"])
            source = ts_el.attrib.get("source")
            if source:
                tsx_path = os.path.normpath(os.path.join(tmx_dir, source))
                name, tw, th, tilecount, columns, img_src, trans = self._load_tsx(tsx_path)
            else:
                name = ts_el.attrib["name"]
                tw = int(ts_el.attrib["tilewidth"])
                th = int(ts_el.attrib["tileheight"])
                tilecount = int(ts_el.attrib["tilecount"])
                columns = int(ts_el.attrib["columns"])
                img_el = ts_el.find("image")
                img_src = os.path.normpath(os.path.join(tmx_dir, img_el.attrib["source"]))
                trans = img_el.attrib.get("trans")
            tilesets.append(TilesetInfo(firstgid, name, tw, th, tilecount, columns, img_src, trans))
        tilesets.sort(key=lambda t: t.firstgid)
        return tilesets

    @staticmethod
    def _find_tileset(tilesets: List[TilesetInfo], gid: int) -> Optional[TilesetInfo]:
        chosen = None
        for ts in tilesets:
            if ts.firstgid <= gid:
                chosen = ts
            else:
                break
        return chosen

    def _get_tile_image(self, ts: TilesetInfo, raw_gid: int) -> Optional[Image.Image]:
        gid = raw_gid & GID_MASK
        local_id = gid - ts.firstgid
        if local_id < 0 or local_id >= ts.tilecount:
            return None
        col = local_id % ts.columns
        row = local_id // ts.columns
        x0 = col * ts.tilewidth
        y0 = row * ts.tileheight
        tile = ts.get_image(self._image_cache).crop((x0, y0, x0 + ts.tilewidth, y0 + ts.tileheight))

        fh = bool(raw_gid & FLIP_H)
        fv = bool(raw_gid & FLIP_V)
        fd = bool(raw_gid & FLIP_D)
        if fd:
            tile = tile.transpose(Image.Transpose.TRANSPOSE)
        if fh:
            tile = tile.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if fv:
            tile = tile.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
        return tile

    def render(
        self,
        tmx_path: str,
        out_path: str,
        show_passages: bool = False,
        show_systemtags: bool = False,
        show_grid: bool = False,
        scale: float = 1.0,
    ) -> Image.Image:
        root = ET.parse(tmx_path).getroot()
        width = int(root.attrib["width"])
        height = int(root.attrib["height"])
        tw = int(root.attrib["tilewidth"])
        th = int(root.attrib["tileheight"])
        tilesets = self._resolve_tilesets(tmx_path, root)

        canvas = Image.new("RGBA", (width * tw, height * th), (0, 0, 0, 255))
        tile_cache: Dict[int, Optional[Image.Image]] = {}

        def draw_layer(layer_el: ET.Element, alpha_mult: float = 1.0) -> None:
            data_el = layer_el.find("data")
            if data_el is None or data_el.attrib.get("encoding") != "csv":
                return
            raw_vals = [int(v.strip()) for v in data_el.text.replace("\n", ",").split(",") if v.strip()]
            for idx, raw_gid in enumerate(raw_vals):
                if raw_gid == 0:
                    continue
                if raw_gid not in tile_cache:
                    gid = raw_gid & GID_MASK
                    ts = self._find_tileset(tilesets, gid)
                    tile_cache[raw_gid] = self._get_tile_image(ts, raw_gid) if ts else None
                tile = tile_cache[raw_gid]
                if tile is None:
                    continue
                if alpha_mult < 1.0:
                    t = tile.copy()
                    r, g, b, a = t.split()
                    a = a.point(lambda p: int(p * alpha_mult))
                    t = Image.merge("RGBA", (r, g, b, a))
                else:
                    t = tile
                x = (idx % width) * tw
                y = (idx // width) * th
                canvas.alpha_composite(t, (x, y))

        for layer_el in root.findall("layer"):
            name = layer_el.attrib.get("name", "")
            visible = layer_el.attrib.get("visible", "1") != "0"
            if name in HIDDEN_SYSTEM_LAYERS:
                continue
            if not visible:
                continue
            draw_layer(layer_el)

        if show_systemtags:
            for layer_el in root.findall("layer"):
                if layer_el.attrib.get("name") == "systemtags":
                    draw_layer(layer_el, alpha_mult=0.55)

        if show_passages:
            for layer_el in root.findall("layer"):
                if layer_el.attrib.get("name") == "passages":
                    draw_layer(layer_el, alpha_mult=0.45)

        if show_grid:
            draw = ImageDraw.Draw(canvas, "RGBA")
            for x in range(0, width * tw, tw):
                draw.line([(x, 0), (x, height * th)], fill=(255, 255, 255, 45), width=1)
            for y in range(0, height * th, th):
                draw.line([(0, y), (width * tw, y)], fill=(255, 255, 255, 45), width=1)

        if scale != 1.0:
            nw = max(1, int(canvas.width * scale))
            nh = max(1, int(canvas.height * scale))
            canvas = canvas.resize((nw, nh), Image.Resampling.NEAREST)

        os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
        canvas.save(out_path)
        return canvas


if __name__ == "__main__":
    import sys

    if len(sys.argv) < 3:
        print("Usage: python3 renderer.py <input.tmx> <output.png> [--passages] [--systemtags] [--grid]")
        sys.exit(1)
    r = TmxRenderer()
    r.render(
        sys.argv[1],
        sys.argv[2],
        show_passages="--passages" in sys.argv,
        show_systemtags="--systemtags" in sys.argv,
        show_grid="--grid" in sys.argv,
    )
    print(f"Rendered {sys.argv[2]}")
