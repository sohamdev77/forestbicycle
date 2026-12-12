extends Node3D
## Gameplay scene root: builds the forest track, Day/Night lighting, FPP bicycle, coins, boosters, checkpoints, and HUD.

var _track: ForestTrack
var _day_night: DayNightManager
var _bicycle: BicycleController
var _coins: CoinManager
var _boosters: BoosterManager
var _checkpoints: CheckpointManager
var _race_manager: RaceManager
var _hud: GameHUD


func _ready() -> void:
	_setup_lighting()
	_setup_world()
	_setup_hud()
	# Wait one physics frame so trimesh colliders are registered before snapping/raycasting
	await get_tree().physics_frame
	await get_tree().physics_frame
	_coins.setup(_track)
	_boosters.setup(_track)
	_checkpoints.setup(_track)
	_race_manager.setup(_track, _bicycle, _coins, _checkpoints)
	_race_manager.start_new_race()


func _setup_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "SunMoonLight"
	add_child(sun)

	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	add_child(env)

	_day_night = DayNightManager.new()
	_day_night.name = "DayNightManager"
	add_child(_day_night)
	_day_night.setup(sun, env)


func _setup_world() -> void:
	_track = ForestTrack.new()
	_track.name = "ForestTrack"
	add_child(_track)

	_bicycle = BicycleController.new()
	_bicycle.name = "PlayerBicycle"
	_bicycle.set_road_clamp_callback(_track.clamp_to_road_corridor)
	add_child(_bicycle)

	_coins = CoinManager.new()
	_coins.name = "CoinManager"
	add_child(_coins)

	_boosters = BoosterManager.new()
	_boosters.name = "BoosterManager"
	add_child(_boosters)

	_checkpoints = CheckpointManager.new()
	_checkpoints.name = "CheckpointManager"
	add_child(_checkpoints)

	_race_manager = RaceManager.new()
	_race_manager.name = "RaceManager"
	add_child(_race_manager)


func _setup_hud() -> void:
	_hud = GameHUD.new()
	_hud.name = "GameHUD"
	add_child(_hud)
	_hud.setup(_bicycle, _race_manager, _track, _coins)
	_hud.replay_requested.connect(func() -> void:
		_race_manager.start_new_race()
	)
	_hud.main_menu_requested.connect(func() -> void:
		AudioManager.set_gameplay_audio_active(false)
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)

