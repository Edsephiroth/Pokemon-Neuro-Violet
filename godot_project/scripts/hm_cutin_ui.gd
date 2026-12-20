class_name HMCutInUI
extends Control

signal finished

var ds_font: Font
var cry_player: AudioStreamPlayer
var top_bar: ColorRect
var bot_bar: ColorRect
var band_root: Control
var bg_tex: TextureRect
var ball_emblem: TextureRect
var mon_sprite: TextureRect
var move_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ds_font = load("res://assets/fonts/PokemonDS.ttf")
	cry_player = AudioStreamPlayer.new()
	cry_player.volume_db = -2.0
	add_child(cry_player)
	_build_layout()
	visible = false


func _build_layout() -> void:
	# Top & bottom black letterbox bars
	top_bar = ColorRect.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.22
	top_bar.color = Color(0.03, 0.04, 0.07, 0.96)
	add_child(top_bar)

	bot_bar = ColorRect.new()
	bot_bar.anchor_left = 0.0
	bot_bar.anchor_right = 1.0
	bot_bar.anchor_top = 0.78
	bot_bar.anchor_bottom = 1.0
	bot_bar.color = Color(0.03, 0.04, 0.07, 0.96)
	add_child(bot_bar)

	# Central dramatic HM cut-in band
	band_root = Control.new()
	band_root.anchor_left = 0.0
	band_root.anchor_right = 1.0
	band_root.anchor_top = 0.22
	band_root.anchor_bottom = 0.78
	band_root.clip_contents = true
	add_child(band_root)

	var band_bg := ColorRect.new()
	band_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	band_bg.color = Color(0.08, 0.24, 0.48, 0.94)
	band_root.add_child(band_bg)

	bg_tex = TextureRect.new()
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_SCALE
	bg_tex.modulate = Color(1, 1, 1, 0.78)
	band_root.add_child(bg_tex)

	# Poké Ball emblem dead-center behind the Pokémon
	ball_emblem = TextureRect.new()
	ball_emblem.anchor_left = 0.25
	ball_emblem.anchor_right = 0.75
	ball_emblem.anchor_top = 0.08
	ball_emblem.anchor_bottom = 0.92
	ball_emblem.offset_left = 0
	ball_emblem.offset_right = 0
	ball_emblem.offset_top = 0
	ball_emblem.offset_bottom = 0
	ball_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ball_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ball_emblem.modulate = Color(1, 1, 1, 0.42)
	if ResourceLoader.exists("res://assets/battle/balls/ball_1.png"):
		var at := AtlasTexture.new()
		at.atlas = load("res://assets/battle/balls/ball_1.png")
		at.region = Rect2(0, 3 * 64, 64, 64)
		ball_emblem.texture = at
	band_root.add_child(ball_emblem)

	# Pokémon sprite dead-centered horizontally and vertically inside the band!
	mon_sprite = TextureRect.new()
	mon_sprite.anchor_left = 0.25
	mon_sprite.anchor_right = 0.75
	mon_sprite.anchor_top = 0.04
	mon_sprite.anchor_bottom = 0.96
	mon_sprite.offset_left = 0
	mon_sprite.offset_right = 0
	mon_sprite.offset_top = 0
	mon_sprite.offset_bottom = 0
	mon_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mon_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	band_root.add_child(mon_sprite)

	move_lbl = Label.new()
	move_lbl.anchor_left = 0.05
	move_lbl.anchor_right = 0.95
	move_lbl.anchor_top = 0.80
	move_lbl.anchor_bottom = 0.96
	move_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	move_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if ds_font:
		move_lbl.add_theme_font_override("font", ds_font)
	move_lbl.add_theme_font_size_override("font_size", 22)
	move_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	add_child(move_lbl)


func play_hm(mon: PokemonInstance, hm_name: String) -> void:
	visible = true
	mon_sprite.texture = load(mon.get_sprite_path(false))
	move_lbl.text = "%s usou %s!" % [mon.nickname, hm_name]

	# Reset offsets strictly to 0 so anchors center perfectly!
	mon_sprite.offset_left = 0
	mon_sprite.offset_right = 0
	mon_sprite.offset_top = 0
	mon_sprite.offset_bottom = 0

	# Animate black bars closing in
	top_bar.anchor_bottom = 0.0
	bot_bar.anchor_top = 1.0
	band_root.modulate.a = 0.0
	mon_sprite.anchor_left = 1.00
	mon_sprite.anchor_right = 1.50

	var tw_in := create_tween().set_parallel(true)
	tw_in.tween_property(top_bar, "anchor_bottom", 0.22, 0.16)
	tw_in.tween_property(bot_bar, "anchor_top", 0.78, 0.16)
	tw_in.tween_property(band_root, "modulate:a", 1.0, 0.16)
	await tw_in.finished

	# Slide Pokémon dead-center (0.25..0.75) + play Cry!
	var cry := BattleDB.get_cry_stream(mon.dex_id)
	if cry != null:
		cry_player.stream = cry
		cry_player.play()

	var tw_slide := create_tween().set_parallel(true)
	tw_slide.tween_property(mon_sprite, "anchor_left", 0.25, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_slide.tween_property(mon_sprite, "anchor_right", 0.75, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Cycle through official PSDK hidden_move_background_01..05 frames!
	for i in range(1, 6):
		var p := "res://assets/ui/hm_bg_%d.png" % i
		if ResourceLoader.exists(p):
			bg_tex.texture = load(p)
		await get_tree().create_timer(0.11).timeout

	await get_tree().create_timer(0.28).timeout

	# Slide Pokémon out left + open bars
	var tw_out := create_tween().set_parallel(true)
	tw_out.tween_property(mon_sprite, "anchor_left", -0.50, 0.20)
	tw_out.tween_property(mon_sprite, "anchor_right", 0.00, 0.20)
	tw_out.tween_property(top_bar, "anchor_bottom", 0.0, 0.18)
	tw_out.tween_property(bot_bar, "anchor_top", 1.0, 0.18)
	tw_out.tween_property(band_root, "modulate:a", 0.0, 0.18)
	await tw_out.finished

	visible = false
	finished.emit()
