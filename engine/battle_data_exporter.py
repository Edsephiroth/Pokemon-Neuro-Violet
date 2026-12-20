"""Exports PSDK Studio JSON database, Pokédex metadata, cries, footprints, icons & battle sprites into Godot 4 assets."""
from __future__ import annotations

import csv
import glob
import json
import os
import shutil
import colorsys
from PIL import Image

BASE_PSDK = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet"
STUDIO_DIR = os.path.join(BASE_PSDK, "Data", "Studio")
DIALOG_DIR = os.path.join(BASE_PSDK, "Data", "Text", "Dialogs")
GFX_DIR = os.path.join(BASE_PSDK, "graphics")
AUDIO_DIR = os.path.join(BASE_PSDK, "audio")
GODOT_DIR = "/home/antigravity/pokemon-nv/godot_project"

BALL_ITEMS = [
    "poke_ball", "great_ball", "ultra_ball", "master_ball",
    "premier_ball", "quick_ball", "dusk_ball", "net_ball", "timer_ball", "luxury_ball",
]
MEDICINE_ITEMS = [
    "potion", "super_potion", "hyper_potion", "max_potion", "full_restore",
    "revive", "max_revive", "antidote", "paralyze_heal", "burn_heal",
    "ice_heal", "awakening", "full_heal", "rare_candy",
]
STONE_ITEMS = [
    "fire_stone", "water_stone", "thunder_stone", "leaf_stone", "moon_stone",
    "sun_stone", "shiny_stone", "dusk_stone", "dawn_stone", "ice_stone",
]
EVO_ITEMS = [
    "kings_rock", "metal_coat", "dragon_scale", "up_grade", "dubious_disc",
    "protector", "electirizer", "magmarizer", "reaper_cloth", "prism_scale",
    "razor_claw", "razor_fang", "oval_stone", "deep_sea_tooth", "deep_sea_scale",
    "whipped_dream", "sachet",
]
HELD_ITEMS = [
    "leftovers", "oran_berry", "sitrus_berry", "lum_berry",
    "choice_band", "choice_specs", "choice_scarf", "life_orb", "focus_sash",
    "eviolite", "everstone", "lucky_egg", "soothe_bell", "shell_bell",
    "rocky_helmet", "assault_vest",
    "charcoal", "mystic_water", "miracle_seed", "magnet", "silk_scarf",
    "black_belt", "poison_barb", "soft_sand", "sharp_beak", "twisted_spoon",
    "silver_powder", "hard_stone", "spell_tag", "dragon_fang", "black_glasses",
    "never_melt_ice",
]
KEY_ITEMS = ["bike", "exp_share"]

# Official Pokédex color names in Portuguese for classic Kanto overrides + HSV fallback
KANTO_COLORS = {
    1: "Verde", 2: "Verde", 3: "Verde", 4: "Vermelho", 5: "Vermelho", 6: "Vermelho",
    7: "Azul", 8: "Azul", 9: "Azul", 10: "Verde", 11: "Verde", 12: "Branco",
    13: "Marrom", 14: "Amarelo", 15: "Amarelo", 16: "Marrom", 17: "Marrom", 18: "Marrom",
    19: "Roxo", 20: "Marrom", 21: "Marrom", 22: "Marrom", 23: "Roxo", 24: "Roxo",
    25: "Amarelo", 26: "Amarelo", 27: "Amarelo", 28: "Amarelo",
    29: "Azul", 30: "Azul", 31: "Azul", 32: "Roxo", 33: "Roxo", 34: "Roxo",
    35: "Rosa", 36: "Rosa", 37: "Marrom", 38: "Amarelo", 39: "Rosa", 40: "Rosa",
    41: "Roxo", 42: "Roxo", 43: "Azul", 44: "Azul", 45: "Vermelho",
    46: "Vermelho", 47: "Vermelho", 48: "Roxo", 49: "Roxo", 50: "Marrom", 51: "Marrom",
    52: "Amarelo", 53: "Amarelo", 54: "Amarelo", 55: "Azul", 56: "Marrom", 57: "Marrom",
    58: "Marrom", 59: "Marrom", 60: "Azul", 61: "Azul", 62: "Azul",
    63: "Marrom", 64: "Marrom", 65: "Marrom", 66: "Cinza", 67: "Cinza", 68: "Cinza",
    69: "Verde", 70: "Verde", 71: "Verde", 72: "Azul", 73: "Azul",
    74: "Marrom", 75: "Marrom", 76: "Marrom", 77: "Amarelo", 78: "Amarelo",
    79: "Rosa", 80: "Rosa", 81: "Cinza", 82: "Cinza", 83: "Marrom",
    84: "Marrom", 85: "Marrom", 86: "Branco", 87: "Branco", 88: "Roxo", 89: "Roxo",
    90: "Roxo", 91: "Roxo", 92: "Roxo", 93: "Roxo", 94: "Roxo", 95: "Cinza",
    96: "Amarelo", 97: "Amarelo", 98: "Vermelho", 99: "Vermelho", 100: "Vermelho", 101: "Vermelho",
    102: "Rosa", 103: "Amarelo", 104: "Marrom", 105: "Marrom", 106: "Marrom", 107: "Marrom",
    108: "Rosa", 109: "Roxo", 110: "Roxo", 111: "Cinza", 112: "Cinza", 113: "Rosa",
    114: "Azul", 115: "Marrom", 116: "Azul", 117: "Azul", 118: "Vermelho", 119: "Vermelho",
    120: "Marrom", 121: "Roxo", 122: "Rosa", 123: "Verde", 124: "Vermelho",
    125: "Amarelo", 126: "Vermelho", 127: "Marrom", 128: "Marrom", 129: "Vermelho", 130: "Azul",
    131: "Azul", 132: "Roxo", 133: "Marrom", 134: "Azul", 135: "Amarelo", 136: "Vermelho",
    137: "Rosa", 138: "Azul", 139: "Azul", 140: "Marrom", 141: "Marrom", 142: "Roxo",
    143: "Preto", 144: "Azul", 145: "Amarelo", 146: "Amarelo",
    147: "Azul", 148: "Azul", 149: "Marrom", 150: "Roxo", 151: "Rosa",
}


def _pretty_name(sym: str) -> str:
    return " ".join(w.capitalize() for w in sym.replace("-", "_").split("_"))


def _load_csv_col0(csv_id: int) -> list[str]:
    path = os.path.join(DIALOG_DIR, f"{csv_id}.csv")
    if not os.path.exists(path):
        return []
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        rows = list(csv.reader(fh))
    # Row 0 is header (en,fr,...); row i+1 corresponds to PSDK id i
    return [r[0].replace("\\n", " ").strip() if r else "" for r in rows[1:]]


def _guess_color_from_sprite(sprite_path: str) -> str:
    if not os.path.exists(sprite_path):
        return "Cinza"
    try:
        im = Image.open(sprite_path).convert("RGBA")
        counts: dict[str, int] = {}
        for r, g, b, a in im.getdata():
            if a < 180:
                continue
            # skip near-black outlines
            if r < 35 and g < 35 and b < 35:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            if s < 0.16:
                if v > 0.80:
                    c = "Branco"
                elif v < 0.30:
                    c = "Preto"
                else:
                    c = "Cinza"
            else:
                deg = h * 360.0
                if deg < 18 or deg >= 340:
                    c = "Rosa" if v > 0.78 and s < 0.55 else "Vermelho"
                elif deg < 42:
                    c = "Marrom" if v < 0.65 else "Amarelo"
                elif deg < 72:
                    c = "Amarelo"
                elif deg < 165:
                    c = "Verde"
                elif deg < 255:
                    c = "Azul"
                elif deg < 305:
                    c = "Roxo"
                else:
                    c = "Rosa"
            counts[c] = counts.get(c, 0) + 1
        if not counts:
            return "Cinza"
        return max(counts.items(), key=lambda kv: kv[1])[0]
    except Exception:
        return "Cinza"


def export_battle_database() -> None:
    data_out = os.path.join(GODOT_DIR, "assets", "data")
    os.makedirs(data_out, exist_ok=True)

    # Copy Gen 4/5 PokemonDS font
    font_out = os.path.join(GODOT_DIR, "assets", "fonts")
    os.makedirs(font_out, exist_ok=True)
    font_src = os.path.join(BASE_PSDK, "Fonts", "PokemonDS.ttf")
    if os.path.exists(font_src):
        shutil.copy2(font_src, os.path.join(font_out, "PokemonDS.ttf"))

    # Load official PSDK CSV text tables
    pkm_names = _load_csv_col0(100000)
    pkm_cats = _load_csv_col0(100001)
    pkm_descs = _load_csv_col0(100002)
    item_names = _load_csv_col0(100012)
    item_descs = _load_csv_col0(100013)

    # 1. Types (18)
    types_out = {}
    for p in sorted(glob.glob(os.path.join(STUDIO_DIR, "types", "*.json"))):
        with open(p, "r", encoding="utf-8") as f:
            d = json.load(f)
        sym = d["dbSymbol"]
        dmg_to = {e["defensiveType"]: float(e["factor"]) for e in d.get("damageTo", [])}
        types_out[sym] = {
            "name": _pretty_name(sym),
            "color": d.get("color", "#A8A878"),
            "damage_to": dmg_to,
        }
    with open(os.path.join(data_out, "types.json"), "w", encoding="utf-8") as f:
        json.dump(types_out, f, ensure_ascii=False, separators=(",", ":"))

    # 2. Natures (25)
    natures_out = {}
    for p in sorted(glob.glob(os.path.join(STUDIO_DIR, "natures", "*.json"))):
        with open(p, "r", encoding="utf-8") as f:
            d = json.load(f)
        sym = d["dbSymbol"]
        st = d.get("stats", {})
        natures_out[sym] = {
            "name": _pretty_name(sym),
            "atk": float(st.get("atk", 100)) / 100.0,
            "def": float(st.get("dfe", 100)) / 100.0,
            "spa": float(st.get("ats", 100)) / 100.0,
            "spd": float(st.get("dfs", 100)) / 100.0,
            "spe": float(st.get("spd", 100)) / 100.0,
        }
    with open(os.path.join(data_out, "natures.json"), "w", encoding="utf-8") as f:
        json.dump(natures_out, f, ensure_ascii=False, separators=(",", ":"))

    # 3. Moves (all 728)
    moves_out = {}
    for p in sorted(glob.glob(os.path.join(STUDIO_DIR, "moves", "*.json"))):
        with open(p, "r", encoding="utf-8") as f:
            d = json.load(f)
        sym = d["dbSymbol"]
        stages = [
            {"stat": s["battleStage"], "mod": int(s["modificator"])}
            for s in d.get("battleStageMod", [])
        ]
        statuses = [
            {"status": s["status"], "chance": int(s.get("luckRate", 100))}
            for s in d.get("moveStatus", [])
        ]
        moves_out[sym] = {
            "name": _pretty_name(sym),
            "type": d.get("type", "normal"),
            "category": d.get("category", "physical"),
            "power": int(d.get("power", 0)),
            "accuracy": int(d.get("accuracy", 100)),
            "pp": int(d.get("pp", 10)),
            "priority": int(d.get("priority", 0)),
            "crit_rate": int(d.get("movecriticalRate", 1)),
            "effect_chance": int(d.get("effectChance", 0)),
            "method": d.get("battleEngineMethod", "s_basic"),
            "target": d.get("battleEngineAimedTarget", "adjacent_pokemon"),
            "direct": bool(d.get("isDirect", False)),
            "stages": stages,
            "statuses": statuses,
        }
    with open(os.path.join(data_out, "moves.json"), "w", encoding="utf-8") as f:
        json.dump(moves_out, f, ensure_ascii=False, separators=(",", ":"))

    # 4. ALL Pokemon in PSDK Studio (IDs 1..807)
    pokemon_out = {}
    all_pids: list[int] = []
    for p in sorted(glob.glob(os.path.join(STUDIO_DIR, "pokemon", "*.json"))):
        with open(p, "r", encoding="utf-8") as f:
            d = json.load(f)
        pid = int(d.get("id", 0))
        if pid < 1 or pid > 807:
            continue
        sym = d["dbSymbol"]
        forms = d.get("forms", [])
        if not forms:
            continue
        f0 = forms[0]
        types = [f0["type1"]]
        if f0.get("type2") and f0["type2"] != "__undef__":
            types.append(f0["type2"])

        learnset = []
        tm_moves = []
        for m in f0.get("moveSet", []):
            mk = m.get("klass", "")
            if mk == "LevelLearnableMove":
                learnset.append([int(m.get("level", 1)), m["move"]])
            elif mk == "TechLearnableMove":
                mv = m.get("move", "")
                if mv and mv not in tm_moves:
                    tm_moves.append(mv)
        learnset.sort(key=lambda x: x[0])

        # Parse full evolution rules (ignore regional form!=0 duplicates with map=-1)
        evos = []
        seen_evo_targets = set()
        for ev in f0.get("evolutions", []):
            if int(ev.get("form", 0)) != 0:
                continue
            target = ev.get("dbSymbol", "")
            if not target:
                continue
            entry: dict = {"to": target}
            skip = False
            for c in ev.get("conditions", []):
                ct = c.get("type", "")
                cv = c.get("value")
                if ct == "maps" and cv == [-1]:
                    skip = True
                    break
                elif ct == "minLevel":
                    entry["level"] = int(cv)
                elif ct == "stone":
                    entry["stone"] = str(cv)
                elif ct == "itemHold":
                    entry["item_hold"] = str(cv)
                elif ct == "minLoyalty":
                    entry["loyalty"] = int(cv)
                elif ct == "trade":
                    entry["trade"] = True
                elif ct == "gender":
                    entry["gender"] = "M" if int(cv) == 1 else "F"
                elif ct == "skill1":
                    entry["move"] = str(cv)
            if skip:
                continue
            sig = (target, entry.get("level"), entry.get("stone"), entry.get("item_hold"), entry.get("trade"))
            if sig not in seen_evo_targets:
                seen_evo_targets.add(sig)
                evos.append(entry)

        # Official name, category, description from PSDK CSVs
        name = pkm_names[pid] if pid < len(pkm_names) and pkm_names[pid] else _pretty_name(sym)
        category = pkm_cats[pid] if pid < len(pkm_cats) and pkm_cats[pid] else "Pokemon"
        desc = pkm_descs[pid] if pid < len(pkm_descs) and pkm_descs[pid] else ""

        front_src = os.path.join(GFX_DIR, "pokedex", "pokefront", f"{pid:04d}.png")
        color = KANTO_COLORS.get(pid) or _guess_color_from_sprite(front_src)

        pokemon_out[sym] = {
            "id": pid,
            "name": name,
            "category": category,
            "desc": desc,
            "color": color,
            "height": round(float(f0.get("height", 1.0)), 2),
            "weight": round(float(f0.get("weight", 10.0)), 2),
            "female_rate": float(f0.get("femaleRate", 50)),
            "types": types,
            "base": {
                "hp": int(f0["baseHp"]),
                "atk": int(f0["baseAtk"]),
                "def": int(f0["baseDfe"]),
                "spa": int(f0["baseAts"]),
                "spd": int(f0["baseDfs"]),
                "spe": int(f0["baseSpd"]),
            },
            "evs": {
                "hp": int(f0.get("evHp", 0)),
                "atk": int(f0.get("evAtk", 0)),
                "def": int(f0.get("evDfe", 0)),
                "spa": int(f0.get("evAts", 0)),
                "spd": int(f0.get("evDfs", 0)),
                "spe": int(f0.get("evSpd", 0)),
            },
            "abilities": [a for a in f0.get("abilities", []) if a and a != "__undef__"],
            "catch_rate": int(f0.get("catchRate", 45)),
            "base_exp": int(f0.get("baseExperience", 64)),
            "exp_type": int(f0.get("experienceType", 3)),
            "learnset": learnset,
            "tm_moves": tm_moves,
            "evolutions": evos,
        }
        all_pids.append(pid)

    with open(os.path.join(data_out, "pokemon.json"), "w", encoding="utf-8") as f:
        json.dump(pokemon_out, f, ensure_ascii=False, separators=(",", ":"))

    # 5. Expanded Items (Balls, Medicine, Stones, Evo Items, Held Items, Key Items, ALL TMs & HMs)
    items_out = {}
    used_icons: set[str] = set()
    used_balls: set[str] = set()

    def _add_item(sym: str, cat: str, override_sym: str | None = None) -> None:
        p = os.path.join(STUDIO_DIR, "items", f"{sym}.json")
        if not os.path.exists(p):
            return
        with open(p, "r", encoding="utf-8") as f:
            d = json.load(f)
        iid = int(d.get("id", 0))
        out_sym = override_sym or sym
        name = item_names[iid] if iid < len(item_names) and item_names[iid] else _pretty_name(out_sym)
        desc = item_descs[iid] if iid < len(item_descs) and item_descs[iid] else ""
        icon = str(d.get("icon", "")).strip()
        if icon:
            used_icons.add(icon)
        ball_spr = str(d.get("spriteFilename", "")).strip()
        if ball_spr:
            used_balls.add(ball_spr)
        entry = {
            "id": iid,
            "name": name,
            "desc": desc,
            "category": cat,
            "klass": d.get("klass", "Item"),
            "price": int(d.get("price", 0)),
            "catch_rate": float(d.get("catchRate", 0)),
            "hp_count": int(d.get("hpCount", 0)),
            "icon": icon,
            "sprite": ball_spr,
            "holdable": bool(d.get("isHoldable", cat in ("held", "evo_item", "stone"))),
        }
        if "move" in d and d["move"]:
            entry["move"] = str(d["move"])
        items_out[out_sym] = entry

    for s in BALL_ITEMS:
        _add_item(s, "ball")
    for s in MEDICINE_ITEMS:
        _add_item(s, "medicine")
    for s in STONE_ITEMS:
        _add_item(s, "stone")
    for s in EVO_ITEMS:
        _add_item(s, "evo_item")
    for s in HELD_ITEMS:
        _add_item(s, "held")
    _add_item("bike", "key", override_sym="bicycle")
    _add_item("exp_share", "key")
    # Add Linking Cord for single-player trade evolutions (Machoke, Haunter, Kadabra, Graveler, etc.)
    items_out["linking_cord"] = {
        "id": 999,
        "name": "Linking Cord",
        "desc": "Evolui Pokemon que normalmente precisam de troca (Kadabra, Machoke, Graveler, Haunter, etc.).",
        "category": "evo_item",
        "klass": "StoneItem",
        "price": 3000,
        "catch_rate": 0.0,
        "hp_count": 0,
        "icon": "216",
        "sprite": "",
        "holdable": False,
    }
    used_icons.add("216")

    # Export all TMs & HMs
    for fp in sorted(glob.glob(os.path.join(STUDIO_DIR, "items", "tm*.json")) + glob.glob(os.path.join(STUDIO_DIR, "items", "hm*.json"))):
        sym = os.path.splitext(os.path.basename(fp))[0]
        _add_item(sym, "tm")

    with open(os.path.join(data_out, "items.json"), "w", encoding="utf-8") as f:
        json.dump(items_out, f, ensure_ascii=False, separators=(",", ":"))

    # 6. Copy sprites, footprints, item icons, ball sprites, battlebacks & cries
    for sub in ["front", "back", "front_shiny", "back_shiny", "balls", "battlebacks", "footprints", "icons"]:
        os.makedirs(os.path.join(GODOT_DIR, "assets", "battle", sub), exist_ok=True)
    cries_dst = os.path.join(GODOT_DIR, "assets", "audio", "cries")
    os.makedirs(cries_dst, exist_ok=True)

    copied_sprites = 0
    copied_footprints = 0
    copied_cries = 0
    for pid in sorted(set(all_pids)):
        fn = f"{pid:04d}.png"
        fn_shiny = f"{pid:04d}s.png"
        for src_sub, dst_sub, src_fn in [
            ("pokedex/pokefront", "front", fn),
            ("pokedex/pokeback", "back", fn),
            ("pokedex/pokefrontshiny", "front_shiny", fn_shiny),
            ("pokedex/pokebackshiny", "back_shiny", fn_shiny),
        ]:
            src = os.path.join(GFX_DIR, src_sub, src_fn)
            dst = os.path.join(GODOT_DIR, "assets", "battle", dst_sub, fn)
            if os.path.exists(src):
                if not os.path.exists(dst):
                    shutil.copy2(src, dst)
                copied_sprites += 1

        fp_src = os.path.join(GFX_DIR, "pokedex", "footprints", fn)
        fp_dst = os.path.join(GODOT_DIR, "assets", "battle", "footprints", fn)
        if os.path.exists(fp_src):
            if not os.path.exists(fp_dst):
                shutil.copy2(fp_src, fp_dst)
            copied_footprints += 1

        cry_fn = f"{pid:04d}.ogg"
        cry_src = os.path.join(AUDIO_DIR, "se", "cries", cry_fn)
        cry_dst = os.path.join(cries_dst, cry_fn)
        if os.path.exists(cry_src):
            if not os.path.exists(cry_dst):
                shutil.copy2(cry_src, cry_dst)
            copied_cries += 1

    # Item icons
    copied_icons = 0
    for ic in used_icons:
        src = os.path.join(GFX_DIR, "icons", f"{ic}.png")
        if os.path.exists(src):
            dst = os.path.join(GODOT_DIR, "assets", "battle", "icons", f"{ic}.png")
            if not os.path.exists(dst):
                shutil.copy2(src, dst)
            copied_icons += 1

    # Ball sprites
    for bfn in list(used_balls) + ["ball_1", "ball_2", "ball_3", "ball_4"]:
        fname = bfn if bfn.endswith(".png") else f"{bfn}.png"
        src = os.path.join(GFX_DIR, "ball", fname)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(GODOT_DIR, "assets", "battle", "balls", fname))

    for bg in ["back_grass.png", "back_tall_grass.png", "back_sea.png", "back_urban.png"]:
        src = os.path.join(GFX_DIR, "battlebacks", bg)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(GODOT_DIR, "assets", "battle", "battlebacks", bg))

    ic_shiny = os.path.join(GFX_DIR, "pokedex", "ic_shiny.png")
    if os.path.exists(ic_shiny):
        shutil.copy2(ic_shiny, os.path.join(GODOT_DIR, "assets", "battle", "ic_shiny.png"))

    print(
        f"Exported: {len(pokemon_out)} Pokemon, {len(moves_out)} moves, "
        f"{len(types_out)} types, {len(natures_out)} natures, {len(items_out)} items, "
        f"{copied_sprites} sprites, {copied_footprints} footprints, {copied_icons} icons, {copied_cries} cries."
    )


if __name__ == "__main__":
    export_battle_database()
