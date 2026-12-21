class_name BattleUI
extends Control

signal battle_finished(result: String)
signal open_summary_requested(party_idx: int)
signal pokedex_updated(dex_id: int, is_caught: bool)
signal evolution_requested(old_dex_id: int, old_name: String, new_dex_id: int, new_name: String, is_shiny: bool)
signal sent_to_pc(mon: PokemonInstance)

var engine: BattleEngine
var ds_font: Font
var cry_player: AudioStreamPlayer
var anim_manifest: Dictionary = {}
var anim_tex_cache: Dictionary = {}
var idle_bob_t: float = 0.0
var pending_evos: Array = []

var party: Array = []
var bag: Dictionary = {}
var exp_share_on: bool = false
var player_mon: PokemonInstance
var enemy_mon: PokemonInstance
var is_wild: bool = true

var msg_queue: Array[String] = []
var waiting_for_msg: bool = false
var animating: bool = false
var after_msg_callback: Callable

# Keyboard / Gamepad cursor state
var current_submenu: String = "none" # none, main, fight, bag, party
var menu_items: Array = [] # Array of { "btn": Control, "callback": Callable, "disabled": bool, "style_fn": Callable }
var cursor_idx: int = 0

var arena: Control
var bg_rect: TextureRect
var fx_layer: Control
var enemy_sprite: TextureRect
var player_sprite: TextureRect
var red_back_sprite: TextureRect
var ball_sprite: TextureRect
var anim_fx_sprite: TextureRect

# Sword & Shield HUD plates
var enemy_card: PanelContainer
var enemy_name_lbl: Label
var enemy_gender_lbl: Label
var enemy_status_pill: PanelContainer
var enemy_status_lbl: Label
var enemy_hp_bar: ProgressBar

var player_card: PanelContainer
var player_name_lbl: Label
var player_gender_lbl: Label
var player_status_pill: PanelContainer
var player_status_lbl: Label
var player_hp_bar: ProgressBar
var player_hp_lbl: Label
var player_exp_bar: ProgressBar

# Bottom dialogue bar (SwSh sleek dark bar) & Right vertical pill menu
var msg_panel: PanelContainer
var msg_label: Label
var msg_hint: Label
var menu_box: VBoxContainer
var party_overlay: Control
var party_list_box: VBoxContainer


var pokedex_caught_ref: Dictionary = {}
var capture_flow_ui: CaptureFlowUI
var enemy_caught_icon: TextureRect
var party_balls_row: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	engine = BattleEngine.new()
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	_load_anim_manifest()
	_build_layout()
	capture_flow_ui = CaptureFlowUI.new()
	add_child(capture_flow_ui)
	visible = false


func _load_anim_manifest() -> void:
	var f := FileAccess.open("res://assets/battle/anims/manifest.json", FileAccess.READ)
	if f != null:
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			anim_manifest = parsed
		f.close()


func _tex_box(tex_path: String, ml: int = 16, mr: int = 16, mt: int = 8, mb: int = 8) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(tex_path)
	sb.content_margin_left = ml
	sb.content_margin_right = mr
	sb.content_margin_top = mt
	sb.content_margin_bottom = mb
	return sb


func _make_pill(bg: Color, border: Color, rad: int = 16, bw: int = 2, px: int = 12, py: int = 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb


func _ds_label(txt: String, sz: int, col: Color, shadow: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	if ds_font:
		l.add_theme_font_override("font", ds_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _build_layout() -> void:
	# Full-screen SwSh Battle Arena
	arena = Control.new()
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(arena)

	bg_rect = TextureRect.new()
	bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_rect.texture = load("res://assets/battle/battlebacks/back_tall_grass.png")
	arena.add_child(bg_rect)

	# Attack-specific elemental atmosphere backdrop (from graphics/transitions/battle_halo1.png)
	var atk_bg := TextureRect.new()
	atk_bg.name = "AtkBgOverlay"
	atk_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	atk_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	atk_bg.stretch_mode = TextureRect.STRETCH_SCALE
	if ResourceLoader.exists("res://assets/ui/battle_halo1.png"):
		atk_bg.texture = load("res://assets/ui/battle_halo1.png")
	atk_bg.modulate = Color(1, 1, 1, 0.0)
	atk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(atk_bg)

	# Official PSDK Battle Grounds (graphics/battlebacks/ground_1.png & ground_1_back.png) + Shadows!
	var enemy_ground := TextureRect.new()
	enemy_ground.anchor_left = 0.50
	enemy_ground.anchor_top = 0.34
	enemy_ground.anchor_right = 0.98
	enemy_ground.anchor_bottom = 0.58
	enemy_ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	enemy_ground.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	enemy_ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/ui/psdk/ground_1.png"):
		enemy_ground.texture = load("res://assets/ui/psdk/ground_1.png")
	arena.add_child(enemy_ground)

	var enemy_shadow := TextureRect.new()
	enemy_shadow.anchor_left = 0.62
	enemy_shadow.anchor_top = 0.40
	enemy_shadow.anchor_right = 0.86
	enemy_shadow.anchor_bottom = 0.49
	enemy_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	enemy_shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	enemy_shadow.modulate = Color(1, 1, 1, 0.72)
	if ResourceLoader.exists("res://assets/ui/psdk/battle_shadow.png"):
		enemy_shadow.texture = load("res://assets/ui/psdk/battle_shadow.png")
	arena.add_child(enemy_shadow)

	var player_ground := TextureRect.new()
	player_ground.anchor_left = -0.06
	player_ground.anchor_top = 0.58
	player_ground.anchor_right = 0.50
	player_ground.anchor_bottom = 0.94
	player_ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	player_ground.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	player_ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/ui/psdk/ground_1.png"):
		player_ground.texture = load("res://assets/ui/psdk/ground_1.png")
	arena.add_child(player_ground)

	# Large Enemy Pokemon Sprite (raised cleanly onto the upper-right Battle Ground)
	enemy_sprite = TextureRect.new()
	enemy_sprite.anchor_left = 0.56
	enemy_sprite.anchor_top = -0.05
	enemy_sprite.anchor_right = 0.92
	enemy_sprite.anchor_bottom = 0.45
	enemy_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	enemy_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	enemy_sprite.pivot_offset = Vector2(108, 86)
	arena.add_child(enemy_sprite)

	# Larger Player Pokemon Sprite centered squarely inside player_ground!
	player_sprite = TextureRect.new()
	player_sprite.anchor_left = -0.02
	player_sprite.anchor_top = 0.10
	player_sprite.anchor_right = 0.46
	player_sprite.anchor_bottom = 0.76
	player_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	player_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	player_sprite.pivot_offset = Vector2(128, 112)
	arena.add_child(player_sprite)

	# Red Back Trainer Sprite (throws Poké Ball at battle start!)
	red_back_sprite = TextureRect.new()
	red_back_sprite.anchor_left = 0.00
	red_back_sprite.anchor_top = 0.24
	red_back_sprite.anchor_right = 0.40
	red_back_sprite.anchor_bottom = 0.80
	red_back_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	red_back_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	red_back_sprite.visible = false
	arena.add_child(red_back_sprite)

	# FX Layer (real spritesheet attack animations, pokeballs, particles)
	fx_layer = Control.new()
	fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(fx_layer)

	anim_fx_sprite = TextureRect.new()
	anim_fx_sprite.size = Vector2(260, 260)
	anim_fx_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	anim_fx_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	anim_fx_sprite.visible = false
	fx_layer.add_child(anim_fx_sprite)

	ball_sprite = TextureRect.new()
	ball_sprite.size = Vector2(68, 68)
	ball_sprite.pivot_offset = Vector2(34, 34)
	ball_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ball_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ball_sprite.visible = false
	fx_layer.add_child(ball_sprite)

	# --------------------------------------------------------------
	# Official PSDK Enemy Battle Bar (graphics/interface/battle/battlebar_enemy.png)
	# --------------------------------------------------------------
	enemy_card = PanelContainer.new()
	enemy_card.anchor_left = 0.02
	enemy_card.anchor_top = 0.04
	enemy_card.anchor_right = 0.44
	enemy_card.anchor_bottom = 0.21
	if ResourceLoader.exists("res://assets/ui/psdk/battlebar_enemy.png"):
		enemy_card.add_theme_stylebox_override("panel", _tex_box("res://assets/ui/psdk/battlebar_enemy.png", 18, 22, 8, 8))
	else:
		var e_sb := _make_pill(Color(0.98, 0.99, 1.0, 0.96), Color(0.14, 0.16, 0.22, 0.9), 4, 2, 12, 4)
		e_sb.skew = Vector2(-0.16, 0.0)
		enemy_card.add_theme_stylebox_override("panel", e_sb)
	arena.add_child(enemy_card)

	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 3)
	enemy_card.add_child(ev)

	var e_top := HBoxContainer.new()
	e_top.add_theme_constant_override("separation", 4)
	ev.add_child(e_top)

	enemy_caught_icon = TextureRect.new()
	enemy_caught_icon.custom_minimum_size = Vector2(18, 18)
	enemy_caught_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	enemy_caught_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	enemy_caught_icon.visible = false
	if ResourceLoader.exists("res://assets/ui/psdk/ball_caught.png"):
		enemy_caught_icon.texture = load("res://assets/ui/psdk/ball_caught.png")
	e_top.add_child(enemy_caught_icon)

	enemy_name_lbl = _ds_label("Pidgey  Nv.3", 18, Color(0.98, 0.99, 1.0))
	enemy_name_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.14))
	enemy_name_lbl.add_theme_constant_override("outline_size", 3)
	enemy_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_top.add_child(enemy_name_lbl)

	enemy_gender_lbl = _ds_label("", 18, Color(0.45, 0.78, 1.0))
	enemy_gender_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.14))
	enemy_gender_lbl.add_theme_constant_override("outline_size", 3)
	e_top.add_child(enemy_gender_lbl)

	enemy_status_pill = PanelContainer.new()
	enemy_status_pill.visible = false
	enemy_status_lbl = _ds_label("", 12, Color(1, 1, 1))
	enemy_status_pill.add_child(enemy_status_lbl)
	e_top.add_child(enemy_status_pill)

	enemy_hp_bar = ProgressBar.new()
	enemy_hp_bar.custom_minimum_size = Vector2(0, 9)
	enemy_hp_bar.show_percentage = false
	enemy_hp_bar.add_theme_stylebox_override("background", _make_pill(Color(0.24, 0.26, 0.30), Color(0.24, 0.26, 0.30), 2, 0, 0, 0))
	ev.add_child(enemy_hp_bar)

	# --------------------------------------------------------------
	# Official PSDK Player Battle Bar (graphics/interface/battle/battlebar_actor.png)
	# --------------------------------------------------------------
	player_card = PanelContainer.new()
	player_card.anchor_left = 0.54
	player_card.anchor_top = 0.50
	player_card.anchor_right = 0.98
	player_card.anchor_bottom = 0.72
	if ResourceLoader.exists("res://assets/ui/psdk/battlebar_actor.png"):
		player_card.add_theme_stylebox_override("panel", _tex_box("res://assets/ui/psdk/battlebar_actor.png", 24, 18, 8, 8))
	else:
		var p_sb := _make_pill(Color(0.98, 0.99, 1.0, 0.96), Color(0.14, 0.16, 0.22, 0.9), 4, 2, 12, 4)
		p_sb.skew = Vector2(-0.14, 0.0)
		player_card.add_theme_stylebox_override("panel", p_sb)
	arena.add_child(player_card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	player_card.add_child(pv)

	var p_top := HBoxContainer.new()
	p_top.add_theme_constant_override("separation", 4)
	pv.add_child(p_top)
	player_name_lbl = _ds_label("Bulbasaur  Nv.5", 18, Color(0.98, 0.99, 1.0))
	player_name_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.14))
	player_name_lbl.add_theme_constant_override("outline_size", 3)
	player_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_top.add_child(player_name_lbl)

	player_gender_lbl = _ds_label("", 18, Color(0.45, 0.78, 1.0))
	player_gender_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.14))
	player_gender_lbl.add_theme_constant_override("outline_size", 3)
	p_top.add_child(player_gender_lbl)

	cry_player = AudioStreamPlayer.new()
	cry_player.volume_db = -4.0
	add_child(cry_player)

	player_status_pill = PanelContainer.new()
	player_status_pill.visible = false
	player_status_lbl = _ds_label("", 12, Color(1, 1, 1))
	player_status_pill.add_child(player_status_lbl)
	p_top.add_child(player_status_pill)

	player_hp_bar = ProgressBar.new()
	player_hp_bar.custom_minimum_size = Vector2(0, 9)
	player_hp_bar.show_percentage = false
	player_hp_bar.add_theme_stylebox_override("background", _make_pill(Color(0.24, 0.26, 0.30), Color(0.24, 0.26, 0.30), 2, 0, 0, 0))
	pv.add_child(player_hp_bar)

	var p_bot := HBoxContainer.new()
	p_bot.add_theme_constant_override("separation", 8)
	pv.add_child(p_bot)

	player_hp_lbl = _ds_label("20/20", 16, Color(0.98, 0.99, 1.0))
	player_hp_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.14))
	player_hp_lbl.add_theme_constant_override("outline_size", 3)
	p_bot.add_child(player_hp_lbl)

	party_balls_row = HBoxContainer.new()
	party_balls_row.add_theme_constant_override("separation", 3)
	p_bot.add_child(party_balls_row)

	player_exp_bar = ProgressBar.new()
	player_exp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_exp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	player_exp_bar.custom_minimum_size = Vector2(0, 5)
	player_exp_bar.max_value = 100.0
	player_exp_bar.show_percentage = false
	player_exp_bar.add_theme_stylebox_override("background", _make_pill(Color(0.35, 0.38, 0.42), Color(0.35, 0.38, 0.42), 2, 0, 0, 0))
	var exp_fill := StyleBoxFlat.new()
	exp_fill.bg_color = Color(0.22, 0.78, 0.98)
	exp_fill.set_corner_radius_all(2)
	player_exp_bar.add_theme_stylebox_override("fill", exp_fill)
	p_bot.add_child(player_exp_bar)

	# --------------------------------------------------------------
	# Sword & Shield Vertical Pill Command Stack (BOTTOM-LEFT/RIGHT clean)
	# --------------------------------------------------------------
	menu_box = VBoxContainer.new()
	menu_box.anchor_left = 0.56
	menu_box.anchor_top = 0.73
	menu_box.anchor_right = 0.98
	menu_box.anchor_bottom = 0.99
	menu_box.alignment = BoxContainer.ALIGNMENT_END
	menu_box.add_theme_constant_override("separation", 3)
	arena.add_child(menu_box)

	# --------------------------------------------------------------
	# Official PSDK Battle Message Box (graphics/interface/battle/message_box.png)
	# --------------------------------------------------------------
	msg_panel = PanelContainer.new()
	msg_panel.anchor_left = 0.02
	msg_panel.anchor_top = 0.75
	msg_panel.anchor_right = 0.98
	msg_panel.anchor_bottom = 0.98
	msg_panel.visible = false
	msg_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://assets/ui/psdk/battle_msg_box.png"):
		msg_panel.add_theme_stylebox_override("panel", _tex_box("res://assets/ui/psdk/battle_msg_box.png", 26, 26, 14, 10))
	else:
		msg_panel.add_theme_stylebox_override("panel", _make_pill(Color(0.08, 0.10, 0.15, 0.92), Color(0.92, 0.94, 0.98, 0.9), 8, 2, 16, 8))
	msg_panel.gui_input.connect(func(ev_in: InputEvent):
		if (ev_in is InputEventMouseButton and ev_in.pressed) or (ev_in is InputEventScreenTouch and ev_in.pressed):
			_advance_message()
	)
	arena.add_child(msg_panel)

	var mv := VBoxContainer.new()
	msg_panel.add_child(mv)
	msg_label = _ds_label("", 20, Color(0.98, 0.99, 1.0), true)
	msg_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mv.add_child(msg_label)

	msg_hint = _ds_label(">> A / Z / Espaco / Toque", 13, Color(0.45, 0.85, 1.0))
	msg_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mv.add_child(msg_hint)

	# --------------------------------------------------------------
	# Sword & Shield Cyan Party Switch Overlay (matches HUD_SS_3.jpg)
	# --------------------------------------------------------------
	party_overlay = Control.new()
	party_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	party_overlay.visible = false
	add_child(party_overlay)

	var pbg := ColorRect.new()
	pbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pbg.color = Color(0.08, 0.62, 0.88, 0.96)
	party_overlay.add_child(pbg)

	var phead := PanelContainer.new()
	phead.anchor_left = 0.0
	phead.anchor_top = 0.0
	phead.anchor_right = 1.0
	phead.anchor_bottom = 0.12
	phead.add_theme_stylebox_override("panel", _make_pill(Color(0.06, 0.24, 0.42, 0.98), Color(0.4, 0.85, 1.0), 0, 2, 14, 4))
	party_overlay.add_child(phead)
	phead.add_child(_ds_label("POKEMON — Escolha para trocar ou ver Sumario", 16, Color(1, 1, 1)))

	party_list_box = VBoxContainer.new()
	party_list_box.anchor_left = 0.18
	party_list_box.anchor_top = 0.15
	party_list_box.anchor_right = 0.82
	party_list_box.anchor_bottom = 0.94
	party_list_box.add_theme_constant_override("separation", 6)
	party_overlay.add_child(party_list_box)


# ------------------------------------------------------------------
# Full Keyboard & Gamepad Navigation in Battle
# ------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if not visible or animating:
		return

	if waiting_for_msg:
		if event.is_action_pressed("interact") or event.is_action_pressed("cancel"):
			_advance_message()
			get_viewport().set_input_as_handled()
		return

	if menu_items.is_empty():
		return

	if event.is_action_pressed("move_up"):
		cursor_idx = (cursor_idx - 1 + menu_items.size()) % menu_items.size()
		_apply_cursor_styles()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down"):
		cursor_idx = (cursor_idx + 1) % menu_items.size()
		_apply_cursor_styles()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		var item: Dictionary = menu_items[cursor_idx]
		if not bool(item.get("disabled", false)):
			item["callback"].call()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cancel"):
		if current_submenu != "main" and current_submenu != "none":
			if current_submenu == "party" and player_mon.is_fainted():
				return
			party_overlay.visible = false
			_show_menu("main")
			get_viewport().set_input_as_handled()


func _apply_cursor_styles() -> void:
	for i in range(menu_items.size()):
		var it: Dictionary = menu_items[i]
		var fn: Callable = it["style_fn"]
		fn.call(i == cursor_idx)


func _process(delta: float) -> void:
	if not visible or animating:
		return
	idle_bob_t += delta * 4.2
	if enemy_sprite.visible and enemy_mon != null and not enemy_mon.is_fainted():
		var es := 1.0 + sin(idle_bob_t) * 0.025
		enemy_sprite.scale = Vector2(2.0 - es, es)
	if player_sprite.visible and player_mon != null and not player_mon.is_fainted():
		var ps := 1.0 + sin(idle_bob_t + 1.4) * 0.025
		player_sprite.scale = Vector2(2.0 - ps, ps)


func _set_red_frame(frame_idx: int) -> void:
	var sheet: Texture2D = load("res://assets/battle/red_back.png")
	if sheet == null:
		return
	var at := AtlasTexture.new()
	at.atlas = sheet
	at.region = Rect2(0, frame_idx * 80, 80, 80)
	red_back_sprite.texture = at


func _play_entrance_hop(rect: TextureRect) -> void:
	var tw := create_tween()
	tw.tween_property(rect, "scale", Vector2(1.12, 0.88), 0.08)
	tw.tween_property(rect, "scale", Vector2(0.92, 1.12), 0.09)
	tw.tween_property(rect, "scale", Vector2.ONE, 0.08)


func _play_red_send_out() -> void:
	animating = true
	msg_panel.visible = true
	msg_label.text = "Vai, %s!" % player_mon.nickname

	# Switch Red to throwing arm frame (Frame 1) and slide him off-screen FAST!
	_set_red_frame(1)
	var red_orig_l := red_back_sprite.anchor_left
	var red_orig_r := red_back_sprite.anchor_right
	var rtw := create_tween().set_parallel(true)
	rtw.tween_property(red_back_sprite, "anchor_left", -0.42, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	rtw.tween_property(red_back_sprite, "anchor_right", -0.02, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Fast crisp Poké Ball throw arc!
	ball_sprite.texture = _get_ball_texture("poke_ball", 3)
	ball_sprite.visible = true
	ball_sprite.modulate = Color(1, 1, 1, 1)
	ball_sprite.rotation = 0.0
	var start_p := _sprite_center(red_back_sprite) - Vector2(12, 34)
	var land_p := _sprite_center(player_sprite) - Vector2(34, 16)
	var arc_mid := (start_p + land_p) * 0.5 + Vector2(0, -64)
	ball_sprite.position = start_p

	var btw := create_tween()
	btw.tween_property(ball_sprite, "position", arc_mid, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	btw.parallel().tween_property(ball_sprite, "rotation", PI, 0.11)
	btw.tween_property(ball_sprite, "position", land_p, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	btw.parallel().tween_property(ball_sprite, "rotation", TAU, 0.11)
	await btw.finished

	# Open Poké Ball flash frames (4 -> 5 -> 6 -> 7 -> 8)
	for f_idx in [4, 5, 6, 7, 8]:
		ball_sprite.texture = _get_ball_texture("poke_ball", f_idx)
		await get_tree().create_timer(0.032).timeout
	ball_sprite.visible = false
	red_back_sprite.visible = false
	red_back_sprite.anchor_left = red_orig_l
	red_back_sprite.anchor_right = red_orig_r

	# Reveal player Pokémon emerging from bright flash + cry + hop!
	_spawn_burst_particles(_sprite_center(player_sprite), Color(1.0, 0.96, 0.78), 12, 56.0)
	player_sprite.visible = true
	player_card.visible = true
	player_sprite.scale = Vector2(0.15, 0.15)
	player_sprite.modulate = Color(2.5, 2.5, 2.5, 1.0)
	var pop := create_tween().set_parallel(true)
	pop.tween_property(player_sprite, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(player_sprite, "modulate", Color(1, 1, 1, 1), 0.18)
	await pop.finished

	var p_cry := BattleDB.get_cry_stream(player_mon.dex_id)
	if p_cry != null and cry_player != null:
		cry_player.stream = p_cry
		cry_player.play()
	_play_entrance_hop(player_sprite)
	await get_tree().create_timer(0.18).timeout
	animating = false


func start_wild_battle(p_party: Array, p_bag: Dictionary, wild_mon: PokemonInstance, p_exp_share: bool = false, p_dex_caught: Dictionary = {}) -> void:
	party = p_party
	bag = p_bag
	exp_share_on = p_exp_share
	pokedex_caught_ref = p_dex_caught
	pending_evos.clear()
	enemy_mon = wild_mon
	is_wild = true
	enemy_mon.reset_battle_state()
	pokedex_updated.emit(enemy_mon.dex_id, false)

	player_mon = _first_healthy_party_mon()
	if player_mon == null:
		battle_finished.emit("blackout")
		return
	player_mon.reset_battle_state()

	visible = true
	party_overlay.visible = false
	enemy_sprite.visible = true
	enemy_sprite.scale = Vector2.ONE
	enemy_sprite.modulate = Color(1, 1, 1, 1)
	player_sprite.visible = false
	player_card.visible = false
	red_back_sprite.visible = true
	red_back_sprite.anchor_left = 0.04
	red_back_sprite.anchor_right = 0.40
	_set_red_frame(0)
	ball_sprite.visible = false
	anim_fx_sprite.visible = false
	_refresh_hud(false)

	var cry := BattleDB.get_cry_stream(enemy_mon.dex_id)
	if cry != null and cry_player != null:
		cry_player.stream = cry
		cry_player.play()
	_play_entrance_hop(enemy_sprite)

	if enemy_mon.shiny:
		_play_shiny_sparkles(enemy_sprite)

	var intro_msg := ("Uau! Um %s SHINY (Nv.%d) selvagem apareceu!" if enemy_mon.shiny else "Um %s selvagem (Nv.%d) apareceu!") % [enemy_mon.nickname, enemy_mon.level]
	_queue_messages([intro_msg], func():
		await _play_red_send_out()
		var enter_logs: Array[String] = []
		enter_logs.append_array(engine.on_enter_battle(player_mon, enemy_mon))
		enter_logs.append_array(engine.on_enter_battle(enemy_mon, player_mon))
		if enter_logs.is_empty():
			_show_menu("main")
		else:
			_queue_messages(enter_logs, func(): _show_menu("main"))
	)


func _first_healthy_party_mon() -> PokemonInstance:
	for m in party:
		if not m.is_fainted():
			return m
	return null


func _refresh_hud(animate_bars: bool = true) -> void:
	enemy_sprite.texture = load(enemy_mon.get_sprite_path(false))
	player_sprite.texture = load(player_mon.get_sprite_path(true))

	var e_shiny := " ★" if enemy_mon.shiny else ""
	enemy_name_lbl.text = "%s%s   Nv.%d" % [enemy_mon.nickname, e_shiny, enemy_mon.level]
	if enemy_caught_icon != null:
		enemy_caught_icon.visible = pokedex_caught_ref.has(enemy_mon.dex_id)
	enemy_gender_lbl.text = enemy_mon.get_gender_symbol()
	enemy_gender_lbl.visible = (enemy_gender_lbl.text != "")
	enemy_gender_lbl.add_theme_color_override("font_color", enemy_mon.get_gender_color())
	_update_status_pill(enemy_status_pill, enemy_status_lbl, enemy_mon.get_display_status())
	_update_hp_bar(enemy_hp_bar, enemy_mon.hp, enemy_mon.max_hp, animate_bars)

	var p_shiny := " ★" if player_mon.shiny else ""
	player_name_lbl.text = "%s%s   Nv.%d" % [player_mon.nickname, p_shiny, player_mon.level]
	player_gender_lbl.text = player_mon.get_gender_symbol()
	player_gender_lbl.visible = (player_gender_lbl.text != "")
	player_gender_lbl.add_theme_color_override("font_color", player_mon.get_gender_color())
	_update_status_pill(player_status_pill, player_status_lbl, player_mon.get_display_status())
	_update_hp_bar(player_hp_bar, player_mon.hp, player_mon.max_hp, animate_bars)
	player_hp_lbl.text = "%d/%d" % [player_mon.hp, player_mon.max_hp]

	if party_balls_row != null:
		for c in party_balls_row.get_children():
			c.queue_free()
		for i in range(6):
			var bi := TextureRect.new()
			bi.custom_minimum_size = Vector2(14, 14)
			bi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var bpath := "res://assets/ui/psdk/ball_null.png"
			if i < party.size():
				var pm: PokemonInstance = party[i]
				if pm.is_fainted():
					bpath = "res://assets/ui/psdk/ball_dead.png"
				elif pm.status != "":
					bpath = "res://assets/ui/psdk/ball_sick.png"
				else:
					bpath = "res://assets/ui/psdk/ball_normal.png"
			if ResourceLoader.exists(bpath):
				bi.texture = load(bpath)
			party_balls_row.add_child(bi)

	var target_exp := player_mon.get_exp_progress() * 100.0
	if animate_bars:
		var tw := create_tween()
		tw.tween_property(player_exp_bar, "value", target_exp, 0.35)
	else:
		player_exp_bar.value = target_exp


func _update_hp_bar(bar: ProgressBar, cur: int, mx: int, animate: bool) -> void:
	bar.max_value = maxf(1.0, float(mx))
	var target := clampf(float(cur), 0.0, bar.max_value)
	var ratio := float(cur) / maxf(1.0, float(mx))
	var col := Color(0.16, 0.88, 0.28) if ratio > 0.5 else (Color(0.96, 0.78, 0.14) if ratio > 0.2 else Color(0.92, 0.22, 0.22))
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("fill", fill)
	if animate:
		var tw := create_tween()
		tw.tween_property(bar, "value", target, 0.32)
	else:
		bar.value = target


func _update_status_pill(pill: PanelContainer, lbl: Label, code: String) -> void:
	if code == "":
		pill.visible = false
		return
	pill.visible = true
	lbl.text = code
	var col := Color(0.4, 0.4, 0.5)
	match code:
		"BRN": col = Color(0.88, 0.32, 0.14)
		"PAR": col = Color(0.86, 0.66, 0.08)
		"PSN", "TOX": col = Color(0.62, 0.22, 0.78)
		"SLP": col = Color(0.45, 0.52, 0.62)
		"FRZ": col = Color(0.18, 0.65, 0.88)
	pill.add_theme_stylebox_override("panel", _make_pill(col, Color(1, 1, 1, 0.85), 4, 1, 5, 1))


# ------------------------------------------------------------------
# Real Spritesheet Attack Animations + Pokeball + Heal + Shiny FX
# ------------------------------------------------------------------
func _sprite_center(rect: TextureRect) -> Vector2:
	return rect.position + rect.size * 0.5


func _resolve_move_anim(m_sym: String, m_type: String, m_cat: String, m_method: String, m_target: String) -> Dictionary:
	# style: "contact" | "slash" | "bite" | "projectile" | "beam" | "strike" | "quake" | "self_buff" | "debuff" | "status"
	var on_user := (m_target == "user" or m_target == "user_or_adjacent_ally")
	var tint := Color(1, 1, 1, 1)

	if m_cat == "status":
		if m_sym == "thunder_wave" or m_sym == "stun_spore" or m_sym == "glare":
			return {"style": "status", "key": "paralysis", "proj": "", "tint": Color(1, 1, 1), "on_user": false, "count": 1}
		if on_user:
			return {"style": "self_buff", "key": "stat_up", "proj": "", "tint": Color(1, 1, 1), "on_user": true, "count": 1}
		if m_method == "s_stat" or m_sym in ["growl", "leer", "tail_whip", "string_shot", "sand_attack", "screech", "smokescreen"]:
			return {"style": "debuff", "key": "stat_down", "proj": "", "tint": Color(1, 1, 1), "on_user": false, "count": 1}
		return {"style": "status", "key": "status_fx", "proj": "", "tint": BattleDB.get_type_color(m_type).lightened(0.25), "on_user": false, "count": 1}

	# 1. Bite / Fang moves -> chomping fangs on target
	if "bite" in m_sym or "crunch" in m_sym or "fang" in m_sym:
		var bt := Color(1, 1, 1)
		if "fire" in m_sym: bt = Color(1.0, 0.55, 0.30)
		elif "ice" in m_sym: bt = Color(0.65, 0.92, 1.0)
		elif "thunder" in m_sym: bt = Color(1.0, 0.95, 0.40)
		return {"style": "bite", "key": "bite", "proj": "", "tint": bt, "on_user": false, "count": 1}

	# 2. Slash / Claw / Cut / Scratch moves -> diagonal blade slash
	if "scratch" in m_sym or "slash" in m_sym or "claw" in m_sym or "cut" in m_sym or "fury" in m_sym or "aerial_ace" in m_sym or "x_scissor" in m_sym:
		tint = Color(1, 1, 1) if m_type == "normal" else BattleDB.get_type_color(m_type).lightened(0.30)
		return {"style": "slash", "key": "slash", "proj": "", "tint": tint, "on_user": false, "count": 1}

	# 3. Contact lunge moves -> fast dash + clean golden impact starburst
	if m_sym in ["tackle", "pound", "quick_attack", "take_down", "headbutt", "body_slam", "peck", "drill_peck", "double_edge", "mega_punch", "karate_chop", "slam", "wrap", "bind", "horn_attack", "extreme_speed", "mach_punch", "brick_break", "close_combat"]:
		var hit_k := "impact_hit" if m_type == "fighting" else "tackle_hit"
		tint = Color(1, 1, 1) if m_type == "normal" else BattleDB.get_type_color(m_type).lightened(0.25)
		return {"style": "contact", "key": hit_k, "proj": "", "tint": tint, "on_user": false, "count": 1}

	# 4. Fire projectile / blast / pillar moves
	if m_type == "fire":
		if "spin" in m_sym or "blast" in m_sym or "overheat" in m_sym:
			return {"style": "projectile", "key": "fire_pillar", "proj": "fireball", "tint": Color(1, 1, 1), "on_user": false, "count": 2}
		return {"style": "projectile", "key": "fire_burst", "proj": "fireball", "tint": Color(1, 1, 1), "on_user": false, "count": 3 if "thrower" in m_sym else 2}

	# 5. Water jet / bubble / surf moves
	if m_type == "water":
		if "surf" in m_sym or "waterfall" in m_sym or "whirlpool" in m_sym:
			return {"style": "strike", "key": "water_ripple", "proj": "", "tint": Color(1, 1, 1), "on_user": false, "count": 1}
		return {"style": "projectile", "key": "water_ripple", "proj": "water_drop", "tint": Color(1, 1, 1), "on_user": false, "count": 3 if "pump" in m_sym or "gun" in m_sym else 2}

	# 6. Grass vine / leaf / seed moves
	if m_type == "grass":
		if "vine" in m_sym or "whip" in m_sym:
			return {"style": "projectile", "key": "grass_leaf", "proj": "grass_leaf", "tint": Color(0.85, 1.0, 0.85), "on_user": false, "count": 2}
		return {"style": "projectile", "key": "grass_leaf", "proj": "grass_leaf", "tint": Color(1, 1, 1), "on_user": false, "count": 3}

	# 7. Electric vertical lightning strikes
	if m_type == "electric":
		var ek := "thunder_strike" if ("thunder" in m_sym and m_sym != "thunder_shock") else "thunder_bolt"
		return {"style": "strike", "key": ek, "proj": "", "tint": Color(1, 1, 1), "on_user": false, "count": 1}

	# 8. Ice beams & blizzards
	if m_type == "ice":
		if "blizzard" in m_sym or "avalanche" in m_sym:
			return {"style": "strike", "key": "ice_burst", "proj": "", "tint": Color(1, 1, 1), "on_user": false, "count": 1}
		return {"style": "projectile", "key": "ice_burst", "proj": "ice_burst", "tint": Color(1, 1, 1), "on_user": false, "count": 2}

	# 9. Ground / Rock (Earthquake shakes the arena!)
	if m_type == "ground" or m_type == "rock":
		if "quake" in m_sym or "magnitude" in m_sym or "fissure" in m_sym:
			return {"style": "quake", "key": "earth_rock", "proj": "", "tint": Color(1, 1, 1), "on_user": false, "count": 1}
		return {"style": "projectile", "key": "earth_rock", "proj": "earth_rock", "tint": Color(1, 1, 1), "on_user": false, "count": 2}

	# 10. Flying wind / gust / wing attacks
	if m_type == "flying":
		return {"style": "strike", "key": "wind_gust", "proj": "", "tint": Color(1, 1, 1), "on_user": false, "count": 1}

	# 11. Psychic / Fairy / Beam moves
	if m_type == "psychic" or m_type == "fairy" or "beam" in m_sym or "ray" in m_sym:
		return {"style": "projectile", "key": "psychic_light", "proj": "psychic_light", "tint": BattleDB.get_type_color(m_type).lightened(0.25), "on_user": false, "count": 2}

	# 12. Dark / Ghost / Poison
	if m_type == "dark" or m_type == "ghost":
		return {"style": "projectile", "key": "dark_burst", "proj": "dark_burst", "tint": Color(0.85, 0.70, 1.0) if m_type == "ghost" else Color(1, 1, 1), "on_user": false, "count": 2}
	if m_type == "poison":
		return {"style": "projectile", "key": "status_fx", "proj": "water_drop", "tint": Color(0.78, 0.32, 0.96), "on_user": false, "count": 2}

	# 13. Explosion / Self-Destruct
	if "explosion" in m_sym or "self_destruct" in m_sym:
		return {"style": "quake", "key": "explosion", "proj": "", "tint": Color(1, 1, 1), "on_user": false, "count": 1}

	# Default physical vs special
	if m_cat == "special":
		return {"style": "projectile", "key": "psychic_light", "proj": "psychic_light", "tint": BattleDB.get_type_color(m_type).lightened(0.25), "on_user": false, "count": 2}
	return {"style": "contact", "key": "tackle_hit", "proj": "", "tint": Color(1, 1, 1), "on_user": false, "count": 1}


func _play_spritesheet_fx(key: String, center: Vector2, tint: Color = Color(1, 1, 1, 1), frame_time: float = 0.068) -> void:
	if not anim_manifest.has(key):
		return
	var info: Dictionary = anim_manifest[key]
	var n_frames := int(info["frames"])
	var fsize := int(info["size"])
	if not anim_tex_cache.has(key):
		anim_tex_cache[key] = load("res://assets/battle/anims/%s.png" % key)
	var sheet: Texture2D = anim_tex_cache[key]
	if sheet == null:
		return

	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	anim_fx_sprite.texture = atlas
	anim_fx_sprite.modulate = tint
	anim_fx_sprite.position = center - anim_fx_sprite.size * 0.5
	anim_fx_sprite.visible = true

	for i in range(n_frames):
		atlas.region = Rect2(i * fsize, 0, fsize, fsize)
		await get_tree().create_timer(frame_time).timeout

	anim_fx_sprite.visible = false


func _play_projectile_fx(key: String, start_pos: Vector2, end_pos: Vector2, tint: Color, count: int = 2) -> void:
	if not anim_manifest.has(key):
		return
	var info: Dictionary = anim_manifest[key]
	var fsize := int(info["size"])
	if not anim_tex_cache.has(key):
		anim_tex_cache[key] = load("res://assets/battle/anims/%s.png" % key)
	var sheet: Texture2D = anim_tex_cache[key]
	if sheet == null:
		return

	for shot in range(count):
		var sp := TextureRect.new()
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2((shot % int(info["frames"])) * fsize, 0, fsize, fsize)
		sp.texture = at
		sp.size = Vector2(96, 96)
		sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sp.modulate = tint
		sp.position = start_pos - sp.size * 0.5
		fx_layer.add_child(sp)
		var tw := create_tween()
		tw.tween_property(sp, "position", end_pos - sp.size * 0.5, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(sp.queue_free)
		if shot < count - 1:
			await get_tree().create_timer(0.09).timeout
		else:
			await tw.finished


func _spawn_burst_particles(center: Vector2, color: Color, count: int = 10, spread: float = 46.0) -> void:
	for i in range(count):
		var p := ColorRect.new()
		p.size = Vector2(7, 7)
		p.color = color
		p.position = center - Vector2(3.5, 3.5)
		fx_layer.add_child(p)
		var angle := (TAU / float(count)) * float(i) + randf_range(-0.25, 0.25)
		var dest := center + Vector2(cos(angle), sin(angle)) * randf_range(spread * 0.5, spread) - Vector2(3.5, 3.5)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(p, "position", dest, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 0.0, 0.30)
		tw.chain().tween_callback(p.queue_free)


func _play_shiny_sparkles(target_rect: TextureRect) -> void:
	if anim_manifest.has("shiny"):
		_play_spritesheet_fx("shiny", _sprite_center(target_rect), Color(1.0, 0.96, 0.72), 0.06)
	else:
		_spawn_burst_particles(_sprite_center(target_rect), Color(1.0, 0.92, 0.3), 14, 64.0)


func _play_attack_anim(is_player_attacking: bool, m_sym: String, mdata: Dictionary) -> void:
	animating = true
	var atk_rect := player_sprite if is_player_attacking else enemy_sprite
	var def_rect := enemy_sprite if is_player_attacking else player_sprite
	var fx := _resolve_move_anim(m_sym, str(mdata["type"]), str(mdata["category"]), str(mdata.get("method", "")), str(mdata.get("target", "")))
	var style: String = str(fx["style"])
	var atk_center := _sprite_center(atk_rect)
	var def_center := _sprite_center(def_rect)

	var atk_bg: TextureRect = arena.get_node_or_null("AtkBgOverlay")
	var m_type_str := str(mdata.get("type", "normal"))
	if atk_bg != null and m_type_str != "normal" and int(mdata.get("power", 0)) >= 40:
		var tc := BattleDB.get_type_color(m_type_str)
		atk_bg.modulate = Color(tc.r, tc.g, tc.b, 0.0)
		var bg_in := create_tween()
		bg_in.tween_property(atk_bg, "modulate:a", 0.48, 0.12)

	# 1. Attacker choreography depending on move style!
	var orig_pos := atk_rect.position
	if style == "contact" or style == "slash" or style == "bite":
		var lunge := Vector2(36, -16) if is_player_attacking else Vector2(-36, 16)
		var tw := create_tween()
		tw.tween_property(atk_rect, "position", orig_pos + lunge, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(atk_rect, "position", orig_pos, 0.12)
		await tw.finished
	elif style == "projectile":
		# Slight recoil hop + launch real projectile stream from attacker -> defender!
		var hop := create_tween()
		hop.tween_property(atk_rect, "position", orig_pos + (Vector2(10, -6) if is_player_attacking else Vector2(-10, 6)), 0.08)
		hop.tween_property(atk_rect, "position", orig_pos, 0.08)
		await _play_projectile_fx(str(fx["proj"]), atk_center, def_center, fx["tint"], int(fx["count"]))
	elif style == "quake":
		# Screen shake for Earthquake / Explosion!
		var a_orig := arena.position
		var qtw := create_tween()
		for _s in range(4):
			qtw.tween_property(arena, "position", a_orig + Vector2(8, -5), 0.04)
			qtw.tween_property(arena, "position", a_orig + Vector2(-8, 5), 0.04)
		qtw.tween_property(arena, "position", a_orig, 0.04)

	# 2. Clean, unmixed impact / status spritesheet on target (or user for self-buffs)!
	var target_rect := atk_rect if bool(fx["on_user"]) else def_rect
	await _play_spritesheet_fx(str(fx["key"]), _sprite_center(target_rect), fx["tint"], 0.072)

	if atk_bg != null and atk_bg.modulate.a > 0.01:
		var bg_out := create_tween()
		bg_out.tween_property(atk_bg, "modulate:a", 0.0, 0.16)

	# 3. Defender hit flash & shake
	if not bool(fx["on_user"]) and style != "debuff" and style != "status":
		var def_orig := def_rect.position
		var hit_tw := create_tween()
		hit_tw.tween_property(def_rect, "modulate", Color(1.6, 0.65, 0.65, 1.0), 0.06)
		hit_tw.tween_property(def_rect, "position", def_orig + Vector2(8, 0), 0.04)
		hit_tw.tween_property(def_rect, "position", def_orig - Vector2(8, 0), 0.04)
		hit_tw.tween_property(def_rect, "position", def_orig, 0.04)
		hit_tw.tween_property(def_rect, "modulate", Color(1, 1, 1, 1), 0.07)
		await hit_tw.finished

	_refresh_hud(true)
	animating = false


func _play_heal_anim() -> void:
	animating = true
	await _play_spritesheet_fx("heal", _sprite_center(player_sprite), Color(0.85, 1.0, 0.9))
	_refresh_hud(true)
	animating = false


func _get_ball_texture(ball_sym: String, frame_idx: int = 3) -> Texture2D:
	# Frame 3 = closed front-facing Poké Ball; Frame 4 = half-open; Frame 5 = open; Frames 6..9 = open flash!
	var it: Dictionary = BattleDB.items.get(ball_sym, {})
	var spr := str(it.get("sprite", ""))
	var fname := (spr if spr.ends_with(".png") else spr + ".png") if spr != "" else "ball_1.png"
	var path := "res://assets/battle/balls/" + fname
	if not ResourceLoader.exists(path):
		path = "res://assets/battle/balls/ball_1.png"
	var sheet: Texture2D = load(path)
	if sheet == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(0, frame_idx * 64, 64, 64)
	return atlas


func _play_pokeball_anim(ball_sym: String, shakes: int, caught: bool) -> void:
	animating = true
	ball_sprite.texture = _get_ball_texture(ball_sym, 3)
	ball_sprite.visible = true
	ball_sprite.modulate = Color(1, 1, 1, 1)
	ball_sprite.rotation = 0.0

	var start_pos := _sprite_center(player_sprite) - Vector2(34, 34)
	var target_pos := _sprite_center(enemy_sprite) - Vector2(34, 34)
	var mid_pos := (start_pos + target_pos) * 0.5 + Vector2(0, -74)
	ball_sprite.position = start_pos

	# Throw arc with spinning closed Poké Ball
	var tw := create_tween()
	tw.tween_property(ball_sprite, "position", mid_pos, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ball_sprite, "rotation", PI, 0.20)
	tw.tween_property(ball_sprite, "position", target_pos, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ball_sprite, "rotation", TAU, 0.20)
	await tw.finished
	ball_sprite.rotation = 0.0

	# OPEN Poké Ball animation (frames 4 -> 5 -> 6 -> 7 -> 8) sucking in the Pokémon!
	_spawn_burst_particles(_sprite_center(enemy_sprite), Color(1, 0.95, 0.85), 10, 46.0)
	var shrink := create_tween().set_parallel(true)
	shrink.tween_property(enemy_sprite, "scale", Vector2(0.05, 0.05), 0.25)
	shrink.tween_property(enemy_sprite, "modulate", Color(2.5, 1.2, 1.2, 0), 0.25)
	for f_idx in [4, 5, 6, 7, 8, 5, 4]:
		ball_sprite.texture = _get_ball_texture(ball_sym, f_idx)
		await get_tree().create_timer(0.045).timeout

	# CLOSE Poké Ball (Frame 3) and drop to ground
	ball_sprite.texture = _get_ball_texture(ball_sym, 3)
	var rest_pos := target_pos + Vector2(0, 28)
	var drop := create_tween()
	drop.tween_property(ball_sprite, "position", rest_pos, 0.18).set_trans(Tween.TRANS_BOUNCE)
	await drop.finished

	for _i in range(maxi(1, shakes)):
		var sh := create_tween()
		sh.tween_property(ball_sprite, "rotation", -0.38, 0.10)
		sh.tween_property(ball_sprite, "rotation", 0.38, 0.15)
		sh.tween_property(ball_sprite, "rotation", 0.0, 0.10)
		await sh.finished
		await get_tree().create_timer(0.18).timeout

	if caught:
		_spawn_burst_particles(rest_pos + Vector2(34, 34), Color(1.0, 0.88, 0.22), 16, 56.0)
		ball_sprite.modulate = Color(0.75, 0.78, 0.85, 1.0)
		await get_tree().create_timer(0.34).timeout
	else:
		# Open Poké Ball flash on escape!
		for f_idx in [4, 5, 6, 7]:
			ball_sprite.texture = _get_ball_texture(ball_sym, f_idx)
			await get_tree().create_timer(0.04).timeout
		ball_sprite.visible = false
		_spawn_burst_particles(_sprite_center(enemy_sprite), Color(1, 0.5, 0.4), 10, 44.0)
		var pop := create_tween().set_parallel(true)
		pop.tween_property(enemy_sprite, "scale", Vector2.ONE, 0.20)
		pop.tween_property(enemy_sprite, "modulate", Color(1, 1, 1, 1), 0.20)
		await pop.finished

	animating = false


# ------------------------------------------------------------------
# Sword & Shield Menus + Message Queue
# ------------------------------------------------------------------
func _queue_messages(lines: Array[String], callback: Callable) -> void:
	msg_queue = lines.duplicate()
	after_msg_callback = callback
	_clear_menu()
	current_submenu = "none"
	party_overlay.visible = false
	if msg_queue.is_empty():
		waiting_for_msg = false
		msg_panel.visible = false
		_refresh_hud(true)
		if after_msg_callback.is_valid():
			after_msg_callback.call()
		return
	waiting_for_msg = true
	msg_panel.visible = true
	msg_label.text = msg_queue.pop_front()
	_refresh_hud(true)


func _advance_message() -> void:
	if not waiting_for_msg or animating:
		return
	if not msg_queue.is_empty():
		msg_label.text = msg_queue.pop_front()
		_refresh_hud(true)
	else:
		waiting_for_msg = false
		msg_panel.visible = false
		_refresh_hud(true)
		if after_msg_callback.is_valid():
			after_msg_callback.call()


func _clear_menu() -> void:
	menu_items.clear()
	for c in menu_box.get_children():
		c.queue_free()
	for c in party_list_box.get_children():
		c.queue_free()


func _add_swsh_pill(label_text: String, accent_col: Color, on_press: Callable, disabled: bool = false, right_cap: String = "") -> void:
	var idx := menu_items.size()
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.disabled = disabled
	btn.custom_minimum_size = Vector2(0, 22)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if ds_font:
		btn.add_theme_font_override("font", ds_font)
	btn.add_theme_font_size_override("font_size", 13)

	var base_txt := label_text if right_cap == "" else "%s   [%s]" % [label_text, right_cap]
	btn.text = "  " + base_txt

	var style_fn := func(selected: bool):
		if selected:
			btn.text = "> " + base_txt
			btn.add_theme_color_override("font_color", Color(1, 1, 1))
			btn.add_theme_stylebox_override("normal", _make_pill(Color(0.06, 0.08, 0.12, 0.96), accent_col, 12, 2, 10, 2))
			btn.add_theme_stylebox_override("hover", _make_pill(Color(0.10, 0.12, 0.18, 0.98), accent_col, 12, 2, 10, 2))
		else:
			btn.text = "  " + base_txt
			var bg := Color(0.97, 0.98, 1.0, 0.95) if right_cap == "" else accent_col.lightened(0.35)
			btn.add_theme_color_override("font_color", Color(0.10, 0.12, 0.16))
			btn.add_theme_stylebox_override("normal", _make_pill(bg, accent_col, 12, 2, 10, 2))
			btn.add_theme_stylebox_override("hover", _make_pill(bg.lightened(0.05), Color(0.08, 0.10, 0.14), 12, 2, 10, 2))

	btn.mouse_entered.connect(func():
		cursor_idx = idx
		_apply_cursor_styles()
	)
	btn.pressed.connect(func():
		cursor_idx = idx
		_apply_cursor_styles()
		if not disabled:
			on_press.call()
	)
	menu_box.add_child(btn)
	menu_items.append({"btn": btn, "callback": on_press, "disabled": disabled, "style_fn": style_fn})


func _show_menu(kind: String) -> void:
	current_submenu = kind
	_clear_menu()
	cursor_idx = 0
	msg_panel.visible = false
	party_overlay.visible = (kind == "party")
	_refresh_hud(false)

	if kind == "main":
		_add_swsh_pill("Lutar", Color(0.88, 0.16, 0.24), func(): _show_menu("fight"))
		_add_swsh_pill("Pokemon", Color(0.24, 0.74, 0.36), func(): _show_menu("party"))
		_add_swsh_pill("Bag", Color(0.92, 0.56, 0.18), func(): _show_menu("bag"))
		_add_swsh_pill("Fugir", Color(0.56, 0.36, 0.84), func(): _try_run())
	elif kind == "fight":
		for i in range(player_mon.moves.size()):
			var slot: Dictionary = player_mon.moves[i]
			var md: Dictionary = BattleDB.moves[slot["id"]]
			var tcol := BattleDB.get_type_color(str(md["type"]))
			var eff_tag := ""
			if str(md["category"]) != "status":
				var eff := BattleDB.get_type_effectiveness(str(md["type"]), enemy_mon.types)
				if eff >= 2.0: eff_tag = " (Super!)"
				elif eff == 0.0: eff_tag = " (0x)"
				elif eff < 1.0: eff_tag = " (Fraco)"
			var pp_str := "%d/%d" % [int(slot["pp"]), int(slot["max_pp"])]
			var idx := i
			_add_swsh_pill(str(md["name"]) + eff_tag, tcol, func(): _execute_turn_fight(idx), int(slot["pp"]) <= 0, pp_str)
		_add_swsh_pill("Voltar", Color(0.45, 0.52, 0.62), func(): _show_menu("main"))
	elif kind == "bag":
		var battle_syms: Array = [
			"poke_ball", "great_ball", "ultra_ball", "master_ball", "premier_ball", "quick_ball", "dusk_ball", "net_ball", "timer_ball", "luxury_ball",
			"potion", "super_potion", "hyper_potion", "max_potion", "full_restore", "full_heal", "antidote", "paralyze_heal", "burn_heal", "ice_heal", "awakening"
		]
		var shown := 0
		for item_sym in battle_syms:
			var qty := int(bag.get(item_sym, 0))
			if qty <= 0 or shown >= 6:
				continue
			var it: Dictionary = BattleDB.items.get(item_sym, {"name": item_sym})
			var col := Color(0.86, 0.22, 0.28) if str(it.get("category", "")) == "ball" else Color(0.18, 0.68, 0.48)
			var sym_copy: String = str(item_sym)
			_add_swsh_pill(str(it["name"]), col, func(): _use_item(sym_copy), false, "x%d" % qty)
			shown += 1
		_add_swsh_pill("Voltar", Color(0.45, 0.52, 0.62), func(): _show_menu("main"))
	elif kind == "party":
		# Sword & Shield Cyan Party Screen with Pokemon Sprite + White Pill + Green HP Bar (HUD_SS_3.jpg)
		for i in range(party.size()):
			var m: PokemonInstance = party[i]
			var idx := i
			var disabled := (m == player_mon or m.is_fainted())
			var card := PanelContainer.new()
			card.custom_minimum_size = Vector2(0, 42)
			card.mouse_filter = Control.MOUSE_FILTER_STOP
			var hrow := HBoxContainer.new()
			hrow.add_theme_constant_override("separation", 10)
			card.add_child(hrow)

			var icon := TextureRect.new()
			icon.texture = load(m.get_sprite_path(false))
			icon.custom_minimum_size = Vector2(38, 38)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			hrow.add_child(icon)

			var info_v := VBoxContainer.new()
			info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_v.add_theme_constant_override("separation", 2)
			hrow.add_child(info_v)

			var act := " [ATIVO]" if m == player_mon else ""
			var st := (" [" + m.get_display_status() + "]") if m.get_display_status() != "" else ""
			var nm_lbl := _ds_label("%s%s%s   Nv.%d" % [m.nickname, act, st, m.level], 14, Color(0.10, 0.14, 0.20))
			info_v.add_child(nm_lbl)

			var hp_b := ProgressBar.new()
			hp_b.custom_minimum_size = Vector2(0, 8)
			hp_b.show_percentage = false
			hp_b.add_theme_stylebox_override("background", _make_pill(Color(0.24, 0.26, 0.30), Color(0.24, 0.26, 0.30), 2, 0, 0, 0))
			_update_hp_bar(hp_b, m.hp, m.max_hp, false)
			info_v.add_child(hp_b)

			var right_badge := PanelContainer.new()
			right_badge.add_theme_stylebox_override("panel", _make_pill(Color(0.06, 0.42, 0.64), Color(0.06, 0.42, 0.64), 6, 0, 8, 2))
			right_badge.add_child(_ds_label("%d/%d\n%s" % [m.hp, m.max_hp, "/".join(m.types).to_upper()], 11, Color(1, 1, 1)))
			hrow.add_child(right_badge)

			var cb := func():
				if not disabled:
					party_overlay.visible = false
					_switch_to(idx)
			var sfn := func(selected: bool):
				if selected:
					nm_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
					card.add_theme_stylebox_override("panel", _make_pill(Color(0.08, 0.12, 0.18, 0.96), Color(1, 1, 1), 20, 3, 12, 3))
				else:
					nm_lbl.add_theme_color_override("font_color", Color(0.10, 0.14, 0.20))
					card.add_theme_stylebox_override("panel", _make_pill(Color(0.98, 0.99, 1.0, 0.98), Color(0.12, 0.72, 0.92), 20, 2, 12, 3))
			card.mouse_entered.connect(func():
				cursor_idx = idx
				_apply_cursor_styles()
			)
			card.gui_input.connect(func(ev_in: InputEvent):
				if (ev_in is InputEventMouseButton and ev_in.pressed) or (ev_in is InputEventScreenTouch and ev_in.pressed):
					cursor_idx = idx
					_apply_cursor_styles()
					cb.call()
			)
			party_list_box.add_child(card)
			menu_items.append({"btn": card, "callback": cb, "disabled": disabled, "style_fn": sfn})

		# Summary & Back pill buttons on SwSh Party overlay
		var sum_idx := menu_items.size()
		var sum_btn := Button.new()
		sum_btn.focus_mode = Control.FOCUS_NONE
		sum_btn.custom_minimum_size = Vector2(0, 34)
		if ds_font:
			sum_btn.add_theme_font_override("font", ds_font)
		sum_btn.add_theme_font_size_override("font_size", 14)
		var sum_cb := func():
			var cur_i := party.find(player_mon)
			open_summary_requested.emit(maxi(0, cur_i))
		var sum_sfn := func(selected: bool):
			sum_btn.text = ("> " if selected else "  ") + "Ver Sumario (Nature / Habilidade / IVs)"
			sum_btn.add_theme_color_override("font_color", Color(1, 1, 1))
			sum_btn.add_theme_stylebox_override("normal", _make_pill(Color(0.08, 0.12, 0.20) if selected else Color(0.14, 0.38, 0.68), Color(1, 1, 1), 16, 2, 12, 4))
		sum_btn.mouse_entered.connect(func():
			cursor_idx = sum_idx
			_apply_cursor_styles()
		)
		sum_btn.pressed.connect(sum_cb)
		party_list_box.add_child(sum_btn)
		menu_items.append({"btn": sum_btn, "callback": sum_cb, "disabled": false, "style_fn": sum_sfn})

		if not player_mon.is_fainted():
			var back_idx := menu_items.size()
			var back_btn := Button.new()
			back_btn.focus_mode = Control.FOCUS_NONE
			back_btn.custom_minimum_size = Vector2(0, 34)
			if ds_font:
				back_btn.add_theme_font_override("font", ds_font)
			back_btn.add_theme_font_size_override("font_size", 14)
			var back_cb := func():
				party_overlay.visible = false
				_show_menu("main")
			var back_sfn := func(selected: bool):
				back_btn.text = ("> " if selected else "  ") + "Voltar"
				back_btn.add_theme_color_override("font_color", Color(1, 1, 1))
				back_btn.add_theme_stylebox_override("normal", _make_pill(Color(0.08, 0.12, 0.18) if selected else Color(0.28, 0.34, 0.42), Color(1, 1, 1), 16, 2, 12, 4))
			back_btn.mouse_entered.connect(func():
				cursor_idx = back_idx
				_apply_cursor_styles()
			)
			back_btn.pressed.connect(back_cb)
			party_list_box.add_child(back_btn)
			menu_items.append({"btn": back_btn, "callback": back_cb, "disabled": false, "style_fn": back_sfn})

	_apply_cursor_styles()


func _pick_enemy_move() -> Dictionary:
	var usable: Array = []
	for s in enemy_mon.moves:
		if int(s["pp"]) > 0:
			usable.append(s)
	if usable.is_empty():
		return {"id": "tackle", "pp": 1, "max_pp": 1}
	return usable[engine.rng.randi() % usable.size()]


func _show_timed_msg(txt: String, secs: float = 0.72) -> void:
	msg_panel.visible = true
	msg_label.text = txt
	await get_tree().create_timer(secs).timeout


func _perform_single_attack(is_player_atk: bool, attacker: PokemonInstance, defender: PokemonInstance, slot: Dictionary, m_sym: String, m_md: Dictionary) -> void:
	if attacker.is_fainted():
		return
	var hp_before_def: int = defender.hp
	var all_logs: Array[String] = engine.execute_move(attacker, defender, slot)
	var res: Dictionary = engine.last_move_result
	var hp_after_def: int = int(res.get("target_hp_after", defender.hp))
	var did_attack: bool = bool(res.get("did_attack", false))
	var used_text: String = str(res.get("used_text", ""))
	var pre_logs: Array = res.get("pre_logs", [])

	# Hold defender's visual HP at pre-hit value until the attack animation lands!
	defender.hp = hp_before_def

	# Show any pre-attack status messages (woke up, paralyzed, asleep, flinched, confused)
	for pl in pre_logs:
		await _show_timed_msg(str(pl), 0.70)

	if not did_attack:
		defender.hp = hp_after_def
		_refresh_hud(true)
		return

	# 1. Show "<Pokemon> usou <Golpe>!" IMMEDIATELY as the attack starts!
	msg_panel.visible = true
	msg_label.text = used_text
	await _play_attack_anim(is_player_atk, m_sym, m_md)

	# 2. The moment the attack lands: drop HP bar smoothly + show damage/crit/effectiveness!
	defender.hp = hp_after_def
	_refresh_hud(true)

	var post_logs: Array[String] = []
	var skipped_pre := pre_logs.size()
	var seen_used := false
	for idx in range(all_logs.size()):
		if idx < skipped_pre:
			continue
		var line: String = str(all_logs[idx])
		if not seen_used and line == used_text:
			seen_used = true
			continue
		post_logs.append(line)

	var did_dmg: bool = bool(res.get("did_damage", false))
	var dmg: int = int(res.get("damage", 0))
	var is_crit: bool = bool(res.get("is_crit", false))

	if did_dmg:
		if is_crit:
			await _show_timed_msg("Um acerto critico! %s sofreu %d de dano!" % [defender.nickname, dmg], 0.85)
		else:
			await _show_timed_msg("%s sofreu %d de dano!" % [defender.nickname, dmg], 0.68)

	for line in post_logs:
		if line == "Um acerto critico!":
			continue
		await _show_timed_msg(line, 0.72)


func _execute_turn_fight(move_idx: int) -> void:
	_clear_menu()
	current_submenu = "none"
	var p_slot: Dictionary = player_mon.moves[move_idx]
	var e_slot: Dictionary = _pick_enemy_move()

	var p_sym: String = str(p_slot["id"])
	var e_sym: String = str(e_slot["id"])
	var p_md: Dictionary = BattleDB.moves[p_sym]
	var e_md: Dictionary = BattleDB.moves[e_sym]
	var p_prio := int(p_md.get("priority", 0))
	var e_prio := int(e_md.get("priority", 0))
	var p_first := false
	if p_prio != e_prio:
		p_first = p_prio > e_prio
	else:
		var ps := engine.effective_speed(player_mon)
		var es := engine.effective_speed(enemy_mon)
		p_first = (ps > es) or (ps == es and engine.rng.randi() % 2 == 0)

	if p_first:
		await _perform_single_attack(true, player_mon, enemy_mon, p_slot, p_sym, p_md)
		if not enemy_mon.is_fainted():
			await _perform_single_attack(false, enemy_mon, player_mon, e_slot, e_sym, e_md)
	else:
		await _perform_single_attack(false, enemy_mon, player_mon, e_slot, e_sym, e_md)
		if not player_mon.is_fainted():
			await _perform_single_attack(true, player_mon, enemy_mon, p_slot, p_sym, p_md)

	var eot_logs: Array[String] = []
	if not player_mon.is_fainted() and not enemy_mon.is_fainted():
		eot_logs.append_array(engine.end_of_turn_effects(player_mon))
		eot_logs.append_array(engine.end_of_turn_effects(enemy_mon))
		_refresh_hud(true)

	if eot_logs.is_empty():
		_check_post_turn()
	else:
		_queue_messages(eot_logs, func(): _check_post_turn())


func _use_item(item_sym: String) -> void:
	var qty := int(bag.get(item_sym, 0))
	if qty <= 0:
		return
	bag[item_sym] = qty - 1
	_clear_menu()
	current_submenu = "none"
	var logs: Array[String] = []

	var it_data: Dictionary = BattleDB.items.get(item_sym, {"name": item_sym, "category": "medicine"})
	if str(it_data.get("category", "")) == "ball" or "ball" in item_sym:
		var res := engine.attempt_catch(enemy_mon, item_sym)
		msg_panel.visible = true
		msg_label.text = "Voce lancou uma %s!" % str(res["ball_name"])
		await _play_pokeball_anim(item_sym, int(res["shakes"]), bool(res["caught"]))
		if bool(res["caught"]):
			var is_first_time: bool = not pokedex_caught_ref.has(enemy_mon.dex_id)
			pokedex_updated.emit(enemy_mon.dex_id, true)
			await _show_timed_msg("Capturou! %s foi pego!" % enemy_mon.nickname, 0.85)
			capture_flow_ui.start_capture_flow(enemy_mon, is_first_time)
			await capture_flow_ui.completed
			if party.size() < 6:
				party.append(enemy_mon)
				logs.append("%s entrou na sua Party!" % enemy_mon.nickname)
			else:
				sent_to_pc.emit(enemy_mon)
				logs.append("(Party cheia — %s foi enviado para a Box do PC!)" % enemy_mon.nickname)
			_queue_messages(logs, func(): _end_battle("caught"))
			return
		else:
			logs.append("Ah! %s escapou da Pokebola!" % enemy_mon.nickname)
	else:
		var it_name := str(it_data.get("name", item_sym))
		var hp_cnt := int(it_data.get("hp_count", 0))
		msg_panel.visible = true
		msg_label.text = "Usou %s em %s!" % [it_name, player_mon.nickname]
		await _play_heal_anim()
		if item_sym == "full_restore" or item_sym == "max_potion":
			var heal := player_mon.max_hp - player_mon.hp
			player_mon.hp = player_mon.max_hp
			if item_sym == "full_restore":
				player_mon.status = ""
				player_mon.confused_turns = 0
			logs.append("%s recuperou %d HP!" % [player_mon.nickname, heal])
		elif hp_cnt > 0:
			var heal := mini(hp_cnt, player_mon.max_hp - player_mon.hp)
			player_mon.hp += heal
			logs.append("%s recuperou %d HP!" % [player_mon.nickname, heal])
		else:
			player_mon.status = ""
			player_mon.confused_turns = 0
			logs.append("%s foi curado!" % player_mon.nickname)

	if not enemy_mon.is_fainted():
		var e_slot := _pick_enemy_move()
		var e_sym: String = str(e_slot["id"])
		var e_md: Dictionary = BattleDB.moves[e_sym]
		logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
		await _play_attack_anim(false, e_sym, e_md)
		logs.append_array(engine.end_of_turn_effects(player_mon))
		logs.append_array(engine.end_of_turn_effects(enemy_mon))

	_queue_messages(logs, func(): _check_post_turn())


func _switch_to(idx: int) -> void:
	_clear_menu()
	current_submenu = "none"
	var forced := player_mon.is_fainted()
	player_mon = party[idx]
	player_mon.reset_battle_state()
	player_sprite.modulate = Color(1, 1, 1, 1)
	var logs: Array[String] = ["Vai, %s!" % player_mon.nickname]
	logs.append_array(engine.on_enter_battle(player_mon, enemy_mon))
	if not forced and not enemy_mon.is_fainted():
		var e_slot := _pick_enemy_move()
		var e_sym: String = str(e_slot["id"])
		var e_md: Dictionary = BattleDB.moves[e_sym]
		logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
		await _play_attack_anim(false, e_sym, e_md)
	_queue_messages(logs, func(): _check_post_turn())


func _try_run() -> void:
	if not is_wild:
		_queue_messages(["Nao e possivel fugir de uma batalha contra Treinador!"], func(): _show_menu("main"))
		return
	var ps := engine.effective_speed(player_mon)
	var es := engine.effective_speed(enemy_mon)
	if player_mon.ability == "run_away" or ps >= es or engine.rng.randi_range(1, 100) <= 65:
		_queue_messages(["Fugiu com seguranca!"], func(): _end_battle("fled"))
	else:
		var logs: Array[String] = ["Nao conseguiu fugir!"]
		var e_slot := _pick_enemy_move()
		var e_sym: String = str(e_slot["id"])
		var e_md: Dictionary = BattleDB.moves[e_sym]
		logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
		await _play_attack_anim(false, e_sym, e_md)
		_queue_messages(logs, func(): _check_post_turn())


func _check_post_turn() -> void:
	if enemy_mon.is_fainted():
		var tw := create_tween()
		tw.tween_property(enemy_sprite, "modulate:a", 0.0, 0.28)
		var logs: Array[String] = ["%s inimigo desmaiou!" % enemy_mon.nickname]
		var sp: Dictionary = BattleDB.pokemon[enemy_mon.species_id]
		var exp_gain := engine.calc_exp_reward(enemy_mon, not is_wild)
		if not player_mon.is_fainted():
			var prev_id := player_mon.dex_id
			var prev_nm := player_mon.nickname
			player_mon.add_evs(sp.get("evs", {}))
			logs.append_array(player_mon.gain_exp(exp_gain))
			if player_mon.dex_id != prev_id:
				pokedex_updated.emit(player_mon.dex_id, true)
				pending_evos.append({"old_id": prev_id, "old_name": prev_nm, "new_id": player_mon.dex_id, "new_name": player_mon.nickname, "shiny": player_mon.shiny})
		if exp_share_on:
			var share_exp := maxi(1, int(floor(float(exp_gain) * 0.5)))
			var shared_any := false
			for m in party:
				if m == player_mon or m.is_fainted():
					continue
				if not shared_any:
					logs.append("Exp. Share distribuiu EXP para o resto do time!")
					shared_any = true
				var p_id: int = m.dex_id
				var p_nm: String = m.nickname
				m.add_evs(sp.get("evs", {}))
				logs.append_array(m.gain_exp(share_exp))
				if m.dex_id != p_id:
					pokedex_updated.emit(m.dex_id, true)
					pending_evos.append({"old_id": p_id, "old_name": p_nm, "new_id": m.dex_id, "new_name": m.nickname, "shiny": m.shiny})
		_queue_messages(logs, func(): _end_battle("win"))
		return

	if player_mon.is_fainted():
		var tw := create_tween()
		tw.tween_property(player_sprite, "modulate:a", 0.0, 0.28)
		var logs: Array[String] = ["%s desmaiou!" % player_mon.nickname]
		var nxt := _first_healthy_party_mon()
		if nxt == null:
			logs.append("Todos os seus Pokemon desmaiaram! Voltando para Pallet Town...")
			for m in party:
				m.heal_full()
			_queue_messages(logs, func(): _end_battle("blackout"))
		else:
			_queue_messages(logs, func(): _show_menu("party"))
		return

	_show_menu("main")


func _end_battle(result: String) -> void:
	visible = false
	ball_sprite.visible = false
	red_back_sprite.visible = false
	anim_fx_sprite.visible = false
	party_overlay.visible = false
	current_submenu = "none"
	battle_finished.emit(result)
	if not pending_evos.is_empty():
		var ev: Dictionary = pending_evos[0]
		pending_evos.clear()
		evolution_requested.emit(int(ev["old_id"]), str(ev["old_name"]), int(ev["new_id"]), str(ev["new_name"]), bool(ev["shiny"]))
