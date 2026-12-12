class_name BicycleController
extends CharacterBody3D
## Main player bicycle controller: rigs cycle.glb parts, drives physics, wheels, steering, hands, FPP camera, headlight, and boost FX.

signal boost_activated(duration_sec: float)
signal boost_ended
signal collided_with_obstacle(impact_speed: float)

const STEER_PIVOT_POS := Vector3(0.0, 0.785, -0.370)
const HEAD_TUBE_TILT_DEG := 19.47
const FRONT_AXLE_LOCAL := Vector3(0.0, 0.389, -0.510)
const REAR_AXLE_LOCAL := Vector3(0.0, 0.389, 0.599)
const CRANK_PIVOT_POS := Vector3(0.0, 0.306, 0.140)
const LEFT_GRIP_WORLD_LOCAL := Vector3(-0.252, 1.090, -0.395)
const RIGHT_GRIP_WORLD_LOCAL := Vector3(0.252, 1.090, -0.395)

var physics := BicyclePhysics.new()
var pedal_ctrl := PedalController.new()
var hand_ctrl := HandController.new()

var _visual_root: Node3D
var _frame_pivot: Node3D
var _steering_pivot: Node3D
var _front_wheel_pivot: Node3D
var _rear_wheel_pivot: Node3D
var _crank_pivot: Node3D
var _headlight: SpotLight3D
var _cockpit_fill_light: OmniLight3D
var _boost_particles: GPUParticles3D
var _cam_rig: BicycleCamera

var _ray_front: RayCast3D
var _ray_rear: RayCast3D
var _ray_safety: RayCast3D

var _wheel_spin_angle: float = 0.0
var _terrain_pitch: float = 0.0
var _was_braking: bool = false
var _was_grounded: bool = true
var _controls_locked: bool = true
var _road_clamp_callback: Callable

# Touch / mobile HUD overrides
var touch_steer_left: bool = false
var touch_steer_right: bool = false
var touch_accelerate: bool = false
var touch_brake: bool = false

# Telemetry for race results
var max_speed_kmh: float = 0.0
var distance_traveled_m: float = 0.0
var boosts_activated_count: int = 0


func _ready() -> void:
	add_to_group("player_bicycle")
	_build_collision_and_rays()
	_build_bicycle_visuals()
	_build_camera_and_hands()
	_build_headlight_and_fx()
	SettingsManager.settings_changed.connect(_apply_night_headlight)
	_apply_night_headlight()


func set_controls_locked(locked: bool) -> void:
	_controls_locked = locked


func set_road_clamp_callback(cb: Callable) -> void:
	_road_clamp_callback = cb


func reset_for_race(spawn_transform: Transform3D) -> void:
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	physics.reset()
	_wheel_spin_angle = 0.0
	_terrain_pitch = 0.0
	_was_braking = false
	_was_grounded = true
	max_speed_kmh = 0.0
	distance_traveled_m = 0.0
	boosts_activated_count = 0
	if _boost_particles:
		_boost_particles.emitting = false


func _build_collision_and_rays() -> void:
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.35
	safe_margin = 0.04
	collision_layer = 4
	collision_mask = 3 # Ground/Road (1) + Obstacles/Walls/Trunks (2)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.45
	col.shape = cap
	# Bottom of capsule sits at local Y = 0.0 (0.725 - 1.45/2 = 0.0) so move_and_slide matches ground Y
	col.position = Vector3(0.0, 0.725, 0.0)
	add_child(col)

	_ray_front = RayCast3D.new()
	_ray_front.position = Vector3(0.0, 1.25, -0.51)
	_ray_front.target_position = Vector3(0.0, -2.10, 0.0)
	_ray_front.collision_mask = 1 # Ground/Road only
	_ray_front.enabled = true
	add_child(_ray_front)

	_ray_rear = RayCast3D.new()
	_ray_rear.position = Vector3(0.0, 1.25, 0.60)
	_ray_rear.target_position = Vector3(0.0, -2.10, 0.0)
	_ray_rear.collision_mask = 1 # Ground/Road only
	_ray_rear.enabled = true
	add_child(_ray_rear)

	_ray_safety = RayCast3D.new()
	_ray_safety.position = Vector3(0.0, 2.2, 0.0)
	_ray_safety.target_position = Vector3(0.0, -6.0, 0.0)
	_ray_safety.collision_mask = 1 # Ground/Road only
	_ray_safety.enabled = true
	add_child(_ray_safety)


func _build_bicycle_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_frame_pivot = Node3D.new()
	_frame_pivot.name = "FramePivot"
	_visual_root.add_child(_frame_pivot)

	_steering_pivot = Node3D.new()
	_steering_pivot.name = "SteeringPivot"
	_steering_pivot.position = STEER_PIVOT_POS
	_steering_pivot.rotation.x = deg_to_rad(HEAD_TUBE_TILT_DEG)
	_visual_root.add_child(_steering_pivot)

	# Un-tilted wheel mount inside SteeringPivot so front wheel spins cleanly around horizontal X
	var front_mount := Node3D.new()
	front_mount.name = "FrontWheelMount"
	front_mount.position = Vector3(0.0, -0.4197, 0.0)
	front_mount.rotation.x = deg_to_rad(-HEAD_TUBE_TILT_DEG)
	_steering_pivot.add_child(front_mount)

	_front_wheel_pivot = Node3D.new()
	_front_wheel_pivot.name = "FrontWheelPivot"
	front_mount.add_child(_front_wheel_pivot)

	_rear_wheel_pivot = Node3D.new()
	_rear_wheel_pivot.name = "RearWheelPivot"
	_rear_wheel_pivot.position = REAR_AXLE_LOCAL
	_frame_pivot.add_child(_rear_wheel_pivot)

	_crank_pivot = Node3D.new()
	_crank_pivot.name = "CrankPivot"
	_crank_pivot.position = CRANK_PIVOT_POS
	_frame_pivot.add_child(_crank_pivot)

	pedal_ctrl.setup(_crank_pivot)
	add_child(pedal_ctrl)

	var cycle_scene: PackedScene = load("res://assets/models/cycle.glb")
	if cycle_scene == null:
		push_error("Failed to load res://assets/models/cycle.glb")
		return
	var glb_inst := cycle_scene.instantiate()
	var bike_rot := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)

	var mesh_nodes: Array[MeshInstance3D] = []
	_collect_meshes(glb_inst, mesh_nodes)

	var steer_inv := _steering_pivot.transform.affine_inverse()
	var front_inv := Transform3D(Basis.IDENTITY, -FRONT_AXLE_LOCAL)
	var rear_inv := Transform3D(Basis.IDENTITY, -REAR_AXLE_LOCAL)
	var crank_inv := Transform3D(Basis.IDENTITY, -CRANK_PIVOT_POS)

	for mi in mesh_nodes:
		var rel_xform := _get_relative_transform(mi, glb_inst)
		var bike_xform := bike_rot * rel_xform
		var mname := mi.name.to_lower()

		if mname.contains("004"):
			# Front Wheel
			var fw_mesh := _transform_and_filter_mesh(mi.mesh, front_inv * bike_xform, func(_c: Vector3) -> bool: return true)
			_attach_mesh(_front_wheel_pivot, "FrontWheelMesh", fw_mesh)
		elif mname.contains("006"):
			# Rear Wheel
			var rw_mesh := _transform_and_filter_mesh(mi.mesh, rear_inv * bike_xform, func(_c: Vector3) -> bool: return true)
			_attach_mesh(_rear_wheel_pivot, "RearWheelMesh", rw_mesh)
		elif mname.contains("047") or mname.contains("bike_body"):
			# Split Handlebar + Stem + Fork (steering) vs Frame + Seat
			var frame_and_steer := _split_mesh_in_bike_space(mi.mesh, bike_xform, Transform3D.IDENTITY, steer_inv, func(bpos: Vector3) -> bool:
				# Steering assembly: handlebar/grips/levers/stem (y>0.965 & z<-0.30) OR fork/crown (y<0.81 & z<-0.34)
				return (bpos.y > 0.965 and bpos.z < -0.30) or (bpos.y < 0.81 and bpos.z < -0.34)
			)
			if frame_and_steer["a"]:
				_attach_mesh(_frame_pivot, "FrameMesh", frame_and_steer["a"])
			if frame_and_steer["b"]:
				_attach_mesh(_steering_pivot, "SteeringMesh", frame_and_steer["b"])
		elif mname.contains("001") or mname.contains("bike_chain"):
			# Split Crank/Pedals vs Chain/Cassette
			var chain_and_crank := _split_mesh_in_bike_space(mi.mesh, bike_xform, Transform3D.IDENTITY, crank_inv, func(bpos: Vector3) -> bool:
				return absf(bpos.x) > 0.062 and bpos.z < 0.36
			)
			if chain_and_crank["a"]:
				_attach_mesh(_frame_pivot, "ChainMesh", chain_and_crank["a"])
			if chain_and_crank["b"]:
				_attach_mesh(_crank_pivot, "CrankMesh", chain_and_crank["b"])

	glb_inst.queue_free()


func _attach_mesh(parent_node: Node3D, node_name: String, arr_mesh: ArrayMesh) -> void:
	if arr_mesh == null or arr_mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = arr_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent_node.add_child(mi)


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect_meshes(c, out)


func _get_relative_transform(node: Node3D, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _transform_and_filter_mesh(src_mesh: Mesh, xform: Transform3D, _pred: Callable) -> ArrayMesh:
	var res := _split_mesh_in_bike_space(src_mesh, xform, Transform3D.IDENTITY, Transform3D.IDENTITY, func(_p: Vector3) -> bool: return false)
	return res["a"]


func _split_mesh_in_bike_space(src_mesh: Mesh, to_bike_xf: Transform3D, to_a_xf: Transform3D, to_b_xf: Transform3D, is_b_pred: Callable) -> Dictionary:
	var out_a := ArrayMesh.new()
	var out_b := ArrayMesh.new()

	for surf_idx in src_mesh.get_surface_count():
		var arrays := src_mesh.surface_get_arrays(surf_idx)
		var mat := src_mesh.surface_get_material(surf_idx)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()

		var bike_verts := PackedVector3Array()
		bike_verts.resize(verts.size())
		for i in verts.size():
			bike_verts[i] = to_bike_xf * verts[i]

		var tris_a := PackedInt32Array()
		var tris_b := PackedInt32Array()
		var tri_count := indices.size() / 3 if not indices.is_empty() else verts.size() / 3

		for t in tri_count:
			var i0: int = indices[t * 3] if not indices.is_empty() else t * 3
			var i1: int = indices[t * 3 + 1] if not indices.is_empty() else t * 3 + 1
			var i2: int = indices[t * 3 + 2] if not indices.is_empty() else t * 3 + 2
			var centroid := (bike_verts[i0] + bike_verts[i1] + bike_verts[i2]) / 3.0
			if is_b_pred.call(centroid):
				tris_b.append(i0); tris_b.append(i1); tris_b.append(i2)
			else:
				tris_a.append(i0); tris_a.append(i1); tris_a.append(i2)

		if not tris_a.is_empty():
			_add_compacted_surface(out_a, tris_a, bike_verts, normals, tangents, uvs, to_bike_xf, to_a_xf, mat)
		if not tris_b.is_empty():
			_add_compacted_surface(out_b, tris_b, bike_verts, normals, tangents, uvs, to_bike_xf, to_b_xf, mat)

	return {"a": out_a, "b": out_b}


func _add_compacted_surface(target: ArrayMesh, tri_indices: PackedInt32Array, bike_verts: PackedVector3Array, src_normals: PackedVector3Array, src_tangents: PackedFloat32Array, src_uvs: PackedVector2Array, to_bike_xf: Transform3D, bike_to_target_xf: Transform3D, mat: Material) -> void:
	var full_xf := bike_to_target_xf * to_bike_xf
	var n_xf := full_xf.basis.inverse().transposed()
	var t_basis := full_xf.basis

	var remap := {}
	var new_verts := PackedVector3Array()
	var new_normals := PackedVector3Array()
	var new_tangents := PackedFloat32Array()
	var new_uvs := PackedVector2Array()
	var new_indices := PackedInt32Array()
	new_indices.resize(tri_indices.size())

	var has_norm := src_normals.size() == bike_verts.size()
	var has_tan := src_tangents.size() == bike_verts.size() * 4
	var has_uv := src_uvs.size() == bike_verts.size()

	for k in tri_indices.size():
		var old_idx := tri_indices[k]
		if not remap.has(old_idx):
			var new_idx := new_verts.size()
			remap[old_idx] = new_idx
			new_verts.append(bike_to_target_xf * bike_verts[old_idx])
			if has_norm:
				new_normals.append((n_xf * src_normals[old_idx]).normalized())
			if has_tan:
				var tv := Vector3(src_tangents[old_idx * 4], src_tangents[old_idx * 4 + 1], src_tangents[old_idx * 4 + 2])
				var tv_x := (t_basis * tv).normalized()
				new_tangents.append(tv_x.x); new_tangents.append(tv_x.y); new_tangents.append(tv_x.z)
				new_tangents.append(src_tangents[old_idx * 4 + 3])
			if has_uv:
				new_uvs.append(src_uvs[old_idx])
		new_indices[k] = remap[old_idx]

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = new_verts
	if has_norm:
		arr[Mesh.ARRAY_NORMAL] = new_normals
	if has_tan:
		arr[Mesh.ARRAY_TANGENT] = new_tangents
	if has_uv:
		arr[Mesh.ARRAY_TEX_UV] = new_uvs
	arr[Mesh.ARRAY_INDEX] = new_indices

	target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if mat:
		target.surface_set_material(target.get_surface_count() - 1, mat)


func _build_camera_and_hands() -> void:
	_cam_rig = BicycleCamera.new()
	_cam_rig.name = "CameraRig"
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.near = 0.15
	cam.far = SettingsManager.get_render_distance()
	cam.current = true
	_cam_rig.add_child(cam)
	_cam_rig.camera = cam
	_visual_root.add_child(_cam_rig)

	# Shoulder anchors follow rider torso near camera
	var left_shoulder := Node3D.new()
	left_shoulder.name = "LeftShoulderAnchor"
	left_shoulder.position = Vector3(-0.22, -0.20, 0.06)
	_cam_rig.add_child(left_shoulder)

	var right_shoulder := Node3D.new()
	right_shoulder.name = "RightShoulderAnchor"
	right_shoulder.position = Vector3(0.22, -0.20, 0.06)
	_cam_rig.add_child(right_shoulder)

	# Grip anchors locked inside SteeringPivot
	var steer_inv := _steering_pivot.transform.affine_inverse()
	var left_grip := Node3D.new()
	left_grip.name = "LeftGripAnchor"
	left_grip.transform = Transform3D(steer_inv.basis, steer_inv * LEFT_GRIP_WORLD_LOCAL)
	_steering_pivot.add_child(left_grip)

	var right_grip := Node3D.new()
	right_grip.name = "RightGripAnchor"
	right_grip.transform = Transform3D(steer_inv.basis, steer_inv * RIGHT_GRIP_WORLD_LOCAL)
	_steering_pivot.add_child(right_grip)

	add_child(hand_ctrl)
	hand_ctrl.setup(left_grip, right_grip, left_shoulder, right_shoulder)


func _build_headlight_and_fx() -> void:
	var steer_inv := _steering_pivot.transform.affine_inverse()
	_headlight = SpotLight3D.new()
	_headlight.name = "BicycleHeadlight"
	_headlight.position = steer_inv * Vector3(0.0, 1.03, -0.44)
	_headlight.rotation = steer_inv.basis.get_euler() + Vector3(deg_to_rad(-8.0), 0.0, 0.0)
	_headlight.light_color = Color(1.0, 0.96, 0.86)
	_headlight.light_energy = 5.5
	_headlight.spot_range = 42.0
	_headlight.spot_angle = 36.0
	_headlight.spot_attenuation = 1.15
	_headlight.shadow_enabled = false
	_steering_pivot.add_child(_headlight)

	# Subtle cockpit fill light in Night Mode so hands, grips, and front wheel remain clearly readable
	_cockpit_fill_light = OmniLight3D.new()
	_cockpit_fill_light.name = "NightCockpitFill"
	_cockpit_fill_light.position = Vector3(0.0, 1.38, -0.05)
	_cockpit_fill_light.light_color = Color(0.68, 0.80, 1.0)
	_cockpit_fill_light.light_energy = 0.42
	_cockpit_fill_light.omni_range = 1.6
	_cockpit_fill_light.shadow_enabled = false
	_visual_root.add_child(_cockpit_fill_light)

	# Speed streaks particle system for Fast Pedal Booster
	_boost_particles = GPUParticles3D.new()
	_boost_particles.name = "BoostSpeedParticles"
	_boost_particles.amount = 36
	_boost_particles.lifetime = 0.45
	_boost_particles.emitting = false
	_boost_particles.local_coords = true
	_boost_particles.position = Vector3(0.0, 1.35, -3.5)

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(1.8, 0.9, 0.5)
	pmat.direction = Vector3(0.0, 0.0, 1.0)
	pmat.spread = 4.0
	pmat.initial_velocity_min = 16.0
	pmat.initial_velocity_max = 26.0
	pmat.gravity = Vector3.ZERO
	_boost_particles.process_material = pmat

	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(0.015, 0.015, 0.9)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.35, 0.95, 1.0, 0.75)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak_mesh.material = smat
	_boost_particles.draw_pass_1 = streak_mesh
	_visual_root.add_child(_boost_particles)


func _apply_night_headlight() -> void:
	var night := SettingsManager.is_night_mode()
	if _headlight:
		_headlight.visible = night
	if _cockpit_fill_light:
		_cockpit_fill_light.visible = night


func activate_pedal_booster(booster_id: int, duration_sec: float = 5.0) -> bool:
	var ok := physics.trigger_boost(booster_id, duration_sec)
	if ok:
		boosts_activated_count += 1
		if _boost_particles:
			_boost_particles.emitting = true
		AudioManager.play_boost_activate()
		boost_activated.emit(duration_sec)
	return ok


func _physics_process(delta: float) -> void:
	var steer_in := 0.0
	var accel_in := false
	var brake_in := false

	if not _controls_locked:
		if Input.is_action_pressed("steer_left") or touch_steer_left:
			steer_in += 1.0
		if Input.is_action_pressed("steer_right") or touch_steer_right:
			steer_in -= 1.0
		accel_in = Input.is_action_pressed("accelerate") or touch_accelerate
		brake_in = Input.is_action_pressed("brake") or touch_brake

	if brake_in and not _was_braking and physics.forward_speed > 1.0:
		AudioManager.play_brake_lever()
	_was_braking = brake_in

	# Dual wheel ground raycasts
	var front_hit := _ray_front.is_colliding()
	var rear_hit := _ray_rear.is_colliding()
	var grounded := front_hit or rear_hit or is_on_floor()

	if grounded and not _was_grounded:
		physics.add_suspension_impulse(-0.65)
		AudioManager.play_suspension_impact(0.75)
	_was_grounded = grounded

	var slope_sin := 0.0
	var target_pitch := _terrain_pitch
	var surface := "dirt"

	if front_hit and rear_hit:
		var pf := _ray_front.get_collision_point()
		var pr := _ray_rear.get_collision_point()
		var dy := pr.y - pf.y # positive when front wheel is LOWER than rear wheel (downhill!)
		slope_sin = clampf(dy / BicyclePhysics.WHEELBASE, -0.55, 0.55)
		target_pitch = -asin(slope_sin)
		var col_obj := _ray_front.get_collider()
		if col_obj:
			surface = _classify_surface(col_obj.name)
	elif is_on_floor():
		var fn := get_floor_normal()
		var fwd := -global_transform.basis.z
		slope_sin = clampf(fwd.dot(Vector3(fn.x, 0.0, fn.z)), -0.5, 0.5)
		target_pitch = -asin(slope_sin) * 0.7

	_terrain_pitch = lerpf(_terrain_pitch, target_pitch, clampf(10.0 * delta, 0.0, 1.0))

	var step_res := physics.step(delta, steer_in, accel_in, brake_in, grounded, slope_sin, surface)
	if bool(step_res["boost_just_ended"]):
		if _boost_particles:
			_boost_particles.emitting = false
		AudioManager.play_boost_deactivate()
		boost_ended.emit()

	# Apply yaw steering
	var yaw_rate: float = float(step_res["yaw_rate"])
	rotate_y(yaw_rate * delta)

	# Forward velocity & gravity
	var fwd_dir := -global_transform.basis.z
	fwd_dir.y = 0.0
	fwd_dir = fwd_dir.normalized()

	var vy := velocity.y
	if not grounded:
		vy -= BicyclePhysics.GRAVITY * delta
	else:
		vy = -2.2 # Gentle ground hug so slopes stay planted

	velocity = Vector3(fwd_dir.x * physics.forward_speed, vy, fwd_dir.z * physics.forward_speed)
	var pre_pos := global_position
	var pre_speed := physics.forward_speed
	move_and_slide()

	# Keep inside forest track safety corridor if callback supplied
	if _road_clamp_callback.is_valid():
		var clamped: Dictionary = _road_clamp_callback.call(global_position)
		if bool(clamped.get("clamped", false)):
			global_position = clamped["pos"]
			physics.forward_speed *= 0.85

	# Hard anti-tunneling ground floor safety: only recover if truly below terrain surface
	_ray_safety.force_raycast_update()
	if _ray_safety.is_colliding():
		var g_y := _ray_safety.get_collision_point().y
		if global_position.y < g_y - 0.18:
			global_position.y = g_y + 0.02
			if velocity.y < 0.0:
				velocity.y = 0.0

	# Collision check
	if get_slide_collision_count() > 0:
		for ci in get_slide_collision_count():
			var col := get_slide_collision(ci)
			var n := col.get_normal()
			if absf(n.y) < 0.45 and pre_speed > 2.5:
				var impact := clampf(pre_speed / 12.0, 0.2, 1.0)
				physics.forward_speed *= 0.55
				physics.add_suspension_impulse(-0.5 * impact)
				if _cam_rig:
					_cam_rig.add_collision_shake(impact)
				AudioManager.play_suspension_impact(impact)
				AudioManager.play_frame_rattle()
				collided_with_obstacle.emit(pre_speed)
				break

	var moved := Vector2(global_position.x - pre_pos.x, global_position.z - pre_pos.z).length()
	distance_traveled_m += moved

	var speed_kmh := get_speed_kmh()
	if speed_kmh > max_speed_kmh:
		max_speed_kmh = speed_kmh

	# Visual alignment: lean into turns + terrain slope pitch + brake dive + suspension bounce
	_visual_root.position.y = physics.suspension_offset
	_visual_root.rotation = Vector3(
		_terrain_pitch + physics.pitch_dive,
		0.0,
		physics.steer_angle * lerpf(0.08, 0.35, clampf(physics.forward_speed / 12.0, 0.0, 1.0))
	)

	# Steering assembly & wheels
	_steering_pivot.rotation.y = physics.steer_angle
	_wheel_spin_angle = fmod(_wheel_spin_angle + float(step_res["wheel_omega"]) * delta, TAU)
	_front_wheel_pivot.rotation.x = -_wheel_spin_angle
	_rear_wheel_pivot.rotation.x = -_wheel_spin_angle

	# Pedals, hands, and FPP camera
	var pedal_bob := pedal_ctrl.update_pedals(delta, physics.is_pedaling, physics.is_boosting, physics.forward_speed, physics.pedal_intensity)
	hand_ctrl.update_hands(delta, physics.forward_speed, physics.steer_angle, physics.is_braking, physics.is_pedaling, surface)
	if _cam_rig:
		_cam_rig.update_camera(delta, physics.forward_speed, physics.steer_angle, pedal_bob, physics.is_pedaling, physics.is_braking, physics.is_boosting, physics.pitch_dive, physics.suspension_offset, surface)

	AudioManager.update_dynamic_audio(
		physics.forward_speed,
		physics.is_pedaling,
		physics.is_braking,
		grounded,
		surface,
		physics.is_boosting,
		physics.pedal_intensity
	)


func _classify_surface(collider_name: String) -> String:
	var lower := collider_name.to_lower()
	if lower.contains("cobble"):
		return "cobble"
	if lower.contains("gravel"):
		return "gravel"
	if lower.contains("grass"):
		return "grass"
	return "dirt"


func get_speed_kmh() -> float:
	return absf(physics.forward_speed) * 3.6

