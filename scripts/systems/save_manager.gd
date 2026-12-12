extends Node
## Persists player settings, race records, and career statistics locally via ConfigFile.

const SAVE_PATH := "user://forest_ride_save.cfg"

var _config := ConfigFile.new()

var graphics_settings: Dictionary = {
	"preset": 1, # 0=Low, 1=Medium, 2=High, 3=Ultra
	"shadows": 2, # 0=Off, 1=Low, 2=Medium, 3=High
	"anti_aliasing": 1, # 0=Off, 1=2x MSAA, 2=4x MSAA
	"render_distance": 1, # 0=Near (160m), 1=Medium (240m), 2=Far (340m)
	"fog_quality": 1, # 0=Off, 1=Standard, 2=Atmospheric
	"texture_quality": 1, # 0=Performance, 1=Balanced, 2=High
	"camera_sensitivity": 1.0, # 0.4 .. 2.0
	"motion_effects": true,
	"target_fps": 60, # 30, 60, 0(Unlimited)
}

var audio_settings: Dictionary = {
	"muted": false,
	"music_volume": 0.65,
	"sfx_volume": 0.90,
	"environment_volume": 0.85,
	"bicycle_volume": 0.90,
}

var gameplay_settings: Dictionary = {
	"is_night_mode": false,
}

var stats: Dictionary = {
	"total_coins": 0,
	"best_time_sec": 0.0, # 0.0 means no record yet
	"best_coins_run": 0,
	"races_completed": 0,
	"total_boosts": 0,
	"top_speed_kmh": 0.0,
	"total_distance_m": 0.0,
}


func _ready() -> void:
	load_all()


func load_all() -> void:
	var err := _config.load(SAVE_PATH)
	if err != OK:
		save_all()
		return
	for k in graphics_settings.keys():
		graphics_settings[k] = _config.get_value("graphics", k, graphics_settings[k])
	for k in audio_settings.keys():
		audio_settings[k] = _config.get_value("audio", k, audio_settings[k])
	for k in gameplay_settings.keys():
		gameplay_settings[k] = _config.get_value("gameplay", k, gameplay_settings[k])
	for k in stats.keys():
		stats[k] = _config.get_value("stats", k, stats[k])


func save_all() -> void:
	for k in graphics_settings.keys():
		_config.set_value("graphics", k, graphics_settings[k])
	for k in audio_settings.keys():
		_config.set_value("audio", k, audio_settings[k])
	for k in gameplay_settings.keys():
		_config.set_value("gameplay", k, gameplay_settings[k])
	for k in stats.keys():
		_config.set_value("stats", k, stats[k])
	_config.save(SAVE_PATH)


func record_race_result(time_sec: float, coins: int, max_speed_kmh: float, boosts: int, distance_m: float) -> bool:
	var is_new_best := false
	stats["total_coins"] = int(stats["total_coins"]) + coins
	stats["races_completed"] = int(stats["races_completed"]) + 1
	stats["total_boosts"] = int(stats["total_boosts"]) + boosts
	stats["total_distance_m"] = float(stats["total_distance_m"]) + distance_m
	if max_speed_kmh > float(stats["top_speed_kmh"]):
		stats["top_speed_kmh"] = max_speed_kmh
	if coins > int(stats["best_coins_run"]):
		stats["best_coins_run"] = coins
	var prev_best := float(stats["best_time_sec"])
	if prev_best <= 0.0 or time_sec < prev_best:
		stats["best_time_sec"] = time_sec
		is_new_best = true
	save_all()
	return is_new_best

