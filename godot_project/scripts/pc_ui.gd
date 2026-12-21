class_name PCStorageUI
extends Control

signal closed
signal state_changed
signal refresh_events_requested

const NUM_BOXES := 8
const BOX_CAPACITY := 30

var ds_font: Font
var sfx_player: AudioStreamPlayer

# References to live game state (mutated in-place)
var party: Array = []
var bag: Dictionary = {}
var pc_boxes: Array = []      # Array of 8 Arrays (each holds up to 30 PokemonInstance or null)
var pc_items: Dictionary = {} # item_sym -> qty
var world_events: Dictionary = {} # {"outbreak": {...}, "shiny": {...}, "rare": {...}}

var current_mode: String = "corner_menu" # "corner_menu" | "your_pc_news" | "your_pc_items" | "bill_pokemon"
var current_box: int = 0
var selected_party_idx: int = -1
var selected_box_slot: int = -1

# Top-right classic Pokémon PC menu
var corner_panel: PanelContainer

# Full-screen terminal for Your PC (News/Items) and Bill's PC (Boxes)
var full_dim: ColorRect
var full_panel: PanelContainer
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
	b.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.14))
	b.add_theme_constant_override("outline_size", 2)
	if ResourceLoader.exists("res://assets/ui/psdk/pc_btn_list.png"):
		var tex: Texture2D = load("res://assets/ui/psdk/pc_btn_list.png")
		var n := StyleBoxTexture.new()
		n.texture = tex
		n.modulate_color = bg.lightened(0.35)
		n.content_margin_left = 10; n.content_margin_right = 10; n.content_margin_top = 6; n.content_margin_bottom = 6
		var h := StyleBoxTexture.new()
		h.texture = tex
		h.modulate_color = bg.lightened(0.55)
		h.content_margin_left = 10; h.content_margin_right = 10; h.content_margin_top = 6; h.content_margin_bottom = 6
		b.add_theme_stylebox_override("normal", n)
		b.add_theme_stylebox_override("hover", h)
		b.add_theme_stylebox_override("pressed", h)
	else:
		b.add_theme_stylebox_override("normal", _sb(bg, border, 8, 2))
		b.add_theme_stylebox_override("hover", _sb(bg.lightened(0.14), Color(1, 1, 1), 8, 2))
		b.add_theme_stylebox_override("pressed", _sb(bg.darkened(0.14), Color(1, 1, 1), 8, 2))
	return b


func _build_layout() -> void:
	# 1. Classic Top-Right Corner PC Menu!
	corner_panel = PanelContainer.new()
	corner_panel.anchor_left = 0.62
	corner_panel.anchor_right = 0.98
	corner_panel.anchor_top = 0.05
	corner_panel.anchor_bottom = 0.56
	corner_panel.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.12, 0.22, 0.97), Color(0.35, 0.84, 1.0), 12, 3))
	add_child(corner_panel)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	corner_panel.add_child(cv)

	var c_head := _lbl("SISTEMA DE PC", 19, Color(0.50, 0.94, 1.0))
	c_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(c_head)

	var b_your_pc := _btn("Your PC  (Noticias & Itens)", Color(0.14, 0.44, 0.38), Color(0.50, 0.95, 0.78), 16)
	b_your_pc.custom_minimum_size = Vector2(0, 44)
	b_your_pc.pressed.connect(func():
		current_mode = "your_pc_news"
		_render()
	)
	cv.add_child(b_your_pc)

	var b_bill_pc := _btn("PC de Bill  (Pokemon Boxes)", Color(0.14, 0.38, 0.64), Color(0.50, 0.88, 1.0), 16)
	b_bill_pc.custom_minimum_size = Vector2(0, 44)
	b_bill_pc.pressed.connect(func():
		current_mode = "bill_pokemon"
		selected_party_idx = -1
		selected_box_slot = -1
		_render()
	)
	cv.add_child(b_bill_pc)

	var b_items_quick := _btn("Armazenar Itens (PC)", Color(0.20, 0.34, 0.52), Color(0.65, 0.86, 1.0), 15)
	b_items_quick.custom_minimum_size = Vector2(0, 38)
	b_items_quick.pressed.connect(func():
		current_mode = "your_pc_items"
		_render()
	)
	cv.add_child(b_items_quick)

	var b_off := _btn("Desligar PC  [Esc]", Color(0.62, 0.16, 0.22), Color(1.0, 0.62, 0.68), 15)
	b_off.custom_minimum_size = Vector2(0, 38)
	b_off.pressed.connect(_close)
	cv.add_child(b_off)

	# 2. Full-screen Terminal Panel (shown when inside Your PC or Bill's PC)
	full_dim = ColorRect.new()
	full_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	full_dim.color = Color(0.03, 0.07, 0.14, 0.88)
	add_child(full_dim)

	full_panel = PanelContainer.new()
	full_panel.anchor_left = 0.03
	full_panel.anchor_right = 0.97
	full_panel.anchor_top = 0.04
	full_panel.anchor_bottom = 0.96
	full_panel.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.12, 0.22, 0.98), Color(0.28, 0.78, 0.98), 12, 3))
	add_child(full_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	full_panel.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)

	title_lbl = _lbl("YOUR PC", 21, Color(0.45, 0.92, 1.0))
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_lbl)

	var btn_back := _btn("< MENU PC", Color(0.16, 0.28, 0.48), Color(0.45, 0.78, 1.0), 14)
	btn_back.pressed.connect(func():
		current_mode = "corner_menu"
		selected_party_idx = -1
		selected_box_slot = -1
		_render()
	)
	top.add_child(btn_back)

	var btn_close := _btn("DESLIGAR", Color(0.65, 0.16, 0.22), Color(1.0, 0.65, 0.70), 14)
	btn_close.pressed.connect(_close)
	top.add_child(btn_close)

	sub_lbl = _lbl("", 14, Color(0.80, 0.90, 1.0))
	v.add_child(sub_lbl)

	content_box = Control.new()
	content_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(content_box)

	status_lbl = _lbl("", 14, Color(1.0, 0.92, 0.55))
	v.add_child(status_lbl)


func open(p_party: Array, p_bag: Dictionary, p_boxes: Array, p_items: Dictionary, p_events: Dictionary = {}) -> void:
	party = p_party
	bag = p_bag
	pc_boxes = p_boxes
	pc_items = p_items
	world_events = p_events
	current_mode = "corner_menu"
	selected_party_idx = -1
	selected_box_slot = -1
	status_lbl.text = ""

	if sfx_player != null and ResourceLoader.exists("res://assets/audio/pc_open.wav"):
		sfx_player.stream = load("res://assets/audio/pc_open.wav")
		sfx_player.play()

	visible = true
	_render()


func update_events(p_events: Dictionary) -> void:
	world_events = p_events
	if visible and current_mode == "your_pc_news":
		status_lbl.text = "Boletim atualizado! Novos acontecimentos detectados em Kanto!"
		_render()


func _close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel") or event.is_action_pressed("open_menu"):
		if current_mode != "corner_menu":
			current_mode = "corner_menu"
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
	var is_corner := (current_mode == "corner_menu")
	corner_panel.visible = is_corner
	full_dim.visible = not is_corner
	full_panel.visible = not is_corner
	if is_corner:
		return

	_clear_content()
	if current_mode == "your_pc_news":
		_render_your_pc_news()
	elif current_mode == "your_pc_items":
		_render_item_storage()
	elif current_mode == "bill_pokemon":
		_render_pokemon_storage()


# ============================================================
# YOUR PC — BOLETIM DE ACONTECIMENTOS (OUTBREAKS / SHINYS / RAROS)
# ============================================================
func _render_your_pc_news() -> void:
	title_lbl.text = "YOUR PC — ACONTECIMENTOS EM KANTO"
	sub_lbl.text = "Acompanhe Mass Outbreaks, avistamentos Shiny e Pokemon raros ativos agora nas rotas!"

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 10)
	content_box.add_child(v)

	# Tabs bar inside Your PC
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)

	var t_news := _btn("Boletim: Outbreaks / Shinys / Raros", Color(0.16, 0.52, 0.42), Color(0.65, 1.0, 0.84), 14)
	tabs.add_child(t_news)

	var t_items := _btn("Armazenamento de Itens", Color(0.16, 0.28, 0.46), Color(0.55, 0.80, 1.0), 14)
	t_items.pressed.connect(func():
		current_mode = "your_pc_items"
		_render()
	)
	tabs.add_child(t_items)

	var spc := Control.new()
	spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spc)

	var b_ref := _btn("Atualizar Noticias", Color(0.56, 0.36, 0.14), Color(1.0, 0.84, 0.42), 14)
	b_ref.pressed.connect(func(): refresh_events_requested.emit())
	tabs.add_child(b_ref)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)

	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 10)
	sc.add_child(cards)

	var now_ms: int = Time.get_ticks_msec()
	var shown_any: bool = false

	# 1. MASS OUTBREAK CARD (NO percentages shown!)
	if world_events.has("outbreak"):
		var ev: Dictionary = world_events["outbreak"]
		var rem_m: int = maxi(1, int(ceil(float(int(ev.get("expires_at_ms", now_ms)) - now_ms) / 60000.0)))
		if int(ev.get("expires_at_ms", now_ms + 1)) > now_ms:
			shown_any = true
			cards.add_child(_build_event_card(
				"MASS OUTBREAK (SURTO EM MASSA)  —  %d min restantes" % rem_m,
				str(ev.get("species_id", "eevee")),
				str(ev.get("zone_name", "Rota 1")),
				"Um grande surto de %s foi detectado em %s! Muitos exemplares estao aparecendo na grama alta desta area por tempo limitado." % [str(ev.get("species_name", "Eevee")), str(ev.get("zone_name", "Rota 1"))],
				Color(0.16, 0.30, 0.54, 0.96),
				Color(0.42, 0.86, 1.0),
				false
			))

	# 2. SHINY SIGHTING CARD (NO percentages shown!)
	if world_events.has("shiny"):
		var ev: Dictionary = world_events["shiny"]
		var rem_m: int = maxi(1, int(ceil(float(int(ev.get("expires_at_ms", now_ms)) - now_ms) / 60000.0)))
		if int(ev.get("expires_at_ms", now_ms + 1)) > now_ms:
			shown_any = true
			cards.add_child(_build_event_card(
				"APARICAO SHINY (★ BRILHANTE)  —  %d min restantes" % rem_m,
				str(ev.get("species_id", "pikachu")),
				str(ev.get("zone_name", "Floresta de Viridian")),
				"Treinadores avistaram um %s SHINY (★) em %s! Explore a area antes que ele desapareca." % [str(ev.get("species_name", "Pikachu")), str(ev.get("zone_name", "Floresta de Viridian"))],
				Color(0.38, 0.28, 0.08, 0.96),
				Color(1.0, 0.88, 0.30),
				true
			))

	# 3. RARE KANTO POKEMON SIGHTING CARD (NO percentages shown!)
	if world_events.has("rare"):
		var ev: Dictionary = world_events["rare"]
		var rem_m: int = maxi(1, int(ceil(float(int(ev.get("expires_at_ms", now_ms)) - now_ms) / 60000.0)))
		if int(ev.get("expires_at_ms", now_ms + 1)) > now_ms:
			shown_any = true
			cards.add_child(_build_event_card(
				"POKEMON RARO NA AREA  —  %d min restantes" % rem_m,
				str(ev.get("species_id", "dratini")),
				str(ev.get("zone_name", "Rota 2")),
				"Um raro %s foi visto vagando por %s! Procure na grama alta desta regiao enquanto o avistamento estiver ativo." % [str(ev.get("species_name", "Dratini")), str(ev.get("zone_name", "Rota 2"))],
				Color(0.28, 0.14, 0.42, 0.96),
				Color(0.84, 0.54, 1.0),
				false
			))

	if not shown_any:
		var empty_p := PanelContainer.new()
		empty_p.add_theme_stylebox_override("panel", _sb(Color(0.10, 0.18, 0.30, 0.92), Color(0.45, 0.72, 0.95), 10, 2))
		var el := _lbl("Nenhum fenomeno especial reportado em Kanto no momento.\nContinue explorando novas areas e batalhando — novos surtos, shinys e raros podem surgir a qualquer hora!", 15, Color(0.88, 0.94, 1.0))
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_p.add_child(el)
		cards.add_child(empty_p)


func _build_event_card(badge: String, species_id: String, zone_name: String, desc: String, bg: Color, border: Color, is_shiny: bool) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(bg, border, 10, 2))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	p.add_child(hb)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(72, 72)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var sp_data: Dictionary = BattleDB.pokemon.get(species_id, {})
	var dex_id := int(sp_data.get("id", 25))
	var folder := "front_shiny" if is_shiny else "front"
	var sp_path := "res://assets/battle/%s/%04d.png" % [folder, dex_id]
	if not ResourceLoader.exists(sp_path):
		sp_path = "res://assets/battle/front/%04d.png" % dex_id
	if ResourceLoader.exists(sp_path):
		ico.texture = load(sp_path)
	hb.add_child(ico)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 4)
	hb.add_child(tv)

	var sp_name := str(sp_data.get("name", species_id.capitalize()))
	var head := _lbl("%s  |  %s  @  %s" % [badge, sp_name.to_upper() + (" ★" if is_shiny else ""), zone_name.to_upper()], 16, border)
	tv.add_child(head)

	var dl := _lbl(desc, 14, Color(0.95, 0.97, 1.0))
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(dl)

	return p


# ============================================================
# POKEMON STORAGE (PARTY <-> BOXES 1..8)
# ============================================================
func _render_pokemon_storage() -> void:
	title_lbl.text = "PC DE BILL — BOX %d / %d" % [current_box + 1, NUM_BOXES]
	sub_lbl.text = "Equipe (%d/6) a esquerda | Box %d a direita. Clique em um Pokemon da Box para colocar na Party ou trocar!" % [party.size(), current_box + 1]

	var box_arr: Array = pc_boxes[current_box]
	var has_box_sel := (selected_box_slot >= 0 and selected_box_slot < box_arr.size() and box_arr[selected_box_slot] != null)

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 12)
	content_box.add_child(hb)

	# LEFT PANEL: PARTY (6 slots)
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(255, 0)
	left_panel.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.16, 0.28, 0.95), Color(0.35, 0.65, 0.95), 8, 2))
	hb.add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	left_panel.add_child(lv)

	lv.add_child(_lbl("PARTY ATUAL (%d/6)" % party.size(), 16, Color(1.0, 0.92, 0.45)))

	for i in range(6):
		if i < party.size():
			var m: PokemonInstance = party[i]
			var is_sel := (selected_party_idx == i)
			var row_btn := Button.new()
			row_btn.focus_mode = Control.FOCUS_NONE
			row_btn.custom_minimum_size = Vector2(0, 42)
			row_btn.add_theme_stylebox_override("normal", _sb(
				Color(0.22, 0.46, 0.72) if is_sel else (Color(0.14, 0.34, 0.44) if has_box_sel else Color(0.12, 0.22, 0.36)),
				Color(1.0, 0.92, 0.40) if is_sel else (Color(0.45, 0.95, 0.72) if has_box_sel else Color(0.35, 0.55, 0.80)), 6, 2
			))
			var rh := HBoxContainer.new()
			rh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_theme_constant_override("separation", 6)
			row_btn.add_child(rh)

			var ico := TextureRect.new()
			ico.custom_minimum_size = Vector2(34, 34)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sp_p := m.get_sprite_path(false)
			if ResourceLoader.exists(sp_p):
				ico.texture = load(sp_p)
			rh.add_child(ico)

			var swap_hint := " [Trocar]" if has_box_sel else ""
			var info := _lbl("%s  Nv.%d%s\nHP %d/%d" % [m.nickname, m.level, swap_hint, m.hp, m.max_hp], 12, Color(1, 1, 1))
			info.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(info)

			var idx: int = i
			row_btn.pressed.connect(func():
				if has_box_sel:
					_swap_party_and_box(idx, selected_box_slot)
				else:
					selected_party_idx = idx
					selected_box_slot = -1
					_render()
			)
			lv.add_child(row_btn)
		else:
			if has_box_sel:
				var sel_bm: PokemonInstance = box_arr[selected_box_slot]
				var add_btn := _btn("+ COLOCAR %s AQUI" % sel_bm.nickname.to_upper(), Color(0.14, 0.54, 0.34), Color(0.55, 1.0, 0.72), 13)
				add_btn.custom_minimum_size = Vector2(0, 38)
				add_btn.pressed.connect(func(): _withdraw_from_box(selected_box_slot))
				lv.add_child(add_btn)
			else:
				var empty_l := _lbl("— Slot Vazio —", 13, Color(0.45, 0.55, 0.68))
				empty_l.custom_minimum_size = Vector2(0, 34)
				empty_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				lv.add_child(empty_l)

	if selected_party_idx >= 0 and selected_party_idx < party.size():
		var sel_m: PokemonInstance = party[selected_party_idx]
		var b_dep := _btn("DEPOSITAR %s -> BOX %d" % [sel_m.nickname.to_upper(), current_box + 1], Color(0.16, 0.44, 0.68), Color(0.55, 0.88, 1.0), 13)
		b_dep.custom_minimum_size = Vector2(0, 34)
		b_dep.pressed.connect(func(): _deposit_from_party(selected_party_idx))
		lv.add_child(b_dep)

	# RIGHT PANEL: BOX NAV + ALWAYS-VISIBLE ACTION BAR + BOX GRID (6x5 = 30 slots)
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.13, 0.24, 0.95), Color(0.32, 0.78, 0.98), 8, 2))
	hb.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right_panel.add_child(rv)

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

	var box_title := _lbl("BOX %d" % (current_box + 1), 17, Color(0.55, 0.95, 1.0))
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

	# ALWAYS-VISIBLE TOP ACTION BAR (never clipped!)
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 8)
	rv.add_child(act)

	if has_box_sel:
		var bmon: PokemonInstance = box_arr[selected_box_slot]
		if party.size() < 6:
			var b_wd := _btn("<< COLOCAR %s NA PARTY" % bmon.nickname.to_upper(), Color(0.14, 0.56, 0.34), Color(0.55, 1.0, 0.72), 14)
			b_wd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_wd.custom_minimum_size = Vector2(0, 34)
			b_wd.pressed.connect(func(): _withdraw_from_box(selected_box_slot))
			act.add_child(b_wd)
		else:
			var sw_lbl := _lbl("Party cheia (6/6): clique em um Pokemon da Party a esquerda para TROCAR com %s!" % bmon.nickname, 13, Color(1.0, 0.92, 0.45))
			sw_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			act.add_child(sw_lbl)

		var b_rel := _btn("SOLTAR", Color(0.62, 0.16, 0.20), Color(1.0, 0.55, 0.60), 13)
		b_rel.custom_minimum_size = Vector2(0, 34)
		b_rel.pressed.connect(func():
			var name_r: String = bmon.nickname
			box_arr[selected_box_slot] = null
			selected_box_slot = -1
			status_lbl.text = "Adeus, %s! Foi solto na natureza." % name_r
			state_changed.emit()
			_render()
		)
		act.add_child(b_rel)
	else:
		var hint_bar := _lbl("Selecione um Pokemon da Box para colocar na Party, ou da Party para depositar/trocar.", 13, Color(0.75, 0.88, 1.0))
		act.add_child(hint_bar)

	var grid_wrap := PanelContainer.new()
	grid_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wp_path := "res://assets/ui/psdk/pc_box_%d.png" % (current_box + 1)
	if ResourceLoader.exists(wp_path):
		var wsb := StyleBoxTexture.new()
		wsb.texture = load(wp_path)
		wsb.content_margin_left = 6
		wsb.content_margin_right = 6
		wsb.content_margin_top = 6
		wsb.content_margin_bottom = 6
		grid_wrap.add_theme_stylebox_override("panel", wsb)
	else:
		grid_wrap.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.12, 0.22, 0.92), Color(0.28, 0.56, 0.80), 6, 1))
	rv.add_child(grid_wrap)

	var grid := GridContainer.new()
	grid.columns = 6
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	grid_wrap.add_child(grid)

	for s in range(BOX_CAPACITY):
		var mon = box_arr[s] if s < box_arr.size() else null
		var is_sel := (selected_box_slot == s)
		var slot_btn := Button.new()
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot_btn.custom_minimum_size = Vector2(44, 38)
		slot_btn.add_theme_stylebox_override("normal", _sb(
			Color(0.24, 0.48, 0.78, 0.88) if is_sel else (Color(0.08, 0.18, 0.30, 0.68) if mon != null else Color(0.05, 0.10, 0.18, 0.28)),
			Color(1.0, 0.92, 0.40) if is_sel else Color(0.85, 0.92, 1.0, 0.45), 6, 2
		))

		if mon != null:
			var sv := VBoxContainer.new()
			sv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sv.alignment = BoxContainer.ALIGNMENT_CENTER
			slot_btn.add_child(sv)

			var ic := TextureRect.new()
			ic.custom_minimum_size = Vector2(28, 28)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var sp_p: String = mon.get_sprite_path(false)
			if ResourceLoader.exists(sp_p):
				ic.texture = load(sp_p)
			sv.add_child(ic)

			var lv_l := _lbl("Nv.%d" % mon.level, 10, Color(0.90, 0.96, 1.0))
			lv_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lv_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sv.add_child(lv_l)

		var slot_idx: int = s
		slot_btn.pressed.connect(func():
			if box_arr[slot_idx] != null:
				if selected_party_idx >= 0 and selected_party_idx < party.size():
					_swap_party_and_box(selected_party_idx, slot_idx)
				else:
					selected_box_slot = slot_idx
					selected_party_idx = -1
					var sm: PokemonInstance = box_arr[slot_idx]
					status_lbl.text = "Selecionado na Box %d: %s (Nv.%d) — clique em COLOCAR NA PARTY ou em um Pokemon da Party para trocar!" % [current_box + 1, sm.nickname, sm.level]
					_render()
			elif selected_party_idx >= 0 and selected_party_idx < party.size():
				_deposit_from_party(selected_party_idx, slot_idx)
		)
		grid.add_child(slot_btn)


func _swap_party_and_box(p_idx: int, slot_idx: int) -> void:
	var box_arr: Array = pc_boxes[current_box]
	var p_mon: PokemonInstance = party[p_idx]
	var b_mon: PokemonInstance = box_arr[slot_idx]
	if b_mon == null:
		return
	party[p_idx] = b_mon
	box_arr[slot_idx] = p_mon
	selected_party_idx = -1
	selected_box_slot = -1
	status_lbl.text = "%s entrou na sua Party e %s foi para a Box %d!" % [b_mon.nickname, p_mon.nickname, current_box + 1]
	state_changed.emit()
	_render()


func _deposit_from_party(p_idx: int, preferred_slot: int = -1) -> void:
	if party.size() <= 1:
		status_lbl.text = "Voce precisa manter pelo menos 1 Pokemon na sua Party!"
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
		status_lbl.text = "Sua Party ja esta cheia (6/6)! Clique em um Pokemon da Party para trocar diretamente."
		return
	var box_arr: Array = pc_boxes[current_box]
	var mon: PokemonInstance = box_arr[slot_idx]
	if mon == null:
		return
	box_arr[slot_idx] = null
	party.append(mon)
	selected_box_slot = -1
	status_lbl.text = "%s entrou na sua Party!" % mon.nickname
	state_changed.emit()
	_render()


# ============================================================
# YOUR PC — ITEM STORAGE (BAG <-> PC ITEMS)
# ============================================================
func _render_item_storage() -> void:
	title_lbl.text = "YOUR PC — ARMAZENAMENTO DE ITENS"
	sub_lbl.text = "Sua Bag a esquerda | Itens no PC a direita. Clique em '1' ou 'Tudo' para mover."

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 8)
	content_box.add_child(v)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)

	var t_news := _btn("Boletim: Outbreaks / Shinys / Raros", Color(0.16, 0.28, 0.46), Color(0.55, 0.80, 1.0), 14)
	t_news.pressed.connect(func():
		current_mode = "your_pc_news"
		_render()
	)
	tabs.add_child(t_news)

	var t_items := _btn("Armazenamento de Itens", Color(0.16, 0.52, 0.42), Color(0.65, 1.0, 0.84), 14)
	tabs.add_child(t_items)

	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 12)
	v.add_child(hb)

	hb.add_child(_build_item_column("SUA BAG (Depositar -> PC)", bag, true))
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

	var keys: Array[String] = []
	for k in source_dict.keys():
		if int(source_dict[k]) > 0:
			keys.append(str(k))
	keys.sort()

	if keys.is_empty():
		list.add_child(_lbl("Nenhum item aqui.", 14, Color(0.55, 0.65, 0.75)))
	else:
		for sym in keys:
			var qty: int = int(source_dict[sym])
			var idata: Dictionary = BattleDB.items.get(sym, {})
			var iname: String = str(idata.get("name", sym))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)

			var ico := TextureRect.new()
			ico.custom_minimum_size = Vector2(26, 26)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var icon_name: String = str(idata.get("icon", ""))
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
