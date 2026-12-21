class_name PokemonInstance
extends RefCounted

const SHINY_DENOMINATOR := 4096

var species_id: String = "bulbasaur"
var dex_id: int = 1
var nickname: String = ""
var level: int = 5
var exp: int = 0
var shiny: bool = false
var gender: String = "M" # "M", "F", or "" (genderless)
var nature: String = "hardy"
var ability: String = "overgrow"
var types: Array = ["grass", "poison"]
var held_item: String = ""
var friendship: int = 70

var ivs: Dictionary = {}
var evs: Dictionary = {"hp": 0, "atk": 0, "def": 0, "spa": 0, "spd": 0, "spe": 0}

var max_hp: int = 20
var hp: int = 20
var atk: int = 10
var def_stat: int = 10
var spa: int = 10
var spd: int = 10
var spe: int = 10

# Primary status: "", "BURN", "POISONED", "TOXIC", "PARALYZED", "ASLEEP", "FROZEN"
var status: String = ""
var sleep_turns: int = 0
var toxic_counter: int = 0

# Volatile battle states (reset on switch/battle end)
var confused_turns: int = 0
var flinched: bool = false
var flash_fire_boost: bool = false
var locked_move: String = ""
var focus_sash_used: bool = false
var stages: Dictionary = {}

# Array of { "id": String, "pp": int, "max_pp": int }
var moves: Array = []


static func create(sym: String, lv: int, force_shiny: bool = false, rng: RandomNumberGenerator = null) -> PokemonInstance:
	BattleDB.ensure_loaded()
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var p := PokemonInstance.new()
	p.species_id = sym if BattleDB.pokemon.has(sym) else "bulbasaur"
	var sp: Dictionary = BattleDB.pokemon[p.species_id]
	p.dex_id = int(sp["id"])
	p.nickname = str(sp["name"])
	p.level = clampi(lv, 1, 100)
	p.types = sp["types"].duplicate()
	p.exp = BattleDB.exp_for_level(int(sp["exp_type"]), p.level)
	p.shiny = force_shiny or (rng.randi_range(1, SHINY_DENOMINATOR) == 1)

	# Roll gender from official PSDK female_rate (-1 = genderless, 0 = male only, 100 = female only)
	var fr := float(sp.get("female_rate", 50.0))
	if fr < 0.0:
		p.gender = ""
	elif fr <= 0.0:
		p.gender = "M"
	elif fr >= 100.0:
		p.gender = "F"
	else:
		p.gender = "F" if (rng.randf() * 100.0) < fr else "M"

	var nat_keys := BattleDB.natures.keys()
	p.nature = str(nat_keys[rng.randi() % nat_keys.size()])

	var ab_list: Array = sp.get("abilities", [])
	if not ab_list.is_empty():
		p.ability = str(ab_list[rng.randi() % ab_list.size()])
	else:
		p.ability = "run_away"

	for k in ["hp", "atk", "def", "spa", "spd", "spe"]:
		p.ivs[k] = rng.randi_range(0, 31)

	p.recalc_stats(true)
	p._init_moves_from_learnset(sp)
	p.reset_battle_state()
	return p


func get_gender_symbol() -> String:
	if gender == "M":
		return "♂"
	elif gender == "F":
		return "♀"
	return ""


func get_gender_color() -> Color:
	if gender == "M":
		return Color(0.22, 0.56, 0.96)
	elif gender == "F":
		return Color(0.94, 0.34, 0.54)
	return Color(0.5, 0.5, 0.5)


func has_evolutions() -> bool:
	var sp: Dictionary = BattleDB.pokemon.get(species_id, {})
	var evos: Array = sp.get("evolutions", [])
	return not evos.is_empty()


func _init_moves_from_learnset(sp: Dictionary) -> void:
	moves.clear()
	var eligible: Array = []
	for entry in sp.get("learnset", []):
		var req_lv := int(entry[0])
		var m_sym := str(entry[1])
		if req_lv <= level and BattleDB.moves.has(m_sym):
			if not eligible.has(m_sym):
				eligible.append(m_sym)
	if eligible.is_empty():
		eligible.append("tackle")
	var start_idx := maxi(0, eligible.size() - 4)
	for i in range(start_idx, eligible.size()):
		var m_sym: String = eligible[i]
		var mdata: Dictionary = BattleDB.moves[m_sym]
		var pp := int(mdata.get("pp", 10))
		moves.append({"id": m_sym, "pp": pp, "max_pp": pp})


func reset_battle_state() -> void:
	stages = {"atk": 0, "def": 0, "spa": 0, "spd": 0, "spe": 0, "acc": 0, "eva": 0}
	confused_turns = 0
	flinched = false
	toxic_counter = 0
	flash_fire_boost = false
	locked_move = ""
	focus_sash_used = false


func recalc_stats(full_heal: bool = false) -> void:
	var sp: Dictionary = BattleDB.pokemon[species_id]
	var base: Dictionary = sp["base"]
	var nat: Dictionary = BattleDB.natures.get(nature, {"atk": 1.0, "def": 1.0, "spa": 1.0, "spd": 1.0, "spe": 1.0})

	var old_max := max_hp
	max_hp = int(floor(((2 * int(base["hp"]) + int(ivs["hp"]) + int(floor(int(evs["hp"]) / 4.0))) * level) / 100.0)) + level + 10
	atk = _calc_other_stat(int(base["atk"]), int(ivs["atk"]), int(evs["atk"]), float(nat["atk"]))
	def_stat = _calc_other_stat(int(base["def"]), int(ivs["def"]), int(evs["def"]), float(nat["def"]))
	spa = _calc_other_stat(int(base["spa"]), int(ivs["spa"]), int(evs["spa"]), float(nat["spa"]))
	spd = _calc_other_stat(int(base["spd"]), int(ivs["spd"]), int(evs["spd"]), float(nat["spd"]))
	spe = _calc_other_stat(int(base["spe"]), int(ivs["spe"]), int(evs["spe"]), float(nat["spe"]))

	if full_heal:
		hp = max_hp
	else:
		hp = clampi(hp + maxi(0, max_hp - old_max), 0, max_hp)


func _calc_other_stat(base_v: int, iv: int, ev: int, nat_mult: float) -> int:
	var raw := int(floor(((2 * base_v + iv + int(floor(ev / 4.0))) * level) / 100.0)) + 5
	return maxi(1, int(floor(float(raw) * nat_mult)))


func is_fainted() -> bool:
	return hp <= 0


func heal_full() -> void:
	hp = max_hp
	status = ""
	sleep_turns = 0
	toxic_counter = 0
	for m in moves:
		m["pp"] = m["max_pp"]


func get_sprite_path(is_back: bool) -> String:
	var folder := ("back_shiny" if shiny else "back") if is_back else ("front_shiny" if shiny else "front")
	var path := "res://assets/battle/%s/%04d.png" % [folder, dex_id]
	if ResourceLoader.exists(path):
		return path
	var fallback := "res://assets/battle/%s/%04d.png" % [("back" if is_back else "front"), dex_id]
	if ResourceLoader.exists(fallback):
		return fallback
	return "res://assets/battle/front/0001.png"


func get_mini_icon_path() -> String:
	if shiny:
		var sp_path := "res://assets/pokeicon/%04ds.png" % dex_id
		if ResourceLoader.exists(sp_path):
			return sp_path
	var p := "res://assets/pokeicon/%04d.png" % dex_id
	if ResourceLoader.exists(p):
		return p
	return get_sprite_path(false)


func get_exp_progress() -> float:
	var sp: Dictionary = BattleDB.pokemon[species_id]
	var et := int(sp["exp_type"])
	var cur_floor := BattleDB.exp_for_level(et, level)
	var nxt_floor := BattleDB.exp_for_level(et, mini(100, level + 1))
	if nxt_floor <= cur_floor:
		return 1.0
	return clampf(float(exp - cur_floor) / float(nxt_floor - cur_floor), 0.0, 1.0)


func add_evs(ev_yield: Dictionary) -> void:
	var total := 0
	for k in evs.keys():
		total += int(evs[k])
	for k in ev_yield.keys():
		var gain := int(ev_yield[k])
		if gain <= 0 or total >= 510:
			continue
		var room := mini(252 - int(evs[k]), 510 - total)
		var actual := mini(gain, room)
		evs[k] = int(evs[k]) + actual
		total += actual


func can_evolve_with_item(item_sym: String) -> String:
	if held_item == "everstone":
		return ""
	var sp: Dictionary = BattleDB.pokemon.get(species_id, {})
	for evo in sp.get("evolutions", []):
		var target := str(evo.get("to", ""))
		if not BattleDB.pokemon.has(target):
			continue
		if evo.has("gender") and str(evo["gender"]) != gender:
			continue
		# Stone evolution
		if evo.has("stone") and str(evo["stone"]) == item_sym:
			return target
		# Held-item evolution used directly as an evolution item
		if evo.has("item_hold") and str(evo["item_hold"]) == item_sym:
			return target
		# Trade evolution via Linking Cord (when no specific held item required, or holding the required item)
		if item_sym == "linking_cord" and bool(evo.get("trade", false)):
			if not evo.has("item_hold") or str(evo["item_hold"]) == held_item:
				return target
	return ""


func check_level_evolution() -> String:
	if held_item == "everstone":
		return ""
	var sp: Dictionary = BattleDB.pokemon.get(species_id, {})
	for evo in sp.get("evolutions", []):
		var target := str(evo.get("to", ""))
		if not BattleDB.pokemon.has(target):
			continue
		if evo.has("stone") or bool(evo.get("trade", false)):
			continue
		if evo.has("gender") and str(evo["gender"]) != gender:
			continue
		if evo.has("item_hold") and str(evo["item_hold"]) != held_item:
			continue
		if evo.has("move") and not _has_move(str(evo["move"])):
			continue
		if evo.has("loyalty") and friendship < int(evo["loyalty"]):
			continue
		if evo.has("level"):
			if level >= int(evo["level"]):
				return target
		elif evo.has("loyalty") or evo.has("item_hold") or evo.has("move"):
			# Pure friendship / held-item / move-known evolution on level up
			return target
	return ""


func evolve_to(target_sym: String) -> String:
	if not BattleDB.pokemon.has(target_sym):
		return ""
	var old_sp: Dictionary = BattleDB.pokemon[species_id]
	var new_sp: Dictionary = BattleDB.pokemon[target_sym]
	var old_name := nickname
	species_id = target_sym
	dex_id = int(new_sp["id"])
	if nickname == str(old_sp["name"]):
		nickname = str(new_sp["name"])
	types = new_sp["types"].duplicate()
	var ab_list: Array = new_sp.get("abilities", [])
	if not ab_list.is_empty() and not ab_list.has(ability):
		ability = str(ab_list[0])
	recalc_stats(false)
	# Learn evolution moves (level 0 or current level)
	for entry in new_sp.get("learnset", []):
		var req_lv := int(entry[0])
		if req_lv == 0 or req_lv == level:
			var m_sym := str(entry[1])
			if BattleDB.moves.has(m_sym) and not _has_move(m_sym):
				var mdata: Dictionary = BattleDB.moves[m_sym]
				var pp := int(mdata.get("pp", 10))
				if moves.size() < 4:
					moves.append({"id": m_sym, "pp": pp, "max_pp": pp})
	return "O que?! %s evoluiu para %s!" % [old_name, str(new_sp["name"])]


func level_up_once() -> Array[String]:
	var logs: Array[String] = []
	if level >= 100:
		return logs
	var sp: Dictionary = BattleDB.pokemon[species_id]
	var et := int(sp["exp_type"])
	level += 1
	exp = maxi(exp, BattleDB.exp_for_level(et, level))
	friendship = mini(255, friendship + (10 if held_item == "soothe_bell" else 5))
	recalc_stats(false)
	logs.append("%s subiu para o Nv. %d!" % [nickname, level])
	for entry in sp.get("learnset", []):
		if int(entry[0]) == level:
			var m_sym := str(entry[1])
			if BattleDB.moves.has(m_sym) and not _has_move(m_sym):
				var mdata: Dictionary = BattleDB.moves[m_sym]
				var pp := int(mdata.get("pp", 10))
				if moves.size() < 4:
					moves.append({"id": m_sym, "pp": pp, "max_pp": pp})
				else:
					moves[0] = {"id": m_sym, "pp": pp, "max_pp": pp}
				logs.append("%s aprendeu %s!" % [nickname, str(mdata["name"])])
	var evo_target := check_level_evolution()
	if evo_target != "":
		var msg := evolve_to(evo_target)
		if msg != "":
			logs.append(msg)
	return logs


func gain_exp(amount: int) -> Array[String]:
	var logs: Array[String] = []
	if level >= 100 or amount <= 0:
		return logs
	var actual := int(floor(float(amount) * 1.5)) if held_item == "lucky_egg" else amount
	var sp: Dictionary = BattleDB.pokemon[species_id]
	var et := int(sp["exp_type"])
	exp += actual
	logs.append("%s ganhou %d pontos de EXP!" % [nickname, actual])

	while level < 100 and exp >= BattleDB.exp_for_level(et, level + 1):
		var lv_logs := level_up_once()
		for l in lv_logs:
			logs.append(l)
		sp = BattleDB.pokemon[species_id]
		et = int(sp["exp_type"])
	return logs


func can_learn_tm(move_sym: String) -> bool:
	if not BattleDB.moves.has(move_sym) or _has_move(move_sym):
		return false
	var sp: Dictionary = BattleDB.pokemon.get(species_id, {})
	var tms: Array = sp.get("tm_moves", [])
	return tms.has(move_sym)


func teach_move(move_sym: String, replace_idx: int = -1) -> String:
	if not BattleDB.moves.has(move_sym):
		return ""
	var mdata: Dictionary = BattleDB.moves[move_sym]
	var pp := int(mdata.get("pp", 10))
	var new_m := {"id": move_sym, "pp": pp, "max_pp": pp}
	if moves.size() < 4:
		moves.append(new_m)
		return "%s aprendeu %s!" % [nickname, str(mdata["name"])]
	var idx := clampi(replace_idx if replace_idx >= 0 else 0, 0, moves.size() - 1)
	var old_name := str(BattleDB.moves.get(str(moves[idx]["id"]), {"name": "?"})["name"])
	moves[idx] = new_m
	return "%s esqueceu %s e aprendeu %s!" % [nickname, old_name, str(mdata["name"])]


func _has_move(m_sym: String) -> bool:
	for m in moves:
		if m["id"] == m_sym:
			return true
	return false


func get_display_status() -> String:
	match status:
		"BURN": return "BRN"
		"POISONED": return "PSN"
		"TOXIC": return "TOX"
		"PARALYZED": return "PAR"
		"ASLEEP": return "SLP"
		"FROZEN": return "FRZ"
		_: return ""


func to_dict() -> Dictionary:
	return {
		"species_id": species_id,
		"nickname": nickname,
		"level": level,
		"exp": exp,
		"shiny": shiny,
		"gender": gender,
		"nature": nature,
		"ability": ability,
		"held_item": held_item,
		"friendship": friendship,
		"ivs": ivs.duplicate(),
		"evs": evs.duplicate(),
		"hp": hp,
		"status": status,
		"moves": moves.duplicate(true),
	}


static func from_dict(d: Dictionary) -> PokemonInstance:
	BattleDB.ensure_loaded()
	var sym := str(d.get("species_id", "bulbasaur"))
	var p := create(sym, int(d.get("level", 5)), bool(d.get("shiny", false)))
	p.nickname = str(d.get("nickname", p.nickname))
	p.exp = int(d.get("exp", p.exp))
	p.gender = str(d.get("gender", p.gender))
	p.nature = str(d.get("nature", p.nature))
	p.ability = str(d.get("ability", p.ability))
	p.held_item = str(d.get("held_item", ""))
	p.friendship = int(d.get("friendship", 70))
	if d.has("ivs") and d["ivs"] is Dictionary:
		p.ivs = d["ivs"].duplicate()
	if d.has("evs") and d["evs"] is Dictionary:
		p.evs = d["evs"].duplicate()
	p.recalc_stats(false)
	p.hp = clampi(int(d.get("hp", p.max_hp)), 0, p.max_hp)
	p.status = str(d.get("status", ""))
	if d.has("moves") and d["moves"] is Array and not d["moves"].is_empty():
		p.moves = d["moves"].duplicate(true)
	return p
