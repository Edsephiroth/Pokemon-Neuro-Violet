class_name BattleUI
extends Control

signal battle_finished(result: String)

var engine: BattleEngine
var party: Array = []
var bag: Dictionary = {}
var player_mon: PokemonInstance
var enemy_mon: PokemonInstance
var is_wild: bool = true

# Message queue
var msg_queue: Array[String] = []
var waiting_for_msg: bool = false
var after_msg_callback: Callable

# UI references
var bg_rect: TextureRect
var enemy_sprite: TextureRect
var player_sprite: TextureRect

var enemy_name_lbl: Label
var enemy_status_lbl: Label
var enemy_hp_bar: ProgressBar
var enemy_meta_lbl: Label

var player_name_lbl: Label
var player_status_lbl: Label
var player_hp_bar: ProgressBar
var player_hp_lbl: Label
var player_exp_bar: ProgressBar
var player_meta_lbl: Label

var msg_label: Label
var msg_hint: Label
var menu_container: GridContainer
var sub_back_btn: Button
var current_submenu: String = "main" # main, fight, bag, party


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	engine = BattleEngine.new()
	_build_layout()
	visible = false


func _make_box(bg: Color, border: Color, rad: int = 8, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


func _build_layout() -> void:
	# Background fill
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.08, 0.1, 0.14, 1.0)
	add_child(backdrop)

	# Arena container (top 64%)
	var arena := Control.new()
	arena.anchor_left = 0.0
	arena.anchor_top = 0.0
	arena.anchor_right = 1.0
	arena.anchor_bottom = 0.64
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

	# Enemy Pokemon Sprite (upper-right, clear of player HUD card)
	enemy_sprite = TextureRect.new()
	enemy_sprite.anchor_left = 0.58
	enemy_sprite.anchor_top = 0.02
	enemy_sprite.anchor_right = 0.88
	enemy_sprite.anchor_bottom = 0.56
	enemy_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	enemy_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arena.add_child(enemy_sprite)

	# Player Pokemon Sprite (lower-left)
	player_sprite = TextureRect.new()
	player_sprite.anchor_left = 0.08
	player_sprite.anchor_top = 0.34
	player_sprite.anchor_right = 0.44
	player_sprite.anchor_bottom = 1.02
	player_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	player_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arena.add_child(player_sprite)

	# Enemy HUD Card (top-left)
	var enemy_card := PanelContainer.new()
	enemy_card.anchor_left = 0.02
	enemy_card.anchor_top = 0.04
	enemy_card.anchor_right = 0.44
	enemy_card.anchor_bottom = 0.33
	enemy_card.add_theme_stylebox_override("panel", _make_box(Color(0.96, 0.97, 0.99, 0.94), Color(0.2, 0.25, 0.35), 8, 2))
	arena.add_child(enemy_card)

	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 2)
	enemy_card.add_child(ev)

	var e_top := HBoxContainer.new()
	ev.add_child(e_top)
	enemy_name_lbl = Label.new()
	enemy_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_name_lbl.add_theme_font_size_override("font_size", 12)
	enemy_name_lbl.add_theme_color_override("font_color", Color(0.1, 0.12, 0.18))
	e_top.add_child(enemy_name_lbl)

	enemy_status_lbl = Label.new()
	enemy_status_lbl.add_theme_font_size_override("font_size", 10)
	e_top.add_child(enemy_status_lbl)

	enemy_hp_bar = ProgressBar.new()
	enemy_hp_bar.custom_minimum_size = Vector2(0, 10)
	enemy_hp_bar.show_percentage = false
	ev.add_child(enemy_hp_bar)

	enemy_meta_lbl = Label.new()
	enemy_meta_lbl.add_theme_font_size_override("font_size", 9)
	enemy_meta_lbl.add_theme_color_override("font_color", Color(0.32, 0.36, 0.45))
	ev.add_child(enemy_meta_lbl)

	# Player HUD Card (bottom-right of arena, cleanly below enemy sprite)
	var player_card := PanelContainer.new()
	player_card.anchor_left = 0.54
	player_card.anchor_top = 0.64
	player_card.anchor_right = 0.98
	player_card.anchor_bottom = 0.98
	player_card.add_theme_stylebox_override("panel", _make_box(Color(0.96, 0.97, 0.99, 0.94), Color(0.18, 0.32, 0.52), 8, 2))
	arena.add_child(player_card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	player_card.add_child(pv)

	var p_top := HBoxContainer.new()
	pv.add_child(p_top)
	player_name_lbl = Label.new()
	player_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_name_lbl.add_theme_font_size_override("font_size", 12)
	player_name_lbl.add_theme_color_override("font_color", Color(0.1, 0.12, 0.18))
	p_top.add_child(player_name_lbl)

	player_status_lbl = Label.new()
	player_status_lbl.add_theme_font_size_override("font_size", 10)
	p_top.add_child(player_status_lbl)

	player_hp_bar = ProgressBar.new()
	player_hp_bar.custom_minimum_size = Vector2(0, 10)
	player_hp_bar.show_percentage = false
	pv.add_child(player_hp_bar)

	var p_hp_row := HBoxContainer.new()
	pv.add_child(p_hp_row)
	player_meta_lbl = Label.new()
	player_meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_meta_lbl.add_theme_font_size_override("font_size", 9)
	player_meta_lbl.add_theme_color_override("font_color", Color(0.32, 0.36, 0.45))
	p_hp_row.add_child(player_meta_lbl)

	player_hp_lbl = Label.new()
	player_hp_lbl.add_theme_font_size_override("font_size", 10)
	player_hp_lbl.add_theme_color_override("font_color", Color(0.12, 0.16, 0.24))
	p_hp_row.add_child(player_hp_lbl)

	player_exp_bar = ProgressBar.new()
	player_exp_bar.custom_minimum_size = Vector2(0, 5)
	player_exp_bar.max_value = 100.0
	player_exp_bar.show_percentage = false
	var exp_fill := StyleBoxFlat.new()
	exp_fill.bg_color = Color(0.22, 0.68, 0.96)
	player_exp_bar.add_theme_stylebox_override("fill", exp_fill)
	pv.add_child(player_exp_bar)

	# Bottom Command Bar (bottom 36%)
	var bottom := HBoxContainer.new()
	bottom.anchor_left = 0.0
	bottom.anchor_top = 0.64
	bottom.anchor_right = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = 8
	bottom.offset_top = 6
	bottom.offset_right = -8
	bottom.offset_bottom = -8
	bottom.add_theme_constant_override("separation", 8)
	add_child(bottom)

	# Message Panel (left 46%)
	var msg_panel := PanelContainer.new()
	msg_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg_panel.size_flags_stretch_ratio = 0.46
	msg_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	msg_panel.add_theme_stylebox_override("panel", _make_box(Color(0.96, 0.97, 0.99, 0.98), Color(0.2, 0.28, 0.44), 8, 3))
	msg_panel.gui_input.connect(func(ev_in: InputEvent):
		if (ev_in is InputEventMouseButton and ev_in.pressed) or (ev_in is InputEventScreenTouch and ev_in.pressed):
			_advance_message()
	)
	bottom.add_child(msg_panel)

	var mv := VBoxContainer.new()
	msg_panel.add_child(mv)
	msg_label = Label.new()
	msg_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_label.add_theme_font_size_override("font_size", 12)
	msg_label.add_theme_color_override("font_color", Color(0.1, 0.12, 0.18))
	mv.add_child(msg_label)

	msg_hint = Label.new()
	msg_hint.text = ">> Toque ou Z/Espaco"
	msg_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	msg_hint.add_theme_font_size_override("font_size", 9)
	msg_hint.add_theme_color_override("font_color", Color(0.35, 0.45, 0.65))
	msg_hint.visible = false
	mv.add_child(msg_hint)

	# Action Menu Panel (right 54%)
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 0.54
	right_panel.add_theme_stylebox_override("panel", _make_box(Color(0.12, 0.15, 0.22, 0.98), Color(0.35, 0.45, 0.65), 8, 2))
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
	sub_back_btn.custom_minimum_size = Vector2(0, 22)
	sub_back_btn.add_theme_font_size_override("font_size", 10)
	sub_back_btn.pressed.connect(func(): _show_menu("main"))
	rv.add_child(sub_back_btn)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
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
	_refresh_hud()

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


func _refresh_hud() -> void:
	# Sprites
	enemy_sprite.texture = load(enemy_mon.get_sprite_path(false))
	enemy_sprite.modulate = Color(1, 1, 1, 0.25 if enemy_mon.is_fainted() else 1.0)
	player_sprite.texture = load(player_mon.get_sprite_path(true))
	player_sprite.modulate = Color(1, 1, 1, 0.25 if player_mon.is_fainted() else 1.0)

	# Enemy info
	var e_shiny := " *" if enemy_mon.shiny else ""
	enemy_name_lbl.text = "%s%s  Nv.%d" % [enemy_mon.nickname, e_shiny, enemy_mon.level]
	_style_status_label(enemy_status_lbl, enemy_mon.get_display_status())
	_update_hp_bar(enemy_hp_bar, enemy_mon.hp, enemy_mon.max_hp)
	enemy_meta_lbl.text = "%s | %s" % ["/".join(enemy_mon.types).to_upper(), enemy_mon.ability.replace("_", " ").capitalize()]

	# Player info
	var p_shiny := " *" if player_mon.shiny else ""
	player_name_lbl.text = "%s%s  Nv.%d" % [player_mon.nickname, p_shiny, player_mon.level]
	_style_status_label(player_status_lbl, player_mon.get_display_status())
	_update_hp_bar(player_hp_bar, player_mon.hp, player_mon.max_hp)
	player_hp_lbl.text = "%d/%d HP" % [player_mon.hp, player_mon.max_hp]
	player_exp_bar.value = player_mon.get_exp_progress() * 100.0
	player_meta_lbl.text = "%s | %s" % [player_mon.nature.capitalize(), player_mon.ability.replace("_", " ").capitalize()]


func _update_hp_bar(bar: ProgressBar, cur: int, mx: int) -> void:
	bar.max_value = maxf(1.0, float(mx))
	bar.value = clampf(float(cur), 0.0, bar.max_value)
	var ratio := float(cur) / maxf(1.0, float(mx))
	var col := Color(0.22, 0.78, 0.36) if ratio > 0.5 else (Color(0.95, 0.76, 0.18) if ratio > 0.2 else Color(0.88, 0.22, 0.22))
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)


func _style_status_label(lbl: Label, code: String) -> void:
	lbl.text = code
	match code:
		"BRN": lbl.add_theme_color_override("font_color", Color(0.9, 0.3, 0.1))
		"PAR": lbl.add_theme_color_override("font_color", Color(0.85, 0.65, 0.05))
		"PSN", "TOX": lbl.add_theme_color_override("font_color", Color(0.6, 0.2, 0.75))
		"SLP": lbl.add_theme_color_override("font_color", Color(0.4, 0.45, 0.55))
		"FRZ": lbl.add_theme_color_override("font_color", Color(0.15, 0.6, 0.85))
		_: lbl.add_theme_color_override("font_color", Color(0.2, 0.2, 0.2))


func _queue_messages(lines: Array[String], callback: Callable) -> void:
	msg_queue = lines.duplicate()
	after_msg_callback = callback
	_clear_menu()
	sub_back_btn.visible = false
	if msg_queue.is_empty():
		waiting_for_msg = false
		msg_hint.visible = false
		_refresh_hud()
		if after_msg_callback.is_valid():
			after_msg_callback.call()
		return
	waiting_for_msg = true
	msg_hint.visible = true
	msg_label.text = msg_queue.pop_front()
	_refresh_hud()


func _advance_message() -> void:
	if not waiting_for_msg:
		return
	if not msg_queue.is_empty():
		msg_label.text = msg_queue.pop_front()
		_refresh_hud()
	else:
		waiting_for_msg = false
		msg_hint.visible = false
		_refresh_hud()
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
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_stylebox_override("normal", _make_box(bg, Color(1, 1, 1, 0.7), 6, 1))
	b.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.12), Color(1, 1, 1, 0.95), 6, 1))
	b.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.15), Color(1, 1, 1, 1.0), 6, 1))
	b.pressed.connect(on_press)
	menu_container.add_child(b)


func _show_menu(kind: String) -> void:
	current_submenu = kind
	_clear_menu()
	_refresh_hud()

	if kind == "main":
		sub_back_btn.visible = false
		msg_label.text = "O que %s vai fazer?" % player_mon.nickname
		_add_btn("LUTAR", Color(0.78, 0.22, 0.24), func(): _show_menu("fight"))
		_add_btn("MOCHILA", Color(0.82, 0.52, 0.14), func(): _show_menu("bag"))
		_add_btn("POKEMON", Color(0.20, 0.62, 0.34), func(): _show_menu("party"))
		_add_btn("FUGIR", Color(0.22, 0.45, 0.78), func(): _try_run())
	elif kind == "fight":
		sub_back_btn.visible = true
		msg_label.text = "Escolha um golpe:"
		for i in range(player_mon.moves.size()):
			var slot: Dictionary = player_mon.moves[i]
			var md: Dictionary = BattleDB.moves[slot["id"]]
			var tcol := BattleDB.get_type_color(str(md["type"])).darkened(0.18)
			var cat_tag := "FIS" if md["category"] == "physical" else ("ESP" if md["category"] == "special" else "EST")
			var lbl := "%s\n%s %s | PP %d/%d" % [md["name"], str(md["type"]).to_upper(), cat_tag, int(slot["pp"]), int(slot["max_pp"])]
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
			var col := Color(0.72, 0.24, 0.28) if "ball" in str(item_sym) else Color(0.22, 0.56, 0.44)
			var sym_copy: String = str(item_sym)
			_add_btn("%s (x%d)" % [str(it["name"]), qty], col, func(): _use_item(sym_copy))
	elif kind == "party":
		sub_back_btn.visible = not player_mon.is_fainted()
		msg_label.text = "Escolha um Pokemon:"
		for i in range(party.size()):
			var m: PokemonInstance = party[i]
			var col := Color(0.2, 0.55, 0.35) if not m.is_fainted() else Color(0.35, 0.2, 0.2)
			var active_mark := " [ATIVO]" if m == player_mon else ""
			var idx := i
			_add_btn("%s Nv.%d%s\n%d/%d HP %s" % [m.nickname, m.level, active_mark, m.hp, m.max_hp, m.get_display_status()], col, func(): _switch_to(idx), m == player_mon or m.is_fainted())


func _pick_enemy_move() -> Dictionary:
	var usable: Array = []
	for s in enemy_mon.moves:
		if int(s["pp"]) > 0:
			usable.append(s)
	if usable.is_empty():
		return {"id": "tackle", "pp": 1, "max_pp": 1}
	return usable[engine.rng.randi() % usable.size()]


func _execute_turn_fight(move_idx: int) -> void:
	var p_slot: Dictionary = player_mon.moves[move_idx]
	var e_slot: Dictionary = _pick_enemy_move()

	var p_prio := int(BattleDB.moves[p_slot["id"]].get("priority", 0))
	var e_prio := int(BattleDB.moves[e_slot["id"]].get("priority", 0))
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
		if not enemy_mon.is_fainted():
			logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
	else:
		logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
		if not player_mon.is_fainted():
			logs.append_array(engine.execute_move(player_mon, enemy_mon, p_slot))

	# End of turn effects (Burn/Poison/Toxic/Shed Skin)
	if not player_mon.is_fainted() and not enemy_mon.is_fainted():
		logs.append_array(engine.end_of_turn_effects(player_mon))
		logs.append_array(engine.end_of_turn_effects(enemy_mon))

	_queue_messages(logs, func(): _check_post_turn())


func _use_item(item_sym: String) -> void:
	var qty := int(bag.get(item_sym, 0))
	if qty <= 0:
		return
	bag[item_sym] = qty - 1
	var logs: Array[String] = []

	if "ball" in item_sym:
		var res := engine.attempt_catch(enemy_mon, item_sym)
		logs.append("Voce lancou uma %s!" % str(res["ball_name"]))
		var shakes := int(res["shakes"])
		if shakes >= 1:
			logs.append("A Pokebola balancou %d vez(es)..." % shakes)
		if bool(res["caught"]):
			logs.append("Capturou! %s foi adicionado ao seu time!" % enemy_mon.nickname)
			if party.size() < 6:
				party.append(enemy_mon)
			else:
				logs.append("(Seu time esta cheio — %s foi enviado ao PC!)" % enemy_mon.nickname)
			_queue_messages(logs, func(): _end_battle("caught"))
			return
		else:
			logs.append("Ah! %s escapou da Pokebola!" % enemy_mon.nickname)
	elif item_sym == "potion":
		var heal := mini(20, player_mon.max_hp - player_mon.hp)
		player_mon.hp += heal
		logs.append("Usou Potion! %s recuperou %d HP!" % [player_mon.nickname, heal])
	elif item_sym == "full_heal":
		player_mon.status = ""
		player_mon.confused_turns = 0
		logs.append("Usou Full Heal! %s foi curado!" % player_mon.nickname)

	# Enemy gets its turn
	if not enemy_mon.is_fainted():
		var e_slot := _pick_enemy_move()
		logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
		logs.append_array(engine.end_of_turn_effects(player_mon))
		logs.append_array(engine.end_of_turn_effects(enemy_mon))

	_queue_messages(logs, func(): _check_post_turn())


func _switch_to(idx: int) -> void:
	var forced := player_mon.is_fainted()
	player_mon = party[idx]
	player_mon.reset_battle_state()
	var logs: Array[String] = ["Vai, %s!" % player_mon.nickname]
	logs.append_array(engine.on_enter_battle(player_mon, enemy_mon))
	if not forced and not enemy_mon.is_fainted():
		var e_slot := _pick_enemy_move()
		logs.append_array(engine.execute_move(enemy_mon, player_mon, e_slot))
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
		logs.append_array(engine.execute_move(enemy_mon, player_mon, _pick_enemy_move()))
		_queue_messages(logs, func(): _check_post_turn())


func _check_post_turn() -> void:
	if enemy_mon.is_fainted():
		var logs: Array[String] = ["%s inimigo desmaiou!" % enemy_mon.nickname]
		if not player_mon.is_fainted():
			var sp: Dictionary = BattleDB.pokemon[enemy_mon.species_id]
			player_mon.add_evs(sp.get("evs", {}))
			var exp_gain := engine.calc_exp_reward(enemy_mon, not is_wild)
			logs.append_array(player_mon.gain_exp(exp_gain))
		_queue_messages(logs, func(): _end_battle("win"))
		return

	if player_mon.is_fainted():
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
	battle_finished.emit(result)
