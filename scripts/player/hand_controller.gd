class_name HandController
extends Node
## Builds and animates procedural articulated 5-finger hands and forearms locked to the bicycle handlebar grips.

var _left_grip_anchor: Node3D
var _right_grip_anchor: Node3D
var _left_shoulder_anchor: Node3D
var _right_shoulder_anchor: Node3D

var _left_hand_pivot: Node3D
var _right_hand_pivot: Node3D
var _left_forearm: Node3D
var _right_forearm: Node3D

var _left_brake_fingers: Array[Node3D] = []
var _right_brake_fingers: Array[Node3D] = []

var _skin_mat: StandardMaterial3D
var _sleeve_mat: StandardMaterial3D
var _nail_mat: StandardMaterial3D

var _brake_blend: float = 0.0
var _accel_blend: float = 0.0
var _vib_phase: float = 0.0


func setup(left_grip: Node3D, right_grip: Node3D, left_shoulder: Node3D, right_shoulder: Node3D) -> void:
	_left_grip_anchor = left_grip
	_right_grip_anchor = right_grip
	_left_shoulder_anchor = left_shoulder
	_right_shoulder_anchor = right_shoulder

	_init_materials()
	var left_parts := _build_hand_and_arm(_left_grip_anchor, -1.0)
	_left_hand_pivot = left_parts["hand_pivot"]
	_left_forearm = left_parts["forearm"]
	_left_brake_fingers = left_parts["brake_fingers"]

	var right_parts := _build_hand_and_arm(_right_grip_anchor, 1.0)
	_right_hand_pivot = right_parts["hand_pivot"]
	_right_forearm = right_parts["forearm"]
	_right_brake_fingers = right_parts["brake_fingers"]


func _init_materials() -> void:
	_skin_mat = StandardMaterial3D.new()
	_skin_mat.albedo_color = Color(0.80, 0.58, 0.44)
	_skin_mat.roughness = 0.68
	_skin_mat.metallic = 0.0

	_sleeve_mat = StandardMaterial3D.new()
	_sleeve_mat.albedo_color = Color(0.14, 0.24, 0.18)
	_sleeve_mat.roughness = 0.85

	_nail_mat = StandardMaterial3D.new()
	_nail_mat.albedo_color = Color(0.88, 0.72, 0.63)
	_nail_mat.roughness = 0.45


func _make_capsule_mesh(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = height
	cap.radial_segments = 10
	cap.rings = 4
	mi.mesh = cap
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_sphere_mesh(radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = radius
	sp.height = radius * 2.0
	sp.radial_segments = 10
	sp.rings = 6
	mi.mesh = sp
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_hand_and_arm(parent_grip: Node3D, side: float) -> Dictionary:
	# side = -1.0 for LEFT hand, +1.0 for RIGHT hand
	var hand_pivot := Node3D.new()
	hand_pivot.name = "LeftHandPivot" if side < 0.0 else "RightHandPivot"
	parent_grip.add_child(hand_pivot)

	# Palm sits snugly on top-back of the 19mm-radius grip cylinder
	var palm := _make_capsule_mesh(0.023, 0.082, _skin_mat)
	palm.position = Vector3(0.0, 0.017, 0.020)
	palm.rotation_degrees = Vector3(72.0, 0.0, side * -6.0)
	palm.scale = Vector3(1.42, 1.0, 0.68)
	hand_pivot.add_child(palm)

	# Wrist joint
	var wrist := _make_sphere_mesh(0.025, _skin_mat)
	wrist.position = Vector3(0.0, 0.024, 0.065)
	wrist.scale = Vector3(1.20, 0.84, 1.12)
	hand_pivot.add_child(wrist)

	# Thumb (inner side toward stem: -side * X) wrapping around under/front of grip
	var thumb_base := Node3D.new()
	thumb_base.position = Vector3(-side * 0.032, 0.010, 0.020)
	thumb_base.rotation_degrees = Vector3(44.0, side * -26.0, side * 36.0)
	hand_pivot.add_child(thumb_base)

	var thumb_prox := _make_capsule_mesh(0.0105, 0.036, _skin_mat)
	thumb_prox.position = Vector3(0.0, -0.012, -0.014)
	thumb_prox.rotation_degrees = Vector3(68.0, 0.0, 0.0)
	thumb_base.add_child(thumb_prox)

	var thumb_dist := _make_capsule_mesh(0.0095, 0.030, _skin_mat)
	thumb_dist.position = Vector3(-side * 0.008, -0.026, -0.030)
	thumb_dist.rotation_degrees = Vector3(124.0, 0.0, side * 18.0)
	thumb_base.add_child(thumb_dist)

	# Four fingers arranged across the grip width (Index = inner, Pinky = outer)
	var brake_fingers: Array[Node3D] = []
	var finger_offsets := [-0.026, -0.009, 0.009, 0.026] # relative from inner to outer
	var finger_lengths := [0.038, 0.042, 0.039, 0.032]
	var finger_radii := [0.0092, 0.0094, 0.0088, 0.0078]

	for i in 4:
		var knuckle := Node3D.new()
		var fx: float = side * finger_offsets[i]
		knuckle.position = Vector3(fx, 0.018, -0.018)
		hand_pivot.add_child(knuckle)

		var knuckle_bump := _make_sphere_mesh(finger_radii[i] * 1.08, _skin_mat)
		knuckle.add_child(knuckle_bump)

		var f_len: float = finger_lengths[i]
		var f_rad: float = finger_radii[i]

		# Proximal phalanx curving forward & down over front of grip
		var prox := _make_capsule_mesh(f_rad, f_len, _skin_mat)
		prox.position = Vector3(0.0, -0.009, -f_len * 0.42)
		prox.rotation_degrees = Vector3(95.0, 0.0, 0.0)
		knuckle.add_child(prox)

		# Distal phalanx wrapping tightly under the grip
		var dist_pivot := Node3D.new()
		dist_pivot.position = Vector3(0.0, -0.018, -f_len * 0.78)
		knuckle.add_child(dist_pivot)

		var dist := _make_capsule_mesh(f_rad * 0.90, f_len * 0.85, _skin_mat)
		dist.position = Vector3(0.0, -f_len * 0.34, 0.012)
		dist.rotation_degrees = Vector3(-38.0, 0.0, 0.0)
		dist_pivot.add_child(dist)

		if i <= 1:
			# Index & middle fingers animate onto brake lever during braking
			brake_fingers.append(knuckle)

	# Forearm extending from wrist toward shoulder anchor
	var forearm := Node3D.new()
	forearm.name = "LeftForearm" if side < 0.0 else "RightForearm"
	forearm.position = Vector3(0.0, 0.032, 0.068)
	hand_pivot.add_child(forearm)

	# Lower bare forearm segment (along -Z of look_at, i.e., +Z when oriented backward)
	var lower_arm := _make_capsule_mesh(0.030, 0.28, _skin_mat)
	lower_arm.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	lower_arm.position = Vector3(0.0, 0.0, -0.14)
	forearm.add_child(lower_arm)

	# Upper jersey sleeve segment continuing toward shoulder
	var upper_arm := _make_capsule_mesh(0.041, 0.36, _sleeve_mat)
	upper_arm.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	upper_arm.position = Vector3(0.0, 0.0, -0.40)
	forearm.add_child(upper_arm)

	return {
		"hand_pivot": hand_pivot,
		"forearm": forearm,
		"brake_fingers": brake_fingers,
	}


func update_hands(delta: float, speed_mps: float, steer_angle: float, is_braking: bool, is_pedaling: bool, surface_type: String) -> void:
	_brake_blend = lerpf(_brake_blend, 1.0 if is_braking else 0.0, clampf(14.0 * delta, 0.0, 1.0))
	_accel_blend = lerpf(_accel_blend, 1.0 if is_pedaling else 0.0, clampf(7.0 * delta, 0.0, 1.0))

	var speed_ratio := clampf(speed_mps / 14.0, 0.0, 1.2)
	var rough := 1.0
	if surface_type == "gravel" or surface_type == "cobble":
		rough = 2.0
	elif surface_type == "grass":
		rough = 2.8

	_vib_phase += delta * (18.0 + speed_mps * 2.2)
	var vib_y := sin(_vib_phase) * 0.0022 * speed_ratio * rough
	var vib_x := cos(_vib_phase * 0.7) * 0.0014 * speed_ratio * rough

	# Subtle wrist pitch/roll during steering, braking, and pedalling
	var brake_pitch := -0.11 * _brake_blend
	var accel_pull := 0.006 * _accel_blend
	var steer_wrist := steer_angle * 0.14

	if _left_hand_pivot:
		_left_hand_pivot.position = Vector3(vib_x, vib_y - 0.004 * _brake_blend, accel_pull - 0.005 * _brake_blend)
		_left_hand_pivot.rotation = Vector3(brake_pitch, steer_wrist, -steer_angle * 0.10)

	if _right_hand_pivot:
		_right_hand_pivot.position = Vector3(-vib_x, vib_y - 0.004 * _brake_blend, accel_pull - 0.005 * _brake_blend)
		_right_hand_pivot.rotation = Vector3(brake_pitch, steer_wrist, -steer_angle * 0.10)

	# Curl index & middle fingers to squeeze brake levers
	var finger_curl := lerpf(0.0, 0.38, _brake_blend)
	for f in _left_brake_fingers:
		f.rotation.x = finger_curl
	for f in _right_brake_fingers:
		f.rotation.x = finger_curl

	# Aim forearms seamlessly from grip wrists toward rider shoulders
	if _left_forearm and _left_shoulder_anchor and _left_shoulder_anchor.is_inside_tree():
		_left_forearm.look_at(_left_shoulder_anchor.global_position, Vector3.UP)
	if _right_forearm and _right_shoulder_anchor and _right_shoulder_anchor.is_inside_tree():
		_right_forearm.look_at(_right_shoulder_anchor.global_position, Vector3.UP)

