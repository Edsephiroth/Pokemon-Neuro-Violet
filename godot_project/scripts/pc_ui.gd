class_name PCStorageUI
extends Control

signal closed
signal state_changed

const NUM_BOXES := 8
const BOX_CAPACITY := 30

var ds_font: Font
var sfx_player: AudioStreamPlayer

# References to live game state (mutated in-place)
var party: Array = []
var bag: Dictionary = {}
var pc_boxes: Array = []      # Array of 8 Arrays (each holds up to 30 PokemonInstance or null)
var pc_items: Dictionary = {} # item_sym -> qty

var current_mode: String = "home" # "home" | "pokemon" | "items"
var current_box: int = 0
var selected_party_idx: int = -1
var selected_box_slot: int = -1

var root_panel: PanelContainer
var title_lbl: Label
var sub_lbl: Label
var content_box: Control
var status_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	sfx_player = AudioStreamPlayer.new()
	sfx_player.volume_db = -3.0
	add_child(sfx_player)
	_build_layout()
	visible = false


func _sb(bg: Color, border: Color, rad: int = 8, bw: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	if ds_font:
		l.add_theme_font_override("font", ds_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _btn(txt: String, bg: Color, border: Color, sz: int = 16) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	if ds_font:
		b.add_theme_font_override("font", ds_font)
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_stylebox_override("normal", _sb(bg, border, 8, 2))
	b.add_theme_stylebox_override("hover", _sb(bg.lightened(0.14), Color(1, 1, 1), 8, 2))
	b.add_theme_stylebox_override("pressed", _sb(bg.darkened(0.14), Color(1, 1, 1), 8, 2))
	return b


func _build_layout() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.07, 0.14, 0.88)
	add_child(dim)

	root_panel = PanelContainer.new()
	root_panel.anchor_left = 0.03
	root_panel.anchor_right = 0.97
	root_panel.anchor_top = 0.04
	root_panel.anchor_bottom = 0.96
	root_panel.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.12, 0.22, 0.98), Color(0.28, 0.78, 0.98), 12, 3))
	add_child(root_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	root_panel.add_child(v)

	# Top Header Bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)

	title_lbl = _lbl("SISTEMA DE PC DE KANTO", 22, Color(0.45, 0.92, 1.0))
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_lbl)

	var btn_home := _btn("INICIO", Color(0.16, 0.28, 0.48), Color(0.45, 0.78, 1.0), 15)
	btn_home.pressed.connect(func():
		current_mode = "home"
		selected_party_idx = -1
		selected_box_slot = -1
		_render()
	)
	top.add_child(btn_home)

	var btn_close := _btn("DESLIGAR (X)", Color(0.65, 0.16, 0.22), Color(1.0, 0.65, 0.70), 15)
	btn_close.pressed.connect(_close)
	top.add_child(btn_close)

	sub_lbl = _lbl("Escolha o sistema de armazenamento desejado.", 14, Color(0.80, 0.90, 1.0))
	v.add_child(sub_lbl)

	content_box = Control.new()
	content_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(content_box)

	status_lbl = _lbl("", 15, Color(1.0, 0.92, 0.55))
	v.add_child(status_lbl)


func open(p_party: Array, p_bag: Dictionary, p_boxes: Array, p_items: Dictionary) -> void:
	party = p_party
	bag = p_bag
	pc_boxes = p_boxes
	pc_items = p_items
	current_mode = "home"
	selected_party_idx = -1
	selected_box_slot = -1
	status_lbl.text = "PC ligado! Conectado ao Sistema de Armazenamento de Kanto."

	if ResourceLoader.exists("res://assets/audio/pc_open.wav"):
		sfx_player.stream = load("res://assets/audio/pc_open.wav")
		sfx_player.play()

	modulate.a = 0.0
	visible = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	_render()


func _close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel") or event.is_action_pressed("open_menu"):
		if current_mode != "home":
			current_mode = "home"
			selected_party_idx = -1
			selected_box_slot = -1
			_render()
		else:
			_close()
		get_viewport().set_input_as_handled()


func _clear_content() -> void:
	for c in content_box.get_children():
		c.queue_free()


func _render() -> void:
	_clear_content()
	if current_mode == "home":
		_render_home()
	elif current_mode == "pokemon":
		_render_pokemon_storage()
	elif current_mode == "items":
		_render_item_storage()


func _count_stored_pokemon() -> int:
	var n := 0
	for bx in pc_boxes:
		for slot in bx:
			if slot != null:
				n += 1
	return n


func _count_stored_items() -> int:
	var n := 0
	for k in pc_items.keys():
		n += int(pc_items[k])
	return n


func _render_home() -> void:
	title_lbl.text = "SISTEMA DE PC DE KANTO"
	sub_lbl.text = "Selecione um terminal: Armazenamento de Pokemon (Boxes) ou Itens."

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content_box.add_child(center)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size = Vector2(460, 0)
	center.add_child(col)

	var b_poke := _btn(
		"PC DE BILL — ARMAZENAMENTO DE POKEMON  (%d guardados)" % _count_stored_pokemon(),
		Color(0.12, 0.38, 0.62), Color(0.45, 0.88, 1.0), 19
	)
	b_poke.custom_minimum_size = Vector2(460, 62)
	b_poke.pressed.connect(func():
		current_mode = "pokemon"
		selected_party_idx = -1
		selected_box_slot = -1
		status_lbl.text = "Toque em um Pokemon da Equipe para depositar, ou em um da Box para retirar."
		_render()
	)
	col.add_child(b_poke)

	var b_items := _btn(
		"PC DE RED — ARMAZENAMENTO DE ITENS  (%d itens guardados)" % _count_stored_items(),
		Color(0.18, 0.44, 0.34), Color(0.50, 0.95, 0.72), 19
	)
	b_items.custom_minimum_size = Vector2(460, 62)
	b_items.pressed.connect(func():
		current_mode = "items"
		status_lbl.text = "Deposite itens da sua Bag ou retire itens guardados no PC."
		_render()
	)
	col.add_child(b_items)

	var b_off := _btn("DESLIGAR O PC", Color(0.45, 0.16, 0.22), Color(0.95, 0.55, 0.60), 18)
	b_off.custom_minimum_size = Vector2(460, 50)
	b_off.pressed.connect(_close)
	col.add_child(b_off)


# ============================================================
# POKEMON STORAGE (PARTY <-> BOXES 1..8)
# ============================================================
func _render_pokemon_storage() -> void:
	title_lbl.text = "PC DE BILL — BOX %d / %d" % [current_box + 1, NUM_BOXES]
	sub_lbl.text = "Equipe (%d/6) a esquerda | Box %d a direita. Clique para depositar, retirar ou soltar." % [party.size(), current_box + 1]

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 12)
	content_box.add_child(hb)

	# LEFT PANEL: PARTY (6 slots)
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(250, 0)
	left_panel.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.16, 0.28, 0.95), Color(0.35, 0.65, 0.95), 8, 2))
	hb.add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	left_panel.add_child(lv)

	lv.add_child(_lbl("EQUIPE ATUAL (%d/6)" % party.size(), 16, Color(1.0, 0.92, 0.45)))

	for i in range(6):
		if i < party.size():
			var m: PokemonInstance = party[i]
			var is_sel := (selected_party_idx == i)
			var row_btn := Button.new()
			row_btn.focus_mode = Control.FOCUS_NONE
			row_btn.custom_minimum_size = Vector2(0, 44)
			row_btn.add_theme_stylebox_override("normal", _sb(
				Color(0.22, 0.42, 0.68) if is_sel else Color(0.12, 0.22, 0.36),
				Color(1.0, 0.92, 0.40) if is_sel else Color(0.35, 0.55, 0.80), 6, 2
			))
			var rh := HBoxContainer.new()
			rh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_theme_constant_override("separation", 6)
			row_btn.add_child(rh)

			var ico := TextureRect.new()
			ico.custom_minimum_size = Vector2(36, 36)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sp_p := m.get_sprite_path(false)
			if ResourceLoader.exists(sp_p):
				ico.texture = load(sp_p)
			rh.add_child(ico)

			var info := _lbl("%s  Nv.%d\nHP %d/%d" % [m.nickname, m.level, m.hp, m.max_hp], 13, Color(1, 1, 1))
			info.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(info)

			var idx := i
			row_btn.pressed.connect(func():
				selected_party_idx = idx
				selected_box_slot = -1
				_render()
			)
			lv.add_child(row_btn)
		else:
			var empty_l := _lbl("— Slot Vazio —", 13, Color(0.45, 0.55, 0.68))
			empty_l.custom_minimum_size = Vector2(0, 36)
			empty_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lv.add_child(empty_l)

	# Action buttons for selected Party Pokémon
	if selected_party_idx >= 0 and selected_party_idx < party.size():
		var sel_m: PokemonInstance = party[selected_party_idx]
		var b_dep := _btn("DEPOSITAR %s -> BOX %d" % [sel_m.nickname.to_upper(), current_box + 1], Color(0.16, 0.52, 0.34), Color(0.55, 1.0, 0.72), 14)
		b_dep.pressed.connect(func(): _deposit_from_party(selected_party_idx))
		lv.add_child(b_dep)

	# RIGHT PANEL: BOX GRID (5x6 = 30 slots)
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.13, 0.24, 0.95), Color(0.32, 0.78, 0.98), 8, 2))
	hb.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right_panel.add_child(rv)

	# Box navigation bar
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	rv.add_child(nav)

	var b_prev := _btn("<< BOX", Color(0.16, 0.28, 0.48), Color(0.45, 0.78, 1.0), 14)
	b_prev.pressed.connect(func():
		current_box = (current_box - 1 + NUM_BOXES) % NUM_BOXES
		selected_box_slot = -1
		_render()
	)
	nav.add_child(b_prev)

	var box_title := _lbl("BOX %d" % (current_box + 1), 18, Color(0.55, 0.95, 1.0))
	box_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(box_title)

	var b_next := _btn("BOX >>", Color(0.16, 0.28, 0.48), Color(0.45, 0.78, 1.0), 14)
	b_next.pressed.connect(func():
		current_box = (current_box + 1) % NUM_BOXES
		selected_box_slot = -1
		_render()
	)
	nav.add_child(b_next)

	# Grid of 30 slots (6 cols x 5 rows)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	rv.add_child(grid)

	var box_arr: Array = pc_boxes[current_box]
	for s in range(BOX_CAPACITY):
		var mon = box_arr[s] if s < box_arr.size() else null
		var is_sel := (selected_box_slot == s)
		var slot_btn := Button.new()
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot_btn.custom_minimum_size = Vector2(58, 52)
		slot_btn.add_theme_stylebox_override("normal", _sb(
			Color(0.24, 0.46, 0.72) if is_sel else (Color(0.11, 0.22, 0.35) if mon != null else Color(0.07, 0.12, 0.20)),
			Color(1.0, 0.92, 0.40) if is_sel else Color(0.26, 0.46, 0.68), 6, 2
		))

		if mon != null:
			var sv := VBoxContainer.new()
			sv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sv.alignment = BoxContainer.ALIGNMENT_CENTER
			slot_btn.add_child(sv)

			var ic := TextureRect.new()
			ic.custom_minimum_size = Vector2(34, 34)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sp_p: String = mon.get_sprite_path(false)
			if ResourceLoader.exists(sp_p):
				ic.texture = load(sp_p)
			sv.add_child(ic)

			var lv_l := _lbl("Nv.%d" % mon.level, 11, Color(0.90, 0.96, 1.0))
			lv_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lv_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sv.add_child(lv_l)

		var slot_idx := s
		slot_btn.pressed.connect(func():
			if box_arr[slot_idx] != null:
				selected_box_slot = slot_idx
				selected_party_idx = -1
				var sm: PokemonInstance = box_arr[slot_idx]
				status_lbl.text = "Selecionado na Box %d: %s (Nv.%d) — %s" % [current_box + 1, sm.nickname, sm.level, sm.species_id.capitalize()]
				_render()
			elif selected_party_idx >= 0 and selected_party_idx < party.size():
				_deposit_from_party(selected_party_idx, slot_idx)
		)
		grid.add_child(slot_btn)

	# Action bar for selected Box Pokémon
	if selected_box_slot >= 0 and box_arr[selected_box_slot] != null:
		var bmon: PokemonInstance = box_arr[selected_box_slot]
		var act := HBoxContainer.new()
		act.add_theme_constant_override("separation", 10)
		rv.add_child(act)

		var b_wd := _btn("RETIRAR %s PARA EQUIPE" % bmon.nickname.to_upper(), Color(0.16, 0.52, 0.34), Color(0.55, 1.0, 0.72), 14)
		b_wd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_wd.pressed.connect(func(): _withdraw_from_box(selected_box_slot))
		act.add_child(b_wd)

		var b_rel := _btn("SOLTAR", Color(0.62, 0.16, 0.20), Color(1.0, 0.55, 0.60), 14)
		b_rel.pressed.connect(func():
			var name_r := bmon.nickname
			box_arr[selected_box_slot] = null
			selected_box_slot = -1
			status_lbl.text = "Adeus, %s! Foi solto na natureza." % name_r
			state_changed.emit()
			_render()
		)
		act.add_child(b_rel)


func _deposit_from_party(p_idx: int, preferred_slot: int = -1) -> void:
	if party.size() <= 1:
		status_lbl.text = "Voce precisa manter pelo menos 1 Pokemon na sua equipe!"
		return
	var box_arr: Array = pc_boxes[current_box]
	var target_slot := preferred_slot
	if target_slot < 0 or box_arr[target_slot] != null:
		target_slot = -1
		for s in range(BOX_CAPACITY):
			if box_arr[s] == null:
				target_slot = s
				break
	if target_slot < 0:
		status_lbl.text = "A Box %d esta cheia! Troque para outra Box." % (current_box + 1)
		return
	var mon: PokemonInstance = party[p_idx]
	party.remove_at(p_idx)
	box_arr[target_slot] = mon
	selected_party_idx = -1
	status_lbl.text = "%s foi depositado na Box %d!" % [mon.nickname, current_box + 1]
	state_changed.emit()
	_render()


func _withdraw_from_box(slot_idx: int) -> void:
	if party.size() >= 6:
		status_lbl.text = "Sua equipe ja esta cheia (6/6)! Deposite alguem primeiro."
		return
	var box_arr: Array = pc_boxes[current_box]
	var mon: PokemonInstance = box_arr[slot_idx]
	if mon == null:
		return
	box_arr[slot_idx] = null
	party.append(mon)
	selected_box_slot = -1
	status_lbl.text = "%s entrou na sua equipe!" % mon.nickname
	state_changed.emit()
	_render()


# ============================================================
# ITEM STORAGE (BAG <-> PC ITEMS)
# ============================================================
func _render_item_storage() -> void:
	title_lbl.text = "PC DE RED — ARMAZENAMENTO DE ITENS"
	sub_lbl.text = "Sua Bag a esquerda | Itens no PC a direita. Clique em '1' ou 'Tudo' para mover."

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 12)
	content_box.add_child(hb)

	# LEFT: BAG ITEMS (Deposit to PC)
	hb.add_child(_build_item_column("SUA BAG (Depositar -> PC)", bag, true))
	# RIGHT: PC ITEMS (Withdraw to Bag)
	hb.add_child(_build_item_column("ITENS NO PC (Retirar -> Bag)", pc_items, false))


func _build_item_column(header: String, source_dict: Dictionary, is_deposit: bool) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _sb(
		Color(0.08, 0.16, 0.28, 0.95) if is_deposit else Color(0.07, 0.19, 0.22, 0.95),
		Color(0.35, 0.68, 0.98) if is_deposit else Color(0.40, 0.92, 0.72), 8, 2
	))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)

	v.add_child(_lbl(header, 16, Color(1.0, 0.92, 0.45) if is_deposit else Color(0.55, 1.0, 0.78)))

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(sc)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	sc.add_child(list)

	var keys: Array = []
	for k in source_dict.keys():
		if int(source_dict[k]) > 0:
			keys.append(str(k))
	keys.sort()

	if keys.is_empty():
		list.add_child(_lbl("Nenhum item aqui.", 14, Color(0.55, 0.65, 0.75)))
	else:
		for sym in keys:
			var qty := int(source_dict[sym])
			var idata: Dictionary = BattleDB.items.get(sym, {})
			var iname := str(idata.get("name", sym))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)

			var ico := TextureRect.new()
			ico.custom_minimum_size = Vector2(26, 26)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var icon_name := str(idata.get("icon", ""))
			if icon_name != "":
				var ip := "res://assets/battle/icons/%s.png" % icon_name
				if ResourceLoader.exists(ip):
					ico.texture = load(ip)
			row.add_child(ico)

			var nl := _lbl("%s  x%d" % [iname, qty], 14, Color(1, 1, 1))
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(nl)

			var s_key: String = str(sym)
			var b1 := _btn("1", Color(0.18, 0.40, 0.62) if is_deposit else Color(0.18, 0.50, 0.36), Color(0.65, 0.88, 1.0), 13)
			b1.pressed.connect(func(): _transfer_item(s_key, 1, is_deposit))
			row.add_child(b1)

			if qty > 1:
				var ball := _btn("Tudo", Color(0.22, 0.34, 0.54) if is_deposit else Color(0.16, 0.42, 0.46), Color(0.75, 0.90, 1.0), 13)
				ball.pressed.connect(func(): _transfer_item(s_key, qty, is_deposit))
				row.add_child(ball)

			list.add_child(row)

	return panel


func _transfer_item(sym: String, amount: int, deposit: bool) -> void:
	var src: Dictionary = bag if deposit else pc_items
	var dst: Dictionary = pc_items if deposit else bag
	var have := int(src.get(sym, 0))
	var mv := mini(have, amount)
	if mv <= 0:
		return
	src[sym] = have - mv
	if int(src[sym]) <= 0:
		src.erase(sym)
	dst[sym] = int(dst.get(sym, 0)) + mv
	var iname := str(BattleDB.items.get(sym, {}).get("name", sym))
	status_lbl.text = ("Depositou %dx %s no PC!" if deposit else "Retirou %dx %s para a Bag!") % [mv, iname]
	state_changed.emit()
	_render()
