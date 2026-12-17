extends Node2D

const TILE_SIZE := 32
const WALK_DURATION := 0.21
const RUN_DURATION := 0.12
const CHAR_SCALE := Vector2(1.35, 1.35)
const CHAR_OFFSET := Vector2(-5.5, -14.0)

# PSDK passage bitmask: 1=Down, 2=Left, 4=Right, 8=Up, 15=All
const DIR_INFO := {
	"down":  {"vec": Vector2i(0, 1),  "row": 0, "out_bit": 1, "in_bit": 8, "opp": "up"},
	"left":  {"vec": Vector2i(-1, 0), "row": 1, "out_bit": 2, "in_bit": 4, "opp": "right"},
	"right": {"vec": Vector2i(1, 0),  "row": 2, "out_bit": 4, "in_bit": 2, "opp": "left"},
	"up":    {"vec": Vector2i(0, -1), "row": 3, "out_bit": 8, "in_bit": 1, "opp": "down"},
}

const WILD_POOL := [
	{"id": "pidgey", "min_lv": 2, "max_lv": 4, "weight": 30},
	{"id": "rattata", "min_lv": 2, "max_lv": 4, "weight": 30},
	{"id": "caterpie", "min_lv": 2, "max_lv": 4, "weight": 15},
	{"id": "weedle", "min_lv": 2, "max_lv": 4, "weight": 10},
	{"id": "pikachu", "min_lv": 3, "max_lv": 5, "weight": 10},
	{"id": "eevee", "min_lv": 4, "max_lv": 5, "weight": 5},
]

var map_data: Dictionary = {}
var map_w: int = 0
var map_h: int = 0
var passages: Array = []
var systemtags: Array = []

var ground_sprite: Sprite2D
var overhead_sprite: Sprite2D
var player_node: Node2D
var player_sprite: Sprite2D
var camera: Camera2D

var npc_nodes: Dictionary = {} # Vector2i -> Dictionary
var interactable_map: Dictionary = {} # Vector2i -> Array[String]

var player_grid: Vector2i = Vector2i(17, 14)
var player_dir: String = "down"
var is_moving: bool = false
var move_from: Vector2 = Vector2.ZERO
var move_to: Vector2 = Vector2.ZERO
var move_t: float = 0.0
var move_duration: float = WALK_DURATION
var step_parity: int = 0

# Party, Bag & Battle state
var party: Array = []
var bag: Dictionary = {}
var in_battle: bool = false
var battle_ui: BattleUI
var overworld_rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Dialogue state
var dialogue_active: bool = false
var dialogue_lines: Array = []
var dialogue_index: int = 0

# Touch / Virtual controller state
var touch_dirs: Dictionary = {"up": false, "down": false, "left": false, "right": false}
var touch_run: bool = false
var touch_pad_root: Control

# UI nodes
var ui_layer: CanvasLayer
var banner_panel: PanelContainer
var banner_label: Label
var status_label: Label
var dialogue_panel: PanelContainer
var dialogue_label: Label
var dialogue_hint: Label


func _ready() -> void:
	overworld_rng.randomize()
	BattleDB.ensure_loaded()
	_init_starter_team()
	_build_world_nodes()
	_build_ui()
	load_map("pallet_town")


func _init_starter_team() -> void:
	party = [
		PokemonInstance.create("bulbasaur", 5, false, overworld_rng),
		PokemonInstance.create("charmander", 5, false, overworld_rng),
		PokemonInstance.create("squirtle", 5, false, overworld_rng),
	]
	bag = {
		"poke_ball": 10,
		"great_ball": 5,
		"ultra_ball": 3,
		"master_ball": 1,
		"potion": 5,
		"full_heal": 3,
	}


func _build_world_nodes() -> void:
	ground_sprite = Sprite2D.new()
	ground_sprite.centered = false
	ground_sprite.z_index = 0
	add_child(ground_sprite)

	overhead_sprite = Sprite2D.new()
	overhead_sprite.centered = false
	overhead_sprite.z_index = 10
	add_child(overhead_sprite)

	player_node = Node2D.new()
	player_node.z_index = 5
	add_child(player_node)

	player_sprite = Sprite2D.new()
	player_sprite.texture = load("res://assets/sprites/npc_red.png")
	player_sprite.hframes = 4
	player_sprite.vframes = 4
	player_sprite.centered = false
	player_sprite.scale = CHAR_SCALE
	player_sprite.offset = CHAR_OFFSET
	player_node.add_child(player_sprite)

	camera = Camera2D.new()
	camera.position = Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 12.0
	camera.zoom = Vector2(1.15, 1.15)
	player_node.add_child(camera)


func _make_style(bg: Color, border: Color, radius: int = 8, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	var root_ui := Control.new()
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root_ui)

	# Area name banner (top-left)
	banner_panel = PanelContainer.new()
	banner_panel.position = Vector2(12, 12)
	banner_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.11, 0.18, 0.88), Color(0.55, 0.78, 1.0, 0.9), 8, 2))
	root_ui.add_child(banner_panel)

	banner_label = Label.new()
	banner_label.text = "Cidade de Pallet"
	banner_label.add_theme_font_size_override("font_size", 14)
	banner_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	banner_panel.add_child(banner_label)

	# Subtle status / tall grass / controls hint (top-right)
	var status_panel := PanelContainer.new()
	status_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	status_panel.offset_left = -230
	status_panel.offset_right = -12
	status_panel.offset_top = 12
	status_panel.offset_bottom = 42
	status_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.11, 0.18, 0.75), Color(0.4, 0.5, 0.65, 0.7), 6, 1))
	root_ui.add_child(status_panel)

	status_label = Label.new()
	status_label.text = "WASD/Setas • Z/Espaço: A • X: Correr"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.add_theme_font_size_override("font_size", 10)
	status_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.98))
	status_panel.add_child(status_label)

	# Classic Pokemon Dialogue Box (bottom center)
	dialogue_panel = PanelContainer.new()
	dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_panel.offset_left = 18
	dialogue_panel.offset_right = -18
	dialogue_panel.offset_top = -96
	dialogue_panel.offset_bottom = -12
	dialogue_panel.visible = false
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	dialogue_panel.add_theme_stylebox_override("panel", _make_style(Color(0.97, 0.98, 1.0, 0.97), Color(0.18, 0.25, 0.42, 1.0), 10, 3))
	dialogue_panel.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_handle_interact()
	)
	root_ui.add_child(dialogue_panel)

	var vbox := VBoxContainer.new()
	dialogue_panel.add_child(vbox)

	dialogue_label = Label.new()
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.custom_minimum_size = Vector2(0, 48)
	dialogue_label.add_theme_font_size_override("font_size", 14)
	dialogue_label.add_theme_color_override("font_color", Color(0.1, 0.13, 0.2))
	vbox.add_child(dialogue_label)

	dialogue_hint = Label.new()
	dialogue_hint.text = ">> Toque aqui, aperte A ou pressione Z / Espaco"
	dialogue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dialogue_hint.add_theme_font_size_override("font_size", 10)
	dialogue_hint.add_theme_color_override("font_color", Color(0.35, 0.45, 0.65))
	vbox.add_child(dialogue_hint)

	# Virtual Touch Controls (Android + Mouse clickable)
	touch_pad_root = Control.new()
	touch_pad_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	touch_pad_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(touch_pad_root)

	# D-Pad container (bottom-left)
	var dpad := Control.new()
	dpad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	dpad.offset_left = 16
	dpad.offset_top = -148
	dpad.offset_right = 148
	dpad.offset_bottom = -16
	touch_pad_root.add_child(dpad)

	_add_dir_btn(dpad, "^", "up", Vector2(44, 0), Vector2(44, 44))
	_add_dir_btn(dpad, "v", "down", Vector2(44, 88), Vector2(44, 44))
	_add_dir_btn(dpad, "<", "left", Vector2(0, 44), Vector2(44, 44))
	_add_dir_btn(dpad, ">", "right", Vector2(88, 44), Vector2(44, 44))

	# Action buttons container (bottom-right)
	var actions := Control.new()
	actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.offset_left = -148
	actions.offset_top = -128
	actions.offset_right = -16
	actions.offset_bottom = -16
	touch_pad_root.add_child(actions)

	var btn_b := _make_action_btn("B", Color(0.22, 0.45, 0.78, 0.82), Vector2(0, 44), Vector2(54, 54))
	btn_b.button_down.connect(func(): touch_run = true)
	btn_b.button_up.connect(func(): touch_run = false)
	actions.add_child(btn_b)

	var btn_a := _make_action_btn("A", Color(0.82, 0.24, 0.3, 0.88), Vector2(68, 12), Vector2(58, 58))
	btn_a.pressed.connect(func(): _handle_interact())
	actions.add_child(btn_a)

	# Quick Wild Battle test button (top-right, below status bar)
	var btn_battle := Button.new()
	btn_battle.text = "Batalha!"
	btn_battle.focus_mode = Control.FOCUS_NONE
	btn_battle.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_battle.offset_left = -98
	btn_battle.offset_right = -12
	btn_battle.offset_top = 48
	btn_battle.offset_bottom = 76
	btn_battle.add_theme_font_size_override("font_size", 11)
	btn_battle.add_theme_stylebox_override("normal", _make_style(Color(0.76, 0.2, 0.24, 0.92), Color(1, 0.9, 0.7, 0.9), 6, 1))
	btn_battle.add_theme_stylebox_override("hover", _make_style(Color(0.88, 0.28, 0.32, 0.98), Color(1, 1, 1, 1.0), 6, 1))
	btn_battle.pressed.connect(func():
		if not in_battle and not dialogue_active:
			_trigger_wild_encounter()
	)
	touch_pad_root.add_child(btn_battle)

	# Battle UI overlay
	battle_ui = BattleUI.new()
	battle_ui.battle_finished.connect(_on_battle_finished)
	root_ui.add_child(battle_ui)


func _add_dir_btn(parent: Control, label: String, dir_key: String, pos: Vector2, sz: Vector2) -> void:
	var b := Button.new()
	b.text = label
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("normal", _make_style(Color(0.12, 0.16, 0.24, 0.72), Color(0.75, 0.82, 0.95, 0.65), 10, 2))
	b.add_theme_stylebox_override("pressed", _make_style(Color(0.28, 0.46, 0.78, 0.92), Color(1, 1, 1, 0.9), 10, 2))
	b.add_theme_stylebox_override("hover", _make_style(Color(0.18, 0.24, 0.36, 0.82), Color(0.85, 0.9, 1.0, 0.8), 10, 2))
	b.button_down.connect(func(): touch_dirs[dir_key] = true)
	b.button_up.connect(func(): touch_dirs[dir_key] = false)
	parent.add_child(b)


func _make_action_btn(label: String, col: Color, pos: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.text = label
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", _make_style(col, Color(1, 1, 1, 0.85), 28, 2))
	b.add_theme_stylebox_override("pressed", _make_style(col.lightened(0.25), Color(1, 1, 1, 1.0), 28, 2))
	b.add_theme_stylebox_override("hover", _make_style(col.lightened(0.1), Color(1, 1, 1, 0.95), 28, 2))
	return b


func load_map(map_id: String) -> void:
	var base := "res://assets/maps/%s/" % map_id
	var f := FileAccess.open(base + "map_data.json", FileAccess.READ)
	if f == null:
		push_error("Failed to open map_data.json for " + map_id)
		return
	map_data = JSON.parse_string(f.get_as_text())
	f.close()

	map_w = int(map_data["width"])
	map_h = int(map_data["height"])
	passages = map_data["passages"]
	systemtags = map_data["systemtags"]

	ground_sprite.texture = load(base + "ground.png")
	overhead_sprite.texture = load(base + "overhead.png")

	# Clear previous NPCs
	for entry in npc_nodes.values():
		if is_instance_valid(entry["node"]):
			entry["node"].queue_free()
	npc_nodes.clear()
	interactable_map.clear()

	for inter in map_data.get("interactables", []):
		var k := Vector2i(int(inter["x"]), int(inter["y"]))
		interactable_map[k] = inter["lines"]

	for npc in map_data.get("npcs", []):
		var gx := int(npc["x"])
		var gy := int(npc["y"])
		var pos_key := Vector2i(gx, gy)
		var sp := Sprite2D.new()
		sp.texture = load(npc["sprite"])
		sp.hframes = 4
		sp.vframes = 4
		sp.centered = false
		sp.scale = CHAR_SCALE
		sp.offset = CHAR_OFFSET
		sp.z_index = 5
		sp.position = Vector2(gx * TILE_SIZE, gy * TILE_SIZE)
		var ndir: String = npc.get("dir", "down")
		sp.frame = DIR_INFO[ndir]["row"] * 4
		add_child(sp)
		npc_nodes[pos_key] = {
			"id": str(npc.get("id", "")),
			"node": sp,
			"lines": npc.get("lines", []),
			"dir": ndir,
		}

	var spw: Array = map_data.get("spawn", [17, 14])
	player_grid = Vector2i(int(spw[0]), int(spw[1]))
	player_node.position = Vector2(player_grid.x * TILE_SIZE, player_grid.y * TILE_SIZE)
	player_dir = "down"
	_set_player_frame(0)

	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = map_w * TILE_SIZE
	camera.limit_bottom = map_h * TILE_SIZE

	banner_label.text = map_data.get("name", map_id)


func _set_player_frame(col: int) -> void:
	player_sprite.frame = DIR_INFO[player_dir]["row"] * 4 + (col % 4)


func _unhandled_input(event: InputEvent) -> void:
	if in_battle:
		return
	if event.is_action_pressed("interact"):
		_handle_interact()


func _handle_interact() -> void:
	if in_battle:
		return
	if dialogue_active:
		dialogue_index += 1
		if dialogue_index >= dialogue_lines.size():
			dialogue_active = false
			dialogue_panel.visible = false
			touch_pad_root.visible = true
		else:
			dialogue_label.text = str(dialogue_lines[dialogue_index])
		return

	if is_moving:
		return

	var target: Vector2i = player_grid + DIR_INFO[player_dir]["vec"]
	if npc_nodes.has(target):
		var npc_entry: Dictionary = npc_nodes[target]
		var opp: String = DIR_INFO[player_dir]["opp"]
		npc_entry["node"].frame = DIR_INFO[opp]["row"] * 4
		var lines: Array = npc_entry["lines"].duplicate()
		if npc_entry.get("id", "") == "prof_oak":
			for m in party:
				m.heal_full()
			lines.append("Seus Pokemon foram totalmente curados pelo Prof. Carvalho!")
		_start_dialogue(lines)
	elif interactable_map.has(target):
		_start_dialogue(interactable_map[target])


func _start_dialogue(lines: Array) -> void:
	if lines.is_empty():
		return
	dialogue_lines = lines
	dialogue_index = 0
	dialogue_active = true
	dialogue_label.text = str(dialogue_lines[0])
	dialogue_panel.visible = true
	touch_pad_root.visible = false


func _get_input_dir() -> String:
	if Input.is_action_pressed("move_up") or touch_dirs["up"]:
		return "up"
	if Input.is_action_pressed("move_down") or touch_dirs["down"]:
		return "down"
	if Input.is_action_pressed("move_left") or touch_dirs["left"]:
		return "left"
	if Input.is_action_pressed("move_right") or touch_dirs["right"]:
		return "right"
	return ""


func _can_move(from_cell: Vector2i, dir_key: String) -> bool:
	var info: Dictionary = DIR_INFO[dir_key]
	var to_cell: Vector2i = from_cell + info["vec"]
	if to_cell.x < 0 or to_cell.y < 0 or to_cell.x >= map_w or to_cell.y >= map_h:
		return false
	if npc_nodes.has(to_cell):
		return false
	var cp: int = int(passages[from_cell.y][from_cell.x])
	var np: int = int(passages[to_cell.y][to_cell.x])
	if np == 15:
		return false
	if (cp & int(info["out_bit"])) != 0:
		return false
	if (np & int(info["in_bit"])) != 0:
		return false
	return true


func _process(delta: float) -> void:
	if dialogue_active or in_battle:
		return

	if is_moving:
		move_t += delta / move_duration
		if move_t >= 1.0:
			is_moving = false
			player_node.position = move_to
			_set_player_frame(0)
			_on_step_finished()
		else:
			player_node.position = move_from.lerp(move_to, move_t)
			var anim_col := 1 if (step_parity == 0) else 3
			_set_player_frame(anim_col if move_t < 0.7 else 0)
		return

	var req_dir := _get_input_dir()
	if req_dir != "":
		player_dir = req_dir
		if _can_move(player_grid, req_dir):
			var running := Input.is_action_pressed("run") or touch_run
			move_duration = RUN_DURATION if running else WALK_DURATION
			move_from = player_node.position
			player_grid += DIR_INFO[req_dir]["vec"]
			move_to = Vector2(player_grid.x * TILE_SIZE, player_grid.y * TILE_SIZE)
			move_t = 0.0
			step_parity = 1 - step_parity
			is_moving = true
			_set_player_frame(1 if step_parity == 0 else 3)
		else:
			_set_player_frame(0)


func _on_step_finished() -> void:
	var tag: int = int(systemtags[player_grid.y][player_grid.x])
	if tag == 5 or tag == 6:
		status_label.text = "Grama Alta! Cuidado com Pokemon selvagens!"
		if overworld_rng.randf() < 0.22:
			_trigger_wild_encounter()
	else:
		status_label.text = "WASD/Setas • Z/Espaco: A • X: Correr"


func _pick_wild_mon() -> PokemonInstance:
	var total_w := 0
	for e in WILD_POOL:
		total_w += int(e["weight"])
	var roll := overworld_rng.randi_range(1, total_w)
	var acc := 0
	for e in WILD_POOL:
		acc += int(e["weight"])
		if roll <= acc:
			var lv := overworld_rng.randi_range(int(e["min_lv"]), int(e["max_lv"]))
			return PokemonInstance.create(str(e["id"]), lv, false, overworld_rng)
	return PokemonInstance.create("pidgey", 3, false, overworld_rng)


func _trigger_wild_encounter() -> void:
	in_battle = true
	touch_dirs = {"up": false, "down": false, "left": false, "right": false}
	touch_run = false
	touch_pad_root.visible = false
	banner_panel.visible = false
	var wild_mon := _pick_wild_mon()
	battle_ui.start_wild_battle(party, bag, wild_mon)


func _on_battle_finished(_result: String) -> void:
	in_battle = false
	touch_pad_root.visible = true
	banner_panel.visible = true
	status_label.text = "Time: %d Pokemon | WASD/Setas" % party.size()

