class_name OverworldMenuUI
extends Control

signal closed
signal open_pokemon_requested
signal open_pokedex_requested
signal open_town_map_requested
signal open_trainer_card_requested
signal save_requested
signal toggle_audio_requested
signal toggle_exp_share_requested
signal pokedex_updated(dex_id: int, is_caught: bool)
signal evolution_requested(old_dex_id: int, old_name: String, new_dex_id: int, new_name: String, is_shiny: bool)

var ds_font: Font
var party: Array = []
var bag: Dictionary = {}
var current_zone_id: String = "pallet_town"
var bgm_muted: bool = false
var exp_share_on: bool = false

# Navigation state: "grid", "bag", "options", "debug"
var active_sub: String = "grid"
var active_bag_tab: String = "ball"
var active_debug_tab: String = "pokemon"
var debug_pkm_search: String = ""
var debug_item_search: String = ""
var debug_pkm_level: int = 15
var debug_pkm_shiny: bool = false
var debug_item_cat: String = "ball"

var cursor_idx: int = 0
var grid_buttons: Array = []

var main_grid_root: Control
var sub_dim: ColorRect
var sub_panel: PanelContainer
var sub_title_lbl: Label
var sub_tabs_bar: HBoxContainer
var sub_content: VBoxContainer
var objective_lbl: Label
var toast_lbl: Label

const MENU_DEFS := [
	{"id": "pokemon", "label": "POKEMON",  "icon": "PKM", "accent": Color(0.90, 0.22, 0.24), "desc": "Ver time, Sumario (Nature, Habilidade, Item, IVs, EVs e golpes)"},
	{"id": "bag",     "label": "BAG",      "icon": "BAG", "accent": Color(0.92, 0.56, 0.14), "desc": "Pokebolas, Cura, Pedras, Placas, Mega Stones, Berries, Held, TMs/HMs e Key Items"},
	{"id": "pokedex", "label": "POKEDEX",  "icon": "DEX", "accent": Color(0.68, 0.26, 0.86), "desc": "Pokedex oficial com descricoes, peso, altura, cor, pegada e som"},
	{"id": "map",     "label": "TOWN MAP", "icon": "MAP", "accent": Color(0.20, 0.74, 0.34), "desc": "Mapa interativo de Kanto com seletor controlado pelo jogador"},
	{"id": "trainer", "label": "TRAINER",  "icon": "TRN", "accent": Color(0.88, 0.28, 0.42), "desc": "Cartao de Treinador: foto, nome, insignias, dinheiro, inicio e Pokedex"},
	{"id": "save",    "label": "SAVE",     "icon": "SAV", "accent": Color(0.18, 0.72, 0.88), "desc": "Salvar seu progresso, time, itens e Pokedex"},
	{"id": "options", "label": "OPTIONS",  "icon": "OPT", "accent": Color(0.28, 0.42, 0.86), "desc": "Configurar Som ON/OFF, Exp. Share e controles"},
	{"id": "debug",   "label": "DEBUG",    "icon": "DBG", "accent": Color(0.16, 0.18, 0.24), "desc": "Menu Debug: pegar qualquer Pokemon (1-807) e qualquer um dos 932 Itens"},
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


func _style_btn(b: Button, bg: Color, border: Color, fg: Color = Color(1, 1, 1), rad: int = 10, bw: int = 2, px: int = 10, py: int = 4) -> void:
	var n := _pill(bg, border, rad, bw, px, py)
	var h := _pill(bg.lightened(0.10), Color(1, 1, 1), rad, bw, px, py)
	var p := _pill(bg.darkened(0.12), Color(1, 1, 1), rad, bw, px, py)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	if ds_font:
		l.add_theme_font_override("font", ds_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _build_layout() -> void:
	# Iconic SwSh Crimson Diagonal Backdrop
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

	# Main Circular Icon Grid (4x2 symmetric SwSh grid)
	main_grid_root = Control.new()
	main_grid_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(main_grid_root)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.anchor_left = 0.09
	grid.anchor_top = 0.09
	grid.anchor_right = 0.91
	grid.anchor_bottom = 0.72
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 16)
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
		circle.custom_minimum_size = Vector2(72, 72)
		circle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		circle.focus_mode = Control.FOCUS_NONE
		circle.text = str(def["icon"])
		if ds_font:
			circle.add_theme_font_override("font", ds_font)
		circle.add_theme_font_size_override("font_size", 17)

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
	obj_panel.anchor_left = 0.12
	obj_panel.anchor_top = 0.75
	obj_panel.anchor_right = 0.88
	obj_panel.anchor_bottom = 0.89
	obj_panel.add_theme_stylebox_override("panel", _pill(Color(0.08, 0.10, 0.14, 0.90), Color(0.95, 0.96, 0.98, 0.4), 6, 1, 14, 6))
	main_grid_root.add_child(obj_panel)

	objective_lbl = _lbl("", 14, Color(0.98, 0.99, 1.0))
	objective_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obj_panel.add_child(objective_lbl)

	# Bottom Footer Strip
	var footer := PanelContainer.new()
	footer.anchor_left = 0.0
	footer.anchor_top = 0.91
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
	_style_btn(close_btn, Color(0.24, 0.28, 0.36), Color(1, 1, 1, 0.8), Color(1, 1, 1), 6, 1, 8, 2)
	close_btn.pressed.connect(func():
		if active_sub != "grid":
			_show_grid()
		else:
			_close()
	)
	frow.add_child(close_btn)

	# Darkened backdrop behind the Bag / Subscreen (dims the menu behind it)
	sub_dim = ColorRect.new()
	sub_dim.anchor_left = 0.0
	sub_dim.anchor_top = 0.0
	sub_dim.anchor_right = 1.0
	sub_dim.anchor_bottom = 0.91
	sub_dim.color = Color(0.0, 0.0, 0.0, 0.62)
	sub_dim.visible = false
	sub_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(sub_dim)

	# Subscreen Panel (Bag / Options / Debug — docked flush to the LEFT wall!)
	sub_panel = PanelContainer.new()
	sub_panel.anchor_left = 0.0
	sub_panel.anchor_top = 0.04
	sub_panel.anchor_right = 0.84
	sub_panel.anchor_bottom = 0.90
	sub_panel.visible = false
	if ResourceLoader.exists("res://assets/ui/psdk/bag_win_info.png"):
		var bsb := StyleBoxTexture.new()
		bsb.texture = load("res://assets/ui/psdk/bag_win_info.png")
		bsb.content_margin_left = 14
		bsb.content_margin_right = 16
		bsb.content_margin_top = 12
		bsb.content_margin_bottom = 12
		sub_panel.add_theme_stylebox_override("panel", bsb)
	else:
		sub_panel.add_theme_stylebox_override("panel", _pill(Color(0.96, 0.97, 0.99, 0.99), Color(0.12, 0.16, 0.24), 10, 3, 12, 8))
	add_child(sub_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 5)
	sub_panel.add_child(sv)

	var s_head := HBoxContainer.new()
	s_head.add_theme_constant_override("separation", 8)
	sv.add_child(s_head)

	if ResourceLoader.exists("res://assets/ui/psdk/bag_sprite.png"):
		var bag_ic := TextureRect.new()
		bag_ic.texture = load("res://assets/ui/psdk/bag_sprite.png")
		bag_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bag_ic.custom_minimum_size = Vector2(28, 28)
		bag_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bag_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		s_head.add_child(bag_ic)

	sub_title_lbl = _lbl("BAG", 18, Color(0.98, 0.99, 1.0))
	sub_title_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.14))
	sub_title_lbl.add_theme_constant_override("outline_size", 3)
	sub_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_head.add_child(sub_title_lbl)

	var back_sub := Button.new()
	back_sub.text = "< Voltar [B]"
	back_sub.focus_mode = Control.FOCUS_NONE
	if ds_font:
		back_sub.add_theme_font_override("font", ds_font)
	back_sub.add_theme_font_size_override("font_size", 13)
	_style_btn(back_sub, Color(0.12, 0.16, 0.24), Color(1, 1, 1, 0.8), Color(1, 1, 1), 8, 1, 10, 3)
	back_sub.pressed.connect(_show_grid)
	s_head.add_child(back_sub)

	sub_tabs_bar = HBoxContainer.new()
	sub_tabs_bar.add_theme_constant_override("separation", 4)
	sv.add_child(sub_tabs_bar)

	sv.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(scroll)

	sub_content = VBoxContainer.new()
	sub_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_content.add_theme_constant_override("separation", 5)
	scroll.add_child(sub_content)


func open(p_party: Array, p_bag: Dictionary, zone_id: String, is_muted: bool, is_exp_share: bool = false) -> void:
	party = p_party
	bag = p_bag
	current_zone_id = zone_id
	bgm_muted = is_muted
	exp_share_on = is_exp_share
	cursor_idx = 0
	visible = true
	sub_panel.visible = false
	sub_dim.visible = false
	_show_grid()
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.15)


func _animate_sub_in() -> void:
	main_grid_root.visible = true
	sub_dim.visible = true
	sub_dim.modulate.a = 0.0
	sub_panel.visible = true
	sub_panel.modulate.a = 1.0
	var slide_w := maxf(540.0, get_viewport_rect().size.x * 0.86)
	sub_panel.offset_left = -slide_w
	sub_panel.offset_right = -slide_w
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sub_dim, "modulate:a", 1.0, 0.22)
	tw.tween_property(sub_panel, "offset_left", 0.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(sub_panel, "offset_right", 0.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _close() -> void:
	sub_panel.visible = false
	sub_dim.visible = false
	visible = false
	closed.emit()


func _show_grid() -> void:
	var was_sub := (active_sub != "grid" and sub_panel.visible)
	active_sub = "grid"
	main_grid_root.visible = true
	_refresh_grid_selection()
	if was_sub:
		var slide_w := maxf(540.0, get_viewport_rect().size.x * 0.86)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sub_dim, "modulate:a", 0.0, 0.20)
		tw.tween_property(sub_panel, "offset_left", -slide_w, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(sub_panel, "offset_right", -slide_w, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(func():
			if active_sub == "grid":
				sub_panel.visible = false
				sub_dim.visible = false
				sub_panel.offset_left = 0.0
				sub_panel.offset_right = 0.0
		)
	else:
		sub_panel.visible = false
		sub_dim.visible = false
		sub_panel.offset_left = 0.0
		sub_panel.offset_right = 0.0


func _refresh_grid_selection() -> void:
	# FIX FOR BUG REPORT: Override normal, hover, pressed, AND focus StyleBoxes so
	# circular SwSh buttons NEVER revert to Godot's default gray square on hover/click!
	for i in range(grid_buttons.size()):
		var entry: Dictionary = grid_buttons[i]
		var btn: Button = entry["btn"]
		var def: Dictionary = entry["def"]
		var acc: Color = def["accent"]
		if i == cursor_idx:
			btn.text = "> " + str(def["icon"])
			var sel_sb := _pill(Color(0.06, 0.08, 0.12, 1.0), Color(1, 1, 1), 36, 3, 4, 4)
			var sel_press := _pill(Color(0.14, 0.18, 0.26, 1.0), Color(0.35, 0.90, 1.0), 36, 3, 4, 4)
			btn.add_theme_stylebox_override("normal", sel_sb)
			btn.add_theme_stylebox_override("hover", sel_sb)
			btn.add_theme_stylebox_override("pressed", sel_press)
			btn.add_theme_stylebox_override("focus", sel_sb)
			btn.add_theme_color_override("font_color", Color(0.35, 0.90, 1.0))
			btn.add_theme_color_override("font_hover_color", Color(0.35, 0.90, 1.0))
			btn.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
			objective_lbl.text = "%s — %s" % [str(def["label"]), str(def["desc"])]
		else:
			btn.text = str(def["icon"])
			var norm_sb := _pill(Color(0.98, 0.99, 1.0, 1.0), acc, 36, 2, 4, 4)
			btn.add_theme_stylebox_override("normal", norm_sb)
			btn.add_theme_stylebox_override("hover", norm_sb)
			btn.add_theme_stylebox_override("pressed", norm_sb)
			btn.add_theme_stylebox_override("focus", norm_sb)
			btn.add_theme_color_override("font_color", acc)
			btn.add_theme_color_override("font_hover_color", acc)
			btn.add_theme_color_override("font_pressed_color", acc)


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
			cursor_idx = (cursor_idx + 4) % MENU_DEFS.size()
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
			_open_bag_sub(active_bag_tab)
			_animate_sub_in()
		"pokedex":
			visible = false
			open_pokedex_requested.emit()
		"map":
			visible = false
			open_town_map_requested.emit()
		"trainer":
			visible = false
			open_trainer_card_requested.emit()
		"save":
			save_requested.emit()
			objective_lbl.text = "PROGRESSO SALVO! Time, Bag, Key Items e Pokedex guardados."
		"options":
			_open_options_sub()
			_animate_sub_in()
		"debug":
			_open_debug_sub(active_debug_tab)
			_animate_sub_in()


func _clear_sub() -> void:
	for c in sub_tabs_bar.get_children():
		c.queue_free()
	for c in sub_content.get_children():
		c.queue_free()


func _add_tab_btn(label: String, is_active: bool, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	if ds_font:
		b.add_theme_font_override("font", ds_font)
	b.add_theme_font_size_override("font_size", 12)
	var bg := Color(0.86, 0.18, 0.28) if is_active else Color(0.24, 0.30, 0.40)
	_style_btn(b, bg, Color(1, 1, 1, 0.8), Color(1, 1, 1), 8, 1, 8, 3)
	b.pressed.connect(cb)
	sub_tabs_bar.add_child(b)


# ======================================================================
# FULL BAG (Balls, Cura, Evolucao, Placas/Mega, Held/Berries, TMs/HMs, Key)
# ======================================================================
func _open_bag_sub(tab: String = "ball", feedback: String = "") -> void:
	active_sub = "bag"
	active_bag_tab = tab
	main_grid_root.visible = true
	sub_dim.visible = true
	sub_panel.visible = true
	sub_title_lbl.text = "BAG (MOCHILA)"
	_clear_sub()

	var tabs := [
		["ball", "Pokébolas"],
		["medicine", "Cura"],
		["evo", "Evolução"],
		["held", "Equipáveis / Mega"],
		["tm", "TMs / HMs"],
		["key", "Itens-Chave"],
	]
	for t in tabs:
		var tid: String = str(t[0])
		_add_tab_btn(str(t[1]), tid == tab, func(): _open_bag_sub(tid))

	if feedback != "":
		var fb := PanelContainer.new()
		fb.add_theme_stylebox_override("panel", _pill(Color(0.14, 0.56, 0.34), Color(1, 1, 1), 6, 1, 10, 4))
		fb.add_child(_lbl(feedback, 13, Color(1, 1, 1)))
		sub_content.add_child(fb)

	var matching: Array[String] = []
	for sym in bag.keys():
		if int(bag[sym]) <= 0:
			continue
		var it: Dictionary = BattleDB.items.get(sym, {})
		var cat := str(it.get("category", ""))
		if tab == "evo" and (cat == "stone" or cat == "evo_item"):
			matching.append(str(sym))
		elif tab == "held" and (cat == "held" or cat == "plate" or cat == "mega" or cat == "berry"):
			matching.append(str(sym))
		elif cat == tab:
			matching.append(str(sym))
	matching.sort()

	if matching.is_empty():
		sub_content.add_child(_lbl("Nenhum item nesta categoria. Use o menu DEBUG para testar qualquer item!", 13, Color(0.32, 0.36, 0.44)))
		return

	for sym in matching:
		var qty := int(bag.get(sym, 0))
		var it: Dictionary = BattleDB.items.get(sym, {"name": sym, "desc": ""})
		var card := PanelContainer.new()
		if ResourceLoader.exists("res://assets/ui/psdk/bag_btn_list.png"):
			var csb := StyleBoxTexture.new()
			csb.texture = load("res://assets/ui/psdk/bag_btn_list.png")
			csb.content_margin_left = 12
			csb.content_margin_right = 18
			csb.content_margin_top = 8
			csb.content_margin_bottom = 10
			card.add_theme_stylebox_override("panel", csb)
		else:
			card.add_theme_stylebox_override("panel", _pill(Color(0.92, 0.94, 0.98), Color(0.76, 0.80, 0.88), 8, 1, 8, 4))
		sub_content.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var ic_tex := BattleDB.get_item_icon(sym)
		if ic_tex != null:
			var ic := TextureRect.new()
			ic.texture = ic_tex
			ic.custom_minimum_size = Vector2(24, 24)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(ic)

		var title_txt := str(it["name"])
		if tab == "tm" and it.has("move"):
			var mv_name := str(BattleDB.moves.get(str(it["move"]), {"name": str(it["move"])})["name"])
			title_txt += " (%s)" % mv_name
		var info_col := VBoxContainer.new()
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info_col)
		var tl := _lbl("%s   x%d" % [title_txt, qty], 15, Color(0.98, 0.99, 1.0))
		tl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.12))
		tl.add_theme_constant_override("outline_size", 3)
		info_col.add_child(tl)
		var desc_s := str(it.get("desc", "")).strip_edges()
		if desc_s != "":
			var dl := _lbl(desc_s, 13, Color(0.88, 0.93, 1.0))
			dl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.12))
			dl.add_theme_constant_override("outline_size", 2)
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info_col.add_child(dl)

		var sym_copy: String = sym
		if tab == "key":
			var is_active_key := (sym_copy == "exp_share" and exp_share_on)
			var kb := Button.new()
			kb.text = "LIGADO" if is_active_key else "DESLIGADO"
			kb.focus_mode = Control.FOCUS_NONE
			if ds_font: kb.add_theme_font_override("font", ds_font)
			kb.add_theme_font_size_override("font_size", 13)
			_style_btn(kb, Color(0.16, 0.64, 0.36) if is_active_key else Color(0.42, 0.46, 0.54), Color(1, 1, 1), Color(1, 1, 1), 8, 1, 10, 3)
			kb.pressed.connect(func():
				if sym_copy == "exp_share":
					exp_share_on = not exp_share_on
					toggle_exp_share_requested.emit()
					_open_bag_sub("key", "Exp. Share %s!" % ("LIGADO (todo o time ganha EXP)" if exp_share_on else "DESLIGADO"))
			)
			row.add_child(kb)
		elif tab in ["medicine", "evo", "held", "tm"]:
			var ub := Button.new()
			ub.text = "Equipar" if tab == "held" else ("Ensinar" if tab == "tm" else "Usar")
			ub.focus_mode = Control.FOCUS_NONE
			if ds_font: ub.add_theme_font_override("font", ds_font)
			ub.add_theme_font_size_override("font_size", 12)
			_style_btn(ub, Color(0.18, 0.58, 0.42), Color(1, 1, 1), Color(1, 1, 1), 8, 1, 10, 3)
			ub.pressed.connect(func(): _open_item_target_picker(sym_copy, tab))
			row.add_child(ub)


func _open_item_target_picker(item_sym: String, return_tab: String) -> void:
	var it: Dictionary = BattleDB.items.get(item_sym, {"name": item_sym})
	sub_title_lbl.text = "ESCOLHA O POKEMON — %s" % str(it["name"]).to_upper()
	_clear_sub()

	var back_b := Button.new()
	back_b.text = "< Voltar para Bag"
	back_b.focus_mode = Control.FOCUS_NONE
	if ds_font: back_b.add_theme_font_override("font", ds_font)
	back_b.add_theme_font_size_override("font_size", 12)
	_style_btn(back_b, Color(0.24, 0.30, 0.40), Color(1, 1, 1), Color(1, 1, 1), 8, 1, 10, 3)
	back_b.pressed.connect(func(): _open_bag_sub(return_tab))
	sub_tabs_bar.add_child(back_b)

	for i in range(party.size()):
		var m: PokemonInstance = party[i]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _pill(Color(0.92, 0.95, 0.99), Color(0.24, 0.44, 0.72), 8, 1, 8, 5))
		sub_content.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var spr := TextureRect.new()
		spr.texture = load(m.get_sprite_path(false))
		spr.custom_minimum_size = Vector2(32, 32)
		spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(spr)

		var status_hint := ""
		var can_use := true
		if return_tab == "evo":
			var evo_t := m.can_evolve_with_item(item_sym)
			if evo_t != "":
				status_hint = " -> EVOLUI para %s!" % str(BattleDB.pokemon[evo_t]["name"])
			else:
				status_hint = " (Incompativel)"
				can_use = false
		elif return_tab == "tm":
			var mv_sym := str(it.get("move", ""))
			if m.can_learn_tm(mv_sym):
				status_hint = " (Pode aprender!)"
			else:
				status_hint = " (Nao aprende / Ja sabe)"
				can_use = false
		elif return_tab == "held":
			status_hint = (" [Segurando: %s]" % str(BattleDB.items.get(m.held_item, {"name": m.held_item})["name"])) if m.held_item != "" else " [Sem item]"

		var lbl := _lbl("%s %s Nv.%d  HP %d/%d%s" % [m.nickname, m.get_gender_symbol(), m.level, m.hp, m.max_hp, status_hint], 13, Color(0.10, 0.14, 0.22))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var m_ref: PokemonInstance = m
		var act_b := Button.new()
		act_b.text = "Confirmar" if can_use else "---"
		act_b.disabled = not can_use
		act_b.focus_mode = Control.FOCUS_NONE
		if ds_font: act_b.add_theme_font_override("font", ds_font)
		act_b.add_theme_font_size_override("font_size", 12)
		_style_btn(act_b, Color(0.16, 0.62, 0.36) if can_use else Color(0.60, 0.64, 0.70), Color(1, 1, 1), Color(1, 1, 1), 8, 1, 10, 3)
		act_b.pressed.connect(func(): _apply_bag_item_to_mon(item_sym, return_tab, m_ref))
		row.add_child(act_b)


func _apply_bag_item_to_mon(item_sym: String, tab: String, m: PokemonInstance) -> void:
	var it: Dictionary = BattleDB.items.get(item_sym, {"name": item_sym})
	if tab == "medicine":
		if item_sym == "rare_candy":
			if m.level >= 100:
				_open_bag_sub(tab, "%s ja esta no nivel maximo!" % m.nickname)
				return
			bag[item_sym] = int(bag[item_sym]) - 1
			var prev_id := m.dex_id
			var prev_nm := m.nickname
			var logs := m.level_up_once()
			if m.dex_id != prev_id:
				pokedex_updated.emit(m.dex_id, true)
				visible = false
				evolution_requested.emit(prev_id, prev_nm, m.dex_id, m.nickname, m.shiny)
				return
			_open_bag_sub(tab, " | ".join(logs))
			return
		elif item_sym == "revive" or item_sym == "max_revive":
			if not m.is_fainted():
				_open_bag_sub(tab, "%s nao esta desmaiado!" % m.nickname)
				return
			m.hp = m.max_hp if item_sym == "max_revive" else maxi(1, int(floor(float(m.max_hp) * 0.5)))
			bag[item_sym] = int(bag[item_sym]) - 1
			_open_bag_sub(tab, "%s foi revivido!" % m.nickname)
			return
		elif item_sym == "full_restore" or item_sym == "max_potion":
			m.hp = m.max_hp
			if item_sym == "full_restore":
				m.status = ""
			bag[item_sym] = int(bag[item_sym]) - 1
			_open_bag_sub(tab, "%s foi totalmente curado!" % m.nickname)
			return
		elif int(it.get("hp_count", 0)) > 0:
			m.hp = mini(m.max_hp, m.hp + int(it["hp_count"]))
			bag[item_sym] = int(bag[item_sym]) - 1
			_open_bag_sub(tab, "%s recuperou HP!" % m.nickname)
			return
		else:
			m.status = ""
			bag[item_sym] = int(bag[item_sym]) - 1
			_open_bag_sub(tab, "Status de %s curado!" % m.nickname)
			return
	elif tab == "evo":
		var target := m.can_evolve_with_item(item_sym)
		if target != "":
			bag[item_sym] = int(bag[item_sym]) - 1
			var prev_id := m.dex_id
			var prev_nm := m.nickname
			m.evolve_to(target)
			pokedex_updated.emit(m.dex_id, true)
			visible = false
			evolution_requested.emit(prev_id, prev_nm, m.dex_id, m.nickname, m.shiny)
			return
	elif tab == "held":
		if m.held_item != "":
			bag[m.held_item] = int(bag.get(m.held_item, 0)) + 1
		m.held_item = item_sym
		bag[item_sym] = int(bag[item_sym]) - 1
		_open_bag_sub(tab, "%s agora esta segurando %s!" % [m.nickname, str(it["name"])])
		return
	elif tab == "tm":
		var mv_sym := str(it.get("move", ""))
		if m.moves.size() < 4:
			var msg := m.teach_move(mv_sym, -1)
			_open_bag_sub(tab, msg)
		else:
			_open_tm_replace_picker(mv_sym, m)


func _open_tm_replace_picker(move_sym: String, m: PokemonInstance) -> void:
	var mv_name := str(BattleDB.moves.get(move_sym, {"name": move_sym})["name"])
	sub_title_lbl.text = "ESQUECER QUAL GOLPE PARA APRENDER %s?" % mv_name.to_upper()
	_clear_sub()
	for i in range(m.moves.size()):
		var slot: Dictionary = m.moves[i]
		var md: Dictionary = BattleDB.moves.get(str(slot["id"]), {"name": str(slot["id"]), "type": "normal"})
		var b := Button.new()
		b.text = "Substituir: %s [%s]" % [str(md["name"]), str(md["type"]).to_upper()]
		b.focus_mode = Control.FOCUS_NONE
		if ds_font: b.add_theme_font_override("font", ds_font)
		b.add_theme_font_size_override("font_size", 14)
		_style_btn(b, BattleDB.get_type_color(str(md["type"])), Color(1, 1, 1), Color(1, 1, 1), 8, 1, 12, 6)
		var idx := i
		b.pressed.connect(func():
			var msg := m.teach_move(move_sym, idx)
			_open_bag_sub("tm", msg)
		)
		sub_content.add_child(b)


# ======================================================================
# DEBUG MENU (Spawn ANY Pokémon 1..807 + Give ANY Item!)
# ======================================================================
func _open_debug_sub(tab: String = "pokemon", feedback: String = "") -> void:
	active_sub = "debug"
	active_debug_tab = tab
	main_grid_root.visible = false
	sub_panel.visible = true
	sub_title_lbl.text = "MENU DEBUG — QUALQUER POKEMON & ITENS"
	_clear_sub()

	_add_tab_btn("Pegar Pokemon (1-807)", tab == "pokemon", func(): _open_debug_sub("pokemon"))
	_add_tab_btn("Pegar Itens", tab == "items", func(): _open_debug_sub("items"))
	_add_tab_btn("Kit Completo Debug!", false, func():
		bag["exp_share"] = 1
		for k in ["poke_ball", "great_ball", "ultra_ball", "master_ball", "quick_ball", "potion", "super_potion", "hyper_potion", "full_restore", "revive", "full_heal", "rare_candy"]:
			bag[k] = maxi(int(bag.get(k, 0)), 20)
		for st in ["fire_stone", "water_stone", "thunder_stone", "leaf_stone", "moon_stone", "sun_stone", "shiny_stone", "dusk_stone", "dawn_stone", "ice_stone", "linking_cord", "metal_coat", "kings_rock"]:
			bag[st] = maxi(int(bag.get(st, 0)), 5)
		for hi in ["leftovers", "oran_berry", "sitrus_berry", "choice_band", "choice_specs", "life_orb", "focus_sash", "eviolite", "everstone", "lucky_egg", "charcoal", "mystic_water", "miracle_seed", "magnet"]:
			bag[hi] = maxi(int(bag.get(hi, 0)), 3)
		for sym in BattleDB.items.keys():
			if str(BattleDB.items[sym].get("category", "")) == "tm":
				bag[sym] = 1
		_open_debug_sub(tab, "Kit Completo adicionado! Exp. Share, Master Balls, Pedras, Held Items, Rare Candies e TODOS os 109 TMs e HMs!")
	)

	if feedback != "":
		var fb := PanelContainer.new()
		fb.add_theme_stylebox_override("panel", _pill(Color(0.14, 0.56, 0.34), Color(1, 1, 1), 6, 1, 10, 4))
		fb.add_child(_lbl(feedback, 13, Color(1, 1, 1)))
		sub_content.add_child(fb)

	if tab == "pokemon":
		var ctrl_row := HBoxContainer.new()
		ctrl_row.add_theme_constant_override("separation", 6)
		sub_content.add_child(ctrl_row)

		var search := LineEdit.new()
		search.placeholder_text = "Buscar nome ou #ID (ex: pikachu, 150, eevee)..."
		search.text = debug_pkm_search
		search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if ds_font: search.add_theme_font_override("font", ds_font)
		search.add_theme_font_size_override("font_size", 13)
		search.text_submitted.connect(func(t: String):
			debug_pkm_search = t.strip_edges()
			_open_debug_sub("pokemon")
		)
		ctrl_row.add_child(search)

		var go_b := Button.new()
		go_b.text = "Buscar"
		go_b.focus_mode = Control.FOCUS_NONE
		if ds_font: go_b.add_theme_font_override("font", ds_font)
		go_b.add_theme_font_size_override("font_size", 12)
		_style_btn(go_b, Color(0.18, 0.44, 0.78), Color(1, 1, 1), Color(1, 1, 1), 6, 1, 8, 3)
		go_b.pressed.connect(func():
			debug_pkm_search = search.text.strip_edges()
			_open_debug_sub("pokemon")
		)
		ctrl_row.add_child(go_b)

		var lv_b := Button.new()
		lv_b.text = "Nv.%d (+)" % debug_pkm_level
		lv_b.focus_mode = Control.FOCUS_NONE
		if ds_font: lv_b.add_theme_font_override("font", ds_font)
		lv_b.add_theme_font_size_override("font_size", 12)
		_style_btn(lv_b, Color(0.24, 0.30, 0.40), Color(1, 1, 1), Color(1, 1, 1), 6, 1, 8, 3)
		lv_b.pressed.connect(func():
			var presets := [5, 15, 25, 36, 50, 75, 100]
			var ni := (presets.find(debug_pkm_level) + 1) % presets.size()
			debug_pkm_level = presets[ni]
			_open_debug_sub("pokemon")
		)
		ctrl_row.add_child(lv_b)

		var sh_b := Button.new()
		sh_b.text = "Shiny: " + ("ON ★" if debug_pkm_shiny else "OFF")
		sh_b.focus_mode = Control.FOCUS_NONE
		if ds_font: sh_b.add_theme_font_override("font", ds_font)
		sh_b.add_theme_font_size_override("font_size", 12)
		_style_btn(sh_b, Color(0.86, 0.62, 0.12) if debug_pkm_shiny else Color(0.36, 0.40, 0.48), Color(1, 1, 1), Color(1, 1, 1), 6, 1, 8, 3)
		sh_b.pressed.connect(func():
			debug_pkm_shiny = not debug_pkm_shiny
			_open_debug_sub("pokemon")
		)
		ctrl_row.add_child(sh_b)

		var q := debug_pkm_search.to_lower()
		var shown := 0
		for pid in BattleDB.sorted_ids:
			var sym: String = str(BattleDB.id_to_symbol[pid])
			var sp: Dictionary = BattleDB.pokemon[sym]
			var nm: String = str(sp["name"])
			if q != "" and not (q in nm.to_lower() or q in sym.to_lower() or str(pid) == q):
				continue
			if shown >= 45:
				break
			shown += 1

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			sub_content.add_child(row)

			var spr := TextureRect.new()
			var sp_path := "res://assets/battle/%s/%04d.png" % [("front_shiny" if debug_pkm_shiny else "front"), pid]
			if ResourceLoader.exists(sp_path):
				spr.texture = load(sp_path)
			spr.custom_minimum_size = Vector2(28, 28)
			spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(spr)

			var lb := _lbl("#%03d %s  [%s]" % [pid, nm, "/".join(sp["types"]).to_upper()], 13, Color(0.10, 0.14, 0.22))
			lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lb)

			var sym_c: String = sym
			var add_b := Button.new()
			add_b.text = "+ Time (Nv.%d)" % debug_pkm_level
			add_b.focus_mode = Control.FOCUS_NONE
			if ds_font: add_b.add_theme_font_override("font", ds_font)
			add_b.add_theme_font_size_override("font_size", 11)
			_style_btn(add_b, Color(0.16, 0.62, 0.36), Color(1, 1, 1), Color(1, 1, 1), 6, 1, 8, 2)
			add_b.pressed.connect(func():
				var mon := PokemonInstance.create(sym_c, debug_pkm_level, debug_pkm_shiny)
				if party.size() < 6:
					party.append(mon)
				else:
					party[5] = mon
				pokedex_updated.emit(mon.dex_id, true)
				_open_debug_sub("pokemon", "Adicionado %s %s (Nv.%d%s) ao time e registrado na Pokedex!" % [mon.nickname, mon.get_gender_symbol(), mon.level, (" SHINY" if mon.shiny else "")])
			)
			row.add_child(add_b)
	else:
		# Debug Give ANY of the 932 Items (with Search + Plates/Mega/Berries!)
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 6)
		sub_content.add_child(srow)
		var isearch := LineEdit.new()
		isearch.placeholder_text = "Buscar qualquer item (ex: plate, mega, charizardite, berry, tm)..."
		isearch.text = debug_item_search
		isearch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if ds_font: isearch.add_theme_font_override("font", ds_font)
		isearch.add_theme_font_size_override("font_size", 13)
		isearch.text_submitted.connect(func(t: String):
			debug_item_search = t.strip_edges()
			_open_debug_sub("items")
		)
		srow.add_child(isearch)
		var sgo := Button.new()
		sgo.text = "Buscar"
		sgo.focus_mode = Control.FOCUS_NONE
		if ds_font: sgo.add_theme_font_override("font", ds_font)
		sgo.add_theme_font_size_override("font_size", 12)
		_style_btn(sgo, Color(0.18, 0.44, 0.78), Color(1, 1, 1), Color(1, 1, 1), 6, 1, 8, 3)
		sgo.pressed.connect(func():
			debug_item_search = isearch.text.strip_edges()
			_open_debug_sub("items")
		)
		srow.add_child(sgo)

		var cat_row := HBoxContainer.new()
		cat_row.add_theme_constant_override("separation", 3)
		sub_content.add_child(cat_row)
		for ct in [["ball", "Bolas"], ["medicine", "Cura"], ["stone", "Pedras"], ["plate", "Placas"], ["mega", "Mega"], ["berry", "Berries"], ["held", "Held"], ["tm", "TMs/HMs"], ["key", "Key"]]:
			var cid: String = str(ct[0])
			var cb := Button.new()
			cb.text = str(ct[1])
			cb.focus_mode = Control.FOCUS_NONE
			if ds_font: cb.add_theme_font_override("font", ds_font)
			cb.add_theme_font_size_override("font_size", 11)
			_style_btn(cb, Color(0.18, 0.44, 0.78) if cid == debug_item_cat else Color(0.32, 0.36, 0.44), Color(1, 1, 1), Color(1, 1, 1), 6, 1, 5, 2)
			cb.pressed.connect(func():
				debug_item_cat = cid
				debug_item_search = ""
				_open_debug_sub("items")
			)
			cat_row.add_child(cb)

		var iq := debug_item_search.to_lower()
		var keys: Array[String] = []
		for sym in BattleDB.items.keys():
			var it_d: Dictionary = BattleDB.items[sym]
			if iq != "":
				if iq in str(it_d["name"]).to_lower() or iq in str(sym).to_lower():
					keys.append(str(sym))
			elif str(it_d.get("category", "")) == debug_item_cat:
				keys.append(str(sym))
		keys.sort()

		var shown_i := 0
		for sym in keys:
			if shown_i >= 50:
				break
			shown_i += 1
			var it: Dictionary = BattleDB.items[sym]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			sub_content.add_child(row)

			var ic_tex := BattleDB.get_item_icon(sym)
			if ic_tex != null:
				var ic := TextureRect.new()
				ic.texture = ic_tex
				ic.custom_minimum_size = Vector2(22, 22)
				ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				row.add_child(ic)

			var title_s := str(it["name"])
			if str(it.get("category", "")) == "tm" and it.has("move"):
				title_s += " (%s)" % str(BattleDB.moves.get(str(it["move"]), {"name": str(it["move"])})["name"])
			var lb := _lbl("%s  (Bag: %d)" % [title_s, int(bag.get(sym, 0))], 14, Color(0.10, 0.14, 0.22))
			lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lb)

			var sym_c: String = sym
			var amt := 1 if str(it.get("category", "")) in ["key", "tm", "plate", "mega"] else 5
			var gb := Button.new()
			gb.text = "+%d" % amt
			gb.focus_mode = Control.FOCUS_NONE
			if ds_font: gb.add_theme_font_override("font", ds_font)
			gb.add_theme_font_size_override("font_size", 11)
			_style_btn(gb, Color(0.16, 0.62, 0.36), Color(1, 1, 1), Color(1, 1, 1), 6, 1, 10, 2)
			gb.pressed.connect(func():
				bag[sym_c] = int(bag.get(sym_c, 0)) + amt
				_open_debug_sub("items", "Recebeu +%d %s!" % [amt, str(it["name"])])
			)
			row.add_child(gb)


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
	_style_btn(audio_btn, Color(0.16, 0.44, 0.74), Color(1, 1, 1), Color(1, 1, 1), 10, 2, 12, 6)
	audio_btn.pressed.connect(func():
		bgm_muted = not bgm_muted
		toggle_audio_requested.emit()
		_open_options_sub()
	)
	sub_content.add_child(audio_btn)

	var exp_btn := Button.new()
	exp_btn.text = "Exp. Share (Key Item): " + ("LIGADO" if exp_share_on else "DESLIGADO")
	exp_btn.focus_mode = Control.FOCUS_NONE
	if ds_font: exp_btn.add_theme_font_override("font", ds_font)
	exp_btn.add_theme_font_size_override("font_size", 15)
	_style_btn(exp_btn, Color(0.16, 0.62, 0.36) if exp_share_on else Color(0.36, 0.40, 0.48), Color(1, 1, 1), Color(1, 1, 1), 10, 2, 12, 6)
	exp_btn.pressed.connect(func():
		exp_share_on = not exp_share_on
		toggle_exp_share_requested.emit()
		_open_options_sub()
	)
	sub_content.add_child(exp_btn)

	sub_content.add_child(_lbl(
		"CONTROLES:\n"
		+ "- Teclado: WASD / Setas (Mover) | Z / Enter / Espaco (A / Interagir / HM) | X (Correr/Voltar) | Esc / M (Menu)\n"
		+ "- Joystick / Gamepad: D-Pad / Analogico (Mover) | A (Confirmar) | B (Correr/Voltar) | Start / Y (Menu)\n"
		+ "- Android / Touch: D-Pad virtual, botoes A/B e botoes Menu/Bag/Som/Batalha no topo.",
		15, Color(0.14, 0.18, 0.26)
	))
