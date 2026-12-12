extends Control
## Main Menu with live 3D forest & bicycle backdrop, Day/Night selector, Settings, and Shout Out card.

var _day_night := DayNightManager.new()
var _backdrop_cam_pivot: Node3D
var _bicycle_headlight: SpotLight3D

var _day_btn: Button
var _night_btn: Button
var _settings_panel: SettingsPanel
var _shoutout_panel: PanelContainer
var _fade_rect: ColorRect
var _orbit_t: float = 0.0


func _ready() -> void:
	AudioManager.set_gameplay_audio_active(false)
	AudioManager.start_music()
	_build_3d_backdrop()
	_build_menu_ui()
	_refresh_day_night_buttons()


func _build_3d_backdrop() -> void:
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(svc)

	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)

	var world_root := Node3D.new()
	vp.add_child(world_root)

	var sun := DirectionalLight3D.new()
	world_root.add_child(sun)
	var env := WorldEnvironment.new()
	world_root.add_child(env)
	world_root.add_child(_day_night)
	_day_night.setup(sun, env)

	# Load actual forest.glb scenic start clearing
	var forest_scene: PackedScene = load("res://assets/models/forest.glb")
	if forest_scene:
		var f_inst := forest_scene.instantiate()
		world_root.add_child(f_inst)

	# Place actual cycle.glb at scenic road overlook
	var bike_holder := Node3D.new()
	bike_holder.position = Vector3(-10.30, 173.12, 65.51)
	bike_holder.rotation_degrees.y = 148.0
	world_root.add_child(bike_holder)

	var cycle_scene: PackedScene = load("res://assets/models/cycle.glb")
	if cycle_scene:
		var c_inst := cycle_scene.instantiate()
		c_inst.rotation_degrees.y = 90.0
		bike_holder.add_child(c_inst)

	_bicycle_headlight = SpotLight3D.new()
	_bicycle_headlight.position = Vector3(0.0, 1.03, -0.44)
	_bicycle_headlight.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
	_bicycle_headlight.light_color = Color(1.0, 0.95, 0.82)
	_bicycle_headlight.light_energy = 5.0
	_bicycle_headlight.spot_range = 35.0
	_bicycle_headlight.spot_angle = 36.0
	bike_holder.add_child(_bicycle_headlight)

	_backdrop_cam_pivot = Node3D.new()
	_backdrop_cam_pivot.position = bike_holder.position + Vector3(0.0, 0.95, 0.0)
	world_root.add_child(_backdrop_cam_pivot)

	var cam := Camera3D.new()
	cam.position = Vector3(1.85, 0.45, -2.15)
	cam.fov = 58.0
	cam.far = 220.0
	_backdrop_cam_pivot.add_child(cam)
	cam.look_at(_backdrop_cam_pivot.position + Vector3(-0.78, 0.0, 0.0), Vector3.UP)

	SettingsManager.settings_changed.connect(func() -> void:
		if is_instance_valid(_bicycle_headlight):
			_bicycle_headlight.visible = SettingsManager.is_night_mode()
	)
	_bicycle_headlight.visible = SettingsManager.is_night_mode()


func _process(delta: float) -> void:
	_orbit_t += delta
	if _backdrop_cam_pivot:
		_backdrop_cam_pivot.rotation.y = sin(_orbit_t * 0.25) * 0.16


func _build_menu_ui() -> void:
	# Subtle left dark-emerald gradient scrim for readability
	var scrim := ColorRect.new()
	scrim.color = Color(0.02, 0.05, 0.03, 0.62)
	scrim.anchor_right = 0.44
	scrim.anchor_bottom = 1.0
	add_child(scrim)

	var card := VBoxContainer.new()
	card.anchor_left = 0.04
	card.anchor_right = 0.41
	card.anchor_top = 0.08
	card.anchor_bottom = 0.92
	card.add_theme_constant_override("separation", 14)
	add_child(card)

	var title := Label.new()
	title.text = "FOREST RIDE"
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(0.94, 0.99, 0.94))
	card.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "BY SOHAM"
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color(0.98, 0.80, 0.24))
	card.add_child(subtitle)

	# Career Stats badge
	var stats_lbl := Label.new()
	var best_t := float(SaveManager.stats.get("best_time_sec", 0.0))
	var best_str := _format_time(best_t) if best_t > 0.0 else "--:--.--"
	stats_lbl.text = "Best Time: %s   |   Coins: %d" % [best_str, int(SaveManager.stats.get("total_coins", 0))]
	stats_lbl.add_theme_font_size_override("font_size", 15)
	stats_lbl.add_theme_color_override("font_color", Color(0.75, 0.90, 0.80))
	card.add_child(stats_lbl)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	card.add_child(spacer)

	# Day / Night mode selector
	var mode_lbl := Label.new()
	mode_lbl.text = "ENVIRONMENT MODE"
	mode_lbl.add_theme_font_size_override("font_size", 14)
	mode_lbl.add_theme_color_override("font_color", Color(0.66, 0.86, 0.72))
	card.add_child(mode_lbl)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	card.add_child(mode_row)

	_day_btn = _make_menu_button("DAY MODE", Color(0.20, 0.56, 0.34), 48)
	_day_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_day_btn.pressed.connect(func() -> void:
		SettingsManager.set_night_mode(false)
		_refresh_day_night_buttons()
	)
	mode_row.add_child(_day_btn)

	_night_btn = _make_menu_button("NIGHT MODE", Color(0.16, 0.24, 0.44), 48)
	_night_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_night_btn.pressed.connect(func() -> void:
		SettingsManager.set_night_mode(true)
		_refresh_day_night_buttons()
	)
	mode_row.add_child(_night_btn)

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 8)
	card.add_child(spacer2)

	var play_btn := _make_menu_button("PLAY RACE", Color(0.16, 0.68, 0.36), 64)
	play_btn.add_theme_font_size_override("font_size", 24)
	play_btn.pressed.connect(_on_play_pressed)
	card.add_child(play_btn)

	var settings_btn := _make_menu_button("SETTINGS", Color(0.14, 0.28, 0.22), 54)
	settings_btn.pressed.connect(func() -> void:
		_settings_panel.show()
	)
	card.add_child(settings_btn)

	var shoutout_btn := _make_menu_button("SHOUT OUT", Color(0.24, 0.22, 0.14), 54)
	shoutout_btn.pressed.connect(func() -> void:
		_shoutout_panel.show()
	)
	card.add_child(shoutout_btn)

	# Centered Settings modal
	_settings_panel = SettingsPanel.new()
	_settings_panel.visible = false
	_settings_panel.anchor_left = 0.5
	_settings_panel.anchor_right = 0.5
	_settings_panel.anchor_top = 0.5
	_settings_panel.anchor_bottom = 0.5
	_settings_panel.offset_left = -380
	_settings_panel.offset_right = 380
	_settings_panel.offset_top = -260
	_settings_panel.offset_bottom = 260
	_settings_panel.closed.connect(_refresh_day_night_buttons)
	add_child(_settings_panel)

	_build_shoutout_modal()

	# Smooth fade-in
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 1)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade_rect)
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.45)

	# Entrance animation
	card.modulate.a = 0.0
	var tw2 := create_tween()
	tw2.tween_property(card, "modulate:a", 1.0, 0.55)


func _build_shoutout_modal() -> void:
	_shoutout_panel = PanelContainer.new()
	_shoutout_panel.visible = false
	_shoutout_panel.anchor_left = 0.5
	_shoutout_panel.anchor_right = 0.5
	_shoutout_panel.anchor_top = 0.5
	_shoutout_panel.anchor_bottom = 0.5
	_shoutout_panel.offset_left = -280
	_shoutout_panel.offset_right = 280
	_shoutout_panel.offset_top = -185
	_shoutout_panel.offset_bottom = 185

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.08, 0.96)
	sb.border_color = Color(0.98, 0.80, 0.24, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(26)
	_shoutout_panel.add_theme_stylebox_override("panel", sb)
	add_child(_shoutout_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	_shoutout_panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "SHOUT OUT"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 28)
	hdr.add_theme_color_override("font_color", Color(0.98, 0.82, 0.28))
	vb.add_child(hdr)

	var dev := Label.new()
	dev.text = "Developer: Soham Das\nForest Ride by Soham — 3D FPP Bicycle Racing"
	dev.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dev.add_theme_font_size_override("font_size", 18)
	vb.add_child(dev)

	var ig_btn := _make_menu_button("Instagram: @developersohamm", Color(0.55, 0.18, 0.42), 46)
	ig_btn.pressed.connect(func() -> void:
		OS.shell_open("https://www.instagram.com/developersohamm/")
	)
	vb.add_child(ig_btn)

	var li_btn := _make_menu_button("LinkedIn: @sohamdev77", Color(0.12, 0.42, 0.68), 46)
	li_btn.pressed.connect(func() -> void:
		OS.shell_open("https://www.linkedin.com/in/sohamdev77/")
	)
	vb.add_child(li_btn)

	var close_btn := _make_menu_button("CLOSE", Color(0.18, 0.30, 0.24), 44)
	close_btn.pressed.connect(func() -> void:
		_shoutout_panel.hide()
	)
	vb.add_child(close_btn)


func _make_menu_button(txt: String, bg_col: Color, min_h: int) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.add_theme_font_size_override("font_size", 18)

	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = bg_col
	n_sb.set_corner_radius_all(12)
	n_sb.border_color = bg_col.lightened(0.35)
	n_sb.set_border_width_all(2)

	var h_sb := n_sb.duplicate()
	h_sb.bg_color = bg_col.lightened(0.14)

	var p_sb := n_sb.duplicate()
	p_sb.bg_color = bg_col.darkened(0.18)

	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", p_sb)
	btn.add_theme_color_override("font_color", Color(0.97, 0.99, 0.97))
	return btn


func _refresh_day_night_buttons() -> void:
	var night := SettingsManager.is_night_mode()
	_day_btn.modulate = Color(0.65, 0.65, 0.65, 0.8) if night else Color(1.0, 1.0, 1.0, 1.0)
	_night_btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if night else Color(0.65, 0.65, 0.65, 0.8)


func _on_play_pressed() -> void:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.3)
	tw.tween_callback(func() -> void:
		get_tree().change_scene_to_file("res://scenes/gameplay/race_scene.tscn")
	)


func _format_time(sec: float) -> String:
	var mins := int(sec) / 60
	var rem := sec - float(mins * 60)
	return "%02d:%05.2f" % [mins, rem]

