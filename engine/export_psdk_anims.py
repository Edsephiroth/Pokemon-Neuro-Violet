"""Exports CLEAN, UNMIXED PSDK graphics/animations sub-effects with explicit frame indices
so every Pokémon move plays its own authentic, coherent animation (no mixed atlas cells!).
"""
from __future__ import annotations

import json
import os
import shutil
from PIL import Image

PSDK_GFX = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/graphics"
GODOT_ASSETS = "/home/antigravity/pokemon-nv/godot_project/assets"
ANIMS_OUT = os.path.join(GODOT_ASSETS, "battle", "anims")
PARTICLES_OUT = os.path.join(GODOT_ASSETS, "particles")
UI_OUT = os.path.join(GODOT_ASSETS, "ui")

# (output_key, source_filename, cols, rows, explicit_cell_indices)
# Every single entry slices ONLY ONE coherent sub-animation from the PSDK/RMXP sheet!
ANIM_SPECS = [
    # Contact / Slash / Bite
    ("tackle_hit",     "003-attack01.png",  5, 2, [0, 1, 2]),
    ("impact_hit",     "004-attack02.png",  5, 2, [0, 1, 2, 3]),
    ("slash",          "006-weapon01.png",  5, 4, [0, 1, 2, 3, 4]),
    ("bite",           "morsure.png",       5, 1, [0, 1, 2, 3, 4]),

    # Fire (separated into pure Fireball projectile, Fire Burst, and Fire Pillar!)
    ("fireball",       "015-fire01.png",    5, 2, [5, 6, 7]),
    ("fire_burst",     "015-fire01.png",    5, 2, [0, 1, 2, 3]),
    ("fire_pillar",    "015-fire01.png",    5, 2, [8, 9]),

    # Water (separated into pure Water Jet/Drop and Water Splash Ripples!)
    ("water_drop",     "018-water01.png",   5, 3, [0, 1, 2]),
    ("water_ripple",   "018-water01.png",   5, 3, [5, 6, 7, 8]),

    # Electric (clean lightning bolts!)
    ("thunder_bolt",   "017-thunder01.png", 5, 2, [0, 1, 2, 3, 4]),
    ("thunder_strike", "017-thunder02.png", 5, 2, [0, 1, 2, 3, 4]),

    # Grass / Ice / Earth / Wind / Psychic / Dark / Explosion
    ("grass_leaf",     "grass[1].png",      5, 5, [0, 1, 2, 3]),
    ("ice_burst",      "glace[1].png",      5, 2, [0, 1, 2, 3, 4]),
    ("earth_rock",     "019-earth01.png",   5, 2, [0, 1, 2, 3, 4]),
    ("wind_gust",      "020-wind01.png",    5, 3, [0, 1, 2, 3, 4]),
    ("psychic_light",  "021-light01.png",   5, 3, [0, 1, 2, 3, 4]),
    ("dark_burst",     "022-darkness01.png",5, 3, [0, 1, 2, 3, 4]),
    ("explosion",      "explosion[1].png",  5, 3, [0, 1, 2, 3, 4, 5]),

    # Status / Heal / Stat Boost-Drop / Shiny
    ("heal",           "013-heal02.png",    5, 2, [0, 1, 2, 3, 4]),
    ("paralysis",      "paralysis[1].png",  5, 3, [0, 1, 2, 3, 4]),
    ("stat_up",        "stat_up.png",       5, 5, [0, 1, 2, 3, 4]),
    ("stat_down",      "stat_down.png",     5, 5, [0, 1, 2, 3, 4]),
    ("status_fx",      "028-state01.png",   5, 2, [0, 1, 2, 3, 4]),
    ("shiny",          "shiny.png",         5, 5, [0, 1, 2, 3, 4, 5, 6, 7]),
]

FRAME_SIZE = 160


def slice_cells(src_path: str, cols: int, rows: int, cell_indices: list[int]) -> tuple[Image.Image, int]:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    fw = w // cols
    fh = h // rows

    frames = []
    for idx in cell_indices:
        r = idx // cols
        c = idx % cols
        if r >= rows or c >= cols:
            continue
        cell = im.crop((c * fw, r * fh, (c + 1) * fw, (r + 1) * fh))
        bbox = cell.getbbox()
        if bbox is not None:
            frames.append((cell, bbox))

    if not frames:
        frames = [(im.crop((0, 0, fw, fh)), (0, 0, fw, fh))]

    x0 = min(b[0] for _, b in frames)
    y0 = min(b[1] for _, b in frames)
    x1 = max(b[2] for _, b in frames)
    y1 = max(b[3] for _, b in frames)
    bw = max(1, x1 - x0)
    bh = max(1, y1 - y0)

    target_box = FRAME_SIZE - 12
    scale = min(target_box / bw, target_box / bh)
    nw = max(1, int(round(bw * scale)))
    nh = max(1, int(round(bh * scale)))
    ox = (FRAME_SIZE - nw) // 2
    oy = (FRAME_SIZE - nh) // 2

    strip = Image.new("RGBA", (FRAME_SIZE * len(frames), FRAME_SIZE), (0, 0, 0, 0))
    for i, (cell, _) in enumerate(frames):
        cropped = cell.crop((x0, y0, x1, y1)).resize((nw, nh), Image.Resampling.LANCZOS)
        strip.alpha_composite(cropped, (i * FRAME_SIZE + ox, oy))
    return strip, len(frames)


def main() -> None:
    os.makedirs(ANIMS_OUT, exist_ok=True)
    os.makedirs(PARTICLES_OUT, exist_ok=True)
    os.makedirs(UI_OUT, exist_ok=True)

    for fn in os.listdir(ANIMS_OUT):
        if fn.endswith(".png") or fn.endswith(".png.import"):
            os.remove(os.path.join(ANIMS_OUT, fn))

    manifest = {}
    anim_src_dir = os.path.join(PSDK_GFX, "animations")
    for key, src_name, cols, rows, indices in ANIM_SPECS:
        src_p = os.path.join(anim_src_dir, src_name)
        if not os.path.exists(src_p):
            print(f"WARN missing {src_p}")
            continue
        strip, n_frames = slice_cells(src_p, cols, rows, indices)
        strip.save(os.path.join(ANIMS_OUT, f"{key}.png"), optimize=True)
        manifest[key] = {"frames": n_frames, "size": FRAME_SIZE}
        print(f"Exported {key:15s} <- {src_name:20s} cells={indices} ({n_frames}f)")

    with open(os.path.join(ANIMS_OUT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f)

    # Copy real PSDK overworld grass & water particles (including herbe_x2.png!)
    part_src = os.path.join(PSDK_GFX, "particles")
    for fn in ["tall-grass.png", "herbe.png", "herbe_x2.png", "long-grass.png", "dust.png", "splash.png", "ripple.png"]:
        sp = os.path.join(part_src, fn)
        if os.path.exists(sp):
            shutil.copy2(sp, os.path.join(PARTICLES_OUT, fn))
    print("Clean unmixed PSDK animations + grass particles exported!")


if __name__ == "__main__":
    main()
