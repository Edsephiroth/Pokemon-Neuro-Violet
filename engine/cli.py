"""Unified CLI for the Pokemon Neuro Violet Autonomous Map Engine."""
from __future__ import annotations

import argparse
import sys

from catalog import build_all_catalogs
from renderer import TmxRenderer
from validator import validate_tmx


def main() -> int:
    parser = argparse.ArgumentParser(description="Pokemon Neuro Violet Autonomous Map Engine")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_cat = sub.add_parser("catalog", help="Extract prefabs & render contact sheets from Tiled rules")
    p_cat.add_argument("--out", default="/home/antigravity/pokemon-nv/engine/catalog")

    p_ren = sub.add_parser("render", help="Render a .tmx map to .png")
    p_ren.add_argument("tmx")
    p_ren.add_argument("out")
    p_ren.add_argument("--passages", action="store_true")
    p_ren.add_argument("--systemtags", action="store_true")
    p_ren.add_argument("--grid", action="store_true")
    p_ren.add_argument("--scale", type=float, default=1.0)

    p_val = sub.add_parser("validate", help="Validate playability, passages, and systemtags of a .tmx map")
    p_val.add_argument("tmx")

    args = parser.parse_args()
    if args.cmd == "catalog":
        build_all_catalogs(args.out)
        return 0
    if args.cmd == "render":
        TmxRenderer().render(
            args.tmx,
            args.out,
            show_passages=args.passages,
            show_systemtags=args.systemtags,
            show_grid=args.grid,
            scale=args.scale,
        )
        print(f"Rendered {args.out}")
        return 0
    if args.cmd == "validate":
        rep = validate_tmx(args.tmx)
        print(rep.summary())
        return 0 if rep.ok else 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
