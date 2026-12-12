class_name DayNightManager
extends Node
## Controls real lighting, sky, shadows, and atmospheric fog for Day Mode and Night Mode.

var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var _sky_mat: ProceduralSkyMaterial
var _env: Environment


func setup(light: DirectionalLight3D, env_node: WorldEnvironment) -> void:
	sun_light = light
	world_env = env_node
	_ensure_env()
	if not SettingsManager.settings_changed.is_connected(apply_environment):
		SettingsManager.settings_changed.connect(apply_environment)
	apply_environment()


func _ensure_env() -> void:
	if world_env.environment == null:
		_env = Environment.new()
		world_env.environment = _env
	else:
		_env = world_env.environment

	_sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.glow_bloom = 0.20


func apply_environment() -> void:
	if _env == null or sun_light == null:
		return

	var is_night := SettingsManager.is_night_mode()
	var shadow_lvl := SettingsManager.get_shadow_level()
	var fog_q := SettingsManager.get_fog_quality()

	if is_night:
		# Night Mode: cool moonlight, starry twilight sky, deep forest atmosphere
		sun_light.light_color = Color(0.58, 0.72, 1.0)
		sun_light.light_energy = 0.42
		sun_light.rotation_degrees = Vector3(-42.0, 38.0, 0.0)

		_sky_mat.sky_top_color = Color(0.02, 0.04, 0.09)
		_sky_mat.sky_horizon_color = Color(0.06, 0.10, 0.18)
		_sky_mat.ground_bottom_color = Color(0.01, 0.02, 0.03)
		_sky_mat.ground_horizon_color = Color(0.04, 0.07, 0.12)
		_sky_mat.sun_angle_max = 12.0

		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color(0.11, 0.17, 0.28)
		_env.ambient_light_energy = 0.72
		_env.fog_light_color = Color(0.04, 0.07, 0.13)
	else:
		# Day Mode: golden forest sunlight, natural blue sky, vibrant green visibility
		sun_light.light_color = Color(1.0, 0.94, 0.82)
		sun_light.light_energy = 1.48
		sun_light.rotation_degrees = Vector3(-48.0, -35.0, 0.0)

		_sky_mat.sky_top_color = Color(0.24, 0.55, 0.88)
		_sky_mat.sky_horizon_color = Color(0.68, 0.84, 0.92)
		_sky_mat.ground_bottom_color = Color(0.14, 0.22, 0.12)
		_sky_mat.ground_horizon_color = Color(0.45, 0.56, 0.44)
		_sky_mat.sun_angle_max = 28.0

		_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		_env.ambient_light_energy = 0.65
		_env.fog_light_color = Color(0.64, 0.78, 0.72)

	# Shadow quality
	sun_light.shadow_enabled = shadow_lvl > 0
	if shadow_lvl == 1:
		sun_light.directional_shadow_max_distance = 65.0
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	elif shadow_lvl == 2:
		sun_light.directional_shadow_max_distance = 110.0
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	elif shadow_lvl >= 3:
		sun_light.directional_shadow_max_distance = 160.0
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS

	# Fog quality
	if fog_q <= 0:
		_env.fog_enabled = false
	elif fog_q == 1:
		_env.fog_enabled = true
		_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		_env.fog_density = 0.0085 if is_night else 0.0042
	else:
		_env.fog_enabled = true
		_env.fog_mode = Environment.FOG_MODE_DEPTH
		_env.fog_depth_begin = 18.0 if is_night else 32.0
		_env.fog_depth_end = 135.0 if is_night else 220.0
		_env.fog_density = 0.82 if is_night else 0.60

