class_name BattleEngine
extends RefCounted

const CRIT_DENOMS := [16, 8, 2, 1]

const STAGE_KEY_MAP := {
	"ATK_STAGE": "atk",
	"DFE_STAGE": "def",
	"ATS_STAGE": "spa",
	"DFS_STAGE": "spd",
	"SPD_STAGE": "spe",
	"ACC_STAGE": "acc",
	"EVA_STAGE": "eva",
}

const STAT_LABEL_PT := {
	"atk": "Ataque",
	"def": "Defesa",
	"spa": "Atq. Especial",
	"spd": "Def. Especial",
	"spe": "Velocidade",
	"acc": "Precisao",
	"eva": "Evasiva",
}

var rng: RandomNumberGenerator
var last_move_result: Dictionary = {}


func _init() -> void:
	rng = RandomNumberGenerator.new()
	rng.randomize()


static func stage_mult(stage: int) -> float:
	var s := clampi(stage, -6, 6)
	if s >= 0:
		return (2.0 + float(s)) / 2.0
	return 2.0 / (2.0 - float(s))


static func acc_stage_mult(stage: int) -> float:
	var s := clampi(stage, -6, 6)
	if s >= 0:
		return (3.0 + float(s)) / 3.0
	return 3.0 / (3.0 - float(s))


const TYPE_BOOST_ITEMS := {
	"charcoal": "fire", "flame_plate": "fire",
	"mystic_water": "water", "splash_plate": "water",
	"miracle_seed": "grass", "meadow_plate": "grass",
	"magnet": "electric", "zap_plate": "electric",
	"silk_scarf": "normal",
	"black_belt": "fighting", "fist_plate": "fighting",
	"poison_barb": "poison", "toxic_plate": "poison",
	"soft_sand": "ground", "earth_plate": "ground",
	"sharp_beak": "flying", "sky_plate": "flying",
	"twisted_spoon": "psychic", "mind_plate": "psychic",
	"silver_powder": "bug", "insect_plate": "bug",
	"hard_stone": "rock", "stone_plate": "rock",
	"spell_tag": "ghost", "spooky_plate": "ghost",
	"dragon_fang": "dragon", "draco_plate": "dragon",
	"black_glasses": "dark", "dread_plate": "dark",
	"never_melt_ice": "ice", "icicle_plate": "ice",
	"metal_coat": "steel", "iron_plate": "steel",
	"pixie_plate": "fairy",
}


func effective_speed(mon: PokemonInstance) -> int:
	var spd := float(mon.spe) * stage_mult(int(mon.stages["spe"]))
	if mon.status == "PARALYZED":
		spd *= 0.5
	if mon.held_item == "choice_scarf":
		spd *= 1.5
	return maxi(1, int(floor(spd)))


func on_enter_battle(mon: PokemonInstance, foe: PokemonInstance) -> Array[String]:
	var logs: Array[String] = []
	if mon.ability == "intimidate" and not foe.is_fainted():
		logs.append("A habilidade Intimidate de %s intimidou %s!" % [mon.nickname, foe.nickname])
		logs.append_array(modify_stage(foe, "atk", -1))
	return logs


func modify_stage(mon: PokemonInstance, stat_key: String, delta: int) -> Array[String]:
	var logs: Array[String] = []
	if delta == 0 or not mon.stages.has(stat_key):
		return logs
	if stat_key == "acc" and delta < 0 and mon.ability == "keen_eye":
		logs.append("Keen Eye de %s impediu a queda de Precisao!" % mon.nickname)
		return logs
	var cur := int(mon.stages[stat_key])
	var nxt := clampi(cur + delta, -6, 6)
	var label: String = STAT_LABEL_PT.get(stat_key, stat_key)
	if nxt == cur:
		logs.append("%s de %s nao pode %s mais!" % [label, mon.nickname, "subir" if delta > 0 else "cair"])
		return logs
	mon.stages[stat_key] = nxt
	if delta >= 2:
		logs.append("%s de %s subiu muito!" % [label, mon.nickname])
	elif delta == 1:
		logs.append("%s de %s subiu!" % [label, mon.nickname])
	elif delta <= -2:
		logs.append("%s de %s caiu muito!" % [label, mon.nickname])
	else:
		logs.append("%s de %s caiu!" % [label, mon.nickname])
	return logs


func try_inflict_status(target: PokemonInstance, status_name: String) -> Array[String]:
	var logs: Array[String] = []
	if target.is_fainted():
		return logs
	if status_name == "FLINCH":
		target.flinched = true
		return logs
	if status_name == "CONFUSED":
		if target.confused_turns <= 0:
			target.confused_turns = rng.randi_range(2, 5)
			logs.append("%s ficou confuso!" % target.nickname)
		return logs

	if target.status != "":
		return logs

	# Type immunities
	if status_name == "BURN" and target.types.has("fire"):
		return logs
	if (status_name == "POISONED" or status_name == "TOXIC") and (target.types.has("poison") or target.types.has("steel")):
		return logs
	if status_name == "PARALYZED" and target.types.has("electric"):
		return logs
	if status_name == "FROZEN" and target.types.has("ice"):
		return logs

	target.status = status_name
	match status_name:
		"BURN":
			logs.append("%s foi queimado!" % target.nickname)
		"POISONED":
			logs.append("%s foi envenenado!" % target.nickname)
		"TOXIC":
			target.toxic_counter = 1
			logs.append("%s foi gravemente envenenado!" % target.nickname)
		"PARALYZED":
			logs.append("%s ficou paralisado!" % target.nickname)
		"ASLEEP":
			target.sleep_turns = rng.randi_range(1, 3)
			logs.append("%s caiu no sono!" % target.nickname)
		"FROZEN":
			logs.append("%s foi congelado!" % target.nickname)
	return logs


func execute_move(attacker: PokemonInstance, defender: PokemonInstance, move_slot: Dictionary) -> Array[String]:
	var logs: Array[String] = []
	last_move_result = {
		"did_attack": false,
		"used_text": "",
		"pre_logs": [],
		"post_logs": [],
		"did_damage": false,
		"damage": 0,
		"is_crit": false,
		"type_eff": 1.0,
		"target_hp_before": defender.hp,
		"target_hp_after": defender.hp,
	}
	if attacker.is_fainted():
		return logs

	# Flinch check
	if attacker.flinched:
		attacker.flinched = false
		logs.append("%s recuou e nao conseguiu atacar!" % attacker.nickname)
		last_move_result["pre_logs"] = logs.duplicate()
		return logs

	# Sleep check
	if attacker.status == "ASLEEP":
		attacker.sleep_turns -= 1
		if attacker.sleep_turns > 0:
			logs.append("%s esta dormindo profundamente..." % attacker.nickname)
			last_move_result["pre_logs"] = logs.duplicate()
			return logs
		else:
			attacker.status = ""
			logs.append("%s acordou!" % attacker.nickname)

	# Frozen check
	if attacker.status == "FROZEN":
		if rng.randi_range(1, 100) <= 20:
			attacker.status = ""
			logs.append("%s descongelou!" % attacker.nickname)
		else:
			logs.append("%s esta congelado e nao pode se mover!" % attacker.nickname)
			last_move_result["pre_logs"] = logs.duplicate()
			return logs

	# Paralysis check
	if attacker.status == "PARALYZED":
		if rng.randi_range(1, 100) <= 25:
			logs.append("%s esta paralisado e nao conseguiu agir!" % attacker.nickname)
			last_move_result["pre_logs"] = logs.duplicate()
			return logs

	# Confusion check
	if attacker.confused_turns > 0:
		attacker.confused_turns -= 1
		if attacker.confused_turns == 0:
			logs.append("%s saiu da confusao!" % attacker.nickname)
		else:
			logs.append("%s esta confuso!" % attacker.nickname)
			if rng.randi_range(1, 100) <= 33:
				var self_dmg := maxi(1, int(floor((((2.0 * attacker.level / 5.0 + 2.0) * 40.0 * (float(attacker.atk) / float(attacker.def_stat))) / 50.0) + 2.0)))
				attacker.hp = maxi(0, attacker.hp - self_dmg)
				logs.append("Ele se feriu na confusao! (-%d HP)" % self_dmg)
				last_move_result["pre_logs"] = logs.duplicate()
				return logs

	last_move_result["pre_logs"] = logs.duplicate()

	var m_sym: String = str(move_slot["id"])
	var mdata: Dictionary = BattleDB.moves.get(m_sym, {})
	if mdata.is_empty():
		return logs

	if int(move_slot["pp"]) > 0:
		move_slot["pp"] = int(move_slot["pp"]) - 1

	var m_name: String = str(mdata["name"])
	var m_type: String = str(mdata["type"])
	var m_cat: String = str(mdata["category"])
	var m_power: int = int(mdata["power"])
	var m_acc: int = int(mdata["accuracy"])
	var m_target: String = str(mdata.get("target", "adjacent_pokemon"))

	var used_txt := "%s usou %s!" % [attacker.nickname, m_name]
	logs.append(used_txt)
	last_move_result["did_attack"] = true
	last_move_result["used_text"] = used_txt

	# Self-targeting status moves (e.g. Harden, Swords Dance, Agility)
	if m_target == "user" or m_target == "user_or_adjacent_ally":
		for st in mdata.get("stages", []):
			var sk: String = STAGE_KEY_MAP.get(str(st["stat"]), "")
			if sk != "":
				logs.append_array(modify_stage(attacker, sk, int(st["mod"])))
		return logs

	# Accuracy check
	if m_acc > 0:
		var net_stage := int(attacker.stages["acc"]) - int(defender.stages["eva"])
		var hit_prob := float(m_acc) * acc_stage_mult(net_stage)
		if attacker.ability == "compound_eyes":
			hit_prob *= 1.3
		if rng.randf() * 100.0 > hit_prob:
			logs.append("O ataque de %s errou!" % attacker.nickname)
			return logs

	# Defensive ability immunities
	if m_type == "ground" and defender.ability == "levitate" and m_cat != "status":
		logs.append("Levitate de %s tornou o golpe sem efeito!" % defender.nickname)
		return logs
	if m_type == "electric" and defender.ability == "volt_absorb" and m_cat != "status":
		var heal := maxi(1, int(floor(defender.max_hp / 4.0)))
		defender.hp = mini(defender.max_hp, defender.hp + heal)
		logs.append("Volt Absorb de %s absorveu o golpe e recuperou HP!" % defender.nickname)
		return logs
	if m_type == "water" and defender.ability == "water_absorb" and m_cat != "status":
		var heal := maxi(1, int(floor(defender.max_hp / 4.0)))
		defender.hp = mini(defender.max_hp, defender.hp + heal)
		logs.append("Water Absorb de %s absorveu o golpe e recuperou HP!" % defender.nickname)
		return logs
	if m_type == "fire" and defender.ability == "flash_fire":
		defender.flash_fire_boost = true
		logs.append("Flash Fire de %s absorveu o fogo e aumentou seu poder!" % defender.nickname)
		return logs

	# Status-category move
	if m_cat == "status":
		var eff := BattleDB.get_type_effectiveness(m_type, defender.types)
		if eff == 0.0 and mdata.get("statuses", []).size() > 0:
			logs.append("Nao afetou %s..." % defender.nickname)
			return logs
		var did_anything := false
		for st in mdata.get("stages", []):
			var sk: String = STAGE_KEY_MAP.get(str(st["stat"]), "")
			if sk != "":
				logs.append_array(modify_stage(defender, sk, int(st["mod"])))
				did_anything = true
		for st_eff in mdata.get("statuses", []):
			if rng.randi_range(1, 100) <= int(st_eff.get("chance", 100)):
				var slogs := try_inflict_status(defender, str(st_eff["status"]))
				logs.append_array(slogs)
				did_anything = did_anything or (not slogs.is_empty())
		if not did_anything:
			logs.append("Mas falhou!")
		return logs

	# Damaging move
	var type_eff := BattleDB.get_type_effectiveness(m_type, defender.types)
	if type_eff == 0.0:
		logs.append("Nao afetou %s..." % defender.nickname)
		return logs

	# Critical hit roll (Gen 4/5: 1/16 base, 1/8 high-crit/Scope Lens/Super Luck, 1/2, 100%)
	var crit_stage := int(mdata.get("crit_rate", 1)) - 1
	if attacker.held_item == "scope_lens" or attacker.held_item == "razor_claw":
		crit_stage += 1
	if attacker.ability == "super_luck":
		crit_stage += 1
	crit_stage = clampi(crit_stage, 0, 3)
	var is_crit := (rng.randi_range(1, CRIT_DENOMS[crit_stage]) == 1)
	if defender.ability == "battle_armor" or defender.ability == "shell_armor":
		is_crit = false

	# Effective Attack & Defense
	var atk_stage := int(attacker.stages["atk"] if m_cat == "physical" else attacker.stages["spa"])
	var def_stage := int(defender.stages["def"] if m_cat == "physical" else defender.stages["spd"])
	if is_crit:
		atk_stage = maxi(0, atk_stage)
		def_stage = mini(0, def_stage)

	var a_val := float(attacker.atk if m_cat == "physical" else attacker.spa) * stage_mult(atk_stage)
	var d_val := float(defender.def_stat if m_cat == "physical" else defender.spd) * stage_mult(def_stage)
	var power := float(maxi(1, m_power))

	# Ability power modifiers
	if attacker.hp <= int(floor(attacker.max_hp / 3.0)):
		if (attacker.ability == "overgrow" and m_type == "grass") \
		or (attacker.ability == "blaze" and m_type == "fire") \
		or (attacker.ability == "torrent" and m_type == "water") \
		or (attacker.ability == "swarm" and m_type == "bug"):
			power *= 1.5
	if attacker.flash_fire_boost and m_type == "fire":
		power *= 1.5
	if attacker.ability == "guts" and attacker.status != "" and m_cat == "physical":
		a_val *= 1.5

	# Held Item stat & power modifiers
	if attacker.held_item == "choice_band" and m_cat == "physical":
		a_val *= 1.5
	elif attacker.held_item == "choice_specs" and m_cat == "special":
		a_val *= 1.5
	if defender.held_item == "eviolite" and defender.has_evolutions():
		d_val *= 1.5
	elif defender.held_item == "assault_vest" and m_cat == "special":
		d_val *= 1.5
	if TYPE_BOOST_ITEMS.has(attacker.held_item) and str(TYPE_BOOST_ITEMS[attacker.held_item]) == m_type:
		power *= 1.2

	var base_dmg: float = floor(floor(floor(2.0 * float(attacker.level) / 5.0 + 2.0) * power * (a_val / maxf(1.0, d_val))) / 50.0) + 2.0
	if is_crit:
		base_dmg *= 1.5
	var rand_factor := float(rng.randi_range(85, 100)) / 100.0
	base_dmg *= rand_factor

	# STAB
	if attacker.types.has(m_type):
		base_dmg *= (2.0 if attacker.ability == "adaptability" else 1.5)

	# Type effectiveness
	base_dmg *= type_eff

	# Burn halving
	if m_cat == "physical" and attacker.status == "BURN" and attacker.ability != "guts":
		base_dmg *= 0.5

	# Life Orb damage boost
	if attacker.held_item == "life_orb":
		base_dmg *= 1.3

	var dmg := maxi(1, int(floor(base_dmg)))

	# Sturdy & Focus Sash check
	var sturdy_triggered := false
	var sash_triggered := false
	if defender.hp == defender.max_hp and dmg >= defender.hp:
		if defender.ability == "sturdy":
			dmg = defender.hp - 1
			sturdy_triggered = true
		elif defender.held_item == "focus_sash" and not defender.focus_sash_used:
			dmg = defender.hp - 1
			defender.focus_sash_used = true
			defender.held_item = ""
			sash_triggered = true

	defender.hp = maxi(0, defender.hp - dmg)
	last_move_result["did_damage"] = true
	last_move_result["damage"] = dmg
	last_move_result["is_crit"] = is_crit
	last_move_result["type_eff"] = type_eff
	last_move_result["target_hp_after"] = defender.hp

	if is_crit:
		logs.append("Um acerto critico!")
	if type_eff >= 2.0:
		logs.append("Foi super efetivo!")
	elif type_eff < 1.0:
		logs.append("Nao foi muito efetivo...")
	if sturdy_triggered:
		logs.append("%s resistiu com a habilidade Sturdy!" % defender.nickname)
	elif sash_triggered:
		logs.append("%s resistiu usando Focus Sash!" % defender.nickname)

	# Life Orb recoil & Shell Bell heal
	if attacker.held_item == "life_orb" and dmg > 0 and not attacker.is_fainted():
		var lo_rec := maxi(1, int(floor(float(attacker.max_hp) / 10.0)))
		attacker.hp = maxi(0, attacker.hp - lo_rec)
		logs.append("%s perdeu HP por causa do Life Orb!" % attacker.nickname)
	if attacker.held_item == "shell_bell" and dmg > 0 and not attacker.is_fainted() and attacker.hp < attacker.max_hp:
		var sb_heal := maxi(1, int(floor(float(dmg) / 8.0)))
		attacker.hp = mini(attacker.max_hp, attacker.hp + sb_heal)
		logs.append("%s recuperou um pouco de HP com Shell Bell!" % attacker.nickname)

	# Thaw target if hit by fire move
	if m_type == "fire" and defender.status == "FROZEN" and not defender.is_fainted():
		defender.status = ""
		logs.append("%s descongelou com o calor!" % defender.nickname)

	# Drain / Recoil
	var method := str(mdata.get("method", "s_basic"))
	if method == "s_absorb" and dmg > 0 and not attacker.is_fainted():
		var heal := maxi(1, int(floor(dmg * 0.5)))
		attacker.hp = mini(attacker.max_hp, attacker.hp + heal)
		logs.append("%s drenou energia de %s!" % [attacker.nickname, defender.nickname])
	elif method == "s_recoil" and dmg > 0 and not attacker.is_fainted():
		var rec := maxi(1, int(floor(dmg * 0.25)))
		attacker.hp = maxi(0, attacker.hp - rec)
		logs.append("%s sofreu dano de recuo!" % attacker.nickname)

	# Secondary status & stat stage chances
	if not defender.is_fainted():
		for st_eff in mdata.get("statuses", []):
			if rng.randi_range(1, 100) <= int(st_eff.get("chance", 0)):
				logs.append_array(try_inflict_status(defender, str(st_eff["status"])))
		var eff_chance := int(mdata.get("effect_chance", 0))
		if eff_chance > 0 and mdata.get("stages", []).size() > 0:
			if rng.randi_range(1, 100) <= eff_chance:
				for st in mdata["stages"]:
					var sk: String = STAGE_KEY_MAP.get(str(st["stat"]), "")
					if sk != "":
						logs.append_array(modify_stage(defender, sk, int(st["mod"])))

		# Contact abilities & Rocky Helmet
		if bool(mdata.get("direct", false)) and not attacker.is_fainted():
			if defender.held_item == "rocky_helmet":
				var rh_dmg := maxi(1, int(floor(float(attacker.max_hp) / 6.0)))
				attacker.hp = maxi(0, attacker.hp - rh_dmg)
				logs.append("%s se feriu no Rocky Helmet de %s!" % [attacker.nickname, defender.nickname])
			if defender.ability == "static" and rng.randi_range(1, 100) <= 30:
				logs.append_array(try_inflict_status(attacker, "PARALYZED"))
			elif defender.ability == "flame_body" and rng.randi_range(1, 100) <= 30:
				logs.append_array(try_inflict_status(attacker, "BURN"))
			elif defender.ability == "poison_point" and rng.randi_range(1, 100) <= 30:
				logs.append_array(try_inflict_status(attacker, "POISONED"))

		# Defender pinch berries (Oran Berry / Sitrus Berry / Lum Berry)
		if defender.held_item == "oran_berry" and defender.hp > 0 and defender.hp <= int(floor(float(defender.max_hp) / 2.0)):
			defender.hp = mini(defender.max_hp, defender.hp + 10)
			defender.held_item = ""
			logs.append("%s comeu sua Oran Berry e recuperou 10 HP!" % defender.nickname)
		elif defender.held_item == "sitrus_berry" and defender.hp > 0 and defender.hp <= int(floor(float(defender.max_hp) / 2.0)):
			var sh := maxi(1, int(floor(float(defender.max_hp) / 4.0)))
			defender.hp = mini(defender.max_hp, defender.hp + sh)
			defender.held_item = ""
			logs.append("%s comeu sua Sitrus Berry e recuperou HP!" % defender.nickname)
		if defender.held_item == "lum_berry" and defender.status != "":
			defender.status = ""
			defender.held_item = ""
			logs.append("%s comeu sua Lum Berry e curou o status!" % defender.nickname)

	return logs


func end_of_turn_effects(mon: PokemonInstance) -> Array[String]:
	var logs: Array[String] = []
	mon.flinched = false
	if mon.is_fainted():
		return logs

	# Leftovers heal
	if mon.held_item == "leftovers" and mon.hp < mon.max_hp:
		var lh := maxi(1, int(floor(float(mon.max_hp) / 16.0)))
		mon.hp = mini(mon.max_hp, mon.hp + lh)
		logs.append("%s recuperou um pouco de HP com Leftovers!" % mon.nickname)

	# Lum Berry status cure
	if mon.held_item == "lum_berry" and mon.status != "":
		mon.status = ""
		mon.held_item = ""
		logs.append("%s comeu sua Lum Berry e curou o status!" % mon.nickname)

	# Shed Skin
	if mon.ability == "shed_skin" and mon.status != "" and rng.randi_range(1, 100) <= 33:
		mon.status = ""
		logs.append("Shed Skin de %s curou seu status!" % mon.nickname)
		return logs

	match mon.status:
		"BURN":
			var d := maxi(1, int(floor(mon.max_hp / 16.0)))
			mon.hp = maxi(0, mon.hp - d)
			logs.append("%s sofreu dano de queimadura!" % mon.nickname)
		"POISONED":
			var d := maxi(1, int(floor(mon.max_hp / 8.0)))
			mon.hp = maxi(0, mon.hp - d)
			logs.append("%s sofreu dano de veneno!" % mon.nickname)
		"TOXIC":
			mon.toxic_counter = maxi(1, mon.toxic_counter + 1)
			var d := maxi(1, int(floor(mon.max_hp * float(mon.toxic_counter) / 16.0)))
			mon.hp = maxi(0, mon.hp - d)
			logs.append("%s sofreu dano grave de veneno!" % mon.nickname)
	return logs


func attempt_catch(target: PokemonInstance, ball_sym: String) -> Dictionary:
	BattleDB.ensure_loaded()
	var item: Dictionary = BattleDB.items.get(ball_sym, {"name": "Poke Ball", "catch_rate": 1.0})
	var ball_rate := float(item.get("catch_rate", 1.0))
	var sp: Dictionary = BattleDB.pokemon[target.species_id]
	var species_rate := float(sp.get("catch_rate", 45))

	if ball_rate >= 255.0:
		return {"caught": true, "shakes": 3, "ball_name": str(item["name"])}

	var status_bonus := 1.0
	if target.status == "ASLEEP" or target.status == "FROZEN":
		status_bonus = 2.0
	elif target.status != "":
		status_bonus = 1.5

	var a := (((3.0 * float(target.max_hp) - 2.0 * float(target.hp)) * species_rate * ball_rate) / (3.0 * float(target.max_hp))) * status_bonus
	if a >= 255.0:
		return {"caught": true, "shakes": 3, "ball_name": str(item["name"])}

	var b: float = floor(65536.0 / pow(255.0 / maxf(1.0, a), 0.1875))
	var shakes := 0
	for _i in range(3):
		if rng.randi_range(0, 65535) < int(b):
			shakes += 1
		else:
			return {"caught": false, "shakes": shakes, "ball_name": str(item["name"])}
	return {"caught": true, "shakes": 3, "ball_name": str(item["name"])}


func calc_exp_reward(defeated: PokemonInstance, is_trainer: bool = false) -> int:
	var sp: Dictionary = BattleDB.pokemon[defeated.species_id]
	var base_exp := float(sp.get("base_exp", 64))
	var mult := 1.5 if is_trainer else 1.0
	return maxi(1, int(floor((base_exp * float(defeated.level) / 5.0) * mult)))
