extends Node2D

const TILE_SIZE := 32
const WALK_DURATION := 0.21
const RUN_DURATION := 0.12
const JUMP_DURATION := 0.34
const CHAR_SCALE := Vector2(1.35, 1.35)
const CHAR_OFFSET := Vector2(-5.5, -14.0)

# PSDK passage bitmask: 1=Down, 2=Left, 4=Right, 8=Up, 15=All
const DIR_INFO := {
	"down":  {"vec": Vector2i(0, 1),  "row": 0, "out_bit": 1, "in_bit": 8, "opp": "up"},
	"left":  {"vec": Vector2i(-1, 0), "row": 1, "out_bit": 2, "in_bit": 4, "opp": "right"},
	"right": {"vec": Vector2i(1, 0),  "row": 2, "out_bit": 4, "in_bit": 2, "opp": "left"},
	"up":    {"vec": Vector2i(0, -1), "row": 3, "out_bit": 8, "in_bit": 1, "opp": "down"},
}

var ds_font: Font
var current_map_id: String = "kanto_west"
var current_zone_id: String = "pallet_town"
var current_zone_bgm: String = "pallet_town"
var map_data: Dictionary = {}
var map_zones: Array = []
var map_w: int = 0
var map_h: int = 0
var passages: Array = []
var systemtags: Array = []
var map_encounters: Array = []
var warp_map: Dictionary = {} # Vector2i -> Dictionary

var ground_sprite: Sprite2D
var anim_tile_sprite: Sprite2D
var overhead_sprite: Sprite2D
var world_fx_layer: Node2D
var player_node: Node2D
var player_sprite: Sprite2D
var camera: Camera2D

var npc_nodes: Dictionary = {} # Vector2i -> Dictionary
var interactable_map: Dictionary = {} # Vector2i -> Dictionary
var hm_obstacles_map: Dictionary = {} # Vector2i -> Dictionary
var anim_textures: Array[Texture2D] = []
var anim_timer: float = 0.0
var anim_frame_idx: int = 0
const ANIM_FRAME_INTERVAL := 0.20

# Audio / OST state
var bgm_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var current_bgm_id: String = ""
var bgm_muted: bool = false
var btn_audio: Button

var player_grid: Vector2i = Vector2i(21, 107)
var player_dir: String = "down"
var is_moving: bool = false
var is_jumping: bool = false
var is_warping: bool = false
var is_surfing: bool = false
var move_from: Vector2 = Vector2.ZERO
var move_to: Vector2 = Vector2.ZERO
var move_t: float = 0.0
var move_duration: float = WALK_DURATION
var step_parity: int = 0

# Trainer Card, Party, Bag, PC Storage, Key Items, Pokedex & UI Overlays
var trainer_name: String = "Red"
var trainer_money: int = 3000
var adventure_start_date: String = ""
var badges_earned: Array = [false, false, false, false, false, false, false, false]
var party: Array = []
var bag: Dictionary = {}
var pc_boxes: Array = []
var pc_items: Dictionary = {}
var world_events: Dictionary = {}
var exp_share_on: bool = true
var pokedex_seen: Dictionary = {}
var pokedex_caught: Dictionary = {}
var pokedex_shiny_caught: Dictionary = {}
var in_battle: bool = false
var in_summary: bool = false
var in_menu: bool = false
var in_pokedex: bool = false
var in_evo: bool = false
var in_town_map: bool = false
var in_trainer_card: bool = false
var in_hm_cutin: bool = false
var in_pc: bool = false
var in_fly_picker: bool = false
var is_healing: bool = false
var fly_panel: PanelContainer
var battle_ui: BattleUI
var summary_ui: SummaryUI
var menu_ui: OverworldMenuUI
var pokedex_ui: PokedexUI
var evolution_ui: EvolutionUI
var town_map_ui: TownMapUI
var trainer_card_ui: TrainerCardUI
var hm_cutin_ui: HMCutInUI
var pc_ui: PCStorageUI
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
var root_ui: Control
var forest_dark_rect: ColorRect
var fade_rect: ColorRect
var flash_rect: ColorRect
var shutter_top: ColorRect
var shutter_bot: ColorRect
var banner_panel: PanelContainer
var banner_label: Label
var status_panel: PanelContainer
var status_label: Label
var dialogue_panel: PanelContainer
var dialogue_label: Label
var dialogue_hint: Label


func _ready() -> void:
	overworld_rng.randomize()
	var dt := Time.get_date_dict_from_system()
	adventure_start_date = "%02d/%02d/%04d" % [int(dt["day"]), int(dt["month"]), int(dt["year"])]
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	BattleDB.ensure_loaded()
	_init_starter_team()
	_build_world_nodes()
	_build_ui()
	load_map("kanto_west")


func _init_starter_team() -> void:
	party = [
		PokemonInstance.create("bulbasaur", 5, false, overworld_rng),
		PokemonInstance.create("charmander", 5, false, overworld_rng),
		PokemonInstance.create("squirtle", 5, false, overworld_rng),
	]
	for m in party:
		_register_pokedex(m.dex_id, true)
	bag = {
		"poke_ball": 12,
		"great_ball": 6,
		"ultra_ball": 3,
		"master_ball": 1,
		"potion": 6,
		"super_potion": 3,
		"full_heal": 3,
		"rare_candy": 3,
		"fire_stone": 1,
		"water_stone": 1,
		"thunder_stone": 1,
		"leaf_stone": 1,
		"moon_stone": 1,
		"leftovers": 1,
		"oran_berry": 2,
		"lucky_egg": 1,
		"hm01": 1,
		"hm02": 1,
		"hm03": 1,
		"hm04": 1,
		"hm05": 1,
		"hm06": 1,
		"tm24": 1,
		"exp_share": 1,
	}
	pc_boxes.clear()
	for b in range(PCStorageUI.NUM_BOXES):
		var bx: Array = []
		bx.resize(PCStorageUI.BOX_CAPACITY)
		pc_boxes.append(bx)
	pc_items = {
		"potion": 2,
		"poke_ball": 5,
	}
	world_events = {}


const WORLD_EVENT_DURATION_MS := 30 * 60 * 1000  # 30 minutes


func _prune_world_events() -> void:
	var now_ms: int = Time.get_ticks_msec()
	var expired: Array[String] = []
	for k in world_events.keys():
		var ev: Dictionary = world_events[k]
		if int(ev.get("expires_at_ms", 0)) <= now_ms:
			expired.append(str(k))
	for k in expired:
		world_events.erase(k)


func _roll_world_events() -> void:
	# Kept for PC refresh signal — only prunes expired events (never forces events)
	_prune_world_events()


func _try_trigger_world_events() -> void:
	_prune_world_events()
	if world_events.size() >= 2:
		return

	var zones_pool := [
		{"id": "pallet_town",     "name": "Cidade de Pallet"},
		{"id": "route_1",         "name": "Rota 1"},
		{"id": "route_2",         "name": "Rota 2"},
		{"id": "viridian_forest", "name": "Floresta de Viridian"},
	]
	# Strictly Kanto Dex (1..151) — NO fossils, NO legendaries, NO mythicals, NO National Dex
	var outbreak_pool := ["eevee", "vulpix", "growlithe", "abra", "gastly", "jigglypuff", "ponyta", "scyther", "meowth", "psyduck", "pikachu", "oddish", "nidoranm", "nidoranf", "poliwag", "bellsprout"]
	var shiny_pool := ["pikachu", "pidgey", "caterpie", "weedle", "rattata", "oddish", "spearow", "ekans", "sandshrew", "vulpix", "growlithe", "meowth"]
	var rare_pool := ["dratini", "snorlax", "lapras", "eevee", "scyther", "pinsir", "electabuzz", "magmar", "chansey", "kangaskhan", "tauros", "porygon", "clefairy", "abra", "hitmonlee", "hitmonchan"]

	var now_ms: int = Time.get_ticks_msec()
	var exp_ms: int = now_ms + WORLD_EVENT_DURATION_MS

	# 0.5% chance per battle: Mass Outbreak (60% encounter rate in reported zone)
	if world_events.size() < 2 and not world_events.has("outbreak") and overworld_rng.randf() < 0.005:
		var z: Dictionary = zones_pool[overworld_rng.randi() % zones_pool.size()]
		var s: String = outbreak_pool[overworld_rng.randi() % outbreak_pool.size()]
		world_events["outbreak"] = {
			"species_id": s,
			"species_name": str(BattleDB.pokemon.get(s, {}).get("name", s.capitalize())),
			"zone_id": str(z["id"]),
			"zone_name": str(z["name"]),
			"expires_at_ms": exp_ms,
		}

	# 1.0% chance per battle: Reported Shiny Sighting (normal wild shiny odds remain 1/4096)
	if world_events.size() < 2 and not world_events.has("shiny") and overworld_rng.randf() < 0.01:
		var z: Dictionary = zones_pool[overworld_rng.randi() % zones_pool.size()]
		var s: String = shiny_pool[overworld_rng.randi() % shiny_pool.size()]
		world_events["shiny"] = {
			"species_id": s,
			"species_name": str(BattleDB.pokemon.get(s, {}).get("name", s.capitalize())),
			"zone_id": str(z["id"]),
			"zone_name": str(z["name"]),
			"expires_at_ms": exp_ms,
		}

	# 0.1% chance per battle: Rare Kanto Pokémon (no fossils, no legendaries, no mythicals, no National Dex)
	if world_events.size() < 2 and not world_events.has("rare") and overworld_rng.randf() < 0.001:
		var z: Dictionary = zones_pool[overworld_rng.randi() % zones_pool.size()]
		var s: String = rare_pool[overworld_rng.randi() % rare_pool.size()]
		world_events["rare"] = {
			"species_id": s,
			"species_name": str(BattleDB.pokemon.get(s, {}).get("name", s.capitalize())),
			"zone_id": str(z["id"]),
			"zone_name": str(z["name"]),
			"expires_at_ms": exp_ms,
		}


func _deposit_mon_to_pc(mon: PokemonInstance) -> bool:
	for bx in pc_boxes:
		for s in range(bx.size()):
			if bx[s] == null:
				bx[s] = mon
				return true
	return false


func _register_pokedex(dex_id: int, is_caught: bool) -> void:
	if dex_id <= 0:
		return
	pokedex_seen[dex_id] = true
	if is_caught:
		pokedex_caught[dex_id] = true


func _build_world_nodes() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_player.volume_db = -5.0
	add_child(bgm_player)

	sfx_player = AudioStreamPlayer.new()
	sfx_player.volume_db = -2.0
	add_child(sfx_player)

	ground_sprite = Sprite2D.new()
	ground_sprite.centered = false
	ground_sprite.z_index = 0
	add_child(ground_sprite)

	anim_tile_sprite = Sprite2D.new()
	anim_tile_sprite.centered = false
	anim_tile_sprite.z_index = 1
	add_child(anim_tile_sprite)

	world_fx_layer = Node2D.new()
	world_fx_layer.z_index = 6
	add_child(world_fx_layer)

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


func _make_style(bg: Color, border: Color, radius: int = 6, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


func _ds_lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	if ds_font:
		l.add_theme_font_override("font", ds_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	root_ui = Control.new()
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root_ui)

	# Dark canopy overlay for Viridian Forest (active only inside Viridian Forest!)
	forest_dark_rect = ColorRect.new()
	forest_dark_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	forest_dark_rect.color = Color(0.02, 0.08, 0.05, 0.44)
	forest_dark_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	forest_dark_rect.visible = false
	root_ui.add_child(forest_dark_rect)

	# Official PSDK Area Banner (top-left)
	banner_panel = PanelContainer.new()
	banner_panel.position = Vector2(10, 10)
	if ResourceLoader.exists("res://assets/ui/psdk/ow_panel_1.png"):
		var bsb := StyleBoxTexture.new()
		bsb.texture = load("res://assets/ui/psdk/ow_panel_1.png")
		bsb.content_margin_left = 14
		bsb.content_margin_right = 14
		bsb.content_margin_top = 6
		bsb.content_margin_bottom = 6
		banner_panel.add_theme_stylebox_override("panel", bsb)
	else:
		banner_panel.add_theme_stylebox_override("panel", _make_style(Color(0.95, 0.96, 0.98, 0.94), Color(0.20, 0.34, 0.56), 6, 3))
	root_ui.add_child(banner_panel)

	banner_label = _ds_lbl("Cidade de Pallet", 16, Color(0.98, 0.99, 1.0))
	banner_label.add_theme_color_override("font_outline_color", Color(0.06, 0.10, 0.18))
	banner_label.add_theme_constant_override("outline_size", 3)
	banner_panel.add_child(banner_label)

	# Controls / status bar (top-right)
	status_panel = PanelContainer.new()
	status_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	status_panel.offset_left = -240
	status_panel.offset_right = -10
	status_panel.offset_top = 10
	status_panel.offset_bottom = 38
	status_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.12, 0.20, 0.84), Color(0.45, 0.62, 0.85, 0.85), 6, 2))
	root_ui.add_child(status_panel)

	status_label = _ds_lbl("WASD/Setas | Z: A | X: Correr", 12, Color(0.90, 0.94, 1.0))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_panel.add_child(status_label)

	# Official PSDK Overworld Dialogue Box (windowskins/message_box.png)
	dialogue_panel = PanelContainer.new()
	dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dialogue_panel.offset_left = 16
	dialogue_panel.offset_right = -16
	dialogue_panel.offset_top = -98
	dialogue_panel.offset_bottom = -10
	dialogue_panel.visible = false
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://assets/ui/psdk/ow_message_box.png"):
		var msb := StyleBoxTexture.new()
		msb.texture = load("res://assets/ui/psdk/ow_message_box.png")
		msb.content_margin_left = 18
		msb.content_margin_right = 18
		msb.content_margin_top = 12
		msb.content_margin_bottom = 10
		dialogue_panel.add_theme_stylebox_override("panel", msb)
	else:
		dialogue_panel.add_theme_stylebox_override("panel", _make_style(Color(0.96, 0.97, 0.98, 0.98), Color(0.22, 0.34, 0.56), 8, 3))
	dialogue_panel.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_handle_interact()
	)
	root_ui.add_child(dialogue_panel)

	var vbox := VBoxContainer.new()
	dialogue_panel.add_child(vbox)

	dialogue_label = _ds_lbl("", 20, Color(0.98, 0.99, 1.0))
	dialogue_label.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.14))
	dialogue_label.add_theme_constant_override("outline_size", 3)
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.custom_minimum_size = Vector2(0, 52)
	vbox.add_child(dialogue_label)

	dialogue_hint = _ds_lbl(">> Toque aqui, aperte A ou Z / Espaco", 14, Color(0.68, 0.90, 1.0))
	dialogue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vbox.add_child(dialogue_hint)

	# Virtual Touch Controls + Quick HUD Buttons
	touch_pad_root = Control.new()
	touch_pad_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_pad_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(touch_pad_root)

	# D-Pad (bottom-left with safe-area margin)
	var dpad := Control.new()
	dpad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	dpad.offset_left = 22
	dpad.offset_top = -154
	dpad.offset_right = 154
	dpad.offset_bottom = -22
	touch_pad_root.add_child(dpad)

	_add_dir_btn(dpad, "^", "up", Vector2(44, 0), Vector2(44, 44))
	_add_dir_btn(dpad, "v", "down", Vector2(44, 88), Vector2(44, 44))
	_add_dir_btn(dpad, "<", "left", Vector2(0, 44), Vector2(44, 44))
	_add_dir_btn(dpad, ">", "right", Vector2(88, 44), Vector2(44, 44))

	# Action buttons (bottom-right)
	var actions := Control.new()
	actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.offset_left = -148
	actions.offset_top = -126
	actions.offset_right = -14
	actions.offset_bottom = -14
	touch_pad_root.add_child(actions)

	var btn_b := _make_action_btn("B", Color(0.22, 0.45, 0.78, 0.85), Vector2(0, 44), Vector2(54, 54))
	btn_b.button_down.connect(func(): touch_run = true)
	btn_b.button_up.connect(func(): touch_run = false)
	actions.add_child(btn_b)

	var btn_a := _make_action_btn("A", Color(0.82, 0.24, 0.3, 0.90), Vector2(68, 12), Vector2(58, 58))
	btn_a.pressed.connect(func(): _handle_interact())
	actions.add_child(btn_a)

	# Quick HUD Buttons (top-right, below status bar): "Menu" + "Som" + "Bag" + "Batalha!"
	var btn_menu := Button.new()
	btn_menu.text = "Menu"
	btn_menu.focus_mode = Control.FOCUS_NONE
	btn_menu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_menu.offset_left = -336
	btn_menu.offset_right = -274
	btn_menu.offset_top = 44
	btn_menu.offset_bottom = 72
	if ds_font:
		btn_menu.add_theme_font_override("font", ds_font)
	btn_menu.add_theme_font_size_override("font_size", 14)
	btn_menu.add_theme_stylebox_override("normal", _make_style(Color(0.86, 0.18, 0.28, 0.96), Color(1, 1, 1, 0.9), 6, 2))
	btn_menu.add_theme_stylebox_override("hover", _make_style(Color(0.94, 0.26, 0.36, 0.98), Color(1, 1, 1, 1.0), 6, 2))
	btn_menu.pressed.connect(func():
		if not _is_ui_busy():
			_open_overworld_menu()
	)
	touch_pad_root.add_child(btn_menu)

	btn_audio = Button.new()
	btn_audio.text = "Som: ON"
	btn_audio.focus_mode = Control.FOCUS_NONE
	btn_audio.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_audio.offset_left = -268
	btn_audio.offset_right = -190
	btn_audio.offset_top = 44
	btn_audio.offset_bottom = 72
	if ds_font:
		btn_audio.add_theme_font_override("font", ds_font)
	btn_audio.add_theme_font_size_override("font_size", 13)
	btn_audio.add_theme_stylebox_override("normal", _make_style(Color(0.20, 0.34, 0.56, 0.94), Color(0.80, 0.90, 1.0, 0.9), 6, 2))
	btn_audio.add_theme_stylebox_override("hover", _make_style(Color(0.28, 0.44, 0.68, 0.96), Color(1, 1, 1, 1.0), 6, 2))
	btn_audio.pressed.connect(_toggle_audio)
	touch_pad_root.add_child(btn_audio)

	var btn_bag := Button.new()
	btn_bag.text = "Bag"
	btn_bag.focus_mode = Control.FOCUS_NONE
	btn_bag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_bag.offset_left = -184
	btn_bag.offset_right = -104
	btn_bag.offset_top = 44
	btn_bag.offset_bottom = 72
	if ds_font:
		btn_bag.add_theme_font_override("font", ds_font)
	btn_bag.add_theme_font_size_override("font_size", 14)
	btn_bag.add_theme_stylebox_override("normal", _make_style(Color(0.90, 0.52, 0.14, 0.95), Color(1.0, 0.96, 0.85, 0.95), 6, 2))
	btn_bag.add_theme_stylebox_override("hover", _make_style(Color(0.96, 0.60, 0.22, 0.98), Color(1, 1, 1, 1.0), 6, 2))
	btn_bag.pressed.connect(func():
		if not _is_ui_busy():
			_open_overworld_menu(true)
	)
	touch_pad_root.add_child(btn_bag)

	var btn_battle := Button.new()
	btn_battle.text = "Batalha!"
	btn_battle.focus_mode = Control.FOCUS_NONE
	btn_battle.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_battle.offset_left = -98
	btn_battle.offset_right = -10
	btn_battle.offset_top = 44
	btn_battle.offset_bottom = 72
	if ds_font:
		btn_battle.add_theme_font_override("font", ds_font)
	btn_battle.add_theme_font_size_override("font_size", 14)
	btn_battle.add_theme_stylebox_override("normal", _make_style(Color(0.78, 0.22, 0.26, 0.94), Color(1, 0.92, 0.75, 0.9), 6, 2))
	btn_battle.add_theme_stylebox_override("hover", _make_style(Color(0.88, 0.28, 0.32, 0.98), Color(1, 1, 1, 1.0), 6, 2))
	btn_battle.pressed.connect(func():
		if not _is_ui_busy():
			_trigger_wild_encounter()
	)
	touch_pad_root.add_child(btn_battle)

	# Battle UI overlay
	battle_ui = BattleUI.new()
	battle_ui.battle_finished.connect(_on_battle_finished)
	battle_ui.open_summary_requested.connect(func(idx: int): _open_summary(idx))
	battle_ui.pokedex_updated.connect(_register_pokedex)
	battle_ui.evolution_requested.connect(_play_evolution_anim)
	battle_ui.sent_to_pc.connect(_deposit_mon_to_pc)
	root_ui.add_child(battle_ui)

	# SwSh Overworld Menu overlay (Esc / Start)
	menu_ui = OverworldMenuUI.new()
	menu_ui.closed.connect(func():
		in_menu = false
		touch_pad_root.visible = true
	)
	menu_ui.open_pokemon_requested.connect(func():
		in_menu = false
		_open_summary(0)
	)
	menu_ui.open_pokedex_requested.connect(func():
		in_menu = false
		_open_pokedex()
	)
	menu_ui.open_town_map_requested.connect(func():
		in_menu = false
		_open_town_map()
	)
	menu_ui.open_trainer_card_requested.connect(func():
		in_menu = false
		_open_trainer_card()
	)
	menu_ui.save_requested.connect(_save_game)
	menu_ui.toggle_audio_requested.connect(_toggle_audio)
	menu_ui.toggle_exp_share_requested.connect(func(): exp_share_on = not exp_share_on)
	menu_ui.pokedex_updated.connect(_register_pokedex)
	menu_ui.evolution_requested.connect(_play_evolution_anim)
	root_ui.add_child(menu_ui)

	# Official Pokédex UI overlay
	pokedex_ui = PokedexUI.new()
	pokedex_ui.closed.connect(func():
		in_pokedex = false
		touch_pad_root.visible = true
	)
	root_ui.add_child(pokedex_ui)

	# Interactive Kanto Town Map UI overlay
	town_map_ui = TownMapUI.new()
	town_map_ui.closed.connect(func():
		in_town_map = false
		touch_pad_root.visible = true
	)
	root_ui.add_child(town_map_ui)

	# Trainer Card UI overlay
	trainer_card_ui = TrainerCardUI.new()
	trainer_card_ui.closed.connect(func():
		in_trainer_card = false
		touch_pad_root.visible = true
	)
	root_ui.add_child(trainer_card_ui)

	# PC Storage System UI overlay (Pokémon Boxes + Item Storage)
	pc_ui = PCStorageUI.new()
	pc_ui.closed.connect(func():
		in_pc = false
		touch_pad_root.visible = true
	)
	pc_ui.state_changed.connect(func():
		status_label.text = "Time: %d | Dex: %d | Esc: Menu" % [party.size(), pokedex_caught.size()]
	)
	pc_ui.refresh_events_requested.connect(func():
		_roll_world_events()
		pc_ui.update_events(world_events)
	)
	root_ui.add_child(pc_ui)

	# Summary UI overlay (on top of both Overworld and Battle)
	summary_ui = SummaryUI.new()
	summary_ui.closed.connect(func():
		in_summary = false
		if not in_battle:
			touch_pad_root.visible = true
	)
	summary_ui.use_hm_requested.connect(_use_hm_from_menu)
	root_ui.add_child(summary_ui)

	# Official HM Cut-In animation overlay
	hm_cutin_ui = HMCutInUI.new()
	root_ui.add_child(hm_cutin_ui)

	# Animated Evolution UI overlay (topmost!)
	evolution_ui = EvolutionUI.new()
	evolution_ui.finished.connect(func():
		in_evo = false
		in_menu = false
		touch_pad_root.visible = true
	)
	root_ui.add_child(evolution_ui)

	# Screen fade, white flash, and horizontal shutters for transitions
	fade_rect = ColorRect.new()
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(fade_rect)

	flash_rect = ColorRect.new()
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(flash_rect)

	shutter_top = ColorRect.new()
	shutter_top.anchor_left = 0.0
	shutter_top.anchor_right = 1.0
	shutter_top.anchor_top = 0.0
	shutter_top.anchor_bottom = 0.0
	shutter_top.color = Color(0.04, 0.05, 0.08, 1.0)
	shutter_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(shutter_top)

	shutter_bot = ColorRect.new()
	shutter_bot.anchor_left = 0.0
	shutter_bot.anchor_right = 1.0
	shutter_bot.anchor_top = 1.0
	shutter_bot.anchor_bottom = 1.0
	shutter_bot.color = Color(0.04, 0.05, 0.08, 1.0)
	shutter_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(shutter_bot)


func _is_ui_busy() -> bool:
	return in_battle or dialogue_active or is_warping or in_summary or in_menu or in_pokedex or in_evo or in_town_map or in_trainer_card or in_hm_cutin or in_pc or in_fly_picker or is_healing


func _open_overworld_menu(jump_to_bag: bool = false) -> void:
	in_menu = true
	touch_dirs = {"up": false, "down": false, "left": false, "right": false}
	touch_pad_root.visible = false
	menu_ui.open(party, bag, current_zone_id, bgm_muted, exp_share_on)
	if jump_to_bag:
		menu_ui._open_bag_sub("ball")


func _open_pokedex() -> void:
	in_pokedex = true
	touch_dirs = {"up": false, "down": false, "left": false, "right": false}
	touch_pad_root.visible = false
	for m in party:
		if m != null and m.shiny:
			pokedex_shiny_caught[m.dex_id] = true
	for box in pc_boxes:
		for bm in box:
			if bm != null and bm.shiny:
				pokedex_shiny_caught[bm.dex_id] = true
	pokedex_ui.open(pokedex_seen, pokedex_caught, pokedex_shiny_caught)


func _open_town_map() -> void:
	in_town_map = true
	touch_dirs = {"up": false, "down": false, "left": false, "right": false}
	touch_pad_root.visible = false
	town_map_ui.open(current_zone_id)


func _open_trainer_card() -> void:
	in_trainer_card = true
	touch_dirs = {"up": false, "down": false, "left": false, "right": false}
	touch_pad_root.visible = false
	trainer_card_ui.open(trainer_name, trainer_money, adventure_start_date, pokedex_seen.size(), pokedex_caught.size(), badges_earned)


func _open_pc() -> void:
	in_pc = true
	touch_dirs = {"up": false, "down": false, "left": false, "right": false}
	touch_pad_root.visible = false
	pc_ui.open(party, bag, pc_boxes, pc_items, world_events)


func _play_evolution_anim(old_id: int, old_name: String, new_id: int, new_name: String, is_shiny: bool) -> void:
	in_evo = true
	in_menu = false
	touch_dirs = {"up": false, "down": false, "left": false, "right": false}
	touch_pad_root.visible = false
	evolution_ui.play_evolution(old_id, old_name, new_id, new_name, is_shiny)


func _open_summary(idx: int) -> void:
	in_summary = true
	if not in_battle:
		touch_pad_root.visible = false
	summary_ui.open(party, idx, not in_battle)


func _save_game() -> void:
	var party_arr: Array = []
	for m in party:
		party_arr.append(m.to_dict())
	var save_data := {
		"map": current_map_id,
		"zone": current_zone_id,
		"x": player_grid.x,
		"y": player_grid.y,
		"money": trainer_money,
		"start_date": adventure_start_date,
		"badges": badges_earned,
		"bag": bag,
		"pc_items": pc_items,
		"exp_share_on": exp_share_on,
		"pokedex_seen": pokedex_seen.keys(),
		"pokedex_caught": pokedex_caught.keys(),
		"party": party_arr,
	}
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(save_data))
		f.close()


func _toggle_audio() -> void:
	bgm_muted = not bgm_muted
	btn_audio.text = "Som: OFF" if bgm_muted else "Som: ON"
	if bgm_muted:
		bgm_player.stop()
	elif current_bgm_id != "":
		play_bgm(current_bgm_id, true)


func play_bgm(track_id: String, force_restart: bool = false) -> void:
	var resolved := track_id
	var path := "res://assets/audio/%s.ogg" % resolved
	if not ResourceLoader.exists(path):
		path = "res://assets/audio/%s.mp3" % resolved
	if not ResourceLoader.exists(path):
		resolved = "route_1"
		path = "res://assets/audio/route_1.mp3"
	if resolved == current_bgm_id and bgm_player.playing and not force_restart:
		return
	bgm_player.stop()
	current_bgm_id = resolved
	var stream = load(path)
	if stream is AudioStreamMP3:
		stream.loop = true
	elif stream is AudioStreamOggVorbis:
		stream.loop = true
	bgm_player.stream = stream
	if not bgm_muted:
		bgm_player.play()


func _input(event: InputEvent) -> void:
	# Unlock browser/Android WebAudio on first user interaction
	if not bgm_muted and current_bgm_id != "" and bgm_player.stream != null and not bgm_player.playing:
		if (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
			bgm_player.play()


func _add_dir_btn(parent: Control, label: String, dir_key: String, pos: Vector2, sz: Vector2) -> void:
	var b := Button.new()
	b.text = label
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	if ds_font:
		b.add_theme_font_override("font", ds_font)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", _make_style(Color(0.12, 0.16, 0.24, 0.74), Color(0.75, 0.84, 0.98, 0.7), 10, 2))
	b.add_theme_stylebox_override("pressed", _make_style(Color(0.28, 0.48, 0.80, 0.94), Color(1, 1, 1, 0.95), 10, 2))
	b.add_theme_stylebox_override("hover", _make_style(Color(0.18, 0.24, 0.36, 0.84), Color(0.85, 0.92, 1.0, 0.85), 10, 2))
	b.button_down.connect(func(): touch_dirs[dir_key] = true)
	b.button_up.connect(func(): touch_dirs[dir_key] = false)
	parent.add_child(b)


func _make_action_btn(label: String, col: Color, pos: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.text = label
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	if ds_font:
		b.add_theme_font_override("font", ds_font)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", _make_style(col, Color(1, 1, 1, 0.88), 28, 2))
	b.add_theme_stylebox_override("pressed", _make_style(col.lightened(0.25), Color(1, 1, 1, 1.0), 28, 2))
	b.add_theme_stylebox_override("hover", _make_style(col.lightened(0.1), Color(1, 1, 1, 0.95), 28, 2))
	return b


func load_map(map_id: String, override_spawn: Vector2i = Vector2i(-1, -1), override_dir: String = "down") -> void:
	current_map_id = map_id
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
	map_encounters = map_data.get("encounters", [])
	map_zones = map_data.get("zones", [])

	ground_sprite.texture = load(base + "ground.png")
	overhead_sprite.texture = load(base + "overhead.png")

	# Load real multi-frame animated tile overlays (water waves, swaying flowers)
	anim_textures.clear()
	anim_frame_idx = 0
	anim_timer = 0.0
	var n_frames := int(map_data.get("anim_frames", 0))
	for i in range(n_frames):
		var apath := base + "anim_%d.png" % i
		if ResourceLoader.exists(apath):
			anim_textures.append(load(apath))
	anim_tile_sprite.texture = anim_textures[0] if not anim_textures.is_empty() else null

	# Clear previous NPCs & warps
	for entry in npc_nodes.values():
		if is_instance_valid(entry["node"]):
			entry["node"].queue_free()
	npc_nodes.clear()
	interactable_map.clear()
	hm_obstacles_map.clear()
	warp_map.clear()

	for wp in map_data.get("warps", []):
		warp_map[Vector2i(int(wp["x"]), int(wp["y"]))] = wp

	for inter in map_data.get("interactables", []):
		interactable_map[Vector2i(int(inter["x"]), int(inter["y"]))] = {
			"lines": inter.get("lines", []),
			"action": str(inter.get("action", "")),
		}

	for obs in map_data.get("hm_obstacles", []):
		hm_obstacles_map[Vector2i(int(obs["x"]), int(obs["y"]))] = obs

	# Toggle dark forest canopy atmosphere inside Viridian Forest!
	if forest_dark_rect != null:
		forest_dark_rect.color = Color(0.02, 0.08, 0.05, 0.44)
		forest_dark_rect.visible = (map_id == "viridian_forest")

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

	if override_spawn.x >= 0:
		player_grid = override_spawn
	else:
		var spw: Array = map_data.get("spawn", [17, 14])
		player_grid = Vector2i(int(spw[0]), int(spw[1]))
	player_node.position = Vector2(player_grid.x * TILE_SIZE, player_grid.y * TILE_SIZE)
	player_dir = override_dir
	_set_player_frame(0)

	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = map_w * TILE_SIZE
	camera.limit_bottom = map_h * TILE_SIZE
	camera.reset_smoothing()

	banner_label.text = map_data.get("name", map_id)
	current_zone_id = ""
	_update_zone_for_pos(player_grid, false)


func _update_zone_for_pos(cell: Vector2i, animate_banner: bool = true) -> void:
	if map_zones.is_empty():
		play_bgm(current_map_id)
		return
	for z in map_zones:
		var xmin := int(z.get("x_min", 0))
		var xmax := int(z.get("x_max", map_w))
		var ymin := int(z.get("y_min", 0))
		var ymax := int(z.get("y_max", map_h))
		if cell.x >= xmin and cell.x <= xmax and cell.y >= ymin and cell.y <= ymax:
			var zid := str(z.get("id", ""))
			if zid != current_zone_id:
				current_zone_id = zid
				current_zone_bgm = str(z.get("bgm", "route_1"))
				banner_label.text = str(z.get("name", zid))
				map_encounters = z.get("encounters", map_encounters)
				play_bgm(current_zone_bgm)
				_prune_world_events()
				if world_events.has("rare"):
					var rr: Dictionary = world_events["rare"]
					if str(rr.get("zone_id", "")) == zid:
						var r_sp := str(rr.get("species_id", ""))
						var r_dex := int(BattleDB.pokemon.get(r_sp, {}).get("id", 0))
						if r_dex > 0 and sfx_player != null:
							var cry_st := BattleDB.get_cry_stream(r_dex)
							if cry_st != null:
								sfx_player.stream = cry_st
								sfx_player.play()
				if animate_banner:
					banner_panel.position = Vector2(-220, 10)
					var tw := create_tween()
					tw.tween_property(banner_panel, "position", Vector2(10, 10), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			return


func _set_player_frame(col: int) -> void:
	player_sprite.frame = DIR_INFO[player_dir]["row"] * 4 + (col % 4)


func _unhandled_input(event: InputEvent) -> void:
	if dialogue_active and event.is_action_pressed("interact"):
		_handle_interact()
		get_viewport().set_input_as_handled()
		return
	if _is_ui_busy():
		return
	if event.is_action_pressed("open_menu") and not dialogue_active and not is_moving:
		_open_overworld_menu()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		_handle_interact()


func _find_hm_user(move_sym: String) -> PokemonInstance:
	for m in party:
		for slot in m.moves:
			if str(slot["id"]) == move_sym:
				return m
	return null


func _try_use_hm(hm_move: String) -> void:
	var target: Vector2i = player_grid + DIR_INFO[player_dir]["vec"]
	if target.x < 0 or target.y < 0 or target.x >= map_w or target.y >= map_h:
		return
	var user := _find_hm_user(hm_move)
	if hm_move == "surf":
		var t_tag := int(systemtags[target.y][target.x])
		if t_tag == 15 or t_tag == 21:
			if user == null:
				_start_dialogue(["A agua esta calma... Um Pokemon com HM03 Surf pode navegar aqui!"])
				return
			in_hm_cutin = true
			touch_pad_root.visible = false
			await hm_cutin_ui.play_hm(user, "SURF")
			in_hm_cutin = false
			touch_pad_root.visible = true
			is_surfing = true
			player_sprite.modulate = Color(0.65, 0.90, 1.0, 1.0)
			player_grid = target
			player_node.position = Vector2(player_grid.x * TILE_SIZE, player_grid.y * TILE_SIZE)


func _use_hm_from_menu(mon: PokemonInstance, hm_move: String) -> void:
	var target: Vector2i = player_grid + DIR_INFO[player_dir]["vec"]
	var is_interior: bool = (current_map_id == "viridian_pokecenter") or bool(map_data.get("interior", false))

	if hm_move == "fly":
		if is_interior:
			_start_dialogue(["Voce so pode usar FLY em areas externas!"])
			return
		_open_fly_picker(mon)
		return

	if hm_move == "flash":
		if current_map_id == "viridian_forest" and forest_dark_rect != null and forest_dark_rect.color.a > 0.15:
			in_hm_cutin = true
			touch_pad_root.visible = false
			await hm_cutin_ui.play_hm(mon, "FLASH")
			var fl := create_tween()
			fl.tween_property(flash_rect, "color:a", 0.85, 0.12)
			fl.tween_property(flash_rect, "color:a", 0.0, 0.35)
			forest_dark_rect.color = Color(0.02, 0.08, 0.05, 0.08)
			await fl.finished
			in_hm_cutin = false
			_start_dialogue(["%s iluminou a Floresta de Viridian com FLASH!" % mon.nickname])
		else:
			_start_dialogue(["Ja esta claro o suficiente aqui para usar FLASH!"])
		return

	if hm_move == "surf":
		if is_surfing:
			_start_dialogue(["Voce ja esta usando SURF!"])
			return
		if target.x >= 0 and target.y >= 0 and target.x < map_w and target.y < map_h:
			var t_tag := int(systemtags[target.y][target.x])
			if t_tag == 15 or t_tag == 21:
				in_hm_cutin = true
				touch_pad_root.visible = false
				await hm_cutin_ui.play_hm(mon, "SURF")
				in_hm_cutin = false
				touch_pad_root.visible = true
				is_surfing = true
				player_sprite.modulate = Color(0.65, 0.90, 1.0, 1.0)
				player_grid = target
				player_node.position = Vector2(player_grid.x * TILE_SIZE, player_grid.y * TILE_SIZE)
				return
		_start_dialogue(["Voce precisa estar olhando e exatamente na frente da agua para usar SURF!"])
		return

	# Object-targeted HMs (Cut, Strength, Rock Smash, Waterfall): must face the exact obstacle!
	if hm_obstacles_map.has(target) and str(hm_obstacles_map[target].get("type", "")) == hm_move:
		var hm_title := hm_move.to_upper().replace("_", " ")
		in_hm_cutin = true
		touch_pad_root.visible = false
		await hm_cutin_ui.play_hm(mon, hm_title)
		in_hm_cutin = false
		hm_obstacles_map.erase(target)
		if target.y >= 0 and target.y < map_h and target.x >= 0 and target.x < map_w:
			passages[target.y][target.x] = 0
		_start_dialogue(["%s usou %s e liberou o caminho!" % [mon.nickname, hm_title]])
		return

	match hm_move:
		"cut":
			_start_dialogue(["Voce precisa estar exatamente de frente para uma arvore cortavel para usar CUT!"])
		"strength":
			_start_dialogue(["Voce precisa estar exatamente de frente para uma pedra pesada para usar STRENGTH!"])
		"rock_smash":
			_start_dialogue(["Voce precisa estar exatamente de frente para uma rocha quebravel para usar ROCK SMASH!"])
		"waterfall":
			_start_dialogue(["Voce precisa estar exatamente de frente para uma cachoeira para usar WATERFALL!"])
		_:
			_start_dialogue(["Nao e possivel usar esse HM aqui!"])


func _open_fly_picker(mon: PokemonInstance) -> void:
	if fly_panel != null and is_instance_valid(fly_panel):
		fly_panel.queue_free()
	in_fly_picker = true
	touch_dirs = {"up": false, "down": false, "left": false, "right": false}
	touch_pad_root.visible = false

	fly_panel = PanelContainer.new()
	fly_panel.anchor_left = 0.25
	fly_panel.anchor_right = 0.75
	fly_panel.anchor_top = 0.22
	fly_panel.anchor_bottom = 0.78
	fly_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.14, 0.26, 0.97), Color(0.45, 0.86, 1.0), 12, 3))
	root_ui.add_child(fly_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	fly_panel.add_child(v)

	var title := _ds_lbl("VOAR COM %s — ESCOLHA O DESTINO" % mon.nickname.to_upper(), 18, Color(0.55, 0.94, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var dests := [
		{"name": "Cidade de Pallet",   "map": "kanto_west", "pos": Vector2i(21, 107), "dir": "down"},
		{"name": "Cidade de Viridian", "map": "kanto_west", "pos": Vector2i(21, 43),  "dir": "down"},
	]
	for d in dests:
		var b := Button.new()
		b.text = "Voar para " + str(d["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 44)
		if ds_font:
			b.add_theme_font_override("font", ds_font)
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_color", Color(1, 1, 1))
		b.add_theme_stylebox_override("normal", _make_style(Color(0.14, 0.42, 0.72), Color(0.75, 0.92, 1.0), 8, 2))
		b.add_theme_stylebox_override("hover", _make_style(Color(0.20, 0.52, 0.86), Color(1, 1, 1), 8, 2))
		var target_map: String = str(d["map"])
		var target_pos: Vector2i = d["pos"]
		var target_dir: String = str(d["dir"])
		b.pressed.connect(func():
			fly_panel.queue_free()
			fly_panel = null
			in_fly_picker = false
			in_hm_cutin = true
			await hm_cutin_ui.play_hm(mon, "FLY")
			in_hm_cutin = false
			touch_pad_root.visible = true
			_warp_to(target_map, target_pos, target_dir)
		)
		v.add_child(b)

	var cancel_b := Button.new()
	cancel_b.text = "Cancelar"
	cancel_b.focus_mode = Control.FOCUS_NONE
	cancel_b.custom_minimum_size = Vector2(0, 38)
	if ds_font:
		cancel_b.add_theme_font_override("font", ds_font)
	cancel_b.add_theme_font_size_override("font_size", 15)
	cancel_b.add_theme_color_override("font_color", Color(1, 1, 1))
	cancel_b.add_theme_stylebox_override("normal", _make_style(Color(0.58, 0.18, 0.22), Color(1.0, 0.65, 0.70), 8, 2))
	cancel_b.pressed.connect(func():
		fly_panel.queue_free()
		fly_panel = null
		in_fly_picker = false
		touch_pad_root.visible = true
	)
	v.add_child(cancel_b)


func _run_nurse_joy_heal() -> void:
	is_healing = true
	touch_dirs = {"up": false, "down": false, "left": false, "right": false}
	touch_pad_root.visible = false

	# Show greeting box while Nurse Joy heals
	dialogue_panel.visible = true
	dialogue_label.text = "Enfermeira Joy: Bem-vindo ao Centro Pokemon! Vou cuidar dos seus Pokemon agora mesmo..."
	await get_tree().create_timer(0.75).timeout

	# Turn Nurse Joy toward the healing machine
	var joy_node: Sprite2D = null
	for entry in npc_nodes.values():
		if str(entry.get("id", "")) == "nurse_joy_center":
			joy_node = entry["node"]
			break
	if joy_node != null:
		joy_node.frame = DIR_INFO["up"]["row"] * 4

	# Duck BGM slightly & play official Pokemon Healing Jingle!
	var prev_vol := bgm_player.volume_db
	bgm_player.volume_db = -18.0
	if ResourceLoader.exists("res://assets/audio/pokemon_healed.ogg"):
		sfx_player.stream = load("res://assets/audio/pokemon_healed.ogg")
		sfx_player.play()

	# Spawn glowing Poké Ball pulses on the healing machine (x=7..8, y=2..3)
	var balls: Array = []
	for i in range(mini(party.size(), 6)):
		var b := ColorRect.new()
		b.size = Vector2(7, 7)
		b.color = Color(1.0, 0.35, 0.35, 1.0)
		var col_i := i % 2
		var row_i := int(i / 2)
		b.position = Vector2(7 * TILE_SIZE + 20 + col_i * 18, 2 * TILE_SIZE + 14 + row_i * 12)
		world_fx_layer.add_child(b)
		balls.append(b)
		await get_tree().create_timer(0.14).timeout

	# Pulse golden healing light 4 times
	for p in range(4):
		for b in balls:
			b.color = Color(1.0, 0.95, 0.45, 1.0) if (p % 2 == 0) else Color(1.0, 0.35, 0.35, 1.0)
		await get_tree().create_timer(0.24).timeout

	for b in balls:
		b.queue_free()

	# Restore 100% HP, PP & Status of all Pokémon in party!
	for m in party:
		m.heal_full()

	if joy_node != null:
		joy_node.frame = DIR_INFO["down"]["row"] * 4
	bgm_player.volume_db = prev_vol
	is_healing = false

	_start_dialogue([
		"Enfermeira Joy: Obrigada por esperar! Seus Pokemon estao 100% recuperados!",
		"Enfermeira Joy: Esperamos ve-lo novamente!",
	])


func _handle_interact() -> void:
	if in_battle or in_summary or in_menu or in_pokedex or in_evo or in_town_map or in_trainer_card or in_hm_cutin or in_pc or is_healing or is_warping:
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
	# Check Surf water tile directly in front of player!
	if not is_surfing and target.x >= 0 and target.y >= 0 and target.x < map_w and target.y < map_h:
		var t_tag := int(systemtags[target.y][target.x])
		if t_tag == 15 or t_tag == 21:
			_try_use_hm("surf")
			return

	if npc_nodes.has(target):
		var npc_entry: Dictionary = npc_nodes[target]
		var opp: String = DIR_INFO[player_dir]["opp"]
		npc_entry["node"].frame = DIR_INFO[opp]["row"] * 4
		var nid: String = str(npc_entry.get("id", ""))
		if nid == "nurse_joy_center":
			_run_nurse_joy_heal()
			return
		var lines: Array = npc_entry["lines"].duplicate()
		if nid == "prof_oak" or nid == "nurse_joy" or nid == "pewter_nurse":
			for m in party:
				m.heal_full()
			lines.append("Seus Pokemon foram totalmente curados!")
		_start_dialogue(lines)
	elif interactable_map.has(target):
		var inter_data: Dictionary = interactable_map[target]
		var act := str(inter_data.get("action", ""))
		if act == "heal_center":
			_run_nurse_joy_heal()
		elif act == "open_pc":
			_open_pc()
		else:
			_start_dialogue(inter_data.get("lines", []))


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
	var t_tag := int(systemtags[to_cell.y][to_cell.x])
	if is_surfing:
		if t_tag == 15 or t_tag == 21:
			return true
		return int(passages[to_cell.y][to_cell.x]) != 15
	var cp: int = int(passages[from_cell.y][from_cell.x])
	var np: int = int(passages[to_cell.y][to_cell.x])
	if np == 15:
		return false
	if (cp & int(info["out_bit"])) != 0:
		return false
	if (np & int(info["in_bit"])) != 0:
		return false
	return true


func _can_jump_ledge_down(from_cell: Vector2i) -> bool:
	var ledge := from_cell + Vector2i(0, 1)
	var land := from_cell + Vector2i(0, 2)
	if land.y >= map_h or npc_nodes.has(land):
		return false
	if int(systemtags[ledge.y][ledge.x]) != 24:
		return false
	return int(passages[land.y][land.x]) != 15


func _spawn_grass_rustle(cell: Vector2i) -> void:
	if ResourceLoader.exists("res://assets/particles/tall-grass.png"):
		var sp := Sprite2D.new()
		sp.texture = load("res://assets/particles/tall-grass.png")
		sp.hframes = 4
		sp.vframes = 1
		sp.frame = 0
		sp.scale = Vector2(2.0, 2.0)
		sp.z_index = 6
		sp.position = Vector2(cell.x * TILE_SIZE + 16, cell.y * TILE_SIZE + 16)
		world_fx_layer.add_child(sp)
		var tw := create_tween()
		tw.tween_property(sp, "frame", 3, 0.24)
		tw.tween_property(sp, "modulate:a", 0.0, 0.14)
		tw.tween_callback(sp.queue_free)
	if ResourceLoader.exists("res://assets/particles/herbe_x2.png"):
		var lf := Sprite2D.new()
		lf.texture = load("res://assets/particles/herbe_x2.png")
		lf.hframes = 1
		lf.vframes = 4
		lf.frame = 0
		lf.z_index = 7
		lf.position = Vector2(cell.x * TILE_SIZE + 16, cell.y * TILE_SIZE + 12)
		world_fx_layer.add_child(lf)
		var ltw := create_tween()
		ltw.tween_property(lf, "frame", 3, 0.28)
		ltw.tween_property(lf, "position:y", lf.position.y - 10.0, 0.18)
		ltw.tween_property(lf, "modulate:a", 0.0, 0.12)
		ltw.tween_callback(lf.queue_free)


func _process(delta: float) -> void:
	# Animate real multi-frame overworld tiles (ocean waves, pond ripples, swaying flowers)
	if not anim_textures.is_empty():
		anim_timer += delta
		if anim_timer >= ANIM_FRAME_INTERVAL:
			anim_timer -= ANIM_FRAME_INTERVAL
			anim_frame_idx = (anim_frame_idx + 1) % anim_textures.size()
			anim_tile_sprite.texture = anim_textures[anim_frame_idx]

	if _is_ui_busy():
		return

	if is_moving:
		move_t += delta / move_duration
		if move_t >= 1.0:
			is_moving = false
			is_jumping = false
			player_sprite.offset = CHAR_OFFSET
			player_node.position = move_to
			_set_player_frame(0)
			_on_step_finished()
		else:
			player_node.position = move_from.lerp(move_to, move_t)
			if is_jumping:
				var arc := sin(move_t * PI) * 20.0
				player_sprite.offset = CHAR_OFFSET + Vector2(0, -arc)
			var anim_col := 1 if (step_parity == 0) else 3
			_set_player_frame(anim_col if move_t < 0.7 else 0)
		return

	var req_dir := _get_input_dir()
	if req_dir != "":
		player_dir = req_dir
		if not is_surfing and req_dir == "down" and _can_jump_ledge_down(player_grid):
			is_jumping = true
			move_duration = JUMP_DURATION
			move_from = player_node.position
			player_grid += Vector2i(0, 2)
			move_to = Vector2(player_grid.x * TILE_SIZE, player_grid.y * TILE_SIZE)
			move_t = 0.0
			step_parity = 1 - step_parity
			is_moving = true
			_set_player_frame(1)
		elif _can_move(player_grid, req_dir):
			var running := Input.is_action_pressed("run") or touch_run
			move_duration = RUN_DURATION if (running or is_surfing) else WALK_DURATION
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
	_update_zone_for_pos(player_grid, true)
	var tag: int = int(systemtags[player_grid.y][player_grid.x])
	if is_surfing and tag != 15 and tag != 21:
		is_surfing = false
		player_sprite.modulate = Color(1, 1, 1, 1)

	if warp_map.has(player_grid):
		var wp: Dictionary = warp_map[player_grid]
		_warp_to(str(wp["to_map"]), Vector2i(int(wp["to_x"]), int(wp["to_y"])), str(wp.get("to_dir", "down")))
		return

	if tag == 5 or tag == 6:
		_spawn_grass_rustle(player_grid)
		status_label.text = "Grama Alta! Pokemon selvagens de Kanto!"
		if overworld_rng.randf() < 0.18:
			_trigger_wild_encounter()
	else:
		status_label.text = "Navegando (Surf)!" if is_surfing else "WASD/Setas | Z: A/HM | Esc: Menu"


func _warp_to(target_map: String, target_pos: Vector2i, target_dir: String) -> void:
	is_warping = true
	touch_dirs = {"up": false, "down": false, "left": false, "right": false}
	if (target_map == "viridian_pokecenter" or current_map_id == "viridian_pokecenter") and ResourceLoader.exists("res://assets/audio/door_enter.wav"):
		sfx_player.stream = load("res://assets/audio/door_enter.wav")
		sfx_player.play()
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, 0.22)
	await tw.finished

	load_map(target_map, target_pos, target_dir)

	# Slide in Area Banner from off-screen top-left
	banner_panel.position = Vector2(-220, 10)
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(fade_rect, "color:a", 0.0, 0.25)
	tw2.tween_property(banner_panel, "position", Vector2(10, 10), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw2.finished
	is_warping = false


func _pick_wild_mon() -> PokemonInstance:
	# Apply live PC World Events (Mass Outbreaks = 60% encounter rate, Shiny Sightings & Rare Kanto Pokémon!)
	_prune_world_events()
	if world_events.has("outbreak"):
		var ob: Dictionary = world_events["outbreak"]
		if str(ob.get("zone_id", "")) == current_zone_id and overworld_rng.randf() < 0.60:
			var lv_ob := overworld_rng.randi_range(3, 6)
			return PokemonInstance.create(str(ob["species_id"]), lv_ob, false, overworld_rng)
	if world_events.has("shiny"):
		var sh: Dictionary = world_events["shiny"]
		if str(sh.get("zone_id", "")) == current_zone_id and overworld_rng.randf() < 0.25:
			var lv_sh := overworld_rng.randi_range(3, 6)
			return PokemonInstance.create(str(sh["species_id"]), lv_sh, true, overworld_rng)
	if world_events.has("rare"):
		var rr: Dictionary = world_events["rare"]
		if str(rr.get("zone_id", "")) == current_zone_id and overworld_rng.randf() < 0.20:
			var lv_rr := overworld_rng.randi_range(4, 7)
			return PokemonInstance.create(str(rr["species_id"]), lv_rr, false, overworld_rng)

	var pool: Array = map_encounters
	if pool.is_empty():
		pool = [{"id": "pidgey", "min_lv": 2, "max_lv": 4, "weight": 50}, {"id": "rattata", "min_lv": 2, "max_lv": 4, "weight": 50}]
	var total_w := 0
	for e in pool:
		total_w += int(e["weight"])
	var roll := overworld_rng.randi_range(1, maxi(1, total_w))
	var acc := 0
	for e in pool:
		acc += int(e["weight"])
		if roll <= acc:
			var lv := overworld_rng.randi_range(int(e["min_lv"]), int(e["max_lv"]))
			return PokemonInstance.create(str(e["id"]), lv, false, overworld_rng)
	return PokemonInstance.create("pidgey", 3, false, overworld_rng)


func _trigger_wild_encounter() -> void:
	in_battle = true
	is_warping = true
	touch_dirs = {"up": false, "down": false, "left": false, "right": false}
	touch_run = false
	touch_pad_root.visible = false
	banner_panel.visible = false
	status_panel.visible = false

	# Start Wild Battle OST slightly BEFORE the visual transition begins!
	play_bgm("battle_wild", true)
	await get_tree().create_timer(0.28).timeout

	# Classic Pokemon dramatic strobe flash + horizontal black shutters closing
	var fl := create_tween()
	fl.tween_property(flash_rect, "color:a", 0.85, 0.09)
	fl.tween_property(flash_rect, "color:a", 0.0, 0.09)
	fl.tween_property(flash_rect, "color:a", 0.90, 0.09)
	fl.tween_property(flash_rect, "color:a", 0.0, 0.09)
	await fl.finished

	var shut := create_tween().set_parallel(true)
	shut.tween_property(shutter_top, "anchor_bottom", 0.52, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	shut.tween_property(shutter_bot, "anchor_top", 0.48, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await shut.finished

	var wild_mon := _pick_wild_mon()
	battle_ui.start_wild_battle(party, bag, wild_mon, exp_share_on, pokedex_caught)

	var open_sh := create_tween().set_parallel(true)
	open_sh.tween_property(shutter_top, "anchor_bottom", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	open_sh.tween_property(shutter_bot, "anchor_top", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await open_sh.finished
	is_warping = false


func _on_battle_finished(result: String) -> void:
	is_warping = true
	if result == "win":
		trainer_money += 250
	_try_trigger_world_events()
	# Smooth transition returning from battle to overworld!
	fade_rect.color = Color(0, 0, 0, 1.0)
	in_battle = false
	touch_pad_root.visible = true
	banner_panel.visible = true
	status_panel.visible = true
	status_label.text = "Time: %d | Dex: %d | Esc: Menu" % [party.size(), pokedex_caught.size()]
	play_bgm(current_zone_bgm if current_zone_bgm != "" else "pallet_town", true)
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 0.0, 0.30)
	await tw.finished
	is_warping = false
