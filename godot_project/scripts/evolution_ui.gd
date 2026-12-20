class_name EvolutionUI
extends Control

signal finished

var ds_font: Font
var cry_player: AudioStreamPlayer
var bg_rect: ColorRect
var halo_tex: TextureRect
var mon_sprite: TextureRect
var fx_layer: Control
var flash_rect: ColorRect
var msg_panel: PanelContainer
var msg_label: Label
var hint_label: Label

var can_close: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	cry_player = AudioStreamPlayer.new()
	cry_player.volume_db = -3.0
	add_child(cry_player)
	_build_layout()
	visible = false


func _box(bg: Color, border: Color, rad: int = 8, bw: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _build_layout() -> void:
	bg_rect = ColorRect.new()
	bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_rect.color = Color(0.04, 0.06, 0.14, 0.99)
	add_child(bg_rect)

	# Subtle circular radial halo behind the Pokémon (NO ugly square!)
	halo_tex = TextureRect.new()
	halo_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	halo_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	halo_tex.modulate = Color(0.55, 0.85, 1.0, 0.0)
	halo_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/battle_halo1.png"):
		halo_tex.texture = load("res://assets/ui/battle_halo1.png")
	add_child(halo_tex)

	fx_layer = Control.new()
	fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fx_layer)

	# Properly framed & dead-centered Pokémon sprite above the dialogue box
	mon_sprite = TextureRect.new()
	mon_sprite.anchor_left = 0.28
	mon_sprite.anchor_right = 0.72
	mon_sprite.anchor_top = 0.08
	mon_sprite.anchor_bottom = 0.68
	mon_sprite.offset_left = 0
	mon_sprite.offset_right = 0
	mon_sprite.offset_top = 0
	mon_sprite.offset_bottom = 0
	mon_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mon_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mon_sprite.resized.connect(func(): mon_sprite.pivot_offset = mon_sprite.size * 0.5)
	add_child(mon_sprite)

	msg_panel = PanelContainer.new()
	msg_panel.anchor_left = 0.05
	msg_panel.anchor_top = 0.74
	msg_panel.anchor_right = 0.95
	msg_panel.anchor_bottom = 0.95
	msg_panel.add_theme_stylebox_override("panel", _box(Color(0.08, 0.10, 0.16, 0.96), Color(0.88, 0.92, 1.0), 10, 3))
	add_child(msg_panel)

	var mv := VBoxContainer.new()
	msg_panel.add_child(mv)

	msg_label = Label.new()
	if ds_font:
		msg_label.add_theme_font_override("font", ds_font)
	msg_label.add_theme_font_size_override("font_size", 21)
	msg_label.add_theme_color_override("font_color", Color(1, 1, 1))
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.add_child(msg_label)

	hint_label = Label.new()
	hint_label.text = ""
	if ds_font:
		hint_label.add_theme_font_override("font", ds_font)
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mv.add_child(hint_label)

	# Full-screen radiant evolution glow / flash overlay!
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash_rect)


func _spawn_evo_sparkles(count: int = 20) -> void:
	var center := size * Vector2(0.5, 0.38)
	for i in range(count):
		var p := ColorRect.new()
		p.size = Vector2(7, 7)
		p.color = Color(1.0, 0.98, 0.72) if i % 2 == 0 else Color(0.70, 0.92, 1.0)
		p.position = center - Vector2(3.5, 3.5)
		fx_layer.add_child(p)
		var ang := (TAU / float(count)) * float(i) + randf_range(-0.18, 0.18)
		var dist := randf_range(80.0, 190.0)
		var dest := center + Vector2(cos(ang), sin(ang)) * dist
		var tw := create_tween().set_parallel(true)
		tw.tween_property(p, "position", dest, 0.58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 0.0, 0.58)
		tw.chain().tween_callback(p.queue_free)


func play_evolution(old_dex_id: int, old_name: String, new_dex_id: int, new_name: String, is_shiny: bool = false) -> void:
	can_close = false
	visible = true
	hint_label.text = ""
	var folder := "front_shiny" if is_shiny else "front"
	var old_path := "res://assets/battle/%s/%04d.png" % [folder, old_dex_id]
	var new_path := "res://assets/battle/%s/%04d.png" % [folder, new_dex_id]
	var old_tex: Texture2D = load(old_path) if ResourceLoader.exists(old_path) else load("res://assets/battle/front/%04d.png" % old_dex_id)
	var new_tex: Texture2D = load(new_path) if ResourceLoader.exists(new_path) else load("res://assets/battle/front/%04d.png" % new_dex_id)

	# Ensure exact center pivot before any scaling!
	mon_sprite.pivot_offset = mon_sprite.size * 0.5
	mon_sprite.texture = old_tex
	mon_sprite.modulate = Color(1, 1, 1, 1)
	mon_sprite.scale = Vector2.ONE
	halo_tex.modulate = Color(0.55, 0.85, 1.0, 0.0)
	flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	msg_label.text = "O que?! %s esta evoluindo!" % old_name

	# Play pre-evolution cry
	var c1 := BattleDB.get_cry_stream(old_dex_id)
	if c1 != null:
		cry_player.stream = c1
		cry_player.play()
	await get_tree().create_timer(0.85).timeout

	# Glow up into pure bright white silhouette + gentle screen radiance
	mon_sprite.pivot_offset = mon_sprite.size * 0.5
	var glow := create_tween().set_parallel(true)
	glow.tween_property(mon_sprite, "modulate", Color(4.5, 4.5, 4.5, 1.0), 0.45)
	glow.tween_property(halo_tex, "modulate:a", 0.32, 0.45)
	glow.tween_property(flash_rect, "color:a", 0.14, 0.45)
	await glow.finished

	# Classic accelerating morph pulses alternating old <-> new silhouette with rising screen glow
	var intervals := [0.22, 0.19, 0.16, 0.13, 0.10, 0.08, 0.07, 0.06, 0.05, 0.05]
	for i in range(intervals.size()):
		var show_new := (i % 2 == 1)
		mon_sprite.texture = new_tex if show_new else old_tex
		mon_sprite.pivot_offset = mon_sprite.size * 0.5
		var sc := 1.12 if show_new else 0.90
		var screen_glow := 0.14 + float(i) * 0.045
		var tw := create_tween().set_parallel(true)
		tw.tween_property(mon_sprite, "scale", Vector2(sc, sc), intervals[i])
		tw.tween_property(flash_rect, "color:a", minf(screen_glow, 0.65), intervals[i])
		if i % 3 == 0:
			_spawn_evo_sparkles(12)
		await tw.finished

	# FULL-SCREEN BRIGHT WHITE RADIANT FLASH revealing the evolved Pokémon!
	var fl_in := create_tween()
	fl_in.tween_property(flash_rect, "color", Color(1.0, 1.0, 1.0, 1.0), 0.16)
	await fl_in.finished
	await get_tree().create_timer(0.18).timeout

	mon_sprite.texture = new_tex
	mon_sprite.modulate = Color(1, 1, 1, 1)
	mon_sprite.pivot_offset = mon_sprite.size * 0.5
	mon_sprite.scale = Vector2(1.18, 1.18)
	halo_tex.modulate = Color(1.0, 0.95, 0.65, 0.28)
	_spawn_evo_sparkles(28)

	# Fade full-screen glow out smoothly + subtle secondary shimmer
	var fl_out := create_tween().set_parallel(true)
	fl_out.tween_property(flash_rect, "color:a", 0.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fl_out.tween_property(halo_tex, "modulate:a", 0.0, 0.80)
	fl_out.tween_property(mon_sprite, "scale", Vector2(1.0, 1.0), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await fl_out.finished

	# Play evolved cry + celebration bounce
	var c2 := BattleDB.get_cry_stream(new_dex_id)
	if c2 != null:
		cry_player.stream = c2
		cry_player.play()

	var hop := create_tween()
	hop.tween_property(mon_sprite, "scale", Vector2(1.06, 0.94), 0.10)
	hop.tween_property(mon_sprite, "scale", Vector2(0.96, 1.06), 0.12)
	hop.tween_property(mon_sprite, "scale", Vector2.ONE, 0.10)

	msg_label.text = "Parabens! Seu %s evoluiu para %s!" % [old_name, new_name]
	hint_label.text = ">> Toque ou aperte A / Z / Enter para continuar"
	can_close = true


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not can_close:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("cancel"):
		_finish()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not visible or not can_close:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		_finish()


func _finish() -> void:
	can_close = false
	visible = false
	finished.emit()
