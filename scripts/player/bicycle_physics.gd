class_name BicyclePhysics
extends RefCounted
## Custom bicycle longitudinal, lateral, steering, braking, and suspension physics model.

const WHEEL_RADIUS := 0.388
const WHEELBASE := 1.109 # 0.510 front + 0.599 rear
const GRAVITY := 19.6

# Tuned for fun, believable mobile forest racing
const BASE_PEDAL_ACCEL := 7.2
const BOOST_PEDAL_ACCEL := 14.5
const MAX_PEDAL_SPEED := 11.2 # ~40.3 km/h on flat with full pedal
const MAX_COAST_SPEED := 15.5 # downhill coast limit
const MAX_BOOST_SPEED := 16.8 # ~60.5 km/h during Fast Pedal Booster
const BRAKE_DECEL := 11.5
const AERO_DRAG := 0.022

const SURFACE_ROLLING := {
	"dirt": 0.32,
	"gravel": 0.48,
	"cobble": 0.42,
	"grass": 1.35,
}

var forward_speed: float = 0.0
var steer_angle: float = 0.0
var target_steer: float = 0.0
var lean_angle: float = 0.0
var pitch_dive: float = 0.0
var suspension_offset: float = 0.0
var suspension_vel: float = 0.0

var boost_time_remaining: float = 0.0
var boost_duration: float = 5.0
var is_boosting: bool = false
var _boost_cooldowns: Dictionary = {}

var is_pedaling: bool = false
var is_braking: bool = false
var pedal_intensity: float = 0.0
var surface_type: String = "dirt"
var ground_slope_sin: float = 0.0


func reset() -> void:
	forward_speed = 0.0
	steer_angle = 0.0
	target_steer = 0.0
	lean_angle = 0.0
	pitch_dive = 0.0
	suspension_offset = 0.0
	suspension_vel = 0.0
	boost_time_remaining = 0.0
	is_boosting = false
	_boost_cooldowns.clear()
	is_pedaling = false
	is_braking = false
	pedal_intensity = 0.0


func trigger_boost(booster_id: int, duration_sec: float = 5.0) -> bool:
	var now := Time.get_ticks_msec() * 0.001
	if _boost_cooldowns.has(booster_id) and now < float(_boost_cooldowns[booster_id]):
		return false
	_boost_cooldowns[booster_id] = now + duration_sec + 3.0
	boost_duration = duration_sec
	boost_time_remaining = duration_sec
	is_boosting = true
	forward_speed = maxf(forward_speed + 2.5, 11.0)
	return true


func step(delta: float, steer_input: float, accel_input: bool, brake_input: bool, is_grounded: bool, slope_sin: float, surf: String) -> Dictionary:
	surface_type = surf
	ground_slope_sin = clampf(slope_sin, -0.55, 0.55)
	is_braking = brake_input
	is_pedaling = accel_input and not brake_input

	# Update booster timer
	var boost_just_ended := false
	if is_boosting:
		boost_time_remaining -= delta
		if boost_time_remaining <= 0.0:
			boost_time_remaining = 0.0
			is_boosting = false
			boost_just_ended = true

	# Steering angle (speed-sensitive max angle + smooth self-centering)
	var speed_factor := clampf(forward_speed / 12.0, 0.0, 1.0)
	var max_steer := lerpf(0.56, 0.24, speed_factor)
	target_steer = clampf(steer_input, -1.0, 1.0) * max_steer
	var steer_rate := 6.8 if absf(steer_input) > 0.05 else 8.5
	steer_angle = lerpf(steer_angle, target_steer, clampf(steer_rate * delta, 0.0, 1.0))

	# Natural bicycle lean into turns (counter-balanced centripetal roll)
	var desired_lean := -steer_angle * lerpf(0.18, 0.72, speed_factor)
	lean_angle = lerpf(lean_angle, desired_lean, clampf(7.5 * delta, 0.0, 1.0))

	# Longitudinal forces
	var net_accel := 0.0
	if is_grounded:
		# Downhill/uphill slope gravity component (positive slope_sin = downhill in our convention)
		net_accel += GRAVITY * ground_slope_sin * 0.65

		# Pedalling drive
		var max_spd := MAX_BOOST_SPEED if is_boosting else MAX_PEDAL_SPEED
		if is_boosting:
			net_accel += BOOST_PEDAL_ACCEL * (1.0 - clampf(forward_speed / (max_spd + 2.0), 0.0, 0.85))
			pedal_intensity = lerpf(pedal_intensity, 1.0, clampf(6.0 * delta, 0.0, 1.0))
		elif is_pedaling:
			var gear_curve := clampf(1.0 - (forward_speed / max_spd) * 0.82, 0.18, 1.0)
			# Extra uphill torque at low speed so player never gets stuck
			var low_gear := 1.45 if forward_speed < 4.5 else 1.0
			net_accel += BASE_PEDAL_ACCEL * gear_curve * low_gear
			pedal_intensity = lerpf(pedal_intensity, clampf(0.45 + 0.55 * (forward_speed / max_spd), 0.35, 1.0), clampf(5.0 * delta, 0.0, 1.0))
		else:
			pedal_intensity = lerpf(pedal_intensity, 0.0, clampf(5.0 * delta, 0.0, 1.0))

		# Braking (gradual velocity-dependent deceleration + forward weight transfer)
		if is_braking:
			if forward_speed > 0.15:
				var brake_strength := BRAKE_DECEL * clampf(0.65 + forward_speed / 10.0, 0.65, 1.35)
				net_accel -= brake_strength
			elif not is_pedaling and forward_speed <= 0.15:
				# Gently reverse/walk back only if stopped and holding brake on uphill? Keep stopped cleanly!
				forward_speed = maxf(forward_speed - 1.5 * delta, -1.8)

		# Rolling resistance & aerodynamic drag
		var roll_c: float = float(SURFACE_ROLLING.get(surface_type, 0.35))
		if absf(forward_speed) > 0.05:
			var sign_v := signf(forward_speed)
			net_accel -= sign_v * roll_c
			net_accel -= sign_v * AERO_DRAG * forward_speed * forward_speed
		elif not is_pedaling and not is_braking and absf(ground_slope_sin) < 0.04:
			forward_speed = lerpf(forward_speed, 0.0, clampf(6.0 * delta, 0.0, 1.0))

		forward_speed += net_accel * delta
		var hard_cap := MAX_BOOST_SPEED if is_boosting else MAX_COAST_SPEED
		if not is_boosting and not is_pedaling and ground_slope_sin <= 0.02:
			hard_cap = MAX_PEDAL_SPEED
		forward_speed = clampf(forward_speed, -2.0, hard_cap)
		if is_braking and forward_speed > -0.05 and forward_speed < 0.08:
			forward_speed = 0.0
	else:
		# Airborne slight air drag
		forward_speed = maxf(0.0, forward_speed - 0.15 * delta)
		pedal_intensity = lerpf(pedal_intensity, 0.0, clampf(3.0 * delta, 0.0, 1.0))

	# Forward pitch dive during braking & slight lift during boost/accel
	var target_dive := 0.0
	if is_braking and forward_speed > 1.0:
		target_dive = -clampf(forward_speed / 12.0, 0.2, 1.0) * 0.055
	elif is_boosting:
		target_dive = 0.028
	pitch_dive = lerpf(pitch_dive, target_dive, clampf(9.0 * delta, 0.0, 1.0))

	# Spring-damper suspension
	var spring_acc := -120.0 * suspension_offset - 16.0 * suspension_vel
	suspension_vel += spring_acc * delta
	suspension_offset = clampf(suspension_offset + suspension_vel * delta, -0.09, 0.09)

	# Kinematic bicycle yaw rate: v / L * tan(steer_angle)
	var yaw_rate := 0.0
	if absf(forward_speed) > 0.12:
		yaw_rate = (forward_speed / WHEELBASE) * tan(steer_angle)

	return {
		"yaw_rate": yaw_rate,
		"wheel_omega": forward_speed / WHEEL_RADIUS,
		"boost_just_ended": boost_just_ended,
	}


func add_suspension_impulse(impulse: float) -> void:
	suspension_vel += impulse

