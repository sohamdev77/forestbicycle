extends Control
## Splash & Loading screen displaying assets/ui/loading.png for at least 5 seconds while preloading 3D assets.

const MIN_DISPLAY_SEC := 5.2
const RESOURCE_PATHS := [
	"res://assets/models/cycle.glb",
	"res://assets/models/forest.glb",
	"res://scenes/main/main_menu.tscn",
]

var _progress_bar: ProgressBar
var _status_label: Label
var _fade_rect: ColorRect
var _elapsed: float = 0.0
var _transitioning: bool = false
var _loaded_cache: Array = []


func _ready() -> void:
	_build_ui()
	for p in RESOURCE_PATHS:
		ResourceLoader.load_threaded_request(p)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var splash := TextureRect.new()
	splash.texture = load("res://assets/ui/loading.png")
	splash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	splash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	splash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(splash)

	var bottom_box := VBoxContainer.new()
	bottom_box.anchor_left = 0.24
	bottom_box.anchor_right = 0.76
	bottom_box.anchor_top = 0.80
	bottom_box.anchor_bottom = 0.94
	bottom_box.add_theme_constant_override("separation", 8)
	add_child(bottom_box)

	_status_label = Label.new()
	_status_label.text = "Loading Forest Trail... 0%"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 18)
	_status_label.add_theme_color_override("font_color", Color(0.86, 0.96, 0.88))
	bottom_box.add_child(_status_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 14)

	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.14, 0.16, 0.15, 0.9)
	bg_sb.set_corner_radius_all(7)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.24, 0.86, 0.46)
	fill_sb.set_corner_radius_all(7)
	_progress_bar.add_theme_stylebox_override("background", bg_sb)
	_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	bottom_box.add_child(_progress_bar)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade_rect)


func _process(delta: float) -> void:
	if _transitioning:
		return
	_elapsed += delta

	var total_prog := 0.0
	var all_done := true
	for p in RESOURCE_PATHS:
		var prog_arr := []
		var st := ResourceLoader.load_threaded_get_status(p, prog_arr)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			total_prog += 1.0
		elif st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			all_done = false
			total_prog += (float(prog_arr[0]) if not prog_arr.is_empty() else 0.0)
		else:
			all_done = false
			total_prog += 1.0

	var res_pct := total_prog / float(RESOURCE_PATHS.size())
	var time_pct := clampf(_elapsed / MIN_DISPLAY_SEC, 0.0, 1.0)
	var visual_pct := minf(res_pct, time_pct) * 100.0
	_progress_bar.value = visual_pct

	if visual_pct < 35.0:
		_status_label.text = "Loading Forest Environment... %d%%" % int(visual_pct)
	elif visual_pct < 70.0:
		_status_label.text = "Rigging Bicycle & Physics... %d%%" % int(visual_pct)
	else:
		_status_label.text = "Preparing First-Person Trail... %d%%" % int(visual_pct)

	if all_done and _elapsed >= MIN_DISPLAY_SEC:
		_transitioning = true
		for p in RESOURCE_PATHS:
			_loaded_cache.append(ResourceLoader.load_threaded_get(p))
		var tw := create_tween()
		tw.tween_property(_fade_rect, "color:a", 1.0, 0.45)
		tw.tween_callback(func() -> void:
			get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
		)

