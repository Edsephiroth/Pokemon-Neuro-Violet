"""Exports REAL Pokémon move animation sheets from PSDK graphics/animations into Godot 4 horizontal strips."""
from __future__ import annotations

import json
import os
from PIL import Image

SRC_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/graphics/animations"
OUT_DIR = "/home/antigravity/pokemon-nv/godot_project/assets/battle/anims"

# Maps logical animation key -> (source filename, cols, rows, max_frames)
# Uses the ACTUAL Pokémon attack animation sheets from Pokemon Neuro Violet/graphics/animations/
ANIM_SOURCES = {
    "tackle":     ("tackle.png",         7, 6, 10),
    "vine_whip":  ("vine-whip.png",      8, 9, 10),
    "bite":       ("morsure.png",        5, 1, 5),
    "aqua_tail":  ("aqua_tail.png",      7, 1, 7),
    "aqua_ring":  ("aqua_ring.png",      3, 1, 3),
    "aerial_ace": ("aerial_ace.png",    13, 1, 10),
    "air_slash":  ("air_slash.png",      7, 1, 7),
    "aeroblast":  ("aeroblast_.png",     5, 4, 10),
    "acid_armor": ("acid_armor.png",     4, 1, 4),
    "acrobatics": ("Acrobatics.png",     3, 1, 3),
    "avalanche":  ("Avalanche.png",     10, 1, 10),
    "astonish":   ("Astonish.png",       5, 1, 5),
    "assurance":  ("Assurance.png",      4, 1, 4),
    "fire":       ("flames.png",         5, 5, 10),
    "flame":      ("anim004_feu.png",    5, 13, 10),
    "water":      ("anim005_eau.png",    5, 5, 10),
    "water_splash": ("water[1].png",     5, 3, 10),
    "grass":      ("anim006_plante.png", 5, 8, 10),
    "impact":     ("anim007_phys.png",   5, 3, 10),
    "electric":   ("anim008_elec.png",   5, 7, 10),
    "thunder":    ("thunder[1].png",     5, 2, 10),
    "beam":       ("anim009_rayon.png",  5, 4, 10),
    "ice":        ("glace[1].png",       5, 2, 10),
    "dark":       ("dark[1].png",        5, 4, 10),
    "explosion":  ("explosion[1].png",   5, 3, 10),
    "paralysis":  ("paralysis[1].png",   5, 3, 10),
    "wind":       ("wind[1].png",        5, 2, 10),
    "shock":      ("shock[1].png",       5, 3, 10),
    "heal":       ("soins[1].png",       5, 5, 10),
    "stat_up":    ("stat_up.png",       12, 10, 10),
    "stat_down":  ("stat_down.png",     12, 10, 10),
    "earth":      ("019-earth01.png",    5, 3, 10),
    "slash":      ("006-weapon01.png",   5, 3, 10),
    "light":      ("021-light01.png",    5, 4, 10),
    "status":     ("028-state01.png",    5, 3, 10),
    "mega":       ("megaevo.png",        5, 2, 10),
}

FRAME_OUT_SIZE = 128


def export_anims() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    # Clean old strips
    for fn in os.listdir(OUT_DIR):
        if fn.endswith(".png") or fn == "manifest.json":
            os.remove(os.path.join(OUT_DIR, fn))

    manifest = {}
    for key, (fname, cols, rows, max_frames) in ANIM_SOURCES.items():
        path = os.path.join(SRC_DIR, fname)
        if not os.path.exists(path):
            print("Missing:", path)
            continue
        im = Image.open(path).convert("RGBA")
        fw = max(1, im.width // cols)
        fh = max(1, im.height // rows)
        frames = []
        for r in range(rows):
            for c in range(cols):
                x0 = c * fw
                y0 = r * fh
                crop = im.crop((x0, y0, min(im.width, x0 + fw), min(im.height, y0 + fh)))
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
        print(f"Exported {key:13s} ({fname:18s}): {len(frames):2d} frames -> {os.path.getsize(out_png)//1024}KB")

    with open(os.path.join(OUT_DIR, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, separators=(",", ":"))
    print(f"Total REAL Pokémon animations exported: {len(manifest)}")


if __name__ == "__main__":
    export_anims()
