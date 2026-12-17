class_name SummaryUI
extends Control

signal closed

var party: Array = []
var selected_idx: int = 0
var ds_font: Font

var list_box: VBoxContainer
var detail_title: Label
var detail_types: HBoxContainer
var detail_sprite: TextureRect
var detail_nature: Label
var detail_ability: Label
var detail_stats: Label
var detail_moves: Label
var detail_exp: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	_build_layout()
	visible = false


func _box(bg: Color, border: Color, rad: int = 6, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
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
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.11, 0.16, 0.24, 0.96)
	add_child(bg)

	# Top Gen 4/5 header bar
	var header := PanelContainer.new()
	header.anchor_left = 0.0
	header.anchor_top = 0.0
	header.anchor_right = 1.0
	header.anchor_bottom = 0.13
	header.add_theme_stylebox_override("panel", _box(Color(0.16, 0.28, 0.46, 1.0), Color(0.55, 0.78, 1.0), 0, 2))
	add_child(header)

	var hrow := HBoxContainer.new()
	header.add_child(hrow)
	var title := _lbl("SUMARIO POKEMON", 18, Color(0.98, 0.99, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Fechar [X]"
	close_btn.focus_mode = Control.FOCUS_NONE
	if ds_font:
		close_btn.add_theme_font_override("font", ds_font)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.add_theme_stylebox_override("normal", _box(Color(0.75, 0.22, 0.26), Color(1, 1, 1, 0.8), 6, 1))
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hrow.add_child(close_btn)

	# Body split: Party list (left 34%) | Summary card (right 66%)
	var body := HBoxContainer.new()
	body.anchor_left = 0.02
	body.anchor_top = 0.15
	body.anchor_right = 0.98
	body.anchor_bottom = 0.97
	body.add_theme_constant_override("separation", 8)
	add_child(body)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 0.34
	left_panel.add_theme_stylebox_override("panel", _box(Color(0.14, 0.2, 0.3, 0.98), Color(0.45, 0.62, 0.85), 8, 2))
	body.add_child(left_panel)

	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 5)
	left_panel.add_child(list_box)

	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 0.66
	right_panel.add_theme_stylebox_override("panel", _box(Color(0.95, 0.96, 0.98, 0.99), Color(0.24, 0.34, 0.52), 8, 3))
	body.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	right_panel.add_child(rv)

	var top_info := HBoxContainer.new()
	top_info.add_theme_constant_override("separation", 8)
	rv.add_child(top_info)

	# Left half of card: Sprite + Types + Nature + Ability
	var left_card := VBoxContainer.new()
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_card.size_flags_stretch_ratio = 0.45
	top_info.add_child(left_card)

	detail_title = _lbl("#001 Bulbasaur Nv.5", 16, Color(0.1, 0.14, 0.22))
	left_card.add_child(detail_title)

	detail_types = HBoxContainer.new()
	detail_types.add_theme_constant_override("separation", 4)
	left_card.add_child(detail_types)

	detail_sprite = TextureRect.new()
	detail_sprite.custom_minimum_size = Vector2(96, 96)
	detail_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left_card.add_child(detail_sprite)

	detail_nature = _lbl("Nature: Hardy", 13, Color(0.16, 0.24, 0.4))
	left_card.add_child(detail_nature)

	detail_ability = _lbl("Habilidade: Overgrow", 13, Color(0.16, 0.36, 0.22))
	left_card.add_child(detail_ability)

	# Right half of card: Stats (IV/EV) + EXP + Moves
	var right_card := VBoxContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_stretch_ratio = 0.55
	top_info.add_child(right_card)

	detail_stats = _lbl("", 13, Color(0.12, 0.14, 0.2))
	right_card.add_child(detail_stats)

	detail_exp = _lbl("", 12, Color(0.18, 0.42, 0.68))
	right_card.add_child(detail_exp)

	var sep := HSeparator.new()
	right_card.add_child(sep)

	detail_moves = _lbl("", 12, Color(0.16, 0.18, 0.24))
	detail_moves.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_card.add_child(detail_moves)


func open(p_party: Array, start_idx: int = 0) -> void:
	party = p_party
	selected_idx = clampi(start_idx, 0, maxi(0, party.size() - 1))
	visible = true
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel") or event.is_action_pressed("open_menu"):
		visible = false
		closed.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_up") and party.size() > 0:
		selected_idx = (selected_idx - 1 + party.size()) % party.size()
		_refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down") and party.size() > 0:
		selected_idx = (selected_idx + 1) % party.size()
		_refresh()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	for c in list_box.get_children():
		c.queue_free()

	for i in range(party.size()):
		var m: PokemonInstance = party[i]
		var is_sel := (i == selected_idx)
		var b := Button.new()
		var sh := " *" if m.shiny else ""
		var st := (" [" + m.get_display_status() + "]") if m.get_display_status() != "" else ""
		b.text = "%s%s Nv.%d%s\n%d/%d HP" % [m.nickname, sh, m.level, st, m.hp, m.max_hp]
		b.focus_mode = Control.FOCUS_NONE
		if ds_font:
			b.add_theme_font_override("font", ds_font)
		b.add_theme_font_size_override("font_size", 13)
		var bg_col := Color(0.24, 0.48, 0.78) if is_sel else Color(0.18, 0.26, 0.38)
		b.add_theme_stylebox_override("normal", _box(bg_col, Color(0.85, 0.92, 1.0) if is_sel else Color(0.45, 0.55, 0.7), 6, 2 if is_sel else 1))
		var idx := i
		b.pressed.connect(func():
			selected_idx = idx
			_refresh()
		)
		list_box.add_child(b)

	if party.is_empty():
		return
	var mon: PokemonInstance = party[selected_idx]
	var sh_txt := " [SHINY]" if mon.shiny else ""
	detail_title.text = "#%03d %s%s  Nv.%d" % [mon.dex_id, mon.nickname, sh_txt, mon.level]
	detail_sprite.texture = load(mon.get_sprite_path(false))

	for c in detail_types.get_children():
		c.queue_free()
	for t in mon.types:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _box(BattleDB.get_type_color(str(t)), Color(1, 1, 1, 0.8), 4, 1))
		p.add_child(_lbl(str(t).to_upper(), 11, Color(1, 1, 1)))
		detail_types.add_child(p)

	# Nature with +/- highlight
	var nat_data: Dictionary = BattleDB.natures.get(mon.nature, {})
	var bonus_txt := ""
	for k in ["atk", "def", "spa", "spd", "spe"]:
		if float(nat_data.get(k, 1.0)) > 1.05:
			bonus_txt += " +" + k.to_upper()
		elif float(nat_data.get(k, 1.0)) < 0.95:
			bonus_txt += " -" + k.to_upper()
	if bonus_txt == "":
		bonus_txt = " (Neutra)"
	detail_nature.text = "Nature: %s%s" % [mon.nature.capitalize(), bonus_txt]
	detail_ability.text = "Habilidade: %s" % mon.ability.replace("_", " ").capitalize()

	detail_stats.text = (
		"HP:  %3d/%-3d  (IV:%2d EV:%3d)\n" % [mon.hp, mon.max_hp, int(mon.ivs["hp"]), int(mon.evs["hp"])]
		+ "ATK: %3d      (IV:%2d EV:%3d)\n" % [mon.atk, int(mon.ivs["atk"]), int(mon.evs["atk"])]
		+ "DEF: %3d      (IV:%2d EV:%3d)\n" % [mon.def_stat, int(mon.ivs["def"]), int(mon.evs["def"])]
		+ "SPA: %3d      (IV:%2d EV:%3d)\n" % [mon.spa, int(mon.ivs["spa"]), int(mon.evs["spa"])]
		+ "SPD: %3d      (IV:%2d EV:%3d)\n" % [mon.spd, int(mon.ivs["spd"]), int(mon.evs["spd"])]
		+ "SPE: %3d      (IV:%2d EV:%3d)" % [mon.spe, int(mon.ivs["spe"]), int(mon.evs["spe"])]
	)

	var sp: Dictionary = BattleDB.pokemon[mon.species_id]
	var nxt_exp := BattleDB.exp_for_level(int(sp["exp_type"]), mini(100, mon.level + 1))
	detail_exp.text = "EXP: %d  (Prox. Nv: %d)" % [mon.exp, maxi(0, nxt_exp - mon.exp)]

	var mlines: Array[String] = ["GOLPES:"]
	for slot in mon.moves:
		var md: Dictionary = BattleDB.moves.get(slot["id"], {"name": slot["id"], "type": "normal", "power": 0})
		var pwr := str(int(md["power"])) if int(md["power"]) > 0 else "--"
		mlines.append("- %s [%s | Pwr:%s | PP %d/%d]" % [str(md["name"]), str(md["type"]).to_upper(), pwr, int(slot["pp"]), int(slot["max_pp"])])
	detail_moves.text = "\n".join(mlines)
