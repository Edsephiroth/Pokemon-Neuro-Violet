"""Exports real PSDK graphics/animations, graphics/particles, graphics/battlebacks & transitions
with accurate per-sheet grid slicing and tight union-bbox framing so every attack animation is
large, crisp, centered, and unmistakable in Godot 4.3!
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

# (output_key, source_filename_in_graphics/animations, cols, rows, max_frames)
ANIM_SPECS = [
    # Physical / Normal / Slash / Bite / Impact
    ("tackle",       "003-attack01.png",        5, 2, 10),
    ("impact",       "004-attack02.png",        5, 2, 10),
    ("slash",        "006-weapon01.png",        5, 4, 10),
    ("bite",         "morsure.png",             5, 1, 5),
    ("aerial_ace",   "007-weapon02.png",        5, 4, 10),
    ("air_slash",    "008-weapon03.png",        5, 3, 10),
    ("acrobatics",   "011-weapon06.png",        5, 2, 10),
    ("assurance",    "003-attack01.png",        5, 2, 8),
    ("astonish",     "029-emotion01.png",       5, 2, 8),

    # Elemental Attacks (Official 192x192 5-col PSDK / RMXP sheets!)
    ("fire",         "015-fire01.png",          5, 2, 10),
    ("flame",        "flames.png",              5, 5, 12),
    ("water",        "018-water01.png",         5, 3, 12),
    ("aqua_tail",    "water[1].png",            5, 3, 12),
    ("grass",        "grass[1].png",            5, 5, 10),
    ("vine_whip",    "grass[1].png",            5, 5, 10),
    ("electric",     "017-thunder01.png",       5, 2, 10),
    ("thunder",      "017-thunder02.png",       5, 2, 10),
    ("ice",          "016-ice01.png",           5, 5, 12),
    ("avalanche",    "glace[1].png",            5, 2, 10),
    ("earth",        "019-earth01.png",         5, 2, 10),
    ("wind",         "020-wind01.png",          5, 3, 12),
    ("light",        "021-light01.png",         5, 3, 12),
    ("beam",         "021-light01.png",         5, 3, 12),
    ("dark",         "022-darkness01.png",      5, 3, 12),
    ("explosion",    "explosion[1].png",        5, 3, 12),

    # Status / Support / Heal / Shiny
    ("heal",         "013-heal02.png",          5, 2, 10),
    ("stat_up",      "stat_up.png",             5, 5, 10),
    ("stat_down",    "stat_down.png",           5, 5, 10),
    ("status",       "028-state01.png",         5, 2, 10),
    ("paralysis",    "paralysis[1].png",        5, 3, 10),
    ("aqua_ring",    "025-support02.png",       5, 2, 10),
    ("acid_armor",   "026-support03.png",       5, 2, 10),
    ("shiny",        "shiny.png",               5, 5, 12),
]

FRAME_SIZE = 160


def slice_and_pack(src_path: str, cols: int, rows: int, max_frames: int) -> tuple[Image.Image, int]:
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    fw = w // cols
    fh = h // rows

    raw_frames = []
    for r in range(rows):
        for c in range(cols):
            cell = im.crop((c * fw, r * fh, (c + 1) * fw, (r + 1) * fh))
            bbox = cell.getbbox()
            if bbox is None:
                continue
            # Count visible non-transparent pixels
            alpha = cell.getchannel("A")
            non_zero = sum(1 for v in alpha.getdata() if v > 20)
            if non_zero < 60:
                continue
            raw_frames.append((cell, bbox))

    if not raw_frames:
        # Fallback: take first cell
        raw_frames = [(im.crop((0, 0, fw, fh)), (0, 0, fw, fh))]

    # Uniformly subsample if more frames than max_frames
    if len(raw_frames) > max_frames:
        idxs = [int(round(i * (len(raw_frames) - 1) / (max_frames - 1))) for i in range(max_frames)]
        raw_frames = [raw_frames[i] for i in idxs]

    # Compute union bounding box across all frames so animation stays rock-steady without jumping
    x0 = min(b[0] for _, b in raw_frames)
    y0 = min(b[1] for _, b in raw_frames)
    x1 = max(b[2] for _, b in raw_frames)
    y1 = max(b[3] for _, b in raw_frames)
    bw = max(1, x1 - x0)
    bh = max(1, y1 - y0)

    # Fit union box tightly into FRAME_SIZE x FRAME_SIZE (with small 6px margin)
    target_box = FRAME_SIZE - 12
    scale = min(target_box / bw, target_box / bh)
    nw = max(1, int(round(bw * scale)))
    nh = max(1, int(round(bh * scale)))
    ox = (FRAME_SIZE - nw) // 2
    oy = (FRAME_SIZE - nh) // 2

    strip = Image.new("RGBA", (FRAME_SIZE * len(raw_frames), FRAME_SIZE), (0, 0, 0, 0))
    for i, (cell, _) in enumerate(raw_frames):
        cropped = cell.crop((x0, y0, x1, y1)).resize((nw, nh), Image.Resampling.LANCZOS)
        strip.alpha_composite(cropped, (i * FRAME_SIZE + ox, oy))
    return strip, len(raw_frames)


def main() -> None:
    os.makedirs(ANIMS_OUT, exist_ok=True)
    os.makedirs(PARTICLES_OUT, exist_ok=True)
    os.makedirs(UI_OUT, exist_ok=True)

    # Remove old anim pngs so there are no stale files
    for fn in os.listdir(ANIMS_OUT):
        if fn.endswith(".png"):
            os.remove(os.path.join(ANIMS_OUT, fn))

    manifest = {}
    anim_src_dir = os.path.join(PSDK_GFX, "animations")
    for key, src_name, cols, rows, max_f in ANIM_SPECS:
        src_p = os.path.join(anim_src_dir, src_name)
        if not os.path.exists(src_p):
            print(f"WARN missing {src_p}")
            continue
        strip, n_frames = slice_and_pack(src_p, cols, rows, max_f)
        out_p = os.path.join(ANIMS_OUT, f"{key}.png")
        strip.save(out_p, optimize=True)
        manifest[key] = {"frames": n_frames, "size": FRAME_SIZE}
        print(f"Exported {key:14s} <- {src_name:26s} ({n_frames} frames @ {FRAME_SIZE}px)")

    with open(os.path.join(ANIMS_OUT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f)

    # Copy real PSDK overworld particles (tall-grass, herbe, dust, splash, ripple)
    part_src = os.path.join(PSDK_GFX, "particles")
    for fn in ["tall-grass.png", "herbe.png", "dust.png", "splash.png", "ripple.png"]:
        sp = os.path.join(part_src, fn)
        if os.path.exists(sp):
            shutil.copy2(sp, os.path.join(PARTICLES_OUT, fn))
            print("Copied particle:", fn)

    # Copy real PSDK battle background (back_tall_grass.png) & battle transitions
    bb_src = os.path.join(PSDK_GFX, "battlebacks", "back_tall_grass.png")
    if os.path.exists(bb_src):
        shutil.copy2(bb_src, os.path.join(UI_OUT, "back_tall_grass.png"))
        print("Copied battleback: back_tall_grass.png")

    tr_src = os.path.join(PSDK_GFX, "transitions")
    for fn in ["battle_halo2.png", "black_out00.png", "black_out01.png", "black_out02.png", "black_out03.png", "black_out04.png", "black_out05.png"]:
        sp = os.path.join(tr_src, fn)
        if os.path.exists(sp):
            shutil.copy2(sp, os.path.join(UI_OUT, fn))
    print("Done exporting all real PSDK animations, particles, battleback & transitions!")


if __name__ == "__main__":
    main()
