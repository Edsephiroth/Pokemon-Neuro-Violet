class_name TrainerCardUI
extends Control

signal closed

var ds_font: Font
var card_panel: PanelContainer
var photo_rect: TextureRect
var name_lbl: Label
var money_lbl: Label
var dex_lbl: Label
var date_lbl: Label
var badges_grid: GridContainer

const BADGE_NAMES := ["Rocha", "Cascata", "Trovao", "Arco-Iris", "Alma", "Pantano", "Vulcao", "Terra"]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	_build_layout()
	visible = false


func _box(bg: Color, border: Color, rad: int = 10, bw: int = 2, px: int = 12, py: int = 8) -> StyleBoxFlat:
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


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	if ds_font:
		l.add_theme_font_override("font", ds_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.07, 0.14))
	l.add_theme_constant_override("outline_size", 3)
	return l


func _build_layout() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.14, 0.26, 0.96)
	add_child(bg)

	card_panel = PanelContainer.new()
	card_panel.anchor_left = 0.08
	card_panel.anchor_top = 0.08
	card_panel.anchor_right = 0.92
	card_panel.anchor_bottom = 0.92
	if ResourceLoader.exists("res://assets/ui/psdk/tcard_bg.png"):
		var tsb := StyleBoxTexture.new()
		tsb.texture = load("res://assets/ui/psdk/tcard_bg.png")
		tsb.content_margin_left = 20
		tsb.content_margin_right = 20
		tsb.content_margin_top = 16
		tsb.content_margin_bottom = 16
		card_panel.add_theme_stylebox_override("panel", tsb)
	else:
		card_panel.add_theme_stylebox_override("panel", _box(Color(0.96, 0.97, 0.99, 0.99), Color(0.86, 0.20, 0.28), 14, 4, 18, 14))
	add_child(card_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card_panel.add_child(v)

	# Header
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := _lbl("CARTAO DE TREINADOR — KANTO", 22, Color(1.0, 0.92, 0.45))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Fechar [Esc]"
	close_btn.focus_mode = Control.FOCUS_NONE
	if ds_font:
		close_btn.add_theme_font_override("font", ds_font)
	close_btn.add_theme_font_size_override("font_size", 15)
	var nb := _box(Color(0.14, 0.18, 0.26), Color(1, 1, 1), 8, 2, 12, 4)
	var hb := _box(Color(0.84, 0.18, 0.28), Color(1, 1, 1), 8, 2, 12, 4)
	close_btn.add_theme_stylebox_override("normal", nb)
	close_btn.add_theme_stylebox_override("hover", hb)
	close_btn.add_theme_stylebox_override("pressed", hb)
	close_btn.add_theme_color_override("font_color", Color(1, 1, 1))
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	head.add_child(close_btn)

	v.add_child(HSeparator.new())

	# Middle row: Trainer info (left) + Red Photo (right)
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 16)
	v.add_child(mid)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	mid.add_child(info)

	name_lbl = _lbl("Treinador: Red   |   ID Nº 00151", 20, Color(0.98, 0.99, 1.0))
	info.add_child(name_lbl)

	money_lbl = _lbl("Dinheiro: $ 3.000", 18, Color(0.45, 0.98, 0.65))
	info.add_child(money_lbl)

	dex_lbl = _lbl("Pokedex: 3 Capturados  |  3 Vistos", 18, Color(0.55, 0.88, 1.0))
	info.add_child(dex_lbl)

	date_lbl = _lbl("Inicio da Aventura: --/--/----", 17, Color(0.90, 0.94, 1.0))
	info.add_child(date_lbl)

	var photo_frame := PanelContainer.new()
	photo_frame.add_theme_stylebox_override("panel", _box(Color(0.88, 0.92, 0.98), Color(0.22, 0.36, 0.58), 10, 2, 8, 8))
	mid.add_child(photo_frame)

	photo_rect = TextureRect.new()
	photo_rect.custom_minimum_size = Vector2(124, 124)
	photo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists("res://assets/ui/red_tcard.png"):
		photo_rect.texture = load("res://assets/ui/red_tcard.png")
	photo_frame.add_child(photo_rect)

	v.add_child(HSeparator.new())

	v.add_child(_lbl("INSIGNIAS DE KANTO (0/8):", 17, Color(1.0, 0.94, 0.62)))

	badges_grid = GridContainer.new()
	badges_grid.columns = 8
	badges_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	badges_grid.add_theme_constant_override("h_separation", 8)
	v.add_child(badges_grid)


func open(trainer_name: String, money: int, start_date: String, seen_count: int, caught_count: int, badges_earned: Array) -> void:
	name_lbl.text = "Treinador: %s   |   ID Nº 00151" % trainer_name
	money_lbl.text = "Dinheiro: $ %d" % money
	dex_lbl.text = "Pokedex: %d Capturados  |  %d Vistos" % [caught_count, seen_count]
	date_lbl.text = "Aventura iniciada em: %s" % start_date

	for c in badges_grid.get_children():
		c.queue_free()

	var sheet: Texture2D = load("res://assets/ui/kanto_badges.png") if ResourceLoader.exists("res://assets/ui/kanto_badges.png") else null
	for i in range(8):
		var slot := VBoxContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		badges_grid.add_child(slot)

		var earned: bool = i < badges_earned.size() and bool(badges_earned[i])
		var badge_box := PanelContainer.new()
		badge_box.add_theme_stylebox_override("panel", _box(Color(0.98, 0.94, 0.78) if earned else Color(0.86, 0.88, 0.92), Color(0.85, 0.65, 0.16) if earned else Color(0.65, 0.70, 0.78), 8, 2, 4, 4))
		slot.add_child(badge_box)

		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(36, 36)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if sheet != null:
			var bw := int(sheet.get_width() / 2)
			var bh := int(sheet.get_height() / 4)
			var at := AtlasTexture.new()
			at.atlas = sheet
			at.region = Rect2((i % 2) * bw, int(i / 2) * bh, bw, bh)
			ic.texture = at
		ic.modulate = Color(1, 1, 1, 1) if earned else Color(0.25, 0.28, 0.34, 0.35)
		badge_box.add_child(ic)

		var bl := _lbl(BADGE_NAMES[i], 12, Color(0.96, 0.98, 1.0))
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(bl)

	visible = true
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.16)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("cancel") or event.is_action_pressed("open_menu"):
		visible = false
		closed.emit()
		get_viewport().set_input_as_handled()
