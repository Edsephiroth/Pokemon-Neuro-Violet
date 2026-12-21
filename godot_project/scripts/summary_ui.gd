class_name SummaryUI
extends Control

signal closed
signal use_hm_requested(mon: PokemonInstance, hm_move: String)

const FIELD_HM_MOVES := {
	"cut": "CUT",
	"fly": "FLY",
	"surf": "SURF",
	"strength": "STRENGTH",
	"flash": "FLASH",
	"rock_smash": "ROCK SMASH",
	"waterfall": "WATERFALL",
}

var party: Array = []
var bag_ref: Dictionary = {}
var selected_idx: int = 0
var allow_field_hm: bool = true
var ds_font: Font
var cry_player: AudioStreamPlayer
var bob_t: float = 0.0
var icon_anim_t: float = 0.0
var party_icon_anims: Array = []

var list_box: VBoxContainer
var detail_title: Label
var detail_types: HBoxContainer
var detail_sprite: TextureRect
var detail_nature: Label
var detail_ability: Label
var detail_item: Label
var detail_stats: Label
var detail_moves: Label
var detail_exp: Label
var hm_bar_box: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	cry_player = AudioStreamPlayer.new()
	cry_player.volume_db = -4.0
	add_child(cry_player)
	_build_layout()
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	if detail_sprite != null:
		bob_t += delta * 4.5
		var s := 1.0 + sin(bob_t) * 0.03
		detail_sprite.scale = Vector2(2.0 - s, s)
	if not party_icon_anims.is_empty():
		icon_anim_t += delta
		for entry in party_icon_anims:
			var at: AtlasTexture = entry["atlas"]
			if at == null:
				continue
			var fainted: bool = bool(entry["fainted"])
			if fainted:
				at.region = Rect2(0, 0, 32, 32)
			else:
				var speed: float = 4.6 if bool(entry["selected"]) else 2.6
				var frame_idx: int = int(floor(icon_anim_t * speed)) % 2
				at.region = Rect2(frame_idx * 32, 0, 32, 32)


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
	bg.color = Color(0.08, 0.64, 0.88, 0.98)
	add_child(bg)
	if ResourceLoader.exists("res://assets/ui/psdk/party_bg.png"):
		var bg_tex := TextureRect.new()
		bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg_tex.texture = load("res://assets/ui/psdk/party_bg.png")
		bg_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(bg_tex)

	# Official PSDK Party Header Bar (team/frameen.png + Back button only!)
	var header := PanelContainer.new()
	header.anchor_left = 0.0
	header.anchor_top = 0.0
	header.anchor_right = 1.0
	header.anchor_bottom = 0.12
	if ResourceLoader.exists("res://assets/ui/psdk/party_header.png"):
		var hsb := StyleBoxTexture.new()
		hsb.texture = load("res://assets/ui/psdk/party_header.png")
		hsb.content_margin_left = 12
		hsb.content_margin_right = 12
		hsb.content_margin_top = 5
		hsb.content_margin_bottom = 5
		header.add_theme_stylebox_override("panel", hsb)
	else:
		header.add_theme_stylebox_override("panel", _box(Color(0.06, 0.24, 0.42, 1.0), Color(0.45, 0.88, 1.0), 0, 2))
	add_child(header)

	var hrow := HBoxContainer.new()
	header.add_child(hrow)

	var close_btn := Button.new()
	close_btn.text = "< Voltar [Esc]"
	close_btn.focus_mode = Control.FOCUS_NONE
	if ds_font:
		close_btn.add_theme_font_override("font", ds_font)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.add_theme_stylebox_override("normal", _box(Color(0.14, 0.18, 0.26), Color(1, 1, 1, 0.9), 10, 2))
	close_btn.add_theme_color_override("font_color", Color(1, 1, 1))
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	hrow.add_child(close_btn)

	# Body split: Official Party list (left 40%) | Official PSDK Summary card (right 60%)
	var body := HBoxContainer.new()
	body.anchor_left = 0.02
	body.anchor_top = 0.14
	body.anchor_right = 0.98
	body.anchor_bottom = 0.97
	body.add_theme_constant_override("separation", 10)
	add_child(body)

	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_stretch_ratio = 0.40
	body.add_child(left_scroll)

	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 6)
	left_scroll.add_child(list_box)

	# Official PSDK Summary Card (graphics/interface/summary/memo.png)
	var right_root := Control.new()
	right_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_root.size_flags_stretch_ratio = 0.60
	body.add_child(right_root)

	var sum_bg := TextureRect.new()
	sum_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists("res://assets/ui/psdk/summary_card.png"):
		sum_bg.texture = load("res://assets/ui/psdk/summary_card.png")
	sum_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sum_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sum_bg.stretch_mode = TextureRect.STRETCH_SCALE
	right_root.add_child(sum_bg)

	# Top-left dark header of summary_card.png: Name + Level
	detail_title = _lbl("#001 Bulbasaur Nv.5", 12, Color(1, 1, 1))
	detail_title.anchor_left = 0.025
	detail_title.anchor_top = 0.018
	detail_title.anchor_right = 0.320
	detail_title.anchor_bottom = 0.112
	detail_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail_title.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.14))
	detail_title.add_theme_constant_override("outline_size", 2)
	right_root.add_child(detail_title)

	# Top-left white square of summary_card.png: Large crisp Pokémon sprite (156x156)
	detail_sprite = TextureRect.new()
	detail_sprite.anchor_left = 0.03
	detail_sprite.anchor_top = 0.12
	detail_sprite.anchor_right = 0.32
	detail_sprite.anchor_bottom = 0.565
	detail_sprite.pivot_offset = Vector2(78, 78)
	detail_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	detail_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right_root.add_child(detail_sprite)

	# Top-right lined panel of summary_card.png: Types + Stats (IV/EV) + EXP
	var right_card := VBoxContainer.new()
	right_card.anchor_left = 0.355
	right_card.anchor_top = 0.09
	right_card.anchor_right = 0.965
	right_card.anchor_bottom = 0.60
	right_card.add_theme_constant_override("separation", 4)
	right_root.add_child(right_card)

	detail_types = HBoxContainer.new()
	detail_types.add_theme_constant_override("separation", 5)
	right_card.add_child(detail_types)

	detail_stats = _lbl("", 14, Color(0.10, 0.14, 0.22))
	right_card.add_child(detail_stats)

	detail_exp = _lbl("", 14, Color(0.18, 0.42, 0.68))
	right_card.add_child(detail_exp)

	# Bottom lined panel of summary_card.png: Nature, Ability, Item | Moves + Field HMs
	var bot_row := HBoxContainer.new()
	bot_row.anchor_left = 0.035
	bot_row.anchor_top = 0.645
	bot_row.anchor_right = 0.965
	bot_row.anchor_bottom = 0.945
	bot_row.add_theme_constant_override("separation", 12)
	right_root.add_child(bot_row)

	var bot_left := VBoxContainer.new()
	bot_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_left.size_flags_stretch_ratio = 0.44
	bot_left.add_theme_constant_override("separation", 4)
	bot_row.add_child(bot_left)

	detail_nature = _lbl("Nature: Hardy", 14, Color(0.14, 0.22, 0.40))
	bot_left.add_child(detail_nature)

	detail_ability = _lbl("Habilidade: Overgrow", 14, Color(0.14, 0.38, 0.22))
	bot_left.add_child(detail_ability)

	detail_item = _lbl("Item: Nenhum", 13, Color(0.54, 0.28, 0.10))
	bot_left.add_child(detail_item)

	var bot_right := VBoxContainer.new()
	bot_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_right.size_flags_stretch_ratio = 0.56
	bot_right.add_theme_constant_override("separation", 4)
	bot_row.add_child(bot_right)

	detail_moves = _lbl("", 14, Color(0.12, 0.15, 0.22))
	detail_moves.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bot_right.add_child(detail_moves)

	hm_bar_box = HBoxContainer.new()
	hm_bar_box.add_theme_constant_override("separation", 6)
	bot_right.add_child(hm_bar_box)


func open(p_party: Array, start_idx: int = 0, can_use_hm: bool = true) -> void:
	party = p_party
	allow_field_hm = can_use_hm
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
	party_icon_anims.clear()
	for c in list_box.get_children():
		c.queue_free()

	for i in range(party.size()):
		var m: PokemonInstance = party[i]
		var is_sel := (i == selected_idx)
		var card := Control.new()
		card.custom_minimum_size = Vector2(0, 86)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_STOP

		# Official PSDK Party Slot Graphic (131x56 proportional regions — no yellow tint!)
		var slot_bg := TextureRect.new()
		slot_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var slot_tex_path := "res://assets/ui/psdk/party_slot_sel.png" if is_sel else "res://assets/ui/psdk/party_slot_normal.png"
		if ResourceLoader.exists(slot_tex_path):
			slot_bg.texture = load(slot_tex_path)
		slot_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		slot_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		slot_bg.stretch_mode = TextureRect.STRETCH_SCALE
		slot_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(slot_bg)

		# 1. Official 2-Frame Animated Mini Pokémon Icon (pokeicon 64x32 -> 32x32) centered in top-left cutout
		var icon := TextureRect.new()
		icon.anchor_left = 0.02
		icon.anchor_top = 0.00
		icon.anchor_right = 0.24
		icon.anchor_bottom = 0.56
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mini_path := m.get_mini_icon_path()
		var mini_tex: Texture2D = load(mini_path) if ResourceLoader.exists(mini_path) else null
		if mini_tex != null and mini_tex.get_width() >= 64 and mini_tex.get_height() == 32:
			var at := AtlasTexture.new()
			at.atlas = mini_tex
			at.region = Rect2(0, 0, 32, 32)
			icon.texture = at
			party_icon_anims.append({"atlas": at, "selected": is_sel, "fainted": m.hp <= 0})
		elif mini_tex != null:
			icon.texture = mini_tex
		card.add_child(icon)

		# 2. Name + Gender + Shiny + Status inside the top dark slate band
		var sh := " ★" if m.shiny else ""
		var gs := (" " + m.get_gender_symbol()) if m.get_gender_symbol() != "" else ""
		var st := (" [" + m.get_display_status() + "]") if m.get_display_status() != "" else ""
		var nl := _lbl("%s%s%s%s" % [m.nickname, gs, sh, st], 14, Color(1, 1, 1))
		nl.anchor_left = 0.275
		nl.anchor_top = 0.13
		nl.anchor_right = 0.94
		nl.anchor_bottom = 0.42
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nl.add_theme_color_override("font_outline_color", Color(0.06, 0.09, 0.16))
		nl.add_theme_constant_override("outline_size", 3)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(nl)

		# 3. HP Bar placed directly inside the official dark HP trough next to the PV/HP label
		var hp_bar := ProgressBar.new()
		hp_bar.anchor_left = 0.375
		hp_bar.anchor_top = 0.468
		hp_bar.anchor_right = 0.785
		hp_bar.anchor_bottom = 0.562
		hp_bar.max_value = maxf(1.0, float(m.max_hp))
		hp_bar.value = float(m.hp)
		hp_bar.show_percentage = false
		hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hp_bg := StyleBoxFlat.new()
		hp_bg.bg_color = Color(0.18, 0.20, 0.24, 0.95)
		hp_bg.set_corner_radius_all(2)
		hp_bar.add_theme_stylebox_override("background", hp_bg)
		var ratio := float(m.hp) / maxf(1.0, float(m.max_hp))
		var hcol := Color(0.16, 0.88, 0.32) if ratio > 0.5 else (Color(0.96, 0.78, 0.14) if ratio > 0.2 else Color(0.94, 0.22, 0.22))
		var hfill := StyleBoxFlat.new()
		hfill.bg_color = hcol
		hfill.set_corner_radius_all(2)
		hp_bar.add_theme_stylebox_override("fill", hfill)
		card.add_child(hp_bar)

		# Compact HP digits to the right of the HP bar
		var hl := _lbl("%d/%d" % [m.hp, m.max_hp], 11, Color(0.96, 0.98, 1.0))
		hl.anchor_left = 0.795
		hl.anchor_top = 0.41
		hl.anchor_right = 0.955
		hl.anchor_bottom = 0.60
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hl.add_theme_color_override("font_outline_color", Color(0.06, 0.09, 0.16))
		hl.add_theme_constant_override("outline_size", 2)
		hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(hl)

		# 4. Level number next to the yellow "N." badge on the bottom-left
		var lv_l := _lbl("%d" % m.level, 14, Color(1.0, 0.96, 0.70))
		lv_l.anchor_left = 0.185
		lv_l.anchor_top = 0.60
		lv_l.anchor_right = 0.30
		lv_l.anchor_bottom = 0.85
		lv_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lv_l.add_theme_color_override("font_outline_color", Color(0.06, 0.09, 0.16))
		lv_l.add_theme_constant_override("outline_size", 3)
		lv_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(lv_l)

		# 5. EXP Progress Bar (NO number!) inside the bottom blue strip
		var exp_bar := ProgressBar.new()
		exp_bar.anchor_left = 0.31
		exp_bar.anchor_top = 0.705
		exp_bar.anchor_right = 0.935
		exp_bar.anchor_bottom = 0.805
		exp_bar.max_value = 100.0
		exp_bar.value = clampf(m.get_exp_progress() * 100.0, 0.0, 100.0)
		exp_bar.show_percentage = false
		exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var exp_bg := StyleBoxFlat.new()
		exp_bg.bg_color = Color(0.10, 0.20, 0.34, 0.90)
		exp_bg.border_color = Color(0.75, 0.90, 1.0, 0.85)
		exp_bg.set_border_width_all(1)
		exp_bg.set_corner_radius_all(3)
		exp_bar.add_theme_stylebox_override("background", exp_bg)
		var exp_fill := StyleBoxFlat.new()
		exp_fill.bg_color = Color(0.28, 0.86, 1.0)
		exp_fill.set_corner_radius_all(2)
		exp_bar.add_theme_stylebox_override("fill", exp_fill)
		card.add_child(exp_bar)

		var idx := i
		card.gui_input.connect(func(ev_in: InputEvent):
			if (ev_in is InputEventMouseButton and ev_in.pressed) or (ev_in is InputEventScreenTouch and ev_in.pressed):
				selected_idx = idx
				_refresh()
		)
		list_box.add_child(card)

	if party.is_empty():
		return
	var mon: PokemonInstance = party[selected_idx]
	var sh_txt := " ★" if mon.shiny else ""
	var g_txt := (" " + mon.get_gender_symbol()) if mon.get_gender_symbol() != "" else ""
	detail_title.text = "#%03d %s%s%s  Nv.%d" % [mon.dex_id, mon.nickname, g_txt, sh_txt, mon.level]
	detail_sprite.texture = load(mon.get_sprite_path(false))
	var hop := create_tween()
	hop.tween_property(detail_sprite, "scale", Vector2(1.16, 0.86), 0.08)
	hop.tween_property(detail_sprite, "scale", Vector2(0.90, 1.14), 0.10)
	hop.tween_property(detail_sprite, "scale", Vector2.ONE, 0.09)
	var cry := BattleDB.get_cry_stream(mon.dex_id)
	if cry != null and cry_player != null:
		cry_player.stream = cry
		cry_player.play()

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
	if mon.held_item != "":
		var it_name := str(BattleDB.items.get(mon.held_item, {"name": mon.held_item})["name"])
		detail_item.text = "Item: %s" % it_name
	else:
		detail_item.text = "Item: Nenhum"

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

	# Render clickable Field HM buttons when opened from Overworld Menu!
	for c in hm_bar_box.get_children():
		c.queue_free()
	if allow_field_hm:
		var known_hms: Array[String] = []
		for slot in mon.moves:
			var mid: String = str(slot["id"])
			if FIELD_HM_MOVES.has(mid) and not known_hms.has(mid):
				known_hms.append(mid)
		if not known_hms.is_empty():
			hm_bar_box.add_child(_lbl("HM:", 13, Color(0.10, 0.34, 0.62)))
			for hm_id in known_hms:
				var hm_label: String = str(FIELD_HM_MOVES[hm_id])
				var hb := Button.new()
				hb.text = "Usar " + hm_label
				hb.focus_mode = Control.FOCUS_NONE
				if ds_font:
					hb.add_theme_font_override("font", ds_font)
				hb.add_theme_font_size_override("font_size", 13)
				hb.add_theme_color_override("font_color", Color(1, 1, 1))
				hb.add_theme_stylebox_override("normal", _box(Color(0.12, 0.48, 0.82), Color(0.75, 0.92, 1.0), 8, 2))
				hb.add_theme_stylebox_override("hover", _box(Color(0.18, 0.58, 0.94), Color(1, 1, 1), 8, 2))
				hb.add_theme_stylebox_override("pressed", _box(Color(0.08, 0.36, 0.66), Color(1, 1, 1), 8, 2))
				var m_ref: PokemonInstance = mon
				var hm_ref: String = hm_id
				hb.pressed.connect(func():
					visible = false
					closed.emit()
					use_hm_requested.emit(m_ref, hm_ref)
				)
				hm_bar_box.add_child(hb)
