class_name PedalController
extends Node
## Drives crank and pedal rotation synchronized with player pedalling input and speed.

var crank_pivot: Node3D
var crank_angle: float = 0.0
var cadence_rad_s: float = 0.0
var pedal_bob_phase: float = 0.0


func setup(pivot: Node3D) -> void:
	crank_pivot = pivot


func update_pedals(delta: float, is_pedaling: bool, is_boosting: bool, speed_mps: float, pedal_intensity: float) -> float:
	var target_cadence := 0.0
	if is_boosting:
		target_cadence = 11.5
	elif is_pedaling:
		target_cadence = lerpf(4.8, 9.8, clampf(speed_mps / 11.5, 0.0, 1.0)) * clampf(0.6 + 0.4 * pedal_intensity, 0.5, 1.1)
	else:
		target_cadence = 0.0

	cadence_rad_s = lerpf(cadence_rad_s, target_cadence, clampf(7.0 * delta, 0.0, 1.0))
	crank_angle = fmod(crank_angle + cadence_rad_s * delta, TAU)
	pedal_bob_phase = crank_angle

	if crank_pivot:
		# Rotating around local X axis drives the cranks forward cleanly
		crank_pivot.rotation.x = -crank_angle

	return sin(pedal_bob_phase * 2.0) * clampf(cadence_rad_s / 9.5, 0.0, 1.0)

