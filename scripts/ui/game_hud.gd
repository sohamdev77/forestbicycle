class_name GameHUD
extends CanvasLayer
## Modern 16:9 mobile-first multitouch HUD with speedometer, boost meter, coin counter, pause, and race results.

signal replay_requested
signal main_menu_requested

var bicycle: BicycleController
var race_manager: RaceManager
var track: ForestTrack

var _root: Control
var _coin_lbl: Label
var _cp_lbl: Label
var _time_lbl: Label
var _dist_lbl: Label
var _progress_bar: ProgressBar
var _speed_lbl: Label

var _countdown_lbl: Label
var _notice_lbl: Label
var _notice_timer: float = 0.0

var _boost_box: VBoxContainer
var _boost_bar: ProgressBar

var _pad_left: PanelContainer
var _pad_right: PanelContainer
var _pad_accel: PanelContainer
var _pad_brake: PanelContainer

var _pause_overlay: ColorRect
var _settings_panel: SettingsPanel
var _results_overlay: ColorRect
var _results_body: Label
var _cam_popup: PanelContainer
var _cam_sens_slider: HSlider
var _cam_sens_lbl: Label

var _touch_map: Dictionary = {}
var _mouse_action: String = ""


func setup(p_bike: BicycleController, p_race: RaceManager, p_track: ForestTrack, p_coins: CoinManager) -> void:
	bicycle = p_bike
	race_manager = p_race
	track = p_track

	_build_hud()
	p_coins.coins_changed.connect(_on_coins_changed)
	p_race.countdown_updated.connect(_on_countdown_updated)
	p_race.race_started.connect(func() -> void:
		_cp_lbl.text = "CHECKPOINTS: 0 / %d" % CheckpointManager.CHECKPOINT_DISTANCES.size()
	)
	p_race.race_notice.connect(_on_race_notice)
	p_race.race_finished.connect(_on_race_finished)
	p_bike.boost_activated.connect(_on_boost_activated)
	p_bike.boost_ended.connect(_on_boost_ended)


func _build_hud() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_root)

	# TOP-LEFT: Coin & Checkpoint card
	var tl_panel := _make_glass_card()
	tl_panel.anchor_left = 0.015
	tl_panel.anchor_top = 0.02
	tl_panel.offset_right = 290
	tl_panel.offset_bottom = 96
	_root.add_child(tl_panel)

	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 4)
	tl_panel.add_child(tl_vb)

	_coin_lbl = Label.new()
	_coin_lbl.text = "COINS: 0 / %d  (Need %d)" % [CoinManager.TOTAL_COINS, CoinManager.REQUIRED_COINS]
	_coin_lbl.add_theme_font_size_override("font_size", 17)
	_coin_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
	tl_vb.add_child(_coin_lbl)

	_cp_lbl = Label.new()
	_cp_lbl.text = "CHECKPOINTS: 0 / %d" % CheckpointManager.CHECKPOINT_DISTANCES.size()
	_cp_lbl.add_theme_font_size_override("font_size", 14)
	_cp_lbl.add_theme_color_override("font_color", Color(0.80, 0.96, 0.86))
	tl_vb.add_child(_cp_lbl)

	# TOP-CENTER: Race Progress, Distance, Time
	var tc_panel := _make_glass_card()
	tc_panel.anchor_left = 0.30
	tc_panel.anchor_right = 0.70
	tc_panel.anchor_top = 0.02
	tc_panel.offset_bottom = 86
	_root.add_child(tc_panel)

	var tc_vb := VBoxContainer.new()
	tc_vb.add_theme_constant_override("separation", 4)
	tc_panel.add_child(tc_vb)

	var top_row := HBoxContainer.new()
	tc_vb.add_child(top_row)

	_time_lbl = Label.new()
	_time_lbl.text = "00:00.00"
	_time_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_lbl.add_theme_font_size_override("font_size", 18)
	top_row.add_child(_time_lbl)

	_dist_lbl = Label.new()
	_dist_lbl.text = "0 m / %d m" % int(CheckpointManager.FINISH_DISTANCE)
	_dist_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dist_lbl.add_theme_font_size_override("font_size", 15)
	_dist_lbl.add_theme_color_override("font_color", Color(0.76, 0.92, 0.84))
	top_row.add_child(_dist_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 12)
	var pbg := StyleBoxFlat.new(); pbg.bg_color = Color(0.12, 0.16, 0.14); pbg.set_corner_radius_all(6)
	var pfill := StyleBoxFlat.new(); pfill.bg_color = Color(0.24, 0.88, 0.48); pfill.set_corner_radius_all(6)
	_progress_bar.add_theme_stylebox_override("background", pbg)
	_progress_bar.add_theme_stylebox_override("fill", pfill)
	tc_vb.add_child(_progress_bar)

	# TOP-RIGHT: Camera Settings & Pause Buttons
	var tr_hb := HBoxContainer.new()
	tr_hb.anchor_left = 1.0
	tr_hb.anchor_right = 1.0
	tr_hb.anchor_top = 0.02
	tr_hb.offset_left = -225
	tr_hb.offset_right = -18
	tr_hb.offset_bottom = 70
	tr_hb.add_theme_constant_override("separation", 10)
	_root.add_child(tr_hb)

	var cam_btn := _make_top_button("CAM")
	cam_btn.pressed.connect(func() -> void:
		_cam_popup.visible = not _cam_popup.visible
	)
	tr_hb.add_child(cam_btn)

	var pause_btn := _make_top_button("PAUSE")
	pause_btn.pressed.connect(_toggle_pause)
	tr_hb.add_child(pause_btn)

	# Quick Camera Settings popup
	_build_camera_popup()

	# UPPER-CENTER: Boost HUD meter + Notice + Countdown
	_boost_box = VBoxContainer.new()
	_boost_box.visible = false
	_boost_box.anchor_left = 0.34
	_boost_box.anchor_right = 0.66
	_boost_box.anchor_top = 0.15
	_boost_box.offset_bottom = 200
	_boost_box.add_theme_constant_override("separation", 4)
	_root.add_child(_boost_box)

	var boost_lbl := Label.new()
	boost_lbl.text = "BOOST ACTIVATED!"
	boost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boost_lbl.add_theme_font_size_override("font_size", 24)
	boost_lbl.add_theme_color_override("font_color", Color(0.25, 0.96, 1.0))
	_boost_box.add_child(boost_lbl)

	_boost_bar = ProgressBar.new()
	_boost_bar.min_value = 0.0
	_boost_bar.max_value = 100.0
	_boost_bar.show_percentage = false
	_boost_bar.custom_minimum_size = Vector2(0, 14)
	var bbg := StyleBoxFlat.new(); bbg.bg_color = Color(0.08, 0.14, 0.18, 0.85); bbg.set_corner_radius_all(7)
	var bfill := StyleBoxFlat.new(); bfill.bg_color = Color(0.16, 0.92, 1.0); bfill.set_corner_radius_all(7)
	_boost_bar.add_theme_stylebox_override("background", bbg)
	_boost_bar.add_theme_stylebox_override("fill", bfill)
	_boost_box.add_child(_boost_bar)

	_notice_lbl = Label.new()
	_notice_lbl.visible = false
	_notice_lbl.anchor_left = 0.25
	_notice_lbl.anchor_right = 0.75
	_notice_lbl.anchor_top = 0.24
	_notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_lbl.add_theme_font_size_override("font_size", 24)
	_root.add_child(_notice_lbl)

	_countdown_lbl = Label.new()
	_countdown_lbl.anchor_left = 0.3
	_countdown_lbl.anchor_right = 0.7
	_countdown_lbl.anchor_top = 0.34
	_countdown_lbl.anchor_bottom = 0.56
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_lbl.add_theme_font_size_override("font_size", 86)
	_countdown_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.24))
	_root.add_child(_countdown_lbl)

	# BOTTOM-LEFT: Multitouch Steering Controls
	_pad_left = _make_touch_pad("◀", Vector2(24, -138), Vector2(142, -20), Color(0.12, 0.24, 0.18, 0.72), true)
	_pad_right = _make_touch_pad("▶", Vector2(158, -138), Vector2(276, -20), Color(0.12, 0.24, 0.18, 0.72), true)

	# BOTTOM-RIGHT: Speedometer + Brake + Pedal/Accelerate
	var spd_card := _make_glass_card()
	spd_card.anchor_left = 1.0
	spd_card.anchor_right = 1.0
	spd_card.anchor_top = 1.0
	spd_card.anchor_bottom = 1.0
	spd_card.offset_left = -286
	spd_card.offset_right = -24
	spd_card.offset_top = -222
	spd_card.offset_bottom = -152
	_root.add_child(spd_card)

	_speed_lbl = Label.new()
	_speed_lbl.text = "0 km/h"
	_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_speed_lbl.add_theme_font_size_override("font_size", 30)
	_speed_lbl.add_theme_color_override("font_color", Color(0.95, 0.99, 0.95))
	spd_card.add_child(_speed_lbl)

	_pad_brake = _make_touch_pad("BRAKE", Vector2(-286, -138), Vector2(-162, -20), Color(0.62, 0.16, 0.16, 0.78), false)
	_pad_accel = _make_touch_pad("PEDAL", Vector2(-148, -138), Vector2(-24, -20), Color(0.14, 0.58, 0.28, 0.82), false)

	_build_pause_and_results_overlays()


func _make_glass_card() -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.09, 0.07, 0.72)
	sb.border_color = Color(0.32, 0.76, 0.48, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", sb)
	return pc


func _make_top_button(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(96, 48)
	b.add_theme_font_size_override("font_size", 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.14, 0.11, 0.85)
	sb.border_color = Color(0.35, 0.82, 0.52, 0.75)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	return b


func _make_touch_pad(label_txt: String, off_tl: Vector2, off_br: Vector2, col: Color, is_left_anchor: bool) -> PanelContainer:
	var p := PanelContainer.new()
	p.anchor_left = 0.0 if is_left_anchor else 1.0
	p.anchor_right = 0.0 if is_left_anchor else 1.0
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = off_tl.x
	p.offset_top = off_tl.y
	p.offset_right = off_br.x
	p.offset_bottom = off_br.y
	p.mouse_filter = Control.MOUSE_FILTER_PASS

	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = col.lightened(0.42)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(20)
	p.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24 if label_txt.length() > 2 else 34)
	lbl.add_theme_color_override("font_color", Color(0.98, 1.0, 0.98))
	p.add_child(lbl)

	_root.add_child(p)
	return p


func _build_camera_popup() -> void:
	_cam_popup = _make_glass_card()
	_cam_popup.visible = false
	_cam_popup.anchor_left = 1.0
	_cam_popup.anchor_right = 1.0
	_cam_popup.anchor_top = 0.02
	_cam_popup.offset_left = -290
	_cam_popup.offset_right = -18
	_cam_popup.offset_top = 62
	_cam_popup.offset_bottom = 180
	_root.add_child(_cam_popup)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_cam_popup.add_child(vb)

	var hdr := Label.new()
	hdr.text = "CAMERA SENSITIVITY"
	hdr.add_theme_font_size_override("font_size", 14)
	vb.add_child(hdr)

	_cam_sens_slider = HSlider.new()
	_cam_sens_slider.min_value = 0.4
	_cam_sens_slider.max_value = 2.0
	_cam_sens_slider.step = 0.05
	_cam_sens_slider.value = SettingsManager.get_camera_sensitivity()
	_cam_sens_slider.value_changed.connect(func(v: float) -> void:
		SaveManager.graphics_settings["camera_sensitivity"] = v
		SaveManager.save_all()
		_cam_sens_lbl.text = "Sensitivity: %.2fx" % v
	)
	vb.add_child(_cam_sens_slider)

	_cam_sens_lbl = Label.new()
	_cam_sens_lbl.text = "Sensitivity: %.2fx" % _cam_sens_slider.value
	_cam_sens_lbl.add_theme_font_size_override("font_size", 13)
	vb.add_child(_cam_sens_lbl)


func _build_pause_and_results_overlays() -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.visible = false
	_pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_overlay.color = Color(0.0, 0.02, 0.01, 0.72)
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_pause_overlay)

	var p_card := _make_glass_card()
	p_card.anchor_left = 0.5; p_card.anchor_right = 0.5
	p_card.anchor_top = 0.5; p_card.anchor_bottom = 0.5
	p_card.offset_left = -190; p_card.offset_right = 190
	p_card.offset_top = -170; p_card.offset_bottom = 170
	_pause_overlay.add_child(p_card)

	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 12)
	p_card.add_child(p_vb)

	var p_title := Label.new()
	p_title.text = "RACE PAUSED"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_title.add_theme_font_size_override("font_size", 28)
	p_vb.add_child(p_title)

	var resume_btn := _make_modal_btn("RESUME", Color(0.16, 0.64, 0.34))
	resume_btn.pressed.connect(_toggle_pause)
	p_vb.add_child(resume_btn)

	var settings_btn := _make_modal_btn("SETTINGS", Color(0.16, 0.30, 0.24))
	settings_btn.pressed.connect(func() -> void:
		_settings_panel.show()
	)
	p_vb.add_child(settings_btn)

	var restart_btn := _make_modal_btn("RESTART RACE", Color(0.24, 0.34, 0.16))
	restart_btn.pressed.connect(func() -> void:
		_unpause()
		replay_requested.emit()
	)
	p_vb.add_child(restart_btn)

	var menu_btn := _make_modal_btn("MAIN MENU", Color(0.45, 0.18, 0.18))
	menu_btn.pressed.connect(func() -> void:
		_unpause()
		main_menu_requested.emit()
	)
	p_vb.add_child(menu_btn)

	_settings_panel = SettingsPanel.new()
	_settings_panel.visible = false
	_settings_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_panel.anchor_left = 0.5; _settings_panel.anchor_right = 0.5
	_settings_panel.anchor_top = 0.5; _settings_panel.anchor_bottom = 0.5
	_settings_panel.offset_left = -380; _settings_panel.offset_right = 380
	_settings_panel.offset_top = -260; _settings_panel.offset_bottom = 260
	_pause_overlay.add_child(_settings_panel)

	# Results Overlay
	_results_overlay = ColorRect.new()
	_results_overlay.visible = false
	_results_overlay.color = Color(0.0, 0.03, 0.02, 0.78)
	_results_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_results_overlay)

	var r_card := _make_glass_card()
	r_card.anchor_left = 0.5; r_card.anchor_right = 0.5
	r_card.anchor_top = 0.5; r_card.anchor_bottom = 0.5
	r_card.offset_left = -250; r_card.offset_right = 250
	r_card.offset_top = -210; r_card.offset_bottom = 210
	_results_overlay.add_child(r_card)

	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 12)
	r_card.add_child(r_vb)

	var r_title := Label.new()
	r_title.text = "RACE COMPLETE!"
	r_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_title.add_theme_font_size_override("font_size", 32)
	r_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.26))
	r_vb.add_child(r_title)

	_results_body = Label.new()
	_results_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_body.add_theme_font_size_override("font_size", 18)
	_results_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_vb.add_child(_results_body)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	r_vb.add_child(btn_row)

	var replay_btn := _make_modal_btn("REPLAY", Color(0.16, 0.66, 0.34))
	replay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay_btn.pressed.connect(func() -> void:
		_results_overlay.hide()
		replay_requested.emit()
	)
	btn_row.add_child(replay_btn)

	var r_menu_btn := _make_modal_btn("MAIN MENU", Color(0.18, 0.28, 0.32))
	r_menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_menu_btn.pressed.connect(func() -> void:
		main_menu_requested.emit()
	)
	btn_row.add_child(r_menu_btn)


func _make_modal_btn(txt: String, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = col.lightened(0.35)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	return b


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()
		return

	if get_tree().paused:
		return

	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			var act := _hit_test_pad(te.position)
			if act != "":
				_touch_map[te.index] = act
		else:
			_touch_map.erase(te.index)
		_sync_touch_states()
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		var act := _hit_test_pad(de.position)
		if act != "":
			_touch_map[de.index] = act
		else:
			_touch_map.erase(de.index)
		_sync_touch_states()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_action = _hit_test_pad(mb.position)
			else:
				_mouse_action = ""
			_sync_touch_states()


func _hit_test_pad(pos: Vector2) -> String:
	if _pad_left and _pad_left.get_global_rect().grow(14.0).has_point(pos):
		return "left"
	if _pad_right and _pad_right.get_global_rect().grow(14.0).has_point(pos):
		return "right"
	if _pad_accel and _pad_accel.get_global_rect().grow(14.0).has_point(pos):
		return "accel"
	if _pad_brake and _pad_brake.get_global_rect().grow(14.0).has_point(pos):
		return "brake"
	return ""


func _sync_touch_states() -> void:
	if not bicycle:
		return
	var left := _mouse_action == "left"
	var right := _mouse_action == "right"
	var accel := _mouse_action == "accel"
	var brake := _mouse_action == "brake"

	for act in _touch_map.values():
		match act:
			"left": left = true
			"right": right = true
			"accel": accel = true
			"brake": brake = true

	bicycle.touch_steer_left = left
	bicycle.touch_steer_right = right
	bicycle.touch_accelerate = accel
	bicycle.touch_brake = brake

	_pad_left.modulate = Color(1.3, 1.3, 1.3) if (left or Input.is_action_pressed("steer_left")) else Color.WHITE
	_pad_right.modulate = Color(1.3, 1.3, 1.3) if (right or Input.is_action_pressed("steer_right")) else Color.WHITE
	_pad_accel.modulate = Color(1.3, 1.3, 1.3) if (accel or Input.is_action_pressed("accelerate")) else Color.WHITE
	_pad_brake.modulate = Color(1.3, 1.3, 1.3) if (brake or Input.is_action_pressed("brake")) else Color.WHITE


func _process(delta: float) -> void:
	if not bicycle or not race_manager or not track:
		return

	_sync_touch_states()

	_speed_lbl.text = "%d km/h" % roundi(bicycle.get_speed_kmh())
	_time_lbl.text = _format_time(race_manager.elapsed_time)

	var prog := track.get_progress_along_road(bicycle.global_position)
	var dist_m := minf(float(prog["distance_m"]), CheckpointManager.FINISH_DISTANCE)
	var rem_m := maxf(0.0, CheckpointManager.FINISH_DISTANCE - dist_m)
	_dist_lbl.text = "%dm done  |  %dm left" % [roundi(dist_m), roundi(rem_m)]
	_progress_bar.value = clampf((dist_m / CheckpointManager.FINISH_DISTANCE) * 100.0, 0.0, 100.0)

	if bicycle.physics.is_boosting:
		_boost_box.visible = true
		var pct := (bicycle.physics.boost_time_remaining / maxf(bicycle.physics.boost_duration, 0.1)) * 100.0
		_boost_bar.value = clampf(pct, 0.0, 100.0)
	else:
		_boost_box.visible = false

	if _notice_timer > 0.0:
		_notice_timer -= delta
		if _notice_timer <= 0.0:
			_notice_lbl.visible = false

	if race_manager.state != RaceManager.State.COUNTDOWN and _countdown_lbl.text != "GO!":
		_countdown_lbl.visible = false


func _on_coins_changed(collected: int, total: int, required: int) -> void:
	_coin_lbl.text = "COINS: %d / %d  (Min %d)" % [collected, total, required]
	if collected >= required:
		_coin_lbl.add_theme_color_override("font_color", Color(0.36, 0.98, 0.48))
	else:
		_coin_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))


func _on_countdown_updated(text: String) -> void:
	_countdown_lbl.text = text
	_countdown_lbl.visible = text != ""


func _on_race_notice(text: String, is_warning: bool) -> void:
	_notice_lbl.text = text
	_notice_lbl.add_theme_color_override("font_color", Color(1.0, 0.38, 0.32) if is_warning else Color(0.38, 0.98, 0.56))
	_notice_lbl.visible = true
	_notice_timer = 2.2
	if race_manager and race_manager.checkpoint_manager:
		_cp_lbl.text = "CHECKPOINTS: %d / %d" % [race_manager.checkpoint_manager.next_checkpoint_idx, CheckpointManager.CHECKPOINT_DISTANCES.size()]


func _on_boost_activated(_dur: float) -> void:
	_boost_box.visible = true


func _on_boost_ended() -> void:
	_boost_box.visible = false


func _on_race_finished(res: Dictionary) -> void:
	_touch_map.clear()
	_mouse_action = ""
	var best_line := "Personal Best: %s" % _format_time(float(res["best_time_sec"]))
	if bool(res["is_new_best"]):
		best_line += "  (NEW BEST!)"

	_results_body.text = (
		"Completion Time:  %s\n" +
		"Coins Collected:  %d / %d\n" +
		"Average Speed:    %.1f km/h\n" +
		"Maximum Speed:    %.1f km/h\n" +
		"Boosts Activated: %d\n\n%s"
	) % [
		_format_time(float(res["time_sec"])),
		int(res["coins"]),
		int(res["total_coins"]),
		float(res["avg_speed_kmh"]),
		float(res["max_speed_kmh"]),
		int(res["boosts"]),
		best_line,
	]
	_results_overlay.show()


func _toggle_pause() -> void:
	if race_manager and race_manager.state == RaceManager.State.FINISHED:
		return
	var next_paused := not get_tree().paused
	get_tree().paused = next_paused
	_pause_overlay.visible = next_paused
	if not next_paused:
		_settings_panel.hide()


func _unpause() -> void:
	get_tree().paused = false
	_pause_overlay.visible = false
	_settings_panel.hide()


func _format_time(sec: float) -> String:
	var mins := int(sec) / 60
	var rem := sec - float(mins * 60)
	return "%02d:%05.2f" % [mins, rem]
