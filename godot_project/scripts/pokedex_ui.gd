class_name PokedexUI
extends Control

signal closed

var ds_font: Font
var cry_player: AudioStreamPlayer
var seen_map: Dictionary = {}
var caught_map: Dictionary = {}
var shiny_map: Dictionary = {}
var viewing_shiny: bool = false
var current_ids: Array[int] = []
var selected_idx: int = 0
var bob_t: float = 0.0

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
var shiny_btn: Button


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
	# Official PSDK Pokédex Background (graphics/pokedex/fond.png)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.84, 0.86, 0.90, 1.0)
	add_child(bg)
	if ResourceLoader.exists("res://assets/ui/psdk/pokedex_bg.png"):
		var bg_tex := TextureRect.new()
		bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg_tex.texture = load("res://assets/ui/psdk/pokedex_bg.png")
		bg_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(bg_tex)

	# Top Header Bar (Official untinted PSDK pokedex/frame.png + ONLY Back button!)
	var header := PanelContainer.new()
	header.anchor_left = 0.0
	header.anchor_top = 0.0
	header.anchor_right = 1.0
	header.anchor_bottom = 0.13
	if ResourceLoader.exists("res://assets/ui/psdk/pokedex_frame.png"):
		var hsb := StyleBoxTexture.new()
		hsb.texture = load("res://assets/ui/psdk/pokedex_frame.png")
		hsb.content_margin_left = 14
		hsb.content_margin_right = 14
		hsb.content_margin_top = 6
		hsb.content_margin_bottom = 6
		header.add_theme_stylebox_override("panel", hsb)
	add_child(header)

	var hrow := HBoxContainer.new()
	header.add_child(hrow)

	var close_btn := Button.new()
	close_btn.text = "< Voltar [Esc]"
	close_btn.focus_mode = Control.FOCUS_NONE
	if ds_font:
		close_btn.add_theme_font_override("font", ds_font)
	close_btn.add_theme_font_size_override("font_size", 14)
	_style_btn(close_btn, Color(0.14, 0.16, 0.22), Color(1, 1, 1, 0.9), 10, 2)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hrow.add_child(close_btn)

	# Body split directly over official pokedex_bg.png (NO custom white boxes!)
	var body := HBoxContainer.new()
	body.anchor_left = 0.02
	body.anchor_top = 0.15
	body.anchor_right = 0.98
	body.anchor_bottom = 0.97
	body.add_theme_constant_override("separation", 12)
	add_child(body)

	# Left Official PSDK Pokédex List (uses pokedex/but_list.png per row)
	list_scroll = ScrollContainer.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_stretch_ratio = 0.40
	body.add_child(list_scroll)

	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 5)
	list_scroll.add_child(list_box)

	# Right Official PSDK Pokédex Entry (winsprite.png + winnum.png + wininfos.png directly on fond.png)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_stretch_ratio = 0.60
	rv.add_theme_constant_override("separation", 8)
	body.add_child(rv)

	# Top row: Official winsprite.png + Name/Category/Types/Cry/Shiny
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	rv.add_child(top_row)

	var spr_box := PanelContainer.new()
	if ResourceLoader.exists("res://assets/ui/psdk/pokedex_winsprite.png"):
		var ssb := StyleBoxTexture.new()
		ssb.texture = load("res://assets/ui/psdk/pokedex_winsprite.png")
		ssb.content_margin_left = 12
		ssb.content_margin_right = 12
		ssb.content_margin_top = 4
		ssb.content_margin_bottom = 26
		spr_box.add_theme_stylebox_override("panel", ssb)
	top_row.add_child(spr_box)

	detail_sprite = TextureRect.new()
	detail_sprite.custom_minimum_size = Vector2(124, 124)
	detail_sprite.pivot_offset = Vector2(62, 62)
	detail_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	detail_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spr_box.add_child(detail_sprite)

	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.add_theme_constant_override("separation", 6)
	top_row.add_child(info_col)

	var title_box := PanelContainer.new()
	if ResourceLoader.exists("res://assets/ui/psdk/pokedex_winnum.png"):
		var tsb := StyleBoxTexture.new()
		tsb.texture = load("res://assets/ui/psdk/pokedex_winnum.png")
		tsb.content_margin_left = 14
		tsb.content_margin_right = 14
		tsb.content_margin_top = 6
		tsb.content_margin_bottom = 6
		title_box.add_theme_stylebox_override("panel", tsb)
	info_col.add_child(title_box)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	title_box.add_child(tv)

	detail_title = _lbl("#001 ???", 20, Color(1, 1, 1))
	detail_title.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.14))
	detail_title.add_theme_constant_override("outline_size", 3)
	tv.add_child(detail_title)

	detail_cat = _lbl("???", 14, Color(0.90, 0.94, 1.0))
	tv.add_child(detail_cat)

	detail_types = HBoxContainer.new()
	detail_types.add_theme_constant_override("separation", 6)
	info_col.add_child(detail_types)

	var fp_cry_row := HBoxContainer.new()
	fp_cry_row.add_theme_constant_override("separation", 8)
	info_col.add_child(fp_cry_row)

	var fp_frame := PanelContainer.new()
	fp_frame.add_theme_stylebox_override("panel", _box(Color(0.94, 0.96, 0.98), Color(0.24, 0.28, 0.36), 6, 2, 4, 4))
	fp_cry_row.add_child(fp_frame)

	detail_footprint = TextureRect.new()
	detail_footprint.custom_minimum_size = Vector2(30, 30)
	detail_footprint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_footprint.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fp_frame.add_child(detail_footprint)

	cry_btn = Button.new()
	cry_btn.text = "Ouvir Som"
	cry_btn.focus_mode = Control.FOCUS_NONE
	if ds_font:
		cry_btn.add_theme_font_override("font", ds_font)
	cry_btn.add_theme_font_size_override("font_size", 14)
	_style_btn(cry_btn, Color(0.84, 0.22, 0.28), Color(1, 1, 1), 8, 2)
	cry_btn.pressed.connect(_play_selected_cry)
	fp_cry_row.add_child(cry_btn)

	# Normal / Shiny Toggle Button (shown when species was caught Shiny!)
	shiny_btn = Button.new()
	shiny_btn.text = "Shiny ★"
	shiny_btn.focus_mode = Control.FOCUS_NONE
	shiny_btn.visible = false
	if ResourceLoader.exists("res://assets/ui/psdk/pokedex_shiny.png"):
		shiny_btn.icon = load("res://assets/ui/psdk/pokedex_shiny.png")
	if ds_font:
		shiny_btn.add_theme_font_override("font", ds_font)
	shiny_btn.add_theme_font_size_override("font_size", 14)
	_style_btn(shiny_btn, Color(0.82, 0.58, 0.12), Color(1, 1, 1), 8, 2)
	shiny_btn.pressed.connect(func():
		viewing_shiny = not viewing_shiny
		_update_detail_sprite_texture()
	)
	fp_cry_row.add_child(shiny_btn)

	# Official Description & Measurements Box (PSDK pokedex/wininfos.png)
	var desc_panel := PanelContainer.new()
	desc_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if ResourceLoader.exists("res://assets/ui/psdk/pokedex_wininfos.png"):
		var dsb := StyleBoxTexture.new()
		dsb.texture = load("res://assets/ui/psdk/pokedex_wininfos.png")
		dsb.content_margin_left = 18
		dsb.content_margin_right = 18
		dsb.content_margin_top = 34
		dsb.content_margin_bottom = 14
		desc_panel.add_theme_stylebox_override("panel", dsb)
	rv.add_child(desc_panel)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	desc_panel.add_child(dv)

	detail_meta = _lbl("Altura: -- m   |   Peso: -- kg   |   Cor: --", 15, Color(0.14, 0.24, 0.42))
	dv.add_child(detail_meta)

	detail_desc = _lbl("", 17, Color(0.12, 0.14, 0.20))
	detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(detail_desc)


func _process(delta: float) -> void:
	if not visible or detail_sprite == null or detail_sprite.texture == null:
		return
	bob_t += delta * 4.5
	var s := 1.0 + sin(bob_t) * 0.03
	detail_sprite.scale = Vector2(2.0 - s, s)


func open(p_seen: Dictionary, p_caught: Dictionary, p_shiny: Dictionary = {}) -> void:
	BattleDB.ensure_loaded()
	seen_map = p_seen
	caught_map = p_caught
	shiny_map = p_shiny
	viewing_shiny = false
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
		viewing_shiny = false
		_refresh_detail()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down") and not current_ids.is_empty():
		selected_idx = mini(current_ids.size() - 1, selected_idx + 1)
		viewing_shiny = false
		_refresh_detail()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		_play_selected_cry()
		get_viewport().set_input_as_handled()


func _rebuild_list() -> void:
	current_ids.clear()
	for pid in BattleDB.sorted_ids:
		if pid > 151:
			continue
		current_ids.append(pid)

	for c in list_box.get_children():
		c.queue_free()

	var row_tex: Texture2D = load("res://assets/ui/psdk/pokedex_list_btn.png") if ResourceLoader.exists("res://assets/ui/psdk/pokedex_list_btn.png") else null
	var catch_ico: Texture2D = load("res://assets/ui/psdk/pokedex_catch.png") if ResourceLoader.exists("res://assets/ui/psdk/pokedex_catch.png") else null

	for i in range(current_ids.size()):
		var pid: int = current_ids[i]
		var is_caught := caught_map.has(pid) or caught_map.has(str(pid))
		var is_seen := is_caught or seen_map.has(pid) or seen_map.has(str(pid))
		var sp: Dictionary = BattleDB.get_species_by_id(pid)

		var row := Control.new()
		row.custom_minimum_size = Vector2(0, 48)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.mouse_filter = Control.MOUSE_FILTER_STOP

		# Official PSDK pokedex/but_list.png row background
		var rbg := TextureRect.new()
		rbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if row_tex != null:
			rbg.texture = row_tex
		rbg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rbg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rbg.stretch_mode = TextureRect.STRETCH_SCALE
		rbg.modulate = Color(1, 1, 1, 1) if is_seen else Color(0.75, 0.78, 0.84, 0.85)
		rbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(rbg)

		# Mini pokeicon in left white square cutout
		if is_seen:
			var ic := TextureRect.new()
			ic.anchor_left = 0.02
			ic.anchor_top = 0.08
			ic.anchor_right = 0.21
			ic.anchor_bottom = 0.90
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mp := "res://assets/pokeicon/%04d.png" % pid
			if ResourceLoader.exists(mp):
				var mt: Texture2D = load(mp)
				if mt != null and mt.get_width() >= 64:
					var at := AtlasTexture.new()
					at.atlas = mt
					at.region = Rect2(0, 0, 32, 32)
					ic.texture = at
				else:
					ic.texture = mt
			ic.modulate = Color(1, 1, 1, 1) if is_caught else Color(0.25, 0.25, 0.30, 0.85)
			row.add_child(ic)

		# Dex Number in top dark band
		var num_l := _lbl("Nº %03d" % pid, 12, Color(0.95, 0.97, 1.0))
		num_l.anchor_left = 0.25
		num_l.anchor_top = 0.08
		num_l.anchor_right = 0.80
		num_l.anchor_bottom = 0.45
		num_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		num_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(num_l)

		# Species Name in bottom red band
		var nm := str(sp.get("name", "???")) if is_seen else "?????????"
		var name_l := _lbl(nm, 14, Color(1, 1, 1))
		name_l.anchor_left = 0.25
		name_l.anchor_top = 0.46
		name_l.anchor_right = 0.80
		name_l.anchor_bottom = 0.90
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_l.add_theme_color_override("font_outline_color", Color(0.16, 0.04, 0.06))
		name_l.add_theme_constant_override("outline_size", 2)
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(name_l)

		# Caught Poké Ball inside right circle
		if is_caught and catch_ico != null:
			var cb := TextureRect.new()
			cb.anchor_left = 0.845
			cb.anchor_top = 0.22
			cb.anchor_right = 0.965
			cb.anchor_bottom = 0.78
			cb.texture = catch_ico
			cb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			cb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			cb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			cb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(cb)

		var idx := i
		row.gui_input.connect(func(ev_in: InputEvent):
			if (ev_in is InputEventMouseButton and ev_in.pressed) or (ev_in is InputEventScreenTouch and ev_in.pressed):
				selected_idx = idx
				viewing_shiny = false
				_refresh_detail()
		)
		list_box.add_child(row)

	selected_idx = clampi(selected_idx, 0, maxi(0, current_ids.size() - 1))
	_refresh_detail()


func _update_detail_sprite_texture() -> void:
	if current_ids.is_empty():
		return
	var pid: int = current_ids[selected_idx]
	var is_caught := caught_map.has(pid) or caught_map.has(str(pid))
	var folder := "front_shiny" if viewing_shiny else "front"
	var p_front := "res://assets/battle/%s/%04d.png" % [folder, pid]
	if not ResourceLoader.exists(p_front):
		p_front = "res://assets/battle/front/%04d.png" % pid
	detail_sprite.texture = load(p_front) if ResourceLoader.exists(p_front) else null
	detail_sprite.modulate = Color(1, 1, 1, 1) if is_caught else Color(0.25, 0.25, 0.30, 0.85)
	if shiny_btn != null and shiny_btn.visible:
		shiny_btn.text = "Ver Normal" if viewing_shiny else "Ver Shiny ★"


func _refresh_detail() -> void:
	if current_ids.is_empty():
		return
	var pid: int = current_ids[selected_idx]
	var is_caught := caught_map.has(pid) or caught_map.has(str(pid))
	var is_seen := is_caught or seen_map.has(pid) or seen_map.has(str(pid))
	var is_shiny_reg := shiny_map.has(pid) or shiny_map.has(str(pid))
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
		shiny_btn.visible = false
		return

	shiny_btn.visible = is_shiny_reg
	if not is_shiny_reg:
		viewing_shiny = false
	_update_detail_sprite_texture()

	var hop := create_tween()
	hop.tween_property(detail_sprite, "scale", Vector2(1.16, 0.86), 0.08)
	hop.tween_property(detail_sprite, "scale", Vector2(0.90, 1.14), 0.10)
	hop.tween_property(detail_sprite, "scale", Vector2.ONE, 0.09)
	_play_selected_cry()
	detail_title.text = "#%03d  %s%s" % [pid, str(sp.get("name", "???")), ("  ★" if is_shiny_reg else "")]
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
