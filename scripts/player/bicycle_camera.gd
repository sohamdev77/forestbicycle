class_name BicycleCamera
extends Node3D
## Immersive First-Person rider head camera with pedalling bob, terrain vibration, turn tilt, braking dip, and boost FOV.

@onready var camera: Camera3D = $Camera3D

# Natural seated mountain-bike FPP head position relative to bike origin (ground contact between wheels)
const BASE_LOCAL_POS := Vector3(0.0, 1.48, 0.14)
const BASE_PITCH_DEG := -19.5
const BASE_FOV := 76.0

var _bob_phase: float = 0.0
var _vib_phase: float = 0.0
var _shake_strength: float = 0.0
var _current_roll: float = 0.0
var _current_yaw_lead: float = 0.0
var _current_pitch_offset: float = 0.0
var _current_fov: float = BASE_FOV


func _ready() -> void:
	position = BASE_LOCAL_POS
	if camera:
		camera.fov = BASE_FOV
		camera.far = SettingsManager.get_render_distance()
	SettingsManager.settings_changed.connect(_on_settings_changed)


func _on_settings_changed() -> void:
	if camera:
		camera.far = SettingsManager.get_render_distance()


func add_collision_shake(amount: float) -> void:
	_shake_strength = maxf(_shake_strength, clampf(amount, 0.0, 1.5))


func update_camera(delta: float, speed_mps: float, steer_angle: float, pedal_bob: float, is_pedaling: bool, is_braking: bool, is_boosting: bool, pitch_dive: float, suspension_offset: float, surface_type: String) -> void:
	var sens := SettingsManager.get_camera_sensitivity()
	var motion_on := SettingsManager.are_motion_effects_enabled()
	var motion_scale := 1.0 if motion_on else 0.18

	var speed_ratio := clampf(speed_mps / 14.0, 0.0, 1.3)

	# Cadence head bob while pedalling
	if is_pedaling and speed_mps > 0.5:
		_bob_phase += delta * (7.5 + speed_mps * 0.45)
	var bob_y := pedal_bob * 0.016 * motion_scale * sens
	var bob_x := sin(_bob_phase * 0.5) * 0.010 * (1.0 if is_pedaling else 0.0) * motion_scale

	# Rough terrain vibration
	_vib_phase += delta * (24.0 + speed_mps * 2.5)
	var rough_mult := 1.0
	if surface_type == "gravel" or surface_type == "cobble":
		rough_mult = 2.1
	elif surface_type == "grass":
		rough_mult = 3.0
	var vib_y := sin(_vib_phase) * 0.0038 * speed_ratio * rough_mult * motion_scale
	var vib_x := cos(_vib_phase * 0.83) * 0.0024 * speed_ratio * rough_mult * motion_scale

	# Boost subtle high-frequency buzz
	if is_boosting:
		vib_y += sin(_vib_phase * 2.1) * 0.0045 * motion_scale
		vib_x += cos(_vib_phase * 1.9) * 0.0030 * motion_scale

	# Collision shake decay
	var shake_x := 0.0
	var shake_y := 0.0
	if _shake_strength > 0.001:
		shake_x = randf_range(-1.0, 1.0) * 0.032 * _shake_strength * motion_scale
		shake_y = randf_range(-1.0, 1.0) * 0.028 * _shake_strength * motion_scale
		_shake_strength = lerpf(_shake_strength, 0.0, clampf(8.5 * delta, 0.0, 1.0))

	# Braking forward/downward rider weight transfer
	var brake_drop := -0.035 if (is_braking and speed_mps > 1.0) else 0.0
	var brake_fwd := -0.040 if (is_braking and speed_mps > 1.0) else 0.0

	var target_pos := BASE_LOCAL_POS + Vector3(
		bob_x + vib_x + shake_x,
		bob_y + vib_y + shake_y + brake_drop + suspension_offset * 0.45,
		brake_fwd
	)
	position = position.lerp(target_pos, clampf(16.0 * delta, 0.0, 1.0))

	# Subtle camera tilt & look-ahead into turns (scaled by camera sensitivity)
	var target_roll := -steer_angle * lerpf(0.06, 0.22, clampf(speed_ratio, 0.0, 1.0)) * sens * motion_scale
	var target_yaw := steer_angle * 0.28 * sens
	var target_pitch := deg_to_rad(BASE_PITCH_DEG) + pitch_dive * 0.85 * motion_scale

	_current_roll = lerpf(_current_roll, target_roll, clampf(8.0 * delta, 0.0, 1.0))
	_current_yaw_lead = lerpf(_current_yaw_lead, target_yaw, clampf(7.5 * delta, 0.0, 1.0))
	_current_pitch_offset = lerpf(_current_pitch_offset, target_pitch, clampf(10.0 * delta, 0.0, 1.0))

	rotation = Vector3(_current_pitch_offset, _current_yaw_lead, _current_roll)

	# Speed-sensitive FOV sensation (amplified smoothly during Fast Pedal Booster)
	var target_fov := BASE_FOV + clampf(speed_mps / 15.0, 0.0, 1.0) * 8.0 * motion_scale
	if is_boosting:
		target_fov += 8.5 * motion_scale
	_current_fov = lerpf(_current_fov, target_fov, clampf(5.5 * delta, 0.0, 1.0))
	if camera:
		camera.fov = _current_fov

