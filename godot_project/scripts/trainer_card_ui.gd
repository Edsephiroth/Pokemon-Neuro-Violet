class_name TrainerCardUI
extends Control

signal closed

var ds_font: Font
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


func _box(bg: Color, border: Color, rad: int = 8, bw: int = 2, px: int = 10, py: int = 4) -> StyleBoxFlat:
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


func _lbl(txt: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if ds_font:
		l.add_theme_font_override("font", ds_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.14))
	l.add_theme_constant_override("outline_size", 3)
	return l


func _build_layout() -> void:
	# Clean white backing so transparent areas of official tcard_bg.png render crisp light-white
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.95, 0.96, 0.98, 1.0)
	add_child(bg)

	# Official PSDK Trainer Card Interface (graphics/interface/tcard/background.png)
	var card_tex := TextureRect.new()
	card_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists("res://assets/ui/psdk/tcard_bg.png"):
		card_tex.texture = load("res://assets/ui/psdk/tcard_bg.png")
	card_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_tex.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(card_tex)

	# Top grey header bar (y: 0.00..0.085): Title + Back button
	var title := _lbl("CARTAO DE TREINADOR — KANTO", 20, Color(1.0, 0.94, 0.55))
	title.anchor_left = 0.03
	title.anchor_top = 0.00
	title.anchor_right = 0.72
	title.anchor_bottom = 0.082
	add_child(title)

	var close_btn := Button.new()
	close_btn.text = "< Voltar [Esc]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.anchor_left = 0.80
	close_btn.anchor_top = 0.01
	close_btn.anchor_right = 0.98
	close_btn.anchor_bottom = 0.075
	if ds_font:
		close_btn.add_theme_font_override("font", ds_font)
	close_btn.add_theme_font_size_override("font_size", 14)
	var nb := _box(Color(0.16, 0.20, 0.28), Color(1, 1, 1), 8, 2, 8, 2)
	var hb := _box(Color(0.84, 0.18, 0.28), Color(1, 1, 1), 8, 2, 8, 2)
	close_btn.add_theme_stylebox_override("normal", nb)
	close_btn.add_theme_stylebox_override("hover", hb)
	close_btn.add_theme_stylebox_override("pressed", hb)
	close_btn.add_theme_color_override("font_color", Color(1, 1, 1))
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	add_child(close_btn)

	# Left 2x4 Grid of 8 Official Badge Squares (x: 0.04..0.298, y: 0.12..0.865)
	badges_grid = GridContainer.new()
	badges_grid.columns = 2
	badges_grid.anchor_left = 0.040
	badges_grid.anchor_top = 0.120
	badges_grid.anchor_right = 0.298
	badges_grid.anchor_bottom = 0.865
	badges_grid.add_theme_constant_override("h_separation", 22)
	badges_grid.add_theme_constant_override("v_separation", 18)
	add_child(badges_grid)

	# Right Top Pill (x: 0.665..0.970, y: 0.105..0.182): Trainer Name + ID
	name_lbl = _lbl("Red  |  ID 00151", 17, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER)
	name_lbl.anchor_left = 0.665
	name_lbl.anchor_top = 0.105
	name_lbl.anchor_right = 0.970
	name_lbl.anchor_bottom = 0.182
	add_child(name_lbl)

	# Right Large Square (x: 0.692..0.946, y: 0.202..0.512): Red Photo
	photo_rect = TextureRect.new()
	photo_rect.anchor_left = 0.695
	photo_rect.anchor_top = 0.208
	photo_rect.anchor_right = 0.943
	photo_rect.anchor_bottom = 0.506
	photo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/ui/red_tcard.png"):
		photo_rect.texture = load("res://assets/ui/red_tcard.png")
	add_child(photo_rect)

	# Right Pill Below Photo (x: 0.665..0.970, y: 0.530..0.606): Money
	money_lbl = _lbl("Dinheiro: $ 3000", 17, Color(0.50, 1.0, 0.68), HORIZONTAL_ALIGNMENT_CENTER)
	money_lbl.anchor_left = 0.665
	money_lbl.anchor_top = 0.530
	money_lbl.anchor_right = 0.970
	money_lbl.anchor_bottom = 0.606
	add_child(money_lbl)

	# Bottom-Right Long Bar #1 (x: 0.375..0.968, y: 0.646..0.722): Pokédex Stats
	dex_lbl = _lbl("Pokedex: 3 Capturados   |   3 Vistos", 18, Color(0.62, 0.92, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	dex_lbl.anchor_left = 0.375
	dex_lbl.anchor_top = 0.646
	dex_lbl.anchor_right = 0.968
	dex_lbl.anchor_bottom = 0.722
	add_child(dex_lbl)

	# Bottom-Right Long Bar #2 (x: 0.375..0.968, y: 0.788..0.864): Adventure Start Date
	date_lbl = _lbl("Aventura iniciada em: --/--/----", 17, Color(0.98, 0.99, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	date_lbl.anchor_left = 0.375
	date_lbl.anchor_top = 0.788
	date_lbl.anchor_right = 0.968
	date_lbl.anchor_bottom = 0.864
	add_child(date_lbl)


func open(trainer_name: String, money: int, start_date: String, seen_count: int, caught_count: int, badges_earned: Array) -> void:
	name_lbl.text = "%s  |  ID 00151" % trainer_name
	money_lbl.text = "Dinheiro: $ %d" % money
	dex_lbl.text = "Pokedex: %d Capturados   |   %d Vistos" % [caught_count, seen_count]
	date_lbl.text = "Aventura iniciada em: %s" % start_date

	for c in badges_grid.get_children():
		c.queue_free()

	var sheet: Texture2D = load("res://assets/ui/kanto_badges.png") if ResourceLoader.exists("res://assets/ui/kanto_badges.png") else null
	for i in range(8):
		var slot := VBoxContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_theme_constant_override("separation", 2)
		badges_grid.add_child(slot)

		var earned: bool = i < badges_earned.size() and bool(badges_earned[i])
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(34, 34)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if sheet != null:
			var bw := int(sheet.get_width() / 2)
			var bh := int(sheet.get_height() / 4)
			var at := AtlasTexture.new()
			at.atlas = sheet
			at.region = Rect2((i % 2) * bw, int(i / 2) * bh, bw, bh)
			ic.texture = at
		ic.modulate = Color(1, 1, 1, 1) if earned else Color(0.85, 0.88, 0.94, 0.35)
		slot.add_child(ic)

		var bl := _lbl(BADGE_NAMES[i], 11, Color(0.98, 0.99, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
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
