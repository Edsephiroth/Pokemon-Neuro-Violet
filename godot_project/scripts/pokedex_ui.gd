class_name PokedexUI
extends Control

signal closed

var ds_font: Font
var cry_player: AudioStreamPlayer
var seen_map: Dictionary = {}
var caught_map: Dictionary = {}
var show_all_national: bool = false
var current_ids: Array[int] = []
var selected_idx: int = 0
var bob_t: float = 0.0

var stats_lbl: Label
var filter_btn: Button
var list_box: VBoxContainer
var list_scroll: ScrollContainer

# Right detail card
var detail_title: Label
var detail_cat: Label
var detail_types: HBoxContainer
var detail_sprite: TextureRect
var detail_footprint: TextureRect
var detail_meta: Label
var detail_desc: Label
var cry_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	cry_player = AudioStreamPlayer.new()
	cry_player.volume_db = -3.0
	add_child(cry_player)
	_build_layout()
	visible = false


func _box(bg: Color, border: Color, rad: int = 8, bw: int = 2, px: int = 8, py: int = 5) -> StyleBoxFlat:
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


func _style_btn(b: Button, bg: Color, border: Color, rad: int = 10, bw: int = 2) -> void:
	var n := _box(bg, border, rad, bw, 10, 4)
	var h := _box(bg.lightened(0.12), Color(1, 1, 1), rad, bw, 10, 4)
	var p := _box(bg.darkened(0.14), Color(1, 1, 1), rad, bw, 10, 4)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	if ds_font:
		l.add_theme_font_override("font", ds_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _build_layout() -> void:
	# Official PSDK Pokédex Background
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.76, 0.14, 0.20, 0.99)
	add_child(bg)
	if ResourceLoader.exists("res://assets/ui/psdk/pokedex_bg.png"):
		var bg_tex := TextureRect.new()
		bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg_tex.texture = load("res://assets/ui/psdk/pokedex_bg.png")
		bg_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(bg_tex)

	# Top Header Bar (Official PSDK pokedex/frame.png)
	var header := PanelContainer.new()
	header.anchor_left = 0.0
	header.anchor_top = 0.0
	header.anchor_right = 1.0
	header.anchor_bottom = 0.13
	if ResourceLoader.exists("res://assets/ui/psdk/pokedex_frame.png"):
		var hsb := StyleBoxTexture.new()
		hsb.texture = load("res://assets/ui/psdk/pokedex_frame.png")
		hsb.modulate_color = Color(0.62, 0.12, 0.18, 0.98)
		hsb.content_margin_left = 14
		hsb.content_margin_right = 14
		hsb.content_margin_top = 6
		hsb.content_margin_bottom = 6
		header.add_theme_stylebox_override("panel", hsb)
	else:
		header.add_theme_stylebox_override("panel", _box(Color(0.56, 0.08, 0.14, 0.92), Color(0.98, 0.84, 0.86), 0, 2, 12, 4))
	add_child(header)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	header.add_child(hrow)

	var title := _lbl("POKEDEX OFICIAL", 18, Color(1, 1, 1))
	title.add_theme_color_override("font_outline_color", Color(0.18, 0.02, 0.05))
	title.add_theme_constant_override("outline_size", 3)
	hrow.add_child(title)

	stats_lbl = _lbl("Vistos: 0  |  Capturados: 0", 14, Color(1.0, 0.94, 0.62))
	stats_lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.02, 0.05))
	stats_lbl.add_theme_constant_override("outline_size", 3)
	stats_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(stats_lbl)

	filter_btn = Button.new()
	filter_btn.text = "Kanto (151)"
	filter_btn.focus_mode = Control.FOCUS_NONE
	if ds_font:
		filter_btn.add_theme_font_override("font", ds_font)
	filter_btn.add_theme_font_size_override("font_size", 13)
	_style_btn(filter_btn, Color(0.18, 0.42, 0.72), Color(1, 1, 1, 0.9), 10, 1)
	filter_btn.pressed.connect(func():
		show_all_national = not show_all_national
		selected_idx = 0
		_rebuild_list()
	)
	hrow.add_child(filter_btn)

	var close_btn := Button.new()
	close_btn.text = "Fechar [Esc]"
	close_btn.focus_mode = Control.FOCUS_NONE
	if ds_font:
		close_btn.add_theme_font_override("font", ds_font)
	close_btn.add_theme_font_size_override("font_size", 13)
	_style_btn(close_btn, Color(0.14, 0.16, 0.22), Color(1, 1, 1, 0.9), 10, 1)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hrow.add_child(close_btn)

	# Body split: Left Dex Slot List (38%) | Right Official Entry Card (62%)
	var body := HBoxContainer.new()
	body.anchor_left = 0.02
	body.anchor_top = 0.15
	body.anchor_right = 0.98
	body.anchor_bottom = 0.97
	body.add_theme_constant_override("separation", 8)
	add_child(body)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 0.38
	left_panel.add_theme_stylebox_override("panel", _box(Color(0.95, 0.96, 0.98, 0.94), Color(0.16, 0.18, 0.24), 10, 2, 6, 6))
	body.add_child(left_panel)

	list_scroll = ScrollContainer.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_child(list_scroll)

	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 3)
	list_scroll.add_child(list_box)

	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 0.62
	right_panel.add_theme_stylebox_override("panel", _box(Color(0.98, 0.99, 1.0, 0.95), Color(0.14, 0.16, 0.22), 12, 3, 12, 10))
	body.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right_panel.add_child(rv)

	# Top row of detail card: Sprite + Name/Category/Types + Footprint + Cry button
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	rv.add_child(top_row)

	var spr_box := PanelContainer.new()
	if ResourceLoader.exists("res://assets/ui/psdk/pokedex_winsprite.png"):
		var ssb := StyleBoxTexture.new()
		ssb.texture = load("res://assets/ui/psdk/pokedex_winsprite.png")
		ssb.content_margin_left = 10
		ssb.content_margin_right = 10
		ssb.content_margin_top = 4
		ssb.content_margin_bottom = 22
		spr_box.add_theme_stylebox_override("panel", ssb)
	else:
		spr_box.add_theme_stylebox_override("panel", _box(Color(0.90, 0.94, 0.98), Color(0.68, 0.76, 0.86), 10, 2, 6, 6))
	top_row.add_child(spr_box)

	detail_sprite = TextureRect.new()
	detail_sprite.custom_minimum_size = Vector2(104, 104)
	detail_sprite.pivot_offset = Vector2(52, 52)
	detail_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spr_box.add_child(detail_sprite)

	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.add_theme_constant_override("separation", 4)
	top_row.add_child(info_col)

	detail_title = _lbl("#001 ???", 20, Color(0.10, 0.14, 0.22))
	info_col.add_child(detail_title)

	detail_cat = _lbl("???", 15, Color(0.32, 0.36, 0.44))
	info_col.add_child(detail_cat)

	detail_types = HBoxContainer.new()
	detail_types.add_theme_constant_override("separation", 5)
	info_col.add_child(detail_types)

	var fp_cry_row := HBoxContainer.new()
	fp_cry_row.add_theme_constant_override("separation", 10)
	info_col.add_child(fp_cry_row)

	var fp_frame := PanelContainer.new()
	fp_frame.add_theme_stylebox_override("panel", _box(Color(0.92, 0.94, 0.96), Color(0.70, 0.74, 0.80), 6, 1, 4, 4))
	fp_cry_row.add_child(fp_frame)

	detail_footprint = TextureRect.new()
	detail_footprint.custom_minimum_size = Vector2(30, 30)
	detail_footprint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_footprint.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fp_frame.add_child(detail_footprint)

	cry_btn = Button.new()
	cry_btn.text = "Ouvir Som (Cry)"
	cry_btn.focus_mode = Control.FOCUS_NONE
	if ds_font:
		cry_btn.add_theme_font_override("font", ds_font)
	cry_btn.add_theme_font_size_override("font_size", 15)
	_style_btn(cry_btn, Color(0.84, 0.22, 0.28), Color(1, 1, 1), 10, 1)
	cry_btn.pressed.connect(_play_selected_cry)
	fp_cry_row.add_child(cry_btn)

	rv.add_child(HSeparator.new())

	# Official Measurements: Height, Weight, Color
	detail_meta = _lbl("Altura: -- m   |   Peso: -- kg   |   Cor: --", 16, Color(0.14, 0.22, 0.36))
	rv.add_child(detail_meta)

	rv.add_child(HSeparator.new())

	# Official Description Box (PSDK pokedex/wininfos.png)
	var desc_panel := PanelContainer.new()
	desc_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if ResourceLoader.exists("res://assets/ui/psdk/pokedex_wininfos.png"):
		var dsb := StyleBoxTexture.new()
		dsb.texture = load("res://assets/ui/psdk/pokedex_wininfos.png")
		dsb.content_margin_left = 14
		dsb.content_margin_right = 14
		dsb.content_margin_top = 12
		dsb.content_margin_bottom = 10
		desc_panel.add_theme_stylebox_override("panel", dsb)
	else:
		desc_panel.add_theme_stylebox_override("panel", _box(Color(0.94, 0.96, 0.99), Color(0.76, 0.82, 0.90), 8, 1, 12, 10))
	rv.add_child(desc_panel)

	detail_desc = _lbl("", 17, Color(0.12, 0.14, 0.20))
	detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_panel.add_child(detail_desc)


func _process(delta: float) -> void:
	if not visible or detail_sprite == null or detail_sprite.texture == null:
		return
	bob_t += delta * 4.5
	var s := 1.0 + sin(bob_t) * 0.03
	detail_sprite.scale = Vector2(2.0 - s, s)


func open(p_seen: Dictionary, p_caught: Dictionary) -> void:
	BattleDB.ensure_loaded()
	seen_map = p_seen
	caught_map = p_caught
	visible = true
	_rebuild_list()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel") or event.is_action_pressed("open_menu"):
		visible = false
		closed.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_up") and not current_ids.is_empty():
		selected_idx = maxi(0, selected_idx - 1)
		_refresh_detail()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down") and not current_ids.is_empty():
		selected_idx = mini(current_ids.size() - 1, selected_idx + 1)
		_refresh_detail()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		_play_selected_cry()
		get_viewport().set_input_as_handled()


func _rebuild_list() -> void:
	current_ids.clear()
	for pid in BattleDB.sorted_ids:
		if not show_all_national and pid > 151:
			continue
		current_ids.append(pid)

	filter_btn.text = "Nacional (%d)" % BattleDB.sorted_ids.size() if show_all_national else "Kanto (151)"
	stats_lbl.text = "Vistos: %d   |   Capturados: %d" % [seen_map.size(), caught_map.size()]

	for c in list_box.get_children():
		c.queue_free()

	var catch_ico: Texture2D = load("res://assets/ui/psdk/pokedex_catch.png") if ResourceLoader.exists("res://assets/ui/psdk/pokedex_catch.png") else null

	for i in range(current_ids.size()):
		var pid: int = current_ids[i]
		var is_caught := caught_map.has(pid) or caught_map.has(str(pid))
		var is_seen := is_caught or seen_map.has(pid) or seen_map.has(str(pid))
		var sp: Dictionary = BattleDB.get_species_by_id(pid)

		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if ds_font:
			btn.add_theme_font_override("font", ds_font)
		btn.add_theme_font_size_override("font_size", 13)

		var nm := str(sp.get("name", "???")) if is_seen else "?????????"
		if is_caught and catch_ico != null:
			btn.icon = catch_ico
			btn.text = "#%03d %s" % [pid, nm]
		else:
			var mark := "[★]" if is_caught else ("[+]" if is_seen else "[ ]")
			btn.text = "#%03d %s %s" % [pid, mark, nm]

		var bg := Color(0.18, 0.54, 0.32) if is_caught else (Color(0.28, 0.36, 0.48) if is_seen else Color(0.84, 0.86, 0.90))
		var fg := Color(1, 1, 1) if is_seen else Color(0.36, 0.40, 0.48)
		var n_sb := _box(bg, Color(0.14, 0.18, 0.24, 0.4), 6, 1, 8, 3)
		var h_sb := _box(bg.lightened(0.12), Color(0.95, 0.24, 0.30), 6, 2, 8, 3)
		btn.add_theme_stylebox_override("normal", n_sb)
		btn.add_theme_stylebox_override("hover", h_sb)
		btn.add_theme_stylebox_override("pressed", h_sb)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", fg)
		btn.add_theme_color_override("font_pressed_color", fg)

		var idx := i
		btn.pressed.connect(func():
			selected_idx = idx
			_refresh_detail()
		)
		list_box.add_child(btn)

	selected_idx = clampi(selected_idx, 0, maxi(0, current_ids.size() - 1))
	_refresh_detail()


func _refresh_detail() -> void:
	if current_ids.is_empty():
		return
	var pid: int = current_ids[selected_idx]
	var is_caught := caught_map.has(pid) or caught_map.has(str(pid))
	var is_seen := is_caught or seen_map.has(pid) or seen_map.has(str(pid))
	var sp: Dictionary = BattleDB.get_species_by_id(pid)

	for c in detail_types.get_children():
		c.queue_free()

	if not is_seen:
		detail_title.text = "#%03d  ?????????" % pid
		detail_cat.text = "Pokemon Desconhecido"
		detail_sprite.texture = null
		detail_footprint.texture = null
		detail_meta.text = "Altura: -- m   |   Peso: -- kg   |   Cor: --"
		detail_desc.text = "Espaco vazio na Pokedex.\nEncontre e capture este Pokemon na natureza ou evolua seu time para preencher os dados oficiais!"
		cry_btn.disabled = true
		return

	var p_front := "res://assets/battle/front/%04d.png" % pid
	detail_sprite.texture = load(p_front) if ResourceLoader.exists(p_front) else null
	detail_sprite.modulate = Color(1, 1, 1, 1) if is_caught else Color(0.25, 0.25, 0.30, 0.85)
	var hop := create_tween()
	hop.tween_property(detail_sprite, "scale", Vector2(1.16, 0.86), 0.08)
	hop.tween_property(detail_sprite, "scale", Vector2(0.90, 1.14), 0.10)
	hop.tween_property(detail_sprite, "scale", Vector2.ONE, 0.09)
	_play_selected_cry()
	detail_title.text = "#%03d  %s%s" % [pid, str(sp.get("name", "???")), ("  [CAPTURADO]" if is_caught else "  [VISTO]")]
	detail_cat.text = str(sp.get("category", "Pokemon")) if is_caught else "Capture para liberar dados completos"

	for t in sp.get("types", []):
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", _box(BattleDB.get_type_color(str(t)), Color(1, 1, 1, 0.85), 5, 1, 8, 2))
		pill.add_child(_lbl(str(t).to_upper(), 11, Color(1, 1, 1)))
		detail_types.add_child(pill)

	if is_caught:
		detail_footprint.texture = BattleDB.get_footprint(pid)
		detail_meta.text = "Altura: %.1f m   |   Peso: %.1f kg   |   Cor: %s" % [
			float(sp.get("height", 1.0)),
			float(sp.get("weight", 10.0)),
			str(sp.get("color", "Cinza")),
		]
		var desc := str(sp.get("desc", ""))
		detail_desc.text = desc if desc != "" else "Dados oficiais registrados com sucesso na Pokedex!"
		cry_btn.disabled = false
	else:
		detail_footprint.texture = null
		detail_meta.text = "Altura: -- m   |   Peso: -- kg   |   Cor: --"
		detail_desc.text = "Voce ja viu este Pokemon! Capture-o para desbloquear sua descricao oficial, altura, peso, cor, pegada e som."
		cry_btn.disabled = false


func _play_selected_cry() -> void:
	if current_ids.is_empty():
		return
	var pid: int = current_ids[selected_idx]
	var is_seen := caught_map.has(pid) or caught_map.has(str(pid)) or seen_map.has(pid) or seen_map.has(str(pid))
	if not is_seen:
		return
	var st := BattleDB.get_cry_stream(pid)
	if st != null:
		cry_player.stream = st
		cry_player.play()
