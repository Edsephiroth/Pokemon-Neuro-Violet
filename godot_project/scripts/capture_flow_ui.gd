class_name CaptureFlowUI
extends Control

signal completed

const MAX_NICK_LEN := 10

const KEY_SETS := {
	"upper": [
		"A","B","C","D","E","F","G","H","I","J",
		"K","L","M","N","O","P","Q","R","S","T",
		"U","V","W","X","Y","Z","-","!","?","."
	],
	"lower": [
		"a","b","c","d","e","f","g","h","i","j",
		"k","l","m","n","o","p","q","r","s","t",
		"u","v","w","x","y","z","-","!","?","."
	],
	"sym": [
		"1","2","3","4","5","6","7","8","9","0",
		"!","?","@","#","$","%","&","*","(",")",
		"+","-","=","/",":",";",",",".","'","~"
	],
}

var ds_font: Font
var cry_player: AudioStreamPlayer
var target_mon: PokemonInstance
var is_new_entry: bool = false
var step_mode: String = "none" # "pokedex" | "ask_nick" | "keyboard"
var kb_page: String = "upper"
var current_nick: String = ""
var input_unlock_ms: int = 0

var root_box: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	cry_player = AudioStreamPlayer.new()
	cry_player.volume_db = -3.0
	add_child(cry_player)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.06, 0.12, 0.90)
	add_child(dim)

	root_box = Control.new()
	root_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root_box)
	visible = false


func _sb(bg: Color, border: Color, rad: int = 8, bw: int = 2, px: int = 10, py: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	return s


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	if ds_font:
		l.add_theme_font_override("font", ds_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _btn(txt: String, bg: Color, border: Color, sz: int = 16, px: int = 8, py: int = 4) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	if ds_font:
		b.add_theme_font_override("font", ds_font)
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_stylebox_override("normal", _sb(bg, border, 8, 2, px, py))
	b.add_theme_stylebox_override("hover", _sb(bg.lightened(0.14), Color(1, 1, 1), 8, 2, px, py))
	b.add_theme_stylebox_override("pressed", _sb(bg.darkened(0.14), Color(1, 1, 1), 8, 2, px, py))
	return b


func start_capture_flow(mon: PokemonInstance, first_time: bool) -> void:
	target_mon = mon
	is_new_entry = first_time
	current_nick = ""
	kb_page = "upper"
	input_unlock_ms = Time.get_ticks_msec() + 700
	visible = true
	if is_new_entry:
		step_mode = "pokedex"
		_render_pokedex_register()
	else:
		step_mode = "ask_nick"
		_render_ask_nickname()


func _clear_root() -> void:
	for c in root_box.get_children():
		c.queue_free()


# ============================================================
# STEP 1: OFFICIAL POKEDEX FIRST-CATCH REGISTRATION ANIMATION
# ============================================================
func _render_pokedex_register() -> void:
	_clear_root()

	var sp: Dictionary = BattleDB.pokemon.get(target_mon.species_id, {})
	var dex_id: int = target_mon.dex_id
	var sp_name: String = str(sp.get("name", target_mon.nickname))
	var desc_txt: String = str(sp.get("description", "Dados registrados com sucesso na Pokedex de Kanto!"))
	var h_m: float = float(sp.get("height", 7)) / 10.0
	var w_kg: float = float(sp.get("weight", 69)) / 10.0

	var card := PanelContainer.new()
	card.anchor_left = 0.08
	card.anchor_right = 0.92
	card.anchor_top = 0.08
	card.anchor_bottom = 0.92
	card.add_theme_stylebox_override("panel", _sb(Color(0.84, 0.14, 0.20, 0.98), Color(1.0, 0.92, 0.88), 14, 4, 16, 12))
	root_box.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	# Pokédex Top Bar
	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", _sb(Color(0.12, 0.14, 0.22), Color(0.45, 0.88, 1.0), 8, 2, 12, 6))
	v.add_child(top_bar)
	var head := _lbl("NOVO REGISTRO NA POKEDEX!  #%03d %s" % [dex_id, sp_name.to_upper()], 20, Color(0.55, 0.95, 1.0))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(head)

	# White Pokédex Inner Display Screen
	var screen := PanelContainer.new()
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.add_theme_stylebox_override("panel", _sb(Color(0.96, 0.98, 1.0, 0.98), Color(0.16, 0.22, 0.32), 10, 3, 14, 10))
	v.add_child(screen)

	var shb := HBoxContainer.new()
	shb.add_theme_constant_override("separation", 16)
	screen.add_child(shb)

	# Left: Pokémon Sprite with bounce animation!
	var spr_box := PanelContainer.new()
	spr_box.custom_minimum_size = Vector2(210, 210)
	spr_box.add_theme_stylebox_override("panel", _sb(Color(0.88, 0.94, 0.98), Color(0.32, 0.54, 0.78), 10, 2, 8, 8))
	shb.add_child(spr_box)

	var spr := TextureRect.new()
	spr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spr.texture = load(target_mon.get_sprite_path(false))
	spr.resized.connect(func(): spr.pivot_offset = spr.size * 0.5)
	spr_box.add_child(spr)

	# Right: Official Pokédex Entry Details
	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 8)
	shb.add_child(info_v)

	var nm_lbl := _lbl("#%03d  %s %s" % [dex_id, sp_name, ("★" if target_mon.shiny else "")], 24, Color(0.10, 0.14, 0.22))
	info_v.add_child(nm_lbl)

	var types_row := HBoxContainer.new()
	types_row.add_theme_constant_override("separation", 6)
	info_v.add_child(types_row)
	for t in target_mon.types:
		var tp := PanelContainer.new()
		tp.add_theme_stylebox_override("panel", _sb(BattleDB.get_type_color(str(t)), Color(1, 1, 1), 6, 1, 10, 3))
		tp.add_child(_lbl(str(t).to_upper(), 13, Color(1, 1, 1)))
		types_row.add_child(tp)

	var metrics := _lbl("Altura: %.1f m   |   Peso: %.1f kg" % [h_m, w_kg], 15, Color(0.22, 0.30, 0.42))
	info_v.add_child(metrics)

	var desc_l := _lbl(desc_txt, 15, Color(0.14, 0.18, 0.26))
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_v.add_child(desc_l)

	# Continue Button
	var cont_b := _btn("CONTINUAR  [Z / Enter]", Color(0.14, 0.48, 0.78), Color(0.75, 0.94, 1.0), 17)
	cont_b.custom_minimum_size = Vector2(0, 44)
	cont_b.pressed.connect(func():
		step_mode = "ask_nick"
		_render_ask_nickname()
	)
	v.add_child(cont_b)

	# Slide-in + Pokémon bounce + official Cry!
	card.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.22)
	var cry := BattleDB.get_cry_stream(dex_id)
	if cry != null:
		cry_player.stream = cry
		cry_player.play()
	var hop := create_tween()
	hop.tween_property(spr, "scale", Vector2(1.14, 0.88), 0.10)
	hop.tween_property(spr, "scale", Vector2(0.92, 1.12), 0.12)
	hop.tween_property(spr, "scale", Vector2.ONE, 0.10)


# ============================================================
# STEP 2: ASK IF PLAYER WANTS TO GIVE A NICKNAME
# ============================================================
func _render_ask_nickname() -> void:
	_clear_root()

	var panel := PanelContainer.new()
	panel.anchor_left = 0.20
	panel.anchor_right = 0.80
	panel.anchor_top = 0.22
	panel.anchor_bottom = 0.78
	panel.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.14, 0.24, 0.98), Color(0.45, 0.88, 1.0), 14, 3, 18, 16))
	root_box.add_child(panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(112, 112)
	ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = load(target_mon.get_sprite_path(false))
	v.add_child(ico)

	var q := _lbl("Deseja dar um apelido para %s?" % target_mon.nickname, 21, Color(1, 1, 1))
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(q)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)

	var b_yes := _btn("SIM (Colocar Apelido)", Color(0.14, 0.56, 0.36), Color(0.60, 1.0, 0.78), 17)
	b_yes.custom_minimum_size = Vector2(220, 48)
	b_yes.pressed.connect(func():
		step_mode = "keyboard"
		current_nick = ""
		_render_pokemon_keyboard()
	)
	row.add_child(b_yes)

	var b_no := _btn("NAO", Color(0.62, 0.18, 0.24), Color(1.0, 0.68, 0.72), 17)
	b_no.custom_minimum_size = Vector2(160, 48)
	b_no.pressed.connect(_finish_flow)
	row.add_child(b_no)


# ============================================================
# STEP 3: OFFICIAL POKEMON NAMING KEYBOARD (GEN 4/5 STYLE)
# ============================================================
func _render_pokemon_keyboard() -> void:
	_clear_root()

	var panel := PanelContainer.new()
	panel.anchor_left = 0.05
	panel.anchor_right = 0.95
	panel.anchor_top = 0.05
	panel.anchor_bottom = 0.95
	panel.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.14, 0.26, 0.98), Color(0.45, 0.88, 1.0), 12, 3, 14, 10))
	root_box.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	# Header: Pokemon Sprite + 10-slot Official Name Display
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(68, 68)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = load(target_mon.get_sprite_path(false))
	top.add_child(ico)

	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.add_theme_constant_override("separation", 4)
	top.add_child(nv)

	nv.add_child(_lbl("APELIDO PARA %s (max %d letras)" % [target_mon.nickname.to_upper(), MAX_NICK_LEN], 15, Color(0.65, 0.92, 1.0)))

	# 10 individual letter boxes just like Pokemon DPPt / HGSS / BW!
	var slots_row := HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 4)
	nv.add_child(slots_row)
	for i in range(MAX_NICK_LEN):
		var ch := current_nick.substr(i, 1) if i < current_nick.length() else "_"
		var is_cur := (i == current_nick.length())
		var sb_slot := PanelContainer.new()
		sb_slot.custom_minimum_size = Vector2(30, 36)
		sb_slot.add_theme_stylebox_override("panel", _sb(
			Color(0.16, 0.34, 0.56) if is_cur else Color(0.96, 0.98, 1.0),
			Color(1.0, 0.88, 0.25) if is_cur else Color(0.24, 0.42, 0.68), 6, 2, 2, 2
		))
		var cl := _lbl(ch, 18, Color(1, 1, 1) if is_cur else Color(0.10, 0.14, 0.22))
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sb_slot.add_child(cl)
		slots_row.add_child(sb_slot)

	# Keyboard Mode Tabs (ABC | abc | 123/!?) + Action buttons
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)

	for tab_def in [["upper", "ABC"], ["lower", "abc"], ["sym", "123/!?"]]:
		var tid: String = str(tab_def[0])
		var active := (kb_page == tid)
		var tb := _btn(str(tab_def[1]), Color(0.18, 0.52, 0.84) if active else Color(0.14, 0.22, 0.36), Color(1, 1, 1) if active else Color(0.40, 0.58, 0.82), 14, 6, 4)
		tb.custom_minimum_size = Vector2(72, 34)
		tb.pressed.connect(func():
			kb_page = tid
			_render_pokemon_keyboard()
		)
		tabs.add_child(tb)

	var spc := Control.new()
	spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spc)

	var b_space := _btn("ESPACO", Color(0.20, 0.32, 0.48), Color(0.65, 0.85, 1.0), 13, 6, 4)
	b_space.custom_minimum_size = Vector2(76, 34)
	b_space.pressed.connect(func(): _append_char(" "))
	tabs.add_child(b_space)

	var b_del := _btn("APAGAR", Color(0.68, 0.28, 0.16), Color(1.0, 0.72, 0.55), 13, 6, 4)
	b_del.custom_minimum_size = Vector2(78, 34)
	b_del.pressed.connect(func():
		if current_nick.length() > 0:
			current_nick = current_nick.substr(0, current_nick.length() - 1)
			_render_pokemon_keyboard()
	)
	tabs.add_child(b_del)

	var b_ok := _btn("OK", Color(0.14, 0.58, 0.34), Color(0.65, 1.0, 0.78), 15, 8, 4)
	b_ok.custom_minimum_size = Vector2(68, 34)
	b_ok.pressed.connect(_confirm_nickname)
	tabs.add_child(b_ok)

	# 10x3 Pokemon On-Screen Keyboard Grid!
	var grid := GridContainer.new()
	grid.columns = 10
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)

	var chars: Array = KEY_SETS.get(kb_page, KEY_SETS["upper"])
	for c in chars:
		var ch_str: String = str(c)
		var kb := _btn(ch_str, Color(0.95, 0.97, 1.0), Color(0.28, 0.46, 0.72), 17, 2, 2)
		kb.add_theme_color_override("font_color", Color(0.10, 0.14, 0.22))
		kb.add_theme_color_override("font_hover_color", Color(0.05, 0.10, 0.20))
		kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		kb.pressed.connect(func(): _append_char(ch_str))
		grid.add_child(kb)

	var foot := _lbl("Dica: Clique nas letras ou digite direto no teclado!  [Enter: OK | Backspace: Apagar]", 13, Color(0.75, 0.88, 1.0))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(foot)


func _append_char(ch: String) -> void:
	if current_nick.length() < MAX_NICK_LEN:
		current_nick += ch
		_render_pokemon_keyboard()


func _confirm_nickname() -> void:
	var trimmed := current_nick.strip_edges()
	if trimmed != "":
		target_mon.nickname = trimmed
	_finish_flow()


func _finish_flow() -> void:
	step_mode = "none"
	visible = false
	completed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if Time.get_ticks_msec() < input_unlock_ms:
		return
	if step_mode == "pokedex":
		if event.is_action_pressed("interact") or event.is_action_pressed("cancel"):
			step_mode = "ask_nick"
			input_unlock_ms = Time.get_ticks_msec() + 300
			_render_ask_nickname()
			get_viewport().set_input_as_handled()
	elif step_mode == "ask_nick":
		if event.is_action_pressed("cancel"):
			_finish_flow()
			get_viewport().set_input_as_handled()
	elif step_mode == "keyboard":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_BACKSPACE:
				if current_nick.length() > 0:
					current_nick = current_nick.substr(0, current_nick.length() - 1)
					_render_pokemon_keyboard()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
				_confirm_nickname()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_ESCAPE:
				_finish_flow()
				get_viewport().set_input_as_handled()
			elif event.unicode >= 32 and event.unicode <= 126:
				_append_char(char(event.unicode))
				get_viewport().set_input_as_handled()
