class_name CheckpointManager
extends Node3D
## Manages sequential forest track checkpoints and the finish line arch.

signal checkpoint_passed(index: int, total: int)
signal finish_line_crossed

const CHECKPOINT_DISTANCES: Array[float] = [88.0, 172.0, 256.0, 338.0, 405.0]
const FINISH_DISTANCE := 442.0

var next_checkpoint_idx: int = 0
var _gate_banners: Array[MeshInstance3D] = []
var _active_mat: StandardMaterial3D
var _passed_mat: StandardMaterial3D
var _upcoming_mat: StandardMaterial3D
var _finish_mat: StandardMaterial3D
var _post_mat: StandardMaterial3D


func setup(track: ForestTrack) -> void:
	_init_materials()
	_build_gates(track)
	reset_checkpoints()


func _init_materials() -> void:
	_post_mat = StandardMaterial3D.new()
	_post_mat.albedo_color = Color(0.24, 0.18, 0.13)
	_post_mat.roughness = 0.85

	_active_mat = StandardMaterial3D.new()
	_active_mat.albedo_color = Color(0.15, 0.92, 1.0)
	_active_mat.emission_enabled = true
	_active_mat.emission = Color(0.15, 0.92, 1.0)
	_active_mat.emission_energy_multiplier = 2.0

	_upcoming_mat = StandardMaterial3D.new()
	_upcoming_mat.albedo_color = Color(1.0, 0.68, 0.18)
	_upcoming_mat.emission_enabled = true
	_upcoming_mat.emission = Color(1.0, 0.60, 0.12)
	_upcoming_mat.emission_energy_multiplier = 0.9

	_passed_mat = StandardMaterial3D.new()
	_passed_mat.albedo_color = Color(0.22, 0.95, 0.42)
	_passed_mat.emission_enabled = true
	_passed_mat.emission = Color(0.18, 0.85, 0.35)
	_passed_mat.emission_energy_multiplier = 1.4

	_finish_mat = StandardMaterial3D.new()
	_finish_mat.albedo_color = Color(1.0, 0.86, 0.18)
	_finish_mat.emission_enabled = true
	_finish_mat.emission = Color(1.0, 0.78, 0.12)
	_finish_mat.emission_energy_multiplier = 2.0


func _build_gates(track: ForestTrack) -> void:
	for idx in CHECKPOINT_DISTANCES.size():
		var d: float = CHECKPOINT_DISTANCES[idx]
		var gate := _create_arch(track, d, "Checkpoint_%d" % idx, false)
		var cp_idx := idx
		gate["area"].body_entered.connect(func(body: Node) -> void:
			_on_checkpoint_entered(cp_idx, body)
		)
		_gate_banners.append(gate["banner"])

	var fin := _create_arch(track, FINISH_DISTANCE, "FinishGate", true)
	fin["area"].body_entered.connect(func(body: Node) -> void:
		if body.is_in_group("player_bicycle"):
			finish_line_crossed.emit()
	)


func _create_arch(track: ForestTrack, dist_m: float, gate_name: String, is_finish: bool) -> Dictionary:
	var sample := track.sample_at_distance(dist_m)
	var pos: Vector3 = sample["pos"]
	var tangent: Vector3 = sample["tangent"]
	var snapped := track.snap_to_road_surface(pos, pos.y)

	var root := Node3D.new()
	root.name = gate_name
	root.position = snapped
	var flat_dir := Vector3(tangent.x, 0.0, tangent.z).normalized()
	root.look_at_from_position(snapped, snapped + flat_dir, Vector3.UP)
	add_child(root)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.12
	post_mesh.bottom_radius = 0.15
	post_mesh.height = 4.2
	post_mesh.material = _post_mat

	for sx in [-3.4, 3.4]:
		var post := MeshInstance3D.new()
		post.mesh = post_mesh
		post.position = Vector3(sx, 2.1, 0.0)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(post)

	var banner := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(7.0, 0.72 if is_finish else 0.45, 0.24)
	banner.mesh = bmesh
	banner.material_override = _finish_mat if is_finish else _upcoming_mat
	banner.position = Vector3(0.0, 4.15, 0.0)
	banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(banner)

	if is_finish:
		for z_off in [0.14, -0.14]:
			var lbl := Label3D.new()
			lbl.text = "FINISH"
			lbl.font_size = 96
			lbl.modulate = Color(0.06, 0.08, 0.06)
			lbl.position = Vector3(0.0, 4.15, z_off)
			if z_off < 0.0:
				lbl.rotation_degrees.y = 180.0
			lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			root.add_child(lbl)

	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 4
	area.monitoring = true
	area.monitorable = false
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.5, 4.5, 3.0)
	col.shape = box
	col.position = Vector3(0.0, 2.0, 0.0)
	area.add_child(col)
	root.add_child(area)

	return {"root": root, "banner": banner, "area": area}


func reset_checkpoints() -> void:
	next_checkpoint_idx = 0
	_refresh_gate_visuals()


func _refresh_gate_visuals() -> void:
	for i in _gate_banners.size():
		if i < next_checkpoint_idx:
			_gate_banners[i].material_override = _passed_mat
		elif i == next_checkpoint_idx:
			_gate_banners[i].material_override = _active_mat
		else:
			_gate_banners[i].material_override = _upcoming_mat


func _on_checkpoint_entered(idx: int, body: Node) -> void:
	if not body.is_in_group("player_bicycle"):
		return
	if idx == next_checkpoint_idx:
		next_checkpoint_idx += 1
		_refresh_gate_visuals()
		AudioManager.play_sfx("checkpoint", -1.0)
		checkpoint_passed.emit(next_checkpoint_idx, _gate_banners.size())
	elif idx > next_checkpoint_idx:
		# Allow catching up if rider grazed outside edge of a prior wide checkpoint
		next_checkpoint_idx = idx + 1
		_refresh_gate_visuals()
		AudioManager.play_sfx("checkpoint", -1.0)
		checkpoint_passed.emit(next_checkpoint_idx, _gate_banners.size())


func all_checkpoints_passed() -> bool:
	return next_checkpoint_idx >= _gate_banners.size()
