"""Exports PSDK Studio JSON database & battle sprites into compact Godot 4 assets."""
from __future__ import annotations

import glob
import json
import os
import shutil

STUDIO_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/Data/Studio"
GFX_DIR = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/graphics"
GODOT_DIR = "/home/antigravity/pokemon-nv/godot_project"

# Kanto + Johto + Hoenn early-route & starter sprites bundled in Web build
BUNDLED_SPRITE_IDS = [
    # Kanto starters & early routes
    1, 2, 3,       # Bulbasaur line
    4, 5, 6,       # Charmander line
    7, 8, 9,       # Squirtle line
    10, 11, 12,    # Caterpie line
    13, 14, 15,    # Weedle line
    16, 17, 18,    # Pidgey line
    19, 20,        # Rattata line
    21, 22,        # Spearow line
    25, 26,        # Pikachu line
    29, 32,        # Nidoran F/M
    43, 56, 133,   # Oddish, Mankey, Eevee
    # Johto early-route Pokemon
    161, 162,      # Sentret, Furret
    163, 164,      # Hoothoot, Noctowl
    165, 166,      # Ledyba, Ledian
    167, 168,      # Spinarak, Ariados
    179, 180,      # Mareep, Flaaffy
    187, 188,      # Hoppip, Skiploom
    # Hoenn early-route Pokemon
    261, 262,      # Poochyena, Mightyena
    263, 264,      # Zigzagoon, Linoone
    265,           # Wurmple
    276, 277,      # Taillow, Swellow
    280, 281,      # Ralts, Kirlia
    285,           # Shroomish
]

CORE_ITEMS = [
    "poke_ball", "great_ball", "ultra_ball", "master_ball",
    "potion", "super_potion", "hyper_potion", "full_restore",
    "antidote", "paralyze_heal", "burn_heal", "awakening", "full_heal",
]


def _pretty_name(sym: str) -> str:
    return " ".join(w.capitalize() for w in sym.replace("-", "_").split("_"))


def export_battle_database() -> None:
    data_out = os.path.join(GODOT_DIR, "assets", "data")
    os.makedirs(data_out, exist_ok=True)

    # Copy Gen 4/5 PokemonDS font
    font_out = os.path.join(GODOT_DIR, "assets", "fonts")
    os.makedirs(font_out, exist_ok=True)
    font_src = "/home/antigravity/pokemon-nv/project/Pokemon Neuro Violet/Fonts/PokemonDS.ttf"
    if os.path.exists(font_src):
        shutil.copy2(font_src, os.path.join(font_out, "PokemonDS.ttf"))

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

    # 4. Kanto + Johto + Hoenn Pokemon (IDs 1..386)
    pokemon_out = {}
    for p in sorted(glob.glob(os.path.join(STUDIO_DIR, "pokemon", "*.json"))):
        with open(p, "r", encoding="utf-8") as f:
            d = json.load(f)
        pid = int(d.get("id", 0))
        if pid < 1 or pid > 386:
            continue
        sym = d["dbSymbol"]
        f0 = d["forms"][0]
        types = [f0["type1"]]
        if f0.get("type2") and f0["type2"] != "__undef__":
            types.append(f0["type2"])
        learnset = []
        for m in f0.get("moveSet", []):
            if m.get("klass") == "LevelLearnableMove":
                learnset.append([int(m.get("level", 1)), m["move"]])
        learnset.sort(key=lambda x: x[0])
        evos = []
        for ev in f0.get("evolutions", []):
            conds = ev.get("conditions", [])
            min_lv = None
            for c in conds:
                if c.get("type") == "minLevel":
                    min_lv = int(c.get("value", 0))
            if min_lv is not None:
                evos.append({"to": ev["dbSymbol"], "level": min_lv})
        pokemon_out[sym] = {
            "id": pid,
            "name": _pretty_name(sym),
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
            "evolutions": evos,
        }
    with open(os.path.join(data_out, "pokemon.json"), "w", encoding="utf-8") as f:
        json.dump(pokemon_out, f, ensure_ascii=False, separators=(",", ":"))

    # 5. Core Battle Items
    items_out = {}
    for sym in CORE_ITEMS:
        p = os.path.join(STUDIO_DIR, "items", f"{sym}.json")
        if not os.path.exists(p):
            continue
        with open(p, "r", encoding="utf-8") as f:
            d = json.load(f)
        items_out[sym] = {
            "name": _pretty_name(sym),
            "klass": d.get("klass", "Item"),
            "price": int(d.get("price", 0)),
            "catch_rate": float(d.get("catchRate", 0)),
            "hp_count": int(d.get("hpCount", 0)),
            "sprite": d.get("spriteFilename", ""),
        }
    with open(os.path.join(data_out, "items.json"), "w", encoding="utf-8") as f:
        json.dump(items_out, f, ensure_ascii=False, separators=(",", ":"))

    # 6. Copy sprites (front, back, shiny front, shiny back, balls, battlebacks)
    for sub in ["front", "back", "front_shiny", "back_shiny", "balls", "battlebacks"]:
        os.makedirs(os.path.join(GODOT_DIR, "assets", "battle", sub), exist_ok=True)

    copied = 0
    for pid in BUNDLED_SPRITE_IDS:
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
                shutil.copy2(src, dst)
                copied += 1

    for bfn in ["ball_1.png", "ball_2.png", "ball_3.png", "ball_4.png"]:
        src = os.path.join(GFX_DIR, "ball", bfn)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(GODOT_DIR, "assets", "battle", "balls", bfn))

    for bg in ["back_grass.png", "back_tall_grass.png", "back_sea.png", "back_urban.png"]:
        src = os.path.join(GFX_DIR, "battlebacks", bg)
        if os.path.exists(src):
            shutil.copy2(src, os.path.join(GODOT_DIR, "assets", "battle", "battlebacks", bg))

    ic_shiny = os.path.join(GFX_DIR, "pokedex", "ic_shiny.png")
    if os.path.exists(ic_shiny):
        shutil.copy2(ic_shiny, os.path.join(GODOT_DIR, "assets", "battle", "ic_shiny.png"))

    print(
        f"Exported: {len(pokemon_out)} Kanto Pokemon, {len(moves_out)} moves, "
        f"{len(types_out)} types, {len(natures_out)} natures, {len(items_out)} items, "
        f"{copied} battle sprites."
    )


if __name__ == "__main__":
    export_battle_database()
