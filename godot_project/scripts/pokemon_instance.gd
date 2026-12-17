class_name PokemonInstance
extends RefCounted

const SHINY_DENOMINATOR := 4096

var species_id: String = "bulbasaur"
var dex_id: int = 1
var nickname: String = ""
var level: int = 5
var exp: int = 0
var shiny: bool = false
var nature: String = "hardy"
var ability: String = "overgrow"
var types: Array = ["grass", "poison"]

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


func gain_exp(amount: int) -> Array[String]:
	var logs: Array[String] = []
	if level >= 100 or amount <= 0:
		return logs
	var sp: Dictionary = BattleDB.pokemon[species_id]
	var et := int(sp["exp_type"])
	exp += amount
	logs.append("%s ganhou %d pontos de EXP!" % [nickname, amount])

	while level < 100 and exp >= BattleDB.exp_for_level(et, level + 1):
		level += 1
		recalc_stats(false)
		logs.append("%s subiu para o Nv. %d!" % [nickname, level])
		# Check new moves at this level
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
		# Check level evolution
		for evo in sp.get("evolutions", []):
			var req_lv := int(evo.get("level", 999))
			var target_sym := str(evo.get("to", ""))
			if level >= req_lv and BattleDB.pokemon.has(target_sym):
				var old_name := nickname
				var new_sp: Dictionary = BattleDB.pokemon[target_sym]
				species_id = target_sym
				dex_id = int(new_sp["id"])
				if nickname == str(sp["name"]):
					nickname = str(new_sp["name"])
				types = new_sp["types"].duplicate()
				sp = new_sp
				recalc_stats(false)
				logs.append("O que?! %s evoluiu para %s!" % [old_name, str(new_sp["name"])])
				break
	return logs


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
