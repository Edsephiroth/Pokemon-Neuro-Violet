class_name TownMapUI
extends Control

signal closed

var ds_font: Font
var current_zone_id: String = "pallet_town"

var map_rect: TextureRect
var cursor_node: Control
var arrow_sprite: TextureRect
var player_pin: ColorRect
var info_panel: PanelContainer
var info_title: Label

# Normalized cursor position (0..1) inside the PKMK Kanto map image
var cursor_uv: Vector2 = Vector2(0.21, 0.77)
var pulse_t: float = 0.0

# Exact normalized (u, v) coordinates on PKMK map.jpeg (480x320)
const KANTO_POINTS := [
	{"id": "pallet_town",     "name": "Cidade de Pallet",     "u": 0.21,  "v": 0.77},
	{"id": "route_1",         "name": "Rota 1",               "u": 0.21,  "v": 0.69},
	{"id": "viridian_city",   "name": "Cidade de Viridian",   "u": 0.21,  "v": 0.60},
	{"id": "route_22",        "name": "Rota 22",              "u": 0.16,  "v": 0.60},
	{"id": "route_23",        "name": "Rota 23",              "u": 0.135, "v": 0.45},
	{"id": "indigo_plateau",  "name": "Planalto Indigo",      "u": 0.135, "v": 0.31},
	{"id": "route_2",         "name": "Rota 2",               "u": 0.21,  "v": 0.52},
	{"id": "viridian_forest", "name": "Floresta de Viridian", "u": 0.21,  "v": 0.44},
	{"id": "pewter_city",     "name": "Cidade de Pewter",     "u": 0.21,  "v": 0.37},
	{"id": "route_3",         "name": "Rota 3",               "u": 0.31,  "v": 0.37},
	{"id": "mt_moon",         "name": "Monte Lua",            "u": 0.415, "v": 0.315},
	{"id": "route_4",         "name": "Rota 4",               "u": 0.50,  "v": 0.315},
	{"id": "cerulean_city",   "name": "Cidade de Cerulean",   "u": 0.59,  "v": 0.315},
	{"id": "route_24_25",     "name": "Rotas 24 e 25",        "u": 0.63,  "v": 0.21},
	{"id": "saffron_city",    "name": "Cidade de Saffron",    "u": 0.59,  "v": 0.49},
	{"id": "celadon_city",    "name": "Cidade de Celadon",    "u": 0.48,  "v": 0.49},
	{"id": "vermilion_city",  "name": "Cidade de Vermilion",  "u": 0.59,  "v": 0.66},
	{"id": "rock_tunnel",     "name": "Tunel de Pedra",       "u": 0.75,  "v": 0.315},
	{"id": "lavender_town",   "name": "Vila de Lavender",     "u": 0.745, "v": 0.49},
	{"id": "fuchsia_city",    "name": "Cidade de Fuchsia",    "u": 0.52,  "v": 0.835},
	{"id": "cycling_road",    "name": "Rota 17",              "u": 0.325, "v": 0.66},
	{"id": "seafoam_islands", "name": "Ilhas Seafoam",        "u": 0.35,  "v": 0.945},
	{"id": "cinnabar_island", "name": "Ilha Cinnabar",        "u": 0.205, "v": 0.945},
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	_build_layout()
	visible = false


func _box(bg: Color, border: Color, rad: int = 8, bw: int = 2, px: int = 12, py: int = 6) -> StyleBoxFlat:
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
	bg.color = Color(0.05, 0.10, 0.20, 1.0)
	add_child(bg)
	if ResourceLoader.exists("res://assets/ui/psdk/worldmap_bg.png"):
		var wb := TextureRect.new()
		wb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wb.texture = load("res://assets/ui/psdk/worldmap_bg.png")
		wb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wb.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(wb)
	if ResourceLoader.exists("res://assets/ui/psdk/worldmap_frame.png"):
		var wf := TextureRect.new()
		wf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wf.texture = load("res://assets/ui/psdk/worldmap_frame.png")
		wf.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wf.stretch_mode = TextureRect.STRETCH_SCALE
		add_child(wf)

	# Kanto Map cleanly inside the official worldmap_frame.png inner window
	map_rect = TextureRect.new()
	map_rect.anchor_left = 0.165
	map_rect.anchor_top = 0.195
	map_rect.anchor_right = 0.835
	map_rect.anchor_bottom = 0.845
	map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	map_rect.texture = load("res://assets/ui/kanto_map.jpg")
	map_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	map_rect.gui_input.connect(_on_map_gui_input)
	add_child(map_rect)

	# Red player current position pin
	player_pin = ColorRect.new()
	player_pin.size = Vector2(10, 10)
	player_pin.color = Color(0.98, 0.22, 0.26)
	player_pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(player_pin)

	# Official Arrow Map Selector (compact 18x22 arrow_map.png pointing cleanly at the city/route!)
	cursor_node = Control.new()
	cursor_node.size = Vector2(20, 24)
	cursor_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cursor_node)

	arrow_sprite = TextureRect.new()
	arrow_sprite.size = Vector2(18, 22)
	arrow_sprite.position = Vector2(-9, -22)
	arrow_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrow_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/arrow_map.png"):
		arrow_sprite.texture = load("res://assets/ui/arrow_map.png")
	cursor_node.add_child(arrow_sprite)

	# Clean Top-Left Area Name aligned inside the official frame header (no overlap with map!)
	info_panel = PanelContainer.new()
	info_panel.position = Vector2(18, 10)
	info_panel.custom_minimum_size = Vector2(260, 32)
	info_panel.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 4, 2))
	add_child(info_panel)

	info_title = Label.new()
	if ds_font:
		info_title.add_theme_font_override("font", ds_font)
	info_title.add_theme_font_size_override("font_size", 18)
	info_title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.42))
	info_title.add_theme_color_override("font_outline_color", Color(0.04, 0.07, 0.14))
	info_title.add_theme_constant_override("outline_size", 3)
	info_panel.add_child(info_title)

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
	fl.text = "MAPA DE KANTO  |  Setas / WASD / Stick ou Toque para mover o seletor  |  Esc / B: Fechar"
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
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.16)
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
	pulse_t += delta * 6.0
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
		cursor_uv += move.normalized() * 0.44 * delta
		cursor_uv.x = clampf(cursor_uv.x, 0.02, 0.98)
		cursor_uv.y = clampf(cursor_uv.y, 0.02, 0.98)
	_update_visuals()


func _update_visuals() -> void:
	var mr := _get_rendered_map_rect()
	var bob_y := sin(pulse_t) * 2.5
	cursor_node.position = mr.position + Vector2(cursor_uv.x * mr.size.x, cursor_uv.y * mr.size.y)
	if arrow_sprite != null:
		arrow_sprite.position = Vector2(-9, -23 + bob_y)

	for pt in KANTO_POINTS:
		if str(pt["id"]) == current_zone_id:
			player_pin.position = mr.position + Vector2(float(pt["u"]) * mr.size.x - 5.0, float(pt["v"]) * mr.size.y - 5.0)
			player_pin.color = Color(1.0, 0.20, 0.25) if sin(pulse_t * 1.4) > 0.0 else Color(1.0, 0.90, 0.25)
			break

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
	else:
		info_title.text = "Regiao de Kanto"


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel") or event.is_action_pressed("open_menu"):
		visible = false
		closed.emit()
		get_viewport().set_input_as_handled()
