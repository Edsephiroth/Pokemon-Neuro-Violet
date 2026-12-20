class_name TownMapUI
extends Control

signal closed

var ds_font: Font
var current_zone_id: String = "pallet_town"

var map_rect: TextureRect
var cursor_node: Control
var player_pin: ColorRect
var info_panel: PanelContainer
var info_title: Label
var info_sub: Label

# Normalized cursor position (0..1) inside the Kanto map image
var cursor_uv: Vector2 = Vector2(0.20, 0.71)
var pulse_t: float = 0.0

# Exact normalized (u, v) coordinates on Kanto map.jpg (399x297)
const KANTO_POINTS := [
	{"id": "pallet_town",     "name": "Cidade de Pallet",     "u": 0.20, "v": 0.71, "desc": "Sua cidade natal e Laboratorio do Prof. Carvalho"},
	{"id": "route_1",         "name": "Rota 1",               "u": 0.20, "v": 0.61, "desc": "Selvagens: Pidgey, Rattata, Spearow, Pikachu"},
	{"id": "viridian_city",   "name": "Cidade de Viridian",   "u": 0.20, "v": 0.51, "desc": "Centro Pokemon, Poke Mart, Escola e Ginasio"},
	{"id": "route_22",        "name": "Rota 22",              "u": 0.14, "v": 0.51, "desc": "Selvagens: Nidoran, Mankey, Spearow, Rattata"},
	{"id": "route_23",        "name": "Rota 23 / Victory Rd", "u": 0.10, "v": 0.34, "desc": "Caminho dos campeoes rumo a Liga Pokemon"},
	{"id": "indigo_plateau",  "name": "Planalto Indigo",      "u": 0.10, "v": 0.18, "desc": "Sede da Liga Pokemon de Kanto"},
	{"id": "route_2",         "name": "Rota 2",               "u": 0.20, "v": 0.43, "desc": "Selvagens: Pidgey, Caterpie, Weedle, Oddish (HM Cut)"},
	{"id": "viridian_forest", "name": "Floresta de Viridian", "u": 0.20, "v": 0.37, "desc": "Selvagens: Caterpie, Metapod, Weedle, Kakuna, Pikachu"},
	{"id": "pewter_city",     "name": "Cidade de Pewter",     "u": 0.20, "v": 0.23, "desc": "Ginasio de Pedra (Brock) e Museu de Ciencias"},
	{"id": "route_3",         "name": "Rota 3",               "u": 0.31, "v": 0.23, "desc": "Estrada montanhosa rumo ao Monte Lua"},
	{"id": "mt_moon",         "name": "Monte Lua (Mt. Moon)", "u": 0.45, "v": 0.16, "desc": "Caverna famosa por Clefairy e Pedras da Lua"},
	{"id": "route_4",         "name": "Rota 4",               "u": 0.57, "v": 0.16, "desc": "Descida do Monte Lua para Cerulean"},
	{"id": "cerulean_city",   "name": "Cidade de Cerulean",   "u": 0.70, "v": 0.16, "desc": "Ginasio de Agua (Misty) e Ponte Nugget"},
	{"id": "route_24_25",     "name": "Rotas 24 e 25",        "u": 0.74, "v": 0.05, "desc": "Ponte Nugget e Casa do Bill"},
	{"id": "saffron_city",    "name": "Cidade de Saffron",    "u": 0.70, "v": 0.36, "desc": "Metropole de Kanto — Silph Co. e Ginasio Psiquico"},
	{"id": "celadon_city",    "name": "Cidade de Celadon",    "u": 0.55, "v": 0.36, "desc": "Shopping de Celadon e Ginasio de Planta (Erika)"},
	{"id": "vermilion_city",  "name": "Cidade de Vermilion",  "u": 0.70, "v": 0.57, "desc": "Porto do S.S. Anne e Ginasio Eletrico (Lt. Surge)"},
	{"id": "rock_tunnel",     "name": "Tunel de Pedra",       "u": 0.90, "v": 0.20, "desc": "Caverna escura rumo a Lavender Town"},
	{"id": "lavender_town",   "name": "Vila de Lavender",     "u": 0.90, "v": 0.36, "desc": "Torre Pokemon de Kanto"},
	{"id": "fuchsia_city",    "name": "Cidade de Fuchsia",    "u": 0.60, "v": 0.79, "desc": "Zona do Safari e Ginasio Venenoso (Koga)"},
	{"id": "cycling_road",    "name": "Rota 17",              "u": 0.35, "v": 0.57, "desc": "Ponte costeira ligando Celadon a Fuchsia"},
	{"id": "seafoam_islands", "name": "Ilhas Seafoam",        "u": 0.40, "v": 0.91, "desc": "Ilhas geladas no mar do sul de Kanto"},
	{"id": "cinnabar_island", "name": "Ilha Cinnabar",        "u": 0.20, "v": 0.91, "desc": "Laboratorio de Fosseis e Ginasio de Fogo (Blaine)"},
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	_build_layout()
	visible = false


func _box(bg: Color, border: Color, rad: int = 8, bw: int = 2, px: int = 10, py: int = 6) -> StyleBoxFlat:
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


func _build_layout() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.12, 0.24, 0.98)
	add_child(bg)

	# Kanto Map image centered
	map_rect = TextureRect.new()
	map_rect.anchor_left = 0.08
	map_rect.anchor_top = 0.06
	map_rect.anchor_right = 0.92
	map_rect.anchor_bottom = 0.90
	map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map_rect.texture = load("res://assets/ui/kanto_map.jpg")
	map_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	map_rect.gui_input.connect(_on_map_gui_input)
	add_child(map_rect)

	# Red player current position pin
	player_pin = ColorRect.new()
	player_pin.size = Vector2(12, 12)
	player_pin.color = Color(0.95, 0.18, 0.22)
	player_pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(player_pin)

	# Player-controlled Pointer Arrow (visible golden-red arrow!)
	cursor_node = Control.new()
	cursor_node.size = Vector2(28, 28)
	cursor_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cursor_node)

	var arrow_lbl := Label.new()
	arrow_lbl.text = "▼"
	if ds_font:
		arrow_lbl.add_theme_font_override("font", ds_font)
	arrow_lbl.add_theme_font_size_override("font_size", 26)
	arrow_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.18))
	arrow_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.08, 0.12))
	arrow_lbl.add_theme_constant_override("outline_size", 5)
	arrow_lbl.position = Vector2(-10, -24)
	cursor_node.add_child(arrow_lbl)

	# Small Top-Left Box showing the Area Name pointed by the Arrow!
	info_panel = PanelContainer.new()
	info_panel.position = Vector2(14, 14)
	info_panel.custom_minimum_size = Vector2(270, 56)
	info_panel.add_theme_stylebox_override("panel", _box(Color(0.08, 0.12, 0.20, 0.94), Color(1.0, 0.86, 0.26), 8, 2, 12, 6))
	add_child(info_panel)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 2)
	info_panel.add_child(iv)

	info_title = Label.new()
	if ds_font:
		info_title.add_theme_font_override("font", ds_font)
	info_title.add_theme_font_size_override("font_size", 18)
	info_title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.38))
	iv.add_child(info_title)

	info_sub = Label.new()
	if ds_font:
		info_sub.add_theme_font_override("font", ds_font)
	info_sub.add_theme_font_size_override("font_size", 13)
	info_sub.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	info_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	iv.add_child(info_sub)

	# Top-right Close button
	var close_btn := Button.new()
	close_btn.text = "Fechar [Esc]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_btn.offset_left = -132
	close_btn.offset_right = -14
	close_btn.offset_top = 14
	close_btn.offset_bottom = 46
	if ds_font:
		close_btn.add_theme_font_override("font", ds_font)
	close_btn.add_theme_font_size_override("font_size", 15)
	var n_sb := _box(Color(0.84, 0.18, 0.26), Color(1, 1, 1), 8, 2, 10, 4)
	var h_sb := _box(Color(0.94, 0.26, 0.34), Color(1, 1, 1), 8, 2, 10, 4)
	close_btn.add_theme_stylebox_override("normal", n_sb)
	close_btn.add_theme_stylebox_override("hover", h_sb)
	close_btn.add_theme_stylebox_override("pressed", h_sb)
	close_btn.add_theme_color_override("font_color", Color(1, 1, 1))
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	add_child(close_btn)

	# Bottom Footer Hint
	var foot := PanelContainer.new()
	foot.anchor_left = 0.0
	foot.anchor_top = 0.91
	foot.anchor_right = 1.0
	foot.anchor_bottom = 1.0
	foot.add_theme_stylebox_override("panel", _box(Color(0.05, 0.08, 0.14, 0.95), Color(0.25, 0.40, 0.65), 0, 1, 14, 4))
	add_child(foot)

	var fl := Label.new()
	fl.text = "MAPA DE KANTO  |  Setas / WASD / Stick ou Toque no mapa para mover a seta  |  Esc / B: Fechar"
	if ds_font:
		fl.add_theme_font_override("font", ds_font)
	fl.add_theme_font_size_override("font_size", 14)
	fl.add_theme_color_override("font_color", Color(0.90, 0.95, 1.0))
	foot.add_child(fl)


func open(zone_id: String) -> void:
	current_zone_id = zone_id
	for pt in KANTO_POINTS:
		if str(pt["id"]) == zone_id:
			cursor_uv = Vector2(float(pt["u"]), float(pt["v"]))
			break
	visible = true
	_update_visuals()


func _get_rendered_map_rect() -> Rect2:
	var r := map_rect.get_global_rect()
	if map_rect.texture == null:
		return r
	var tw := float(map_rect.texture.get_width())
	var th := float(map_rect.texture.get_height())
	var scale_f := minf(r.size.x / maxf(1.0, tw), r.size.y / maxf(1.0, th))
	var dw := tw * scale_f
	var dh := th * scale_f
	return Rect2(r.position + (r.size - Vector2(dw, dh)) * 0.5, Vector2(dw, dh))


func _on_map_gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		var mr := _get_rendered_map_rect()
		var gp: Vector2 = event.global_position
		if mr.has_point(gp):
			cursor_uv = Vector2(
				clampf((gp.x - mr.position.x) / maxf(1.0, mr.size.x), 0.02, 0.98),
				clampf((gp.y - mr.position.y) / maxf(1.0, mr.size.y), 0.02, 0.98)
			)
			_update_visuals()


func _process(delta: float) -> void:
	if not visible:
		return
	pulse_t += delta * 5.0
	var move := Vector2.ZERO
	if Input.is_action_pressed("move_left"):
		move.x -= 1.0
	if Input.is_action_pressed("move_right"):
		move.x += 1.0
	if Input.is_action_pressed("move_up"):
		move.y -= 1.0
	if Input.is_action_pressed("move_down"):
		move.y += 1.0
	if move != Vector2.ZERO:
		cursor_uv += move.normalized() * 0.42 * delta
		cursor_uv.x = clampf(cursor_uv.x, 0.02, 0.98)
		cursor_uv.y = clampf(cursor_uv.y, 0.02, 0.98)
	_update_visuals()


func _update_visuals() -> void:
	var mr := _get_rendered_map_rect()
	var bob := sin(pulse_t) * 3.5
	cursor_node.position = mr.position + Vector2(cursor_uv.x * mr.size.x, cursor_uv.y * mr.size.y + bob)

	# Position Red's current location pin
	for pt in KANTO_POINTS:
		if str(pt["id"]) == current_zone_id:
			player_pin.position = mr.position + Vector2(float(pt["u"]) * mr.size.x - 6.0, float(pt["v"]) * mr.size.y - 6.0)
			player_pin.color = Color(1.0, 0.20, 0.25) if sin(pulse_t * 1.4) > 0.0 else Color(1.0, 0.85, 0.20)
			break

	# Find nearest Kanto area to cursor_uv
	var best_pt: Dictionary = {}
	var best_dist := 0.095
	for pt in KANTO_POINTS:
		var d := cursor_uv.distance_to(Vector2(float(pt["u"]), float(pt["v"])))
		if d < best_dist:
			best_dist = d
			best_pt = pt

	if not best_pt.is_empty():
		var here_tag := "  [VOCE ESTA AQUI]" if str(best_pt["id"]) == current_zone_id else ""
		info_title.text = str(best_pt["name"]) + here_tag
		info_sub.text = str(best_pt["desc"])
	else:
		info_title.text = "Regiao de Kanto"
		info_sub.text = "Mova a seta para uma cidade ou rota para ver detalhes."


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel") or event.is_action_pressed("open_menu"):
		visible = false
		closed.emit()
		get_viewport().set_input_as_handled()
