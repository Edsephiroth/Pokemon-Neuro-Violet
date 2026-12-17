"""Exports PSDK graphics/animations spritesheets into compact horizontal strips for Godot 4 Web."""
from __future__ import annotations

import json
import os
from PIL import Image

SRC_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/graphics/animations"
OUT_DIR = "/home/antigravity/pokemon-nv/godot_project/assets/battle/anims"

# Maps logical animation key -> (source filename, cols, frame_w, frame_h, max_frames)
ANIM_SOURCES = {
    "impact":    ("003-attack01.png", 5, 192, 192, 10),
    "slash":     ("006-weapon01.png", 5, 192, 192, 10),
    "strike":    ("004-attack02.png", 5, 192, 192, 10),
    "fire":      ("015-fire01.png",   5, 192, 192, 10),
    "ice":       ("016-ice01.png",    5, 191, 192, 10),
    "electric":  ("017-thunder01.png",5, 192, 192, 10),
    "water":     ("018-water01.png",  5, 192, 192, 10),
    "grass":     ("anim006_plante.png",5, 192, 192, 10),
    "earth":     ("019-earth01.png",  5, 192, 192, 10),
    "wind":      ("020-wind01.png",   5, 192, 192, 10),
    "light":     ("021-light01.png",  5, 192, 192, 10),
    "dark":      ("022-darkness01.png",5, 192, 192, 10),
    "heal":      ("013-heal02.png",   5, 192, 192, 10),
    "stat_up":   ("025-support02.png",5, 192, 192, 10),
    "stat_down": ("026-support03.png",5, 192, 192, 5),
    "status":    ("028-state01.png",  5, 192, 192, 10),
    "beam":      ("anim009_rayon.png",5, 192, 192, 8),
}

FRAME_OUT_SIZE = 128


def export_anims() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    manifest = {}
    for key, (fname, cols, fw, fh, max_frames) in ANIM_SOURCES.items():
        path = os.path.join(SRC_DIR, fname)
        if not os.path.exists(path):
            print("Missing:", path)
            continue
        im = Image.open(path).convert("RGBA")
        rows = im.height // fh
        frames = []
        for r in range(rows):
            for c in range(cols):
                x0 = c * fw
                y0 = r * fh
                if x0 + fw > im.width or y0 + fh > im.height:
                    continue
                crop = im.crop((x0, y0, x0 + fw, y0 + fh))
                if crop.getbbox() is None:
                    continue
                frames.append(crop.resize((FRAME_OUT_SIZE, FRAME_OUT_SIZE), Image.Resampling.BILINEAR))
                if len(frames) >= max_frames:
                    break
            if len(frames) >= max_frames:
                break
        if not frames:
            continue
        strip = Image.new("RGBA", (FRAME_OUT_SIZE * len(frames), FRAME_OUT_SIZE), (0, 0, 0, 0))
        for i, fr in enumerate(frames):
            strip.paste(fr, (i * FRAME_OUT_SIZE, 0))
        out_png = os.path.join(OUT_DIR, f"{key}.png")
        strip.save(out_png, optimize=True)
        manifest[key] = {"frames": len(frames), "size": FRAME_OUT_SIZE}
        print(f"Exported {key:10s}: {len(frames):2d} frames -> {os.path.getsize(out_png)//1024}KB")

    with open(os.path.join(OUT_DIR, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, separators=(",", ":"))
    print(f"Total animations exported: {len(manifest)}")


if __name__ == "__main__":
    export_anims()
