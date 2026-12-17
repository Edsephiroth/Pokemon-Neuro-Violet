"""Playability, collision, and PSDK systemtag validator for TMX maps."""
from __future__ import annotations

import os
import xml.etree.ElementTree as ET
from collections import deque
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Tuple

GID_MASK = 0x1FFFFFFF

# Directional passage bitmask in PSDK/RMXP (passages.tsx local ID 0..15)
# bit 0 (1): down blocked, bit 1 (2): left blocked, bit 2 (4): right blocked, bit 3 (8): up blocked
DIR_DELTAS = [
    (0, 1, 1, 8),   # move DOWN: check current DOWN(1) and dest UP(8)
    (-1, 0, 2, 4),  # move LEFT: check current LEFT(2) and dest RIGHT(4)
    (1, 0, 4, 2),   # move RIGHT: check current RIGHT(4) and dest LEFT(2)
    (0, -1, 8, 1),  # move UP: check current UP(8) and dest DOWN(1)
]


@dataclass
class ValidationReport:
    ok: bool
    width: int
    height: int
    walkable_tiles: int
    blocked_tiles: int
    tall_grass_tiles: int
    water_tiles: int
    poi_results: Dict[str, bool] = field(default_factory=dict)
    errors: List[str] = field(default_factory=list)
    warnings: List[str] = field(default_factory=list)

    def summary(self) -> str:
        status = "PASS" if self.ok else "FAIL"
        lines = [
            f"[{status}] Map {self.width}x{self.height} | walkable={self.walkable_tiles}, "
            f"blocked={self.blocked_tiles}, tall_grass={self.tall_grass_tiles}, water={self.water_tiles}"
        ]
        if self.poi_results:
            poi_str = ", ".join(f"{k}:{'OK' if v else 'UNREACHABLE'}" for k, v in self.poi_results.items())
            lines.append(f"  POIs: {poi_str}")
        for e in self.errors:
            lines.append(f"  ERROR: {e}")
        for w in self.warnings:
            lines.append(f"  WARN: {w}")
        return "\n".join(lines)


def validate_tmx(
    tmx_path: str,
    pois: Optional[Dict[str, Tuple[int, int]]] = None,
) -> ValidationReport:
    root = ET.parse(tmx_path).getroot()
    w = int(root.attrib["width"])
    h = int(root.attrib["height"])

    ts_list = sorted(
        (int(ts.attrib["firstgid"]), os.path.basename(ts.attrib.get("source", "")))
        for ts in root.findall("tileset")
    )

    def local_id_for(raw_gid: int, expected_ts: str) -> int:
        if raw_gid == 0:
            return 0
        gid = raw_gid & GID_MASK
        chosen = None
        for fg, name in ts_list:
            if fg <= gid:
                chosen = (fg, name)
            else:
                break
        if chosen and chosen[1] == expected_ts:
            return gid - chosen[0]
        return 0

    def read_layer(name: str) -> List[List[int]]:
        for l in root.findall("layer"):
            if l.attrib.get("name") == name:
                vals = [int(v.strip()) for v in l.find("data").text.replace("\n", ",").split(",") if v.strip()]
                return [vals[y * w : (y + 1) * w] for y in range(h)]
        return [[0] * w for _ in range(h)]

    pass_raw = read_layer("passages")
    sys_raw = read_layer("systemtags")
    water_raw = read_layer("Water_1")
    tgrass_raw = read_layer("Tall_grass_A_1")

    passages = [[local_id_for(pass_raw[y][x], "passages.tsx") for x in range(w)] for y in range(h)]
    systags = [[local_id_for(sys_raw[y][x], "systemtags.tsx") for x in range(w)] for y in range(h)]

    errors: List[str] = []
    warnings: List[str] = []

    walkable = 0
    blocked = 0
    tall_grass = 0
    water = 0

    for y in range(h):
        for x in range(w):
            p = passages[y][x]
            s = systags[y][x]
            if p == 15:
                blocked += 1
            else:
                walkable += 1
            if tgrass_raw[y][x] != 0:
                tall_grass += 1
                if s not in (5, 6):
                    warnings.append(f"Tall grass at ({x},{y}) missing systemtag 5/6")
            if water_raw[y][x] != 0:
                water += 1
                if p != 15:
                    errors.append(f"Water tile at ({x},{y}) is not marked blocked in passages")
                if s not in (15, 21):
                    warnings.append(f"Water tile at ({x},{y}) missing Pond(15)/Sea(21) systemtag")

    poi_results: Dict[str, bool] = {}
    if pois:
        items = list(pois.items())
        start_name, (sx, sy) = items[0]
        if not (0 <= sx < w and 0 <= sy < h):
            errors.append(f"POI '{start_name}' ({sx},{sy}) out of bounds")
        elif passages[sy][sx] == 15:
            errors.append(f"POI '{start_name}' ({sx},{sy}) is on a blocked tile!")
        else:
            visited = {(sx, sy)}
            q = deque([(sx, sy)])
            while q:
                cx, cy = q.popleft()
                cp = passages[cy][cx]
                for dx, dy, out_bit, in_bit in DIR_DELTAS:
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in visited:
                        np = passages[ny][nx]
                        if np == 15:
                            continue
                        if (cp & out_bit) == 0 and (np & in_bit) == 0:
                            visited.add((nx, ny))
                            q.append((nx, ny))
            for name, (px, py) in items:
                if not (0 <= px < w and 0 <= py < h):
                    poi_results[name] = False
                    errors.append(f"POI '{name}' ({px},{py}) out of bounds")
                elif passages[py][px] == 15:
                    poi_results[name] = False
                    errors.append(f"POI '{name}' ({px},{py}) is blocked!")
                else:
                    reachable = (px, py) in visited
                    poi_results[name] = reachable
                    if not reachable:
                        errors.append(f"POI '{name}' ({px},{py}) is NOT reachable from '{start_name}' ({sx},{sy})")

    ok = len(errors) == 0
    return ValidationReport(
        ok=ok,
        width=w,
        height=h,
        walkable_tiles=walkable,
        blocked_tiles=blocked,
        tall_grass_tiles=tall_grass,
        water_tiles=water,
        poi_results=poi_results,
        errors=errors,
        warnings=warnings,
    )
