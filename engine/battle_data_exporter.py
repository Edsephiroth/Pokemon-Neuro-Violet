"""Exports ALL 807 Pokémon, ALL 935 items (Plates, Mega Stones, Berries, TMs/HMs, etc.), Red sprites, badges, transitions & battle assets."""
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

EVO_ITEM_SYMS = {
    "kings_rock", "metal_coat", "dragon_scale", "up_grade", "dubious_disc",
    "protector", "electirizer", "magmarizer", "reaper_cloth", "prism_scale",
    "razor_claw", "razor_fang", "oval_stone", "deep_sea_tooth", "deep_sea_scale",
    "whipped_dream", "sachet", "linking_cord",
}
SKIP_BIKE_SYMS = {"bike", "bike2", "bicycle", "mach_bike", "acro_bike"}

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
    return [r[0].replace("\\n", " ").strip() if r else "" for r in rows[1:]]


def _guess_color_from_sprite(sprite_path: str) -> str:
    if not os.path.exists(sprite_path):
        return "Cinza"
    try:
        im = Image.open(sprite_path).convert("RGBA")
        counts: dict[str, int] = {}
        for r, g, b, a in im.getdata():
            if a < 180 or (r < 35 and g < 35 and b < 35):
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            if s < 0.16:
                c = "Branco" if v > 0.80 else ("Preto" if v < 0.30 else "Cinza")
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
        return max(counts.items(), key=lambda kv: kv[1])[0] if counts else "Cinza"
    except Exception:
        return "Cinza"


def _make_classic_red_sprite(src_path: str, dst_path: str) -> None:
    """Recolor Ethan's yellow cap panel -> Red's iconic FireRed/HGSS crimson cap (white brim emblem)."""
    if not os.path.exists(src_path):
        return
    im = Image.open(src_path).convert("RGBA")
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            # Detect Ethan's bright yellow cap pixels (high R & G, low B) -> convert to Red's iconic crimson!
            if r > 170 and g > 140 and b < 110 and (r - b) > 75:
                px[x, y] = (min(255, int(r * 0.94)), int(g * 0.24), int(b * 0.30 + 28), a)
            elif r > 120 and g > 100 and b < 75 and (g - b) > 45:
                px[x, y] = (min(255, int(r * 0.92)), int(g * 0.22), int(b * 0.28 + 20), a)
    im.save(dst_path)


def _classify_item(sym: str, d: dict) -> str:
    klass = str(d.get("klass", "Item"))
    socket = int(d.get("socket", 1))
    if klass == "BallItem":
        return "ball"
    if klass == "TechItem":
        return "tm"
    if klass == "StoneItem":
        return "stone"
    if sym in EVO_ITEM_SYMS:
        return "evo_item"
    if sym.endswith("_plate"):
        return "plate"
    if sym.endswith("ite") or sym.endswith("ite_x") or sym.endswith("ite_y") or sym in ("red_orb", "blue_orb"):
        if sym not in ("ev_ite", "nugget", "meteorite", "star_piece", "revive", "max_revive", "antidote", "white_herb", "bright_powder"):
            return "mega"
    if sym.endswith("_berry"):
        return "berry"
    if klass in ("ConstantHealItem", "RateHealItem", "StatusHealItem", "StatusRateHealItem", "HealingItem", "PPHealItem", "AllPPHealItem", "LevelIncreaseItem", "EVBoostItem", "PPIncreaseItem"):
        return "medicine"
    if socket == 5:
        return "key"
    return "held"


def export_battle_database() -> None:
    data_out = os.path.join(GODOT_DIR, "assets", "data")
    ui_out = os.path.join(GODOT_DIR, "assets", "ui")
    os.makedirs(data_out, exist_ok=True)
    os.makedirs(ui_out, exist_ok=True)

    # Copy Gen 4/5 PokemonDS font
    font_out = os.path.join(GODOT_DIR, "assets", "fonts")
    os.makedirs(font_out, exist_ok=True)
    font_src = os.path.join(BASE_PSDK, "Fonts", "PokemonDS.ttf")
    if os.path.exists(font_src):
        shutil.copy2(font_src, os.path.join(font_out, "PokemonDS.ttf"))

    # Copy Trainer Card assets, Kanto Badges, Red Back/Front sprites, HM Cut-In backgrounds & Transitions
    _make_classic_red_sprite(
        os.path.join(GFX_DIR, "battlers", "hero_01_ethan.png"),
        os.path.join(GODOT_DIR, "assets", "battle", "red_back.png"),
    )
    _make_classic_red_sprite(
        os.path.join(GFX_DIR, "interface", "tcard", "player_m.png"),
        os.path.join(ui_out, "red_tcard.png"),
    )
    for src_rel, dst_name in [
        ("interface/tcard/badges.png", "kanto_badges.png"),
        ("transitions/battle_bg.png", "battle_bg.png"),
        ("transitions/battle_halo1.png", "battle_halo1.png"),
        ("transitions/hexatr.png", "hexatr.png"),
        ("transitions/hidden_move_background_01.png", "hm_bg_1.png"),
        ("transitions/hidden_move_background_02.png", "hm_bg_2.png"),
        ("transitions/hidden_move_background_03.png", "hm_bg_3.png"),
        ("transitions/hidden_move_background_04.png", "hm_bg_4.png"),
        ("transitions/hidden_move_background_05.png", "hm_bg_5.png"),
    ]:
        sp = os.path.join(GFX_DIR, src_rel)
        if os.path.exists(sp):
            shutil.copy2(sp, os.path.join(ui_out, dst_name))

    pkm_names = _load_csv_col0(100000)
    pkm_cats = _load_csv_col0(100001)
    pkm_descs = _load_csv_col0(100002)
    item_names = _load_csv_col0(100012)
    item_descs = _load_csv_col0(100013)

    # 1. Types (18)
    types_out = {}
    for p in sorted(glob.glob(os.path.join(STUDIO_DIR, "types", "*.json"))):
        d = json.load(open(p, "r", encoding="utf-8"))
        sym = d["dbSymbol"]
        types_out[sym] = {
            "name": _pretty_name(sym),
            "color": d.get("color", "#A8A878"),
            "damage_to": {e["defensiveType"]: float(e["factor"]) for e in d.get("damageTo", [])},
        }
    json.dump(types_out, open(os.path.join(data_out, "types.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))

    # 2. Natures (25)
    natures_out = {}
    for p in sorted(glob.glob(os.path.join(STUDIO_DIR, "natures", "*.json"))):
        d = json.load(open(p, "r", encoding="utf-8"))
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
    json.dump(natures_out, open(os.path.join(data_out, "natures.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))

    # 3. Moves (all 728)
    moves_out = {}
    for p in sorted(glob.glob(os.path.join(STUDIO_DIR, "moves", "*.json"))):
        d = json.load(open(p, "r", encoding="utf-8"))
        sym = d["dbSymbol"]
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
            "stages": [{"stat": s["battleStage"], "mod": int(s["modificator"])} for s in d.get("battleStageMod", [])],
            "statuses": [{"status": s["status"], "chance": int(s.get("luckRate", 100))} for s in d.get("moveStatus", [])],
        }
    json.dump(moves_out, open(os.path.join(data_out, "moves.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))

    # 4. ALL 807 Pokemon
    pokemon_out = {}
    for p in sorted(glob.glob(os.path.join(STUDIO_DIR, "pokemon", "*.json"))):
        d = json.load(open(p, "r", encoding="utf-8"))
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
                "hp": int(f0["baseHp"]), "atk": int(f0["baseAtk"]), "def": int(f0["baseDfe"]),
                "spa": int(f0["baseAts"]), "spd": int(f0["baseDfs"]), "spe": int(f0["baseSpd"]),
            },
            "evs": {
                "hp": int(f0.get("evHp", 0)), "atk": int(f0.get("evAtk", 0)), "def": int(f0.get("evDfe", 0)),
                "spa": int(f0.get("evAts", 0)), "spd": int(f0.get("evDfs", 0)), "spe": int(f0.get("evSpd", 0)),
            },
            "abilities": [a for a in f0.get("abilities", []) if a and a != "__undef__"],
            "catch_rate": int(f0.get("catchRate", 45)),
            "base_exp": int(f0.get("baseExperience", 64)),
            "exp_type": int(f0.get("experienceType", 3)),
            "learnset": learnset,
            "tm_moves": tm_moves,
            "evolutions": evos,
        }
    json.dump(pokemon_out, open(os.path.join(data_out, "pokemon.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))

    # 5. Export ALL 930+ Pokémon Items from Data/Studio/items/*.json (Arceus Plates, Mega Stones, Berries, Balls, TMs/HMs, Key Items, etc.!)
    items_out = {}
    for fp in sorted(glob.glob(os.path.join(STUDIO_DIR, "items", "*.json"))):
        d = json.load(open(fp, "r", encoding="utf-8"))
        sym = str(d.get("dbSymbol", ""))
        if not sym or sym in SKIP_BIKE_SYMS:
            continue
        iid = int(d.get("id", 0))
        cat = _classify_item(sym, d)
        name = item_names[iid] if iid < len(item_names) and item_names[iid] else _pretty_name(sym)
        desc = item_descs[iid] if iid < len(item_descs) and item_descs[iid] else ""
        entry = {
            "id": iid,
            "name": name,
            "desc": desc,
            "category": cat,
            "klass": str(d.get("klass", "Item")),
            "price": int(d.get("price", 0)),
            "catch_rate": float(d.get("catchRate", 0)),
            "hp_count": int(d.get("hpCount", 0)),
            "icon": str(d.get("icon", "")).strip(),
            "sprite": str(d.get("spriteFilename", "")).strip(),
            "holdable": bool(d.get("isHoldable", cat in ("held", "plate", "mega", "berry", "evo_item", "stone"))),
        }
        if "move" in d and d["move"]:
            entry["move"] = str(d["move"])
        items_out[sym] = entry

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
    json.dump(items_out, open(os.path.join(data_out, "items.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))

    # Copy ALL 926 item icons (only 320 KB total!)
    icons_dst = os.path.join(GODOT_DIR, "assets", "battle", "icons")
    os.makedirs(icons_dst, exist_ok=True)
    copied_icons = 0
    for fn in os.listdir(os.path.join(GFX_DIR, "icons")):
        if fn.endswith(".png"):
            dst = os.path.join(icons_dst, fn)
            if not os.path.exists(dst):
                shutil.copy2(os.path.join(GFX_DIR, "icons", fn), dst)
            copied_icons += 1

    print(
        f"Exported ALL: {len(pokemon_out)} Pokemon, {len(moves_out)} moves, "
        f"{len(items_out)} items (Plates/Mega Stones/Berries/TMs/HMs/Balls/Key), "
        f"{copied_icons} item icons, Red sprites, Kanto badges & HM transitions!"
    )


if __name__ == "__main__":
    export_battle_database()
