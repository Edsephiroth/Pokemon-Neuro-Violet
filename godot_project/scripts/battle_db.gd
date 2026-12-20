class_name BattleDB
extends RefCounted

static var pokemon: Dictionary = {}
static var id_to_symbol: Dictionary = {}
static var sorted_ids: Array[int] = []
static var moves: Dictionary = {}
static var types: Dictionary = {}
static var natures: Dictionary = {}
static var items: Dictionary = {}
static var _loaded: bool = false


static func ensure_loaded() -> void:
	if _loaded:
		return
	pokemon = _load_json("res://assets/data/pokemon.json")
	moves = _load_json("res://assets/data/moves.json")
	types = _load_json("res://assets/data/types.json")
	natures = _load_json("res://assets/data/natures.json")
	items = _load_json("res://assets/data/items.json")
	id_to_symbol.clear()
	sorted_ids.clear()
	for sym in pokemon.keys():
		var pid := int(pokemon[sym].get("id", 0))
		if pid > 0:
			id_to_symbol[pid] = str(sym)
			sorted_ids.append(pid)
	sorted_ids.sort()
	_loaded = true


static func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("BattleDB failed to open " + path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}


static func get_species_by_id(dex_id: int) -> Dictionary:
	ensure_loaded()
	if id_to_symbol.has(dex_id):
		return pokemon[id_to_symbol[dex_id]]
	return {}


static func get_item_icon(item_sym: String) -> Texture2D:
	ensure_loaded()
	if not items.has(item_sym):
		return null
	var ic := str(items[item_sym].get("icon", ""))
	if ic == "":
		return null
	var p := "res://assets/battle/icons/%s.png" % ic
	if ResourceLoader.exists(p):
		return load(p)
	return null


static func get_footprint(dex_id: int) -> Texture2D:
	var p := "res://assets/battle/footprints/%04d.png" % dex_id
	if ResourceLoader.exists(p):
		return load(p)
	return null


static func get_cry_stream(dex_id: int) -> AudioStream:
	var p := "res://assets/audio/cries/%04d.ogg" % dex_id
	if ResourceLoader.exists(p):
		return load(p)
	return null


static func get_type_effectiveness(move_type: String, defender_types: Array) -> float:
	ensure_loaded()
	if not types.has(move_type):
		return 1.0
	var chart: Dictionary = types[move_type].get("damage_to", {})
	var mult := 1.0
	for dt in defender_types:
		if chart.has(dt):
			mult *= float(chart[dt])
	return mult


static func get_type_color(type_sym: String) -> Color:
	ensure_loaded()
	if types.has(type_sym):
		return Color.html(str(types[type_sym].get("color", "#A8A878")))
	return Color(0.65, 0.65, 0.5)


static func exp_for_level(exp_type: int, level: int) -> int:
	if level <= 1:
		return 0
	var n := float(level)
	var n3 := n * n * n
	match exp_type:
		0: # Fast
			return int(floor(0.8 * n3))
		1: # Medium Fast
			return int(floor(n3))
		2: # Slow
			return int(floor(1.25 * n3))
		3: # Medium Slow
			return maxi(0, int(floor(1.2 * n3 - 15.0 * n * n + 100.0 * n - 140.0)))
		4: # Erratic
			if level < 50:
				return int(floor(n3 * (100.0 - n) / 50.0))
			elif level < 68:
				return int(floor(n3 * (150.0 - n) / 100.0))
			elif level < 98:
				return int(floor(n3 * floor((1911.0 - 10.0 * n) / 3.0) / 500.0))
			else:
				return int(floor(n3 * (160.0 - n) / 100.0))
		_: # Fluctuating / default Medium Slow
			return maxi(0, int(floor(1.2 * n3 - 15.0 * n * n + 100.0 * n - 140.0)))
