class_name SettingsPanel
extends PanelContainer
## Reusable Graphics, Camera, Performance, and Audio Settings panel for Main Menu and Pause Menu.

signal closed

var _preset_btn: OptionButton
var _shadow_btn: OptionButton
var _aa_btn: OptionButton
var _dist_btn: OptionButton
var _fog_btn: OptionButton
var _tex_btn: OptionButton
var _fps_btn: OptionButton
var _sens_slider: HSlider
var _sens_val_lbl: Label
var _motion_chk: CheckButton
var _night_chk: CheckButton

var _mute_chk: CheckButton
var _music_slider: HSlider
var _sfx_slider: HSlider
var _env_slider: HSlider
var _bike_slider: HSlider


func _ready() -> void:
	_build_ui()
	_sync_from_save()


func _build_ui() -> void:
	custom_minimum_size = Vector2(760, 520)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.10, 0.08, 0.95)
	style.border_color = Color(0.28, 0.78, 0.48, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.set_content_margin_all(22)
	add_theme_stylebox_override("panel", style)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	add_child(root_vbox)

	# Header
	var hdr := HBoxContainer.new()
	root_vbox.add_child(hdr)
	var title := Label.new()
	title.text = "GAME SETTINGS"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.92, 0.98, 0.92))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "DONE"
	close_btn.custom_minimum_size = Vector2(110, 40)
	close_btn.pressed.connect(func() -> void:
		hide()
		closed.emit()
	)
	hdr.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(scroll)

	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 28)
	scroll.add_child(cols)

	# Left column: Graphics & Camera
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 10)
	cols.add_child(left_col)

	left_col.add_child(_make_section_label("GRAPHICS & CAMERA"))

	_preset_btn = _add_option_row(left_col, "Graphics Preset", ["Low", "Medium", "High", "Ultra"], func(idx: int) -> void:
		SettingsManager.apply_preset(idx)
		_sync_from_save()
	)
	_shadow_btn = _add_option_row(left_col, "Shadows", ["Off", "Low", "Medium", "High"], func(idx: int) -> void:
		SaveManager.graphics_settings["shadows"] = idx
		SaveManager.save_all()
		SettingsManager.apply_all()
	)
	_aa_btn = _add_option_row(left_col, "Anti-Aliasing", ["Off", "2x MSAA", "4x MSAA"], func(idx: int) -> void:
		SaveManager.graphics_settings["anti_aliasing"] = idx
		SaveManager.save_all()
		SettingsManager.apply_all()
	)
	_dist_btn = _add_option_row(left_col, "Render Distance", ["Near", "Medium", "Far"], func(idx: int) -> void:
		SaveManager.graphics_settings["render_distance"] = idx
		SaveManager.save_all()
		SettingsManager.apply_all()
	)
	_fog_btn = _add_option_row(left_col, "Fog Quality", ["Off", "Standard", "Atmospheric"], func(idx: int) -> void:
		SaveManager.graphics_settings["fog_quality"] = idx
		SaveManager.save_all()
		SettingsManager.apply_all()
	)
	_tex_btn = _add_option_row(left_col, "Texture Quality", ["Performance", "Balanced", "High"], func(idx: int) -> void:
		SaveManager.graphics_settings["texture_quality"] = idx
		SaveManager.save_all()
		SettingsManager.apply_all()
	)
	_fps_btn = _add_option_row(left_col, "Frame Rate", ["30 FPS", "60 FPS", "Unlimited"], func(idx: int) -> void:
		var fps_vals := [30, 60, 0]
		SaveManager.graphics_settings["target_fps"] = fps_vals[idx]
		SaveManager.save_all()
		SettingsManager.apply_all()
	)

	# Camera sensitivity slider
	var sens_row := HBoxContainer.new()
	left_col.add_child(sens_row)
	var slbl := Label.new()
	slbl.text = "Camera Sensitivity"
	slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_row.add_child(slbl)
	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.4
	_sens_slider.max_value = 2.0
	_sens_slider.step = 0.05
	_sens_slider.custom_minimum_size = Vector2(140, 24)
	_sens_slider.value_changed.connect(func(v: float) -> void:
		SaveManager.graphics_settings["camera_sensitivity"] = v
		SaveManager.save_all()
		_sens_val_lbl.text = "%.2fx" % v
	)
	sens_row.add_child(_sens_slider)
	_sens_val_lbl = Label.new()
	_sens_val_lbl.custom_minimum_size = Vector2(52, 0)
	_sens_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sens_row.add_child(_sens_val_lbl)

	_motion_chk = CheckButton.new()
	_motion_chk.text = "Camera Motion Effects"
	_motion_chk.toggled.connect(func(on: bool) -> void:
		SaveManager.graphics_settings["motion_effects"] = on
		SaveManager.save_all()
	)
	left_col.add_child(_motion_chk)

	_night_chk = CheckButton.new()
	_night_chk.text = "Night Mode (Moonlight + Headlight)"
	_night_chk.toggled.connect(func(on: bool) -> void:
		SettingsManager.set_night_mode(on)
	)
	left_col.add_child(_night_chk)

	# Right column: Audio
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 12)
	cols.add_child(right_col)

	right_col.add_child(_make_section_label("AUDIO & MIXER"))

	_mute_chk = CheckButton.new()
	_mute_chk.text = "Mute All Audio"
	_mute_chk.toggled.connect(func(on: bool) -> void:
		SaveManager.audio_settings["muted"] = on
		SaveManager.save_all()
		AudioManager.apply_volumes()
	)
	right_col.add_child(_mute_chk)

	_music_slider = _add_volume_slider(right_col, "Music Volume", "music_volume")
	_sfx_slider = _add_volume_slider(right_col, "Sound Effects (Coins / Boost)", "sfx_volume")
	_env_slider = _add_volume_slider(right_col, "Forest Environment", "environment_volume")
	_bike_slider = _add_volume_slider(right_col, "Bicycle & Tyre Audio", "bicycle_volume")


func _make_section_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color(0.42, 0.92, 0.62))
	return l


func _add_option_row(parent: VBoxContainer, label_txt: String, items: Array, on_select: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(150, 32)
	for it in items:
		opt.add_item(str(it))
	opt.item_selected.connect(on_select)
	row.add_child(opt)
	return opt


func _add_volume_slider(parent: VBoxContainer, label_txt: String, key: String) -> HSlider:
	var vbox := VBoxContainer.new()
	parent.add_child(vbox)
	var lbl := Label.new()
	lbl.text = label_txt
	vbox.add_child(lbl)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value_changed.connect(func(v: float) -> void:
		SaveManager.audio_settings[key] = v
		SaveManager.save_all()
		AudioManager.apply_volumes()
	)
	vbox.add_child(s)
	return s


func _sync_from_save() -> void:
	var g := SaveManager.graphics_settings
	_preset_btn.select(clampi(int(g.get("preset", 1)), 0, 3))
	_shadow_btn.select(clampi(int(g.get("shadows", 2)), 0, 3))
	_aa_btn.select(clampi(int(g.get("anti_aliasing", 1)), 0, 2))
	_dist_btn.select(clampi(int(g.get("render_distance", 1)), 0, 2))
	_fog_btn.select(clampi(int(g.get("fog_quality", 1)), 0, 2))
	_tex_btn.select(clampi(int(g.get("texture_quality", 1)), 0, 2))
	var fps := int(g.get("target_fps", 60))
	_fps_btn.select(0 if fps == 30 else (1 if fps == 60 else 2))

	var sens := float(g.get("camera_sensitivity", 1.0))
	_sens_slider.set_value_no_signal(sens)
	_sens_val_lbl.text = "%.2fx" % sens
	_motion_chk.set_pressed_no_signal(bool(g.get("motion_effects", true)))
	_night_chk.set_pressed_no_signal(SettingsManager.is_night_mode())

	var a := SaveManager.audio_settings
	_mute_chk.set_pressed_no_signal(bool(a.get("muted", false)))
	_music_slider.set_value_no_signal(float(a.get("music_volume", 0.65)))
	_sfx_slider.set_value_no_signal(float(a.get("sfx_volume", 0.90)))
	_env_slider.set_value_no_signal(float(a.get("environment_volume", 0.85)))
	_bike_slider.set_value_no_signal(float(a.get("bicycle_volume", 0.90)))

