class_name BattleUI
extends Control

signal battle_finished(result: String)
signal open_summary_requested(party_idx: int)

var engine: BattleEngine
var ds_font: Font
var party: Array = []
var bag: Dictionary = {}
var player_mon: PokemonInstance
var enemy_mon: PokemonInstance
var is_wild: bool = true

var msg_queue: Array[String] = []
var waiting_for_msg: bool = false
var animating: bool = false
var after_msg_callback: Callable

var arena: Control
var bg_rect: TextureRect
var fx_layer: Control
var enemy_sprite: TextureRect
var player_sprite: TextureRect
var ball_sprite: TextureRect

var enemy_name_lbl: Label
var enemy_status_pill: PanelContainer
var enemy_status_lbl: Label
var enemy_hp_bar: ProgressBar

var player_name_lbl: Label
var player_status_pill: PanelContainer
var player_status_lbl: Label
var player_hp_bar: ProgressBar
var player_hp_lbl: Label
var player_exp_bar: ProgressBar

var msg_label: Label
var msg_hint: Label
var menu_container: GridContainer
var sub_back_btn: Button
var current_submenu: String = "main"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	engine = BattleEngine.new()
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	_build_layout()
	visible = false


func _make_box(bg: Color, border: Color, rad: int = 6, bw: int = 2, pad_x: int = 8, pad_y: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _ds_label(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	if ds_font:
		l.add_theme_font_override("font", ds_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.25))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


func _build_layout() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.06, 0.08, 0.12, 1.0)
	add_child(backdrop)

	# Arena (top 65%)
	arena = Control.new()
	arena.anchor_left = 0.0
	arena.anchor_top = 0.0
	arena.anchor_right = 1.0
	arena.anchor_bottom = 0.65
	arena.offset_left = 0
	arena.offset_top = 0
	arena.offset_right = 0
	arena.offset_bottom = 0
	add_child(arena)

	bg_rect = TextureRect.new()
	bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_rect.texture = load("res://assets/battle/battlebacks/back_tall_grass.png")
	arena.add_child(bg_rect)

	# Larger Enemy Pokemon Sprite (upper-right)
	enemy_sprite = TextureRect.new()
	enemy_sprite.anchor_left = 0.54
	enemy_sprite.anchor_top = 0.00
	enemy_sprite.anchor_right = 0.92
	enemy_sprite.anchor_bottom = 0.64
	enemy_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	enemy_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	enemy_sprite.pivot_offset = Vector2(96, 72)
	arena.add_child(enemy_sprite)

	# Larger Player Pokemon Sprite (lower-left)
	player_sprite = TextureRect.new()
	player_sprite.anchor_left = 0.04
	player_sprite.anchor_top = 0.22
	player_sprite.anchor_right = 0.46
	player_sprite.anchor_bottom = 1.05
	player_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	player_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	player_sprite.pivot_offset = Vector2(96, 96)
	arena.add_child(player_sprite)

	# FX Layer (above sprites for attacks, pokeballs, heal sparkles, shiny stars)
	fx_layer = Control.new()
	fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.add_child(fx_layer)

	ball_sprite = TextureRect.new()
	ball_sprite.custom_minimum_size = Vector2(36, 36)
	ball_sprite.size = Vector2(36, 36)
	ball_sprite.pivot_offset = Vector2(18, 18)
	ball_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ball_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ball_sprite.visible = false
	fx_layer.add_child(ball_sprite)

	# Gen 4/5 Enemy HUD Plate (top-left, compact, NO Nature/Ability)
	var enemy_card := PanelContainer.new()
	enemy_card.anchor_left = 0.02
	enemy_card.anchor_top = 0.05
	enemy_card.anchor_right = 0.44
	enemy_card.anchor_bottom = 0.28
	enemy_card.add_theme_stylebox_override("panel", _make_box(Color(0.95, 0.96, 0.94, 0.96), Color(0.22, 0.26, 0.34), 6, 3, 10, 5))
	arena.add_child(enemy_card)

	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 3)
	enemy_card.add_child(ev)

	var e_top := HBoxContainer.new()
	ev.add_child(e_top)
	enemy_name_lbl = _ds_label("Pidgey  Nv.3", 16, Color(0.12, 0.14, 0.18))
	enemy_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_top.add_child(enemy_name_lbl)

	enemy_status_pill = PanelContainer.new()
	enemy_status_pill.visible = false
	enemy_status_lbl = _ds_label("", 11, Color(1, 1, 1))
	enemy_status_pill.add_child(enemy_status_lbl)
	e_top.add_child(enemy_status_pill)

	var e_hp_row := HBoxContainer.new()
	e_hp_row.add_theme_constant_override("separation", 4)
	ev.add_child(e_hp_row)
	var e_hp_tag := PanelContainer.new()
	e_hp_tag.add_theme_stylebox_override("panel", _make_box(Color(0.2, 0.22, 0.28), Color(0.95, 0.78, 0.2), 4, 1, 4, 0))
	e_hp_tag.add_child(_ds_label("HP", 11, Color(1.0, 0.85, 0.25)))
	e_hp_row.add_child(e_hp_tag)

	enemy_hp_bar = ProgressBar.new()
	enemy_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_hp_bar.custom_minimum_size = Vector2(0, 10)
	enemy_hp_bar.show_percentage = false
	enemy_hp_bar.add_theme_stylebox_override("background", _make_box(Color(0.2, 0.22, 0.28), Color(0.12, 0.14, 0.18), 3, 1, 0, 0))
	e_hp_row.add_child(enemy_hp_bar)

	# Gen 4/5 Player HUD Plate (bottom-right of arena, compact, NO Nature/Ability)
	var player_card := PanelContainer.new()
	player_card.anchor_left = 0.54
	player_card.anchor_top = 0.65
	player_card.anchor_right = 0.98
	player_card.anchor_bottom = 0.97
	player_card.add_theme_stylebox_override("panel", _make_box(Color(0.95, 0.96, 0.94, 0.96), Color(0.18, 0.30, 0.48), 6, 3, 10, 5))
	arena.add_child(player_card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	player_card.add_child(pv)

	var p_top := HBoxContainer.new()
	pv.add_child(p_top)
	player_name_lbl = _ds_label("Bulbasaur  Nv.5", 16, Color(0.12, 0.14, 0.18))
	player_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_top.add_child(player_name_lbl)

	player_status_pill = PanelContainer.new()
	player_status_pill.visible = false
	player_status_lbl = _ds_label("", 11, Color(1, 1, 1))
	player_status_pill.add_child(player_status_lbl)
	p_top.add_child(player_status_pill)

	var p_hp_row := HBoxContainer.new()
	p_hp_row.add_theme_constant_override("separation", 4)
	pv.add_child(p_hp_row)
	var p_hp_tag := PanelContainer.new()
	p_hp_tag.add_theme_stylebox_override("panel", _make_box(Color(0.2, 0.22, 0.28), Color(0.95, 0.78, 0.2), 4, 1, 4, 0))
	p_hp_tag.add_child(_ds_label("HP", 11, Color(1.0, 0.85, 0.25)))
	p_hp_row.add_child(p_hp_tag)

	player_hp_bar = ProgressBar.new()
	player_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_hp_bar.custom_minimum_size = Vector2(0, 10)
	player_hp_bar.show_percentage = false
	player_hp_bar.add_theme_stylebox_override("background", _make_box(Color(0.2, 0.22, 0.28), Color(0.12, 0.14, 0.18), 3, 1, 0, 0))
	p_hp_row.add_child(player_hp_bar)

	player_hp_lbl = _ds_label("20 / 20", 13, Color(0.14, 0.18, 0.24))
	player_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pv.add_child(player_hp_lbl)

	player_exp_bar = ProgressBar.new()
	player_exp_bar.custom_minimum_size = Vector2(0, 5)
	player_exp_bar.max_value = 100.0
	player_exp_bar.show_percentage = false
	player_exp_bar.add_theme_stylebox_override("background", _make_box(Color(0.22, 0.26, 0.34), Color(0.14, 0.18, 0.24), 2, 1, 0, 0))
	var exp_fill := StyleBoxFlat.new()
	exp_fill.bg_color = Color(0.18, 0.74, 0.98)
	exp_fill.set_corner_radius_all(2)
	player_exp_bar.add_theme_stylebox_override("fill", exp_fill)
	pv.add_child(player_exp_bar)

	# Gen 5 Dark Slate Bottom Command Dock (bottom 35%)
	var bottom_bg := PanelContainer.new()
	bottom_bg.anchor_left = 0.0
	bottom_bg.anchor_top = 0.65
	bottom_bg.anchor_right = 1.0
	bottom_bg.anchor_bottom = 1.0
	bottom_bg.offset_left = 0
	bottom_bg.offset_top = 0
	bottom_bg.offset_right = 0
	bottom_bg.offset_bottom = 0
	bottom_bg.add_theme_stylebox_override("panel", _make_box(Color(0.11, 0.14, 0.20, 1.0), Color(0.32, 0.42, 0.58), 0, 2, 8, 6))
	add_child(bottom_bg)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	bottom_bg.add_child(bottom)

	# Gen 4/5 Battle Dialogue Box (left 46%)
	var msg_panel := PanelContainer.new()
	msg_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg_panel.size_flags_stretch_ratio = 0.46
	msg_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	msg_panel.add_theme_stylebox_override("panel", _make_box(Color(0.96, 0.97, 0.98, 1.0), Color(0.24, 0.36, 0.58), 8, 3, 10, 6))
	msg_panel.gui_input.connect(func(ev_in: InputEvent):
		if (ev_in is InputEventMouseButton and ev_in.pressed) or (ev_in is InputEventScreenTouch and ev_in.pressed):
			_advance_message()
	)
	bottom.add_child(msg_panel)

	var mv := VBoxContainer.new()
	msg_panel.add_child(mv)
	msg_label = _ds_label("", 16, Color(0.12, 0.14, 0.20))
	msg_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mv.add_child(msg_label)

	msg_hint = _ds_label(">> Toque ou Z/Espaco", 12, Color(0.32, 0.45, 0.68))
	msg_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	msg_hint.visible = false
	mv.add_child(msg_hint)

	# Action Menu Panel (right 54%)
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 0.54
	right_panel.add_theme_stylebox_override("panel", _make_box(Color(0.15, 0.19, 0.28, 1.0), Color(0.42, 0.54, 0.72), 8, 2, 6, 6))
	bottom.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	right_panel.add_child(rv)

	menu_container = GridContainer.new()
	menu_container.columns = 2
	menu_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_container.add_theme_constant_override("h_separation", 6)
	menu_container.add_theme_constant_override("v_separation", 6)
	rv.add_child(menu_container)

	sub_back_btn = Button.new()
	sub_back_btn.text = "< Voltar"
	sub_back_btn.visible = false
	sub_back_btn.focus_mode = Control.FOCUS_NONE
	sub_back_btn.custom_minimum_size = Vector2(0, 22)
	if ds_font:
		sub_back_btn.add_theme_font_override("font", ds_font)
	sub_back_btn.add_theme_font_size_override("font_size", 13)
	sub_back_btn.pressed.connect(func(): _show_menu("main"))
	rv.add_child(sub_back_btn)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or animating:
		return
	if waiting_for_msg and event.is_action_pressed("interact"):
		_advance_message()
		get_viewport().set_input_as_handled()


func start_wild_battle(p_party: Array, p_bag: Dictionary, wild_mon: PokemonInstance) -> void:
	party = p_party
	bag = p_bag
	enemy_mon = wild_mon
	is_wild = true
	enemy_mon.reset_battle_state()

	player_mon = _first_healthy_party_mon()
	if player_mon == null:
		battle_finished.emit("blackout")
		return
	player_mon.reset_battle_state()

	visible = true
	enemy_sprite.scale = Vector2.ONE
	enemy_sprite.modulate = Color(1, 1, 1, 1)
	player_sprite.scale = Vector2.ONE
	player_sprite.modulate = Color(1, 1, 1, 1)
	ball_sprite.visible = false
	_refresh_hud(false)

	if enemy_mon.shiny:
		_play_shiny_sparkles(enemy_sprite)

	var intro: Array[String] = []
	if enemy_mon.shiny:
		intro.append("Uau! Um %s SHINY (Nv.%d) selvagem apareceu!" % [enemy_mon.nickname, enemy_mon.level])
	else:
		intro.append("Um %s selvagem (Nv.%d) apareceu!" % [enemy_mon.nickname, enemy_mon.level])
	intro.append("Vai, %s!" % player_mon.nickname)
	intro.append_array(engine.on_enter_battle(player_mon, enemy_mon))
	intro.append_array(engine.on_enter_battle(enemy_mon, player_mon))

	_queue_messages(intro, func(): _show_menu("main"))


func _first_healthy_party_mon() -> PokemonInstance:
	for m in party:
		if not m.is_fainted():
			return m
	return null


func _refresh_hud(animate_bars: bool = true) -> void:
	enemy_sprite.texture = load(enemy_mon.get_sprite_path(false))
	player_sprite.texture = load(player_mon.get_sprite_path(true))

	var e_shiny := " *" if enemy_mon.shiny else ""
	enemy_name_lbl.text = "%s%s  Nv.%d" % [enemy_mon.nickname, e_shiny, enemy_mon.level]
	_update_status_pill(enemy_status_pill, enemy_status_lbl, enemy_mon.get_display_status())
	_update_hp_bar(enemy_hp_bar, enemy_mon.hp, enemy_mon.max_hp, animate_bars)

	var p_shiny := " *" if player_mon.shiny else ""
	player_name_lbl.text = "%s%s  Nv.%d" % [player_mon.nickname, p_shiny, player_mon.level]
	_update_status_pill(player_status_pill, player_status_lbl, player_mon.get_display_status())
	_update_hp_bar(player_hp_bar, player_mon.hp, player_mon.max_hp, animate_bars)
	player_hp_lbl.text = "%d / %d" % [player_mon.hp, player_mon.max_hp]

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
	var col := Color(0.18, 0.80, 0.38) if ratio > 0.5 else (Color(0.96, 0.78, 0.14) if ratio > 0.2 else Color(0.92, 0.24, 0.24))
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(3)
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
	pill.add_theme_stylebox_override("panel", _make_box(col, Color(1, 1, 1, 0.8), 4, 1, 5, 1))


# ------------------------------------------------------------------
# Battle Animations (Attacks, Pokeballs, Items, Shiny Sparkles)
# ------------------------------------------------------------------
func _sprite_center(rect: TextureRect) -> Vector2:
	return rect.position + rect.size * 0.5


func _spawn_burst_particles(center: Vector2, color: Color, count: int = 10, spread: float = 46.0) -> void:
	for i in range(count):
		var p := ColorRect.new()
		p.size = Vector2(8, 8)
		p.color = color
		p.position = center - Vector2(4, 4)
		fx_layer.add_child(p)
		var angle := (TAU / float(count)) * float(i) + randf_range(-0.25, 0.25)
		var dest := center + Vector2(cos(angle), sin(angle)) * randf_range(spread * 0.5, spread) - Vector2(4, 4)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(p, "position", dest, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 0.0, 0.32)
		tw.chain().tween_callback(p.queue_free)


func _play_shiny_sparkles(target_rect: TextureRect) -> void:
	var c := _sprite_center(target_rect)
	_spawn_burst_particles(c, Color(1.0, 0.92, 0.3), 14, 62.0)


func _play_attack_anim(is_player_attacking: bool, move_type: String, is_status: bool) -> void:
	animating = true
	var atk_rect := player_sprite if is_player_attacking else enemy_sprite
	var def_rect := enemy_sprite if is_player_attacking else player_sprite
	var orig_pos := atk_rect.position
	var lunge := Vector2(22, -10) if is_player_attacking else Vector2(-22, 10)
	var tcol := BattleDB.get_type_color(move_type)

	var tw := create_tween()
	tw.tween_property(atk_rect, "position", orig_pos + lunge, 0.11)
	tw.tween_property(atk_rect, "position", orig_pos, 0.11)
	await tw.finished

	# Impact burst on defender
	_spawn_burst_particles(_sprite_center(def_rect), tcol, 12 if not is_status else 8, 52.0)
	var def_orig := def_rect.position
	var hit_tw := create_tween()
	hit_tw.tween_property(def_rect, "modulate", tcol.lightened(0.45), 0.07)
	hit_tw.tween_property(def_rect, "position", def_orig + Vector2(6, 0), 0.05)
	hit_tw.tween_property(def_rect, "position", def_orig - Vector2(6, 0), 0.05)
	hit_tw.tween_property(def_rect, "position", def_orig, 0.05)
	hit_tw.tween_property(def_rect, "modulate", Color(1, 1, 1, 1), 0.08)
	await hit_tw.finished
	_refresh_hud(true)
	animating = false


func _play_heal_anim() -> void:
	animating = true
	var c := _sprite_center(player_sprite)
	for i in range(10):
		var p := ColorRect.new()
		p.size = Vector2(7, 7)
		p.color = Color(0.3, 0.95, 0.65) if i % 2 == 0 else Color(0.75, 1.0, 0.9)
		p.position = c + Vector2(randf_range(-28, 28), randf_range(0, 26))
		fx_layer.add_child(p)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(p, "position:y", p.position.y - randf_range(38, 62), 0.48)
		tw.tween_property(p, "modulate:a", 0.0, 0.48)
		tw.chain().tween_callback(p.queue_free)
	_refresh_hud(true)
	await get_tree().create_timer(0.45).timeout
	animating = false


func _get_ball_texture(ball_sym: String) -> Texture2D:
	var fname := "ball_1.png"
	if ball_sym == "great_ball":
		fname = "ball_2.png"
	elif ball_sym == "ultra_ball":
		fname = "ball_3.png"
	elif ball_sym == "master_ball":
		fname = "ball_4.png"
	var sheet: Texture2D = load("res://assets/battle/balls/" + fname)
	if sheet == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(0, 0, 64, 64)
	return atlas


func _play_pokeball_anim(ball_sym: String, shakes: int, caught: bool) -> void:
	animating = true
	ball_sprite.texture = _get_ball_texture(ball_sym)
	ball_sprite.visible = true
	ball_sprite.modulate = Color(1, 1, 1, 1)
	ball_sprite.rotation = 0.0

	var start_pos := _sprite_center(player_sprite) - Vector2(18, 18)
	var target_pos := _sprite_center(enemy_sprite) - Vector2(18, 18)
	var mid_pos := (start_pos + target_pos) * 0.5 + Vector2(0, -68)
	ball_sprite.position = start_pos

	# Arc throw
	var tw := create_tween()
	tw.tween_property(ball_sprite, "position", mid_pos, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ball_sprite, "rotation", PI, 0.22)
	tw.tween_property(ball_sprite, "position", target_pos, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(ball_sprite, "rotation", TAU, 0.22)
	await tw.finished

	# Absorb enemy Pokemon into ball
	_spawn_burst_particles(_sprite_center(enemy_sprite), Color(1, 0.95, 0.85), 10, 42.0)
	var shrink := create_tween().set_parallel(true)
	shrink.tween_property(enemy_sprite, "scale", Vector2(0.05, 0.05), 0.22)
	shrink.tween_property(enemy_sprite, "modulate", Color(1, 1, 1, 0), 0.22)
	await shrink.finished

	# Drop ball slightly & shake
	var rest_pos := target_pos + Vector2(0, 26)
	var drop := create_tween()
	drop.tween_property(ball_sprite, "position", rest_pos, 0.16).set_trans(Tween.TRANS_BOUNCE)
	await drop.finished

	for _i in range(maxi(1, shakes)):
		var sh := create_tween()
		sh.tween_property(ball_sprite, "rotation", -0.38, 0.11)
		sh.tween_property(ball_sprite, "rotation", 0.38, 0.16)
		sh.tween_property(ball_sprite, "rotation", 0.0, 0.11)
		await sh.finished
		await get_tree().create_timer(0.18).timeout

	if caught:
		_spawn_burst_particles(rest_pos + Vector2(18, 18), Color(1.0, 0.88, 0.22), 14, 52.0)
		ball_sprite.modulate = Color(0.75, 0.78, 0.85, 1.0)
		await get_tree().create_timer(0.35).timeout
	else:
		# Escape! Enemy pops back out
		ball_sprite.visible = false
		_spawn_burst_particles(_sprite_center(enemy_sprite), Color(1, 0.5, 0.4), 10, 40.0)
		var pop := create_tween().set_parallel(true)
		pop.tween_property(enemy_sprite, "scale", Vector2.ONE, 0.2)
		pop.tween_property(enemy_sprite, "modulate", Color(1, 1, 1, 1), 0.2)
		await pop.finished

	animating = false


# ------------------------------------------------------------------
# Message Queue & Menus
# ------------------------------------------------------------------
func _queue_messages(lines: Array[String], callback: Callable) -> void:
	msg_queue = lines.duplicate()
	after_msg_callback = callback
	_clear_menu()
	sub_back_btn.visible = false
	if msg_queue.is_empty():
		waiting_for_msg = false
		msg_hint.visible = false
		_refresh_hud(true)
		if after_msg_callback.is_valid():
			after_msg_callback.call()
		return
	waiting_for_msg = true
	msg_hint.visible = true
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
		msg_hint.visible = false
		_refresh_hud(true)
		if after_msg_callback.is_valid():
			after_msg_callback.call()


func _clear_menu() -> void:
	for c in menu_container.get_children():
		c.queue_free()


func _add_btn(text: String, bg: Color, on_press: Callable, disabled: bool = false) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if ds_font:
		b.add_theme_font_override("font", ds_font)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_stylebox_override("normal", _make_box(bg, Color(1, 1, 1, 0.78), 6, 2, 6, 4))
	b.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.12), Color(1, 1, 1, 1.0), 6, 2, 6, 4))
	b.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.15), Color(1, 1, 1, 1.0), 6, 2, 6, 4))
	b.pressed.connect(on_press)
	menu_container.add_child(b)


func _show_menu(kind: String) -> void:
	current_submenu = kind
	_clear_menu()
	_refresh_hud(false)

	if kind == "main":
		sub_back_btn.visible = false
		msg_label.text = "O que %s vai fazer?" % player_mon.nickname
		_add_btn("LUTAR", Color(0.80, 0.22, 0.24), func(): _show_menu("fight"))
		_add_btn("MOCHILA", Color(0.84, 0.54, 0.14), func(): _show_menu("bag"))
		_add_btn("POKEMON", Color(0.18, 0.64, 0.34), func(): _show_menu("party"))
		_add_btn("FUGIR", Color(0.20, 0.46, 0.80), func(): _try_run())
	elif kind == "fight":
		sub_back_btn.visible = true
		msg_label.text = "Escolha um golpe:"
		for i in range(player_mon.moves.size()):
			var slot: Dictionary = player_mon.moves[i]
			var md: Dictionary = BattleDB.moves[slot["id"]]
			var tcol := BattleDB.get_type_color(str(md["type"])).darkened(0.18)
			var cat_tag := "FIS" if md["category"] == "physical" else ("ESP" if md["category"] == "special" else "EST")
			var lbl := "%s\n%s %s  PP %d/%d" % [md["name"], str(md["type"]).to_upper(), cat_tag, int(slot["pp"]), int(slot["max_pp"])]
			var idx := i
			_add_btn(lbl, tcol, func(): _execute_turn_fight(idx), int(slot["pp"]) <= 0)
	elif kind == "bag":
		sub_back_btn.visible = true
		msg_label.text = "Escolha um item:"
		for item_sym in ["poke_ball", "great_ball", "ultra_ball", "master_ball", "potion", "full_heal"]:
			var qty := int(bag.get(item_sym, 0))
			if qty <= 0:
				continue
			var it: Dictionary = BattleDB.items.get(item_sym, {"name": item_sym})
			var col := Color(0.74, 0.24, 0.28) if "ball" in str(item_sym) else Color(0.20, 0.58, 0.44)
			var sym_copy: String = str(item_sym)
			_add_btn("%s (x%d)" % [str(it["name"]), qty], col, func(): _use_item(sym_copy))
	elif kind == "party":
		sub_back_btn.visible = not player_mon.is_fainted()
		msg_label.text = "Trocar ou ver Sumario:"
		for i in range(party.size()):
			var m: PokemonInstance = party[i]
			var col := Color(0.20, 0.56, 0.36) if not m.is_fainted() else Color(0.36, 0.20, 0.22)
			var active_mark := " *" if m == player_mon else ""
			var idx := i
			_add_btn("%s Nv.%d%s\n%d/%d HP" % [m.nickname, m.level, active_mark, m.hp, m.max_hp], col, func(): _switch_to(idx), m == player_mon or m.is_fainted())
		_add_btn("VER SUMARIO", Color(0.24, 0.44, 0.72), func():
			var cur_i := party.find(player_mon)
			open_summary_requested.emit(maxi(0, cur_i))
		)


func _pick_enemy_move() -> Dictionary:
	var usable: Array = []
	for s in enemy_mon.moves:
		if int(s["pp"]) > 0:
			usable.append(s)
	if usable.is_empty():
		return {"id": "tackle", "pp": 1, "max_pp": 1}
	return usable[engine.rng.randi() % usable.size()]


func _execute_turn_fight(move_idx: int) -> void:
	_clear_menu()
	sub_back_btn.visible = false
	var p_slot: Dictionary = player_mon.moves[move_idx]
	var e_slot: Dictionary = _pick_enemy_move()

	var p_md: Dictionary = BattleDB.moves[p_slot["id"]]
	var e_md: Dictionary = BattleDB.moves[e_slot["id"]]
	var p_prio := int(p_md.get("priority", 0))
	var e_prio := int(e_md.get("priority", 0))
	var p_first := false
	if p_prio != e_prio:
		p_first = p_prio > e_prio
	else:
		var ps := engine.effective_speed(player_mon)
		var es := engine.effective_speed(enemy_mon)
		p_first = (ps > es) or (ps == es and engine.rng.randi() % 2 == 0)

	var logs: Array[String] = []
	if p_first:
		logs.append_array(engine.execute_move(player_mon, enemy_mon, p_slot))
		await _play_attack_anim(true, str(p_md["type"]), str(p_md["category"]) == "status")
		if not enemy_mon.is_fainted():
			logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
			await _play_attack_anim(false, str(e_md["type"]), str(e_md["category"]) == "status")
	else:
		logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
		await _play_attack_anim(false, str(e_md["type"]), str(e_md["category"]) == "status")
		if not player_mon.is_fainted():
			logs.append_array(engine.execute_move(player_mon, enemy_mon, p_slot))
			await _play_attack_anim(true, str(p_md["type"]), str(p_md["category"]) == "status")

	if not player_mon.is_fainted() and not enemy_mon.is_fainted():
		logs.append_array(engine.end_of_turn_effects(player_mon))
		logs.append_array(engine.end_of_turn_effects(enemy_mon))

	_queue_messages(logs, func(): _check_post_turn())


func _use_item(item_sym: String) -> void:
	var qty := int(bag.get(item_sym, 0))
	if qty <= 0:
		return
	bag[item_sym] = qty - 1
	_clear_menu()
	sub_back_btn.visible = false
	var logs: Array[String] = []

	if "ball" in item_sym:
		var res := engine.attempt_catch(enemy_mon, item_sym)
		msg_label.text = "Voce lancou uma %s!" % str(res["ball_name"])
		await _play_pokeball_anim(item_sym, int(res["shakes"]), bool(res["caught"]))
		if bool(res["caught"]):
			logs.append("Capturou! %s foi adicionado ao seu time!" % enemy_mon.nickname)
			if party.size() < 6:
				party.append(enemy_mon)
			else:
				logs.append("(Time cheio — %s foi enviado ao PC!)" % enemy_mon.nickname)
			_queue_messages(logs, func(): _end_battle("caught"))
			return
		else:
			logs.append("Ah! %s escapou da Pokebola!" % enemy_mon.nickname)
	elif item_sym == "potion":
		var heal := mini(20, player_mon.max_hp - player_mon.hp)
		player_mon.hp += heal
		msg_label.text = "Usou Potion em %s!" % player_mon.nickname
		await _play_heal_anim()
		logs.append("%s recuperou %d HP!" % [player_mon.nickname, heal])
	elif item_sym == "full_heal":
		player_mon.status = ""
		player_mon.confused_turns = 0
		msg_label.text = "Usou Full Heal em %s!" % player_mon.nickname
		await _play_heal_anim()
		logs.append("%s foi curado!" % player_mon.nickname)

	if not enemy_mon.is_fainted():
		var e_slot := _pick_enemy_move()
		var e_md: Dictionary = BattleDB.moves[e_slot["id"]]
		logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
		await _play_attack_anim(false, str(e_md["type"]), str(e_md["category"]) == "status")
		logs.append_array(engine.end_of_turn_effects(player_mon))
		logs.append_array(engine.end_of_turn_effects(enemy_mon))

	_queue_messages(logs, func(): _check_post_turn())


func _switch_to(idx: int) -> void:
	_clear_menu()
	sub_back_btn.visible = false
	var forced := player_mon.is_fainted()
	player_mon = party[idx]
	player_mon.reset_battle_state()
	player_sprite.modulate = Color(1, 1, 1, 1)
	var logs: Array[String] = ["Vai, %s!" % player_mon.nickname]
	logs.append_array(engine.on_enter_battle(player_mon, enemy_mon))
	if not forced and not enemy_mon.is_fainted():
		var e_slot := _pick_enemy_move()
		var e_md: Dictionary = BattleDB.moves[e_slot["id"]]
		logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
		await _play_attack_anim(false, str(e_md["type"]), str(e_md["category"]) == "status")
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
		var e_md: Dictionary = BattleDB.moves[e_slot["id"]]
		logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
		await _play_attack_anim(false, str(e_md["type"]), str(e_md["category"]) == "status")
		_queue_messages(logs, func(): _check_post_turn())


func _check_post_turn() -> void:
	if enemy_mon.is_fainted():
		var tw := create_tween()
		tw.tween_property(enemy_sprite, "modulate:a", 0.0, 0.28)
		var logs: Array[String] = ["%s inimigo desmaiou!" % enemy_mon.nickname]
		if not player_mon.is_fainted():
			var sp: Dictionary = BattleDB.pokemon[enemy_mon.species_id]
			player_mon.add_evs(sp.get("evs", {}))
			var exp_gain := engine.calc_exp_reward(enemy_mon, not is_wild)
			logs.append_array(player_mon.gain_exp(exp_gain))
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
	battle_finished.emit(result)
