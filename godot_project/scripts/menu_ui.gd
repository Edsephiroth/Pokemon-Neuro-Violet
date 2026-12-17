class_name OverworldMenuUI
extends Control

signal closed
signal open_pokemon_requested
signal save_requested
signal toggle_audio_requested

var ds_font: Font
var party: Array = []
var bag: Dictionary = {}
var current_map_id: String = "pallet_town"
var bgm_muted: bool = false

# Navigation state: "grid", "bag", "map", "pokedex", "options"
var active_sub: String = "grid"
var cursor_idx: int = 0
var grid_buttons: Array = []

var main_grid_root: Control
var sub_panel: PanelContainer
var sub_title_lbl: Label
var sub_content: VBoxContainer
var objective_lbl: Label
var toast_lbl: Label

const MENU_DEFS := [
	{"id": "pokemon", "label": "POKEMON", "icon": "PKM", "accent": Color(0.90, 0.22, 0.24), "desc": "Ver time, Sumario (Nature, Habilidade, IVs, EVs e golpes)"},
	{"id": "bag",     "label": "BAG",     "icon": "BAG", "accent": Color(0.92, 0.56, 0.14), "desc": "Usar Potions/Full Heals e conferir suas Pokebolas"},
	{"id": "save",    "label": "SAVE",    "icon": "SAV", "accent": Color(0.18, 0.72, 0.88), "desc": "Salvar seu progresso atual no navegador/dispositivo"},
	{"id": "map",     "label": "TOWN MAP","icon": "MAP", "accent": Color(0.20, 0.74, 0.34), "desc": "Ver o mapa da regiao de Kanto e sua localizacao atual"},
	{"id": "pokedex", "label": "POKEDEX", "icon": "DEX", "accent": Color(0.68, 0.26, 0.86), "desc": "Consultar especies de Kanto, Johto e Hoenn no seu time"},
	{"id": "options", "label": "OPTIONS", "icon": "OPT", "accent": Color(0.28, 0.42, 0.86), "desc": "Configurar Som ON/OFF e ver controles de Teclado/Joystick"},
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	_build_layout()
	visible = false


func _pill(bg: Color, border: Color, rad: int = 12, bw: int = 2, px: int = 10, py: int = 6) -> StyleBoxFlat:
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


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	if ds_font:
		l.add_theme_font_override("font", ds_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _build_layout() -> void:
	# Iconic SwSh Crimson Diagonal Backdrop (matches HUD_SS_M.jpeg)
	var bg_base := ColorRect.new()
	bg_base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_base.color = Color(0.95, 0.96, 0.98, 0.96)
	add_child(bg_base)

	var red_band := PanelContainer.new()
	red_band.anchor_left = 0.04
	red_band.anchor_top = 0.0
	red_band.anchor_right = 0.96
	red_band.anchor_bottom = 1.0
	var rb_sb := _pill(Color(0.86, 0.18, 0.28, 0.98), Color(0.72, 0.12, 0.22), 0, 0, 0, 0)
	rb_sb.skew = Vector2(-0.18, 0.0)
	red_band.add_theme_stylebox_override("panel", rb_sb)
	add_child(red_band)

	# Main Circular Icon Grid (matching HUD_SS_M.jpeg)
	main_grid_root = Control.new()
	main_grid_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(main_grid_root)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.anchor_left = 0.12
	grid.anchor_top = 0.10
	grid.anchor_right = 0.88
	grid.anchor_bottom = 0.72
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 18)
	main_grid_root.add_child(grid)

	grid_buttons.clear()
	for i in range(MENU_DEFS.size()):
		var def: Dictionary = MENU_DEFS[i]
		var slot := VBoxContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_theme_constant_override("separation", 4)
		grid.add_child(slot)

		var circle := Button.new()
		circle.custom_minimum_size = Vector2(74, 74)
		circle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		circle.focus_mode = Control.FOCUS_NONE
		circle.text = str(def["icon"])
		if ds_font:
			circle.add_theme_font_override("font", ds_font)
		circle.add_theme_font_size_override("font_size", 18)

		var idx := i
		circle.mouse_entered.connect(func():
			cursor_idx = idx
			_refresh_grid_selection()
		)
		circle.pressed.connect(func():
			cursor_idx = idx
			_refresh_grid_selection()
			_activate_menu_item(str(def["id"]))
		)
		slot.add_child(circle)

		var cap := _lbl(str(def["label"]), 13, Color(1, 1, 1))
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(cap)

		grid_buttons.append({"btn": circle, "def": def})

	# SwSh Bottom Dark Objective Bar
	var obj_panel := PanelContainer.new()
	obj_panel.anchor_left = 0.14
	obj_panel.anchor_top = 0.76
	obj_panel.anchor_right = 0.86
	obj_panel.anchor_bottom = 0.90
	obj_panel.add_theme_stylebox_override("panel", _pill(Color(0.08, 0.10, 0.14, 0.90), Color(0.95, 0.96, 0.98, 0.4), 6, 1, 14, 6))
	main_grid_root.add_child(obj_panel)

	objective_lbl = _lbl("", 14, Color(0.98, 0.99, 1.0))
	objective_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obj_panel.add_child(objective_lbl)

	# Bottom Footer Strip (A Confirmar | B / Esc Fechar)
	var footer := PanelContainer.new()
	footer.anchor_left = 0.0
	footer.anchor_top = 0.92
	footer.anchor_right = 1.0
	footer.anchor_bottom = 1.0
	footer.add_theme_stylebox_override("panel", _pill(Color(0.06, 0.08, 0.12, 0.96), Color(0.06, 0.08, 0.12), 0, 0, 14, 2))
	add_child(footer)

	var frow := HBoxContainer.new()
	footer.add_child(frow)
	toast_lbl = _lbl("Setas/Stick: Mover  |  Z/A: Confirmar  |  Esc/X/B: Fechar", 12, Color(0.92, 0.95, 1.0))
	toast_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frow.add_child(toast_lbl)

	var close_btn := Button.new()
	close_btn.text = "Fechar [Esc]"
	close_btn.focus_mode = Control.FOCUS_NONE
	if ds_font:
		close_btn.add_theme_font_override("font", ds_font)
	close_btn.add_theme_font_size_override("font_size", 12)
	close_btn.add_theme_stylebox_override("normal", _pill(Color(0.24, 0.28, 0.36), Color(1, 1, 1, 0.8), 6, 1, 8, 2))
	close_btn.pressed.connect(func():
		if active_sub != "grid":
			_show_grid()
		else:
			_close()
	)
	frow.add_child(close_btn)

	# Subscreen Panel (Bag / Town Map / Pokedex / Options)
	sub_panel = PanelContainer.new()
	sub_panel.anchor_left = 0.08
	sub_panel.anchor_top = 0.06
	sub_panel.anchor_right = 0.92
	sub_panel.anchor_bottom = 0.90
	sub_panel.visible = false
	sub_panel.add_theme_stylebox_override("panel", _pill(Color(0.96, 0.97, 0.99, 0.98), Color(0.12, 0.16, 0.24), 10, 3, 14, 10))
	add_child(sub_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sub_panel.add_child(sv)

	var s_head := HBoxContainer.new()
	sv.add_child(s_head)
	sub_title_lbl = _lbl("BAG", 18, Color(0.10, 0.14, 0.22))
	sub_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_head.add_child(sub_title_lbl)

	var back_sub := Button.new()
	back_sub.text = "< Voltar [B]"
	back_sub.focus_mode = Control.FOCUS_NONE
	if ds_font:
		back_sub.add_theme_font_override("font", ds_font)
	back_sub.add_theme_font_size_override("font_size", 13)
	back_sub.add_theme_stylebox_override("normal", _pill(Color(0.12, 0.16, 0.24), Color(1, 1, 1, 0.8), 8, 1, 10, 3))
	back_sub.pressed.connect(_show_grid)
	s_head.add_child(back_sub)

	sv.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(scroll)

	sub_content = VBoxContainer.new()
	sub_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_content.add_theme_constant_override("separation", 6)
	scroll.add_child(sub_content)


func open(p_party: Array, p_bag: Dictionary, map_id: String, is_muted: bool) -> void:
	party = p_party
	bag = p_bag
	current_map_id = map_id
	bgm_muted = is_muted
	cursor_idx = 0
	visible = true
	_show_grid()


func _close() -> void:
	visible = false
	closed.emit()


func _show_grid() -> void:
	active_sub = "grid"
	main_grid_root.visible = true
	sub_panel.visible = false
	_refresh_grid_selection()


func _refresh_grid_selection() -> void:
	for i in range(grid_buttons.size()):
		var entry: Dictionary = grid_buttons[i]
		var btn: Button = entry["btn"]
		var def: Dictionary = entry["def"]
		var acc: Color = def["accent"]
		if i == cursor_idx:
			btn.text = "> " + str(def["icon"])
			btn.add_theme_color_override("font_color", Color(0.35, 0.90, 1.0))
			btn.add_theme_stylebox_override("normal", _pill(Color(0.06, 0.08, 0.12, 1.0), Color(1, 1, 1), 37, 3, 6, 6))
			objective_lbl.text = "%s — %s" % [str(def["label"]), str(def["desc"])]
		else:
			btn.text = str(def["icon"])
			btn.add_theme_color_override("font_color", acc)
			btn.add_theme_stylebox_override("normal", _pill(Color(0.98, 0.99, 1.0, 1.0), acc, 37, 2, 6, 6))


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("cancel") or event.is_action_pressed("open_menu"):
		if active_sub != "grid":
			_show_grid()
		else:
			_close()
		get_viewport().set_input_as_handled()
		return

	if active_sub == "grid":
		if event.is_action_pressed("move_right"):
			cursor_idx = (cursor_idx + 1) % MENU_DEFS.size()
			_refresh_grid_selection()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("move_left"):
			cursor_idx = (cursor_idx - 1 + MENU_DEFS.size()) % MENU_DEFS.size()
			_refresh_grid_selection()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("move_down") or event.is_action_pressed("move_up"):
			cursor_idx = (cursor_idx + 3) % MENU_DEFS.size()
			_refresh_grid_selection()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("interact"):
			_activate_menu_item(str(MENU_DEFS[cursor_idx]["id"]))
			get_viewport().set_input_as_handled()


func _activate_menu_item(id: String) -> void:
	match id:
		"pokemon":
			visible = false
			open_pokemon_requested.emit()
		"bag":
			_open_bag_sub()
		"save":
			save_requested.emit()
			objective_lbl.text = "PROGRESSO SALVO! Seu time, Bag e localizacao foram guardados."
		"map":
			_open_map_sub()
		"pokedex":
			_open_pokedex_sub()
		"options":
			_open_options_sub()


func _clear_sub() -> void:
	for c in sub_content.get_children():
		c.queue_free()


func _open_bag_sub() -> void:
	active_sub = "bag"
	main_grid_root.visible = false
	sub_panel.visible = true
	sub_title_lbl.text = "BAG (MOCHILA)"
	_clear_sub()

	sub_content.add_child(_lbl("Toque em Potion ou Full Heal para curar o 1o Pokemon ferido do seu time:", 13, Color(0.25, 0.30, 0.40)))
	for sym in ["poke_ball", "great_ball", "ultra_ball", "master_ball", "potion", "full_heal"]:
		var qty := int(bag.get(sym, 0))
		var it: Dictionary = BattleDB.items.get(sym, {"name": sym})
		var row := HBoxContainer.new()
		sub_content.add_child(row)
		var lbl := _lbl("%s   (x%d)" % [str(it["name"]), qty], 15, Color(0.10, 0.14, 0.22))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		if (sym == "potion" or sym == "full_heal") and qty > 0:
			var b := Button.new()
			b.text = "Usar"
			b.focus_mode = Control.FOCUS_NONE
			if ds_font: b.add_theme_font_override("font", ds_font)
			b.add_theme_font_size_override("font_size", 13)
			b.add_theme_stylebox_override("normal", _pill(Color(0.18, 0.66, 0.42), Color(1, 1, 1), 10, 1, 12, 3))
			var s_copy: String = sym
			b.pressed.connect(func():
				for m in party:
					if s_copy == "potion" and m.hp < m.max_hp and not m.is_fainted():
						m.hp = mini(m.max_hp, m.hp + 20)
						bag[s_copy] = int(bag[s_copy]) - 1
						_open_bag_sub()
						return
					elif s_copy == "full_heal" and m.status != "":
						m.status = ""
						bag[s_copy] = int(bag[s_copy]) - 1
						_open_bag_sub()
						return
			)
			row.add_child(b)


func _open_map_sub() -> void:
	active_sub = "map"
	main_grid_root.visible = false
	sub_panel.visible = true
	sub_title_lbl.text = "TOWN MAP — REGIAO DE KANTO"
	_clear_sub()

	var areas := [
		{"id": "viridian_city", "name": "Cidade de Viridian", "info": "Centro Pokemon, Poke Mart, Ginasio e Escola de Treinadores"},
		{"id": "route_1",       "name": "Rota 1",             "info": "Degraus pulaveis + Pokemon de Kanto, Johto e Hoenn"},
		{"id": "pallet_town",   "name": "Cidade de Pallet",   "info": "Sua cidade natal e Laboratorio do Prof. Carvalho"},
	]
	for a in areas:
		var is_here: bool = (str(a["id"]) == current_map_id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _pill(Color(0.88, 0.22, 0.30) if is_here else Color(0.88, 0.92, 0.96), Color(0.14, 0.18, 0.26), 10, 2, 12, 6))
		sub_content.add_child(card)
		var txt := ("%s  [VOCE ESTA AQUI]\n%s" if is_here else "%s\n%s") % [str(a["name"]), str(a["info"])]
		card.add_child(_lbl(txt, 14, Color(1, 1, 1) if is_here else Color(0.14, 0.18, 0.26)))


func _open_pokedex_sub() -> void:
	active_sub = "pokedex"
	main_grid_root.visible = false
	sub_panel.visible = true
	sub_title_lbl.text = "POKEDEX (TIME ATUAL: %d)" % party.size()
	_clear_sub()

	for m in party:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _pill(Color(0.92, 0.95, 0.99), Color(0.24, 0.44, 0.72), 10, 2, 10, 5))
		sub_content.add_child(card)
		var sh := " [SHINY]" if m.shiny else ""
		var t_str := "/".join(m.types).to_upper()
		card.add_child(_lbl("#%03d %s%s  |  Tipo: %s  |  Nv.%d  |  HP %d/%d" % [m.dex_id, m.nickname, sh, t_str, m.level, m.hp, m.max_hp], 14, Color(0.10, 0.14, 0.22)))


func _open_options_sub() -> void:
	active_sub = "options"
	main_grid_root.visible = false
	sub_panel.visible = true
	sub_title_lbl.text = "OPTIONS & CONTROLES"
	_clear_sub()

	var audio_btn := Button.new()
	audio_btn.text = "Musica / Som: " + ("DESLIGADO" if bgm_muted else "LIGADO")
	audio_btn.focus_mode = Control.FOCUS_NONE
	if ds_font: audio_btn.add_theme_font_override("font", ds_font)
	audio_btn.add_theme_font_size_override("font_size", 15)
	audio_btn.add_theme_stylebox_override("normal", _pill(Color(0.16, 0.44, 0.74), Color(1, 1, 1), 10, 2, 12, 6))
	audio_btn.pressed.connect(func():
		bgm_muted = not bgm_muted
		toggle_audio_requested.emit()
		_open_options_sub()
	)
	sub_content.add_child(audio_btn)

	sub_content.add_child(_lbl(
		"CONTROLES:\n"
		+ "- Teclado: WASD / Setas (Mover) | Z / Enter / Espaco (A) | X (Correr/Voltar) | Esc / M (Menu)\n"
		+ "- Joystick / Gamepad: D-Pad / Analogico (Mover) | A (Confirmar) | B (Correr/Voltar) | Start / Y (Menu)\n"
		+ "- Android / Touch: D-Pad virtual, botoes A/B e botoes Menu/Bag/Batalha no topo.",
		13, Color(0.14, 0.18, 0.26)
	))
