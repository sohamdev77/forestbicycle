class_name ForestTrack
extends Node3D
## Loads forest.glb with mobile-optimized selective collision meshes and provides exact road spline & surface queries.

# Extracted centerline waypoints along forest.glb's Dirt_Road_0 (from start crest down to finish valley)
const ROAD_WAYPOINTS: Array[Vector3] = [
	Vector3(-22.39, 172.76, 72.97),
	Vector3(-10.30, 173.07, 65.51),
	Vector3(1.60, 173.22, 57.37),
	Vector3(14.03, 173.23, 49.49),
	Vector3(24.10, 173.14, 43.67),
	Vector3(33.60, 173.24, 39.57),
	Vector3(41.81, 173.10, 38.84),
	Vector3(54.47, 172.35, 38.82),
	Vector3(68.95, 170.39, 39.82),
	Vector3(82.28, 168.50, 40.55),
	Vector3(89.25, 167.94, 39.70),
	Vector3(92.81, 166.91, 33.02),
	Vector3(93.12, 165.74, 24.95),
	Vector3(90.82, 164.39, 16.68),
	Vector3(87.13, 163.17, 9.89),
	Vector3(80.20, 161.25, 0.13),
	Vector3(71.55, 158.85, -11.35),
	Vector3(67.50, 156.95, -19.67),
	Vector3(63.97, 154.83, -29.02),
	Vector3(59.84, 153.32, -38.29),
	Vector3(53.11, 152.11, -41.16),
	Vector3(45.13, 150.92, -39.90),
	Vector3(37.66, 149.84, -36.80),
	Vector3(31.11, 148.83, -32.39),
	Vector3(25.51, 147.80, -26.10),
	Vector3(16.87, 146.43, -15.18),
	Vector3(11.08, 146.31, -9.77),
	Vector3(3.43, 146.09, -10.05),
	Vector3(-3.45, 145.52, -13.71),
	Vector3(-9.01, 144.64, -19.52),
	Vector3(-13.55, 143.66, -26.64),
	Vector3(-19.39, 142.18, -38.58),
	Vector3(-22.78, 141.20, -47.08),
	Vector3(-27.26, 140.12, -56.51),
	Vector3(-32.31, 139.23, -62.49),
	Vector3(-39.05, 138.22, -67.08),
	Vector3(-46.45, 137.21, -70.52),
	Vector3(-58.26, 135.83, -74.32),
	Vector3(-66.30, 135.06, -75.05),
	Vector3(-74.14, 134.40, -74.39),
	Vector3(-88.28, 133.43, -71.70),
	Vector3(-97.43, 132.98, -68.31),
	Vector3(-106.75, 132.74, -63.19),
	Vector3(-113.69, 132.66, -57.61),
	Vector3(-120.73, 132.79, -49.98),
	Vector3(-126.64, 133.09, -41.30),
]

const ROAD_CORRIDOR_HALF_WIDTH := 6.8

var _cumulative_dist: Array[float] = []
var _total_length: float = 0.0
var _forest_root: Node3D
var _shadow_casters: Array[MeshInstance3D] = []


func _ready() -> void:
	_compute_distances()
	_load_forest_glb()
	SettingsManager.settings_changed.connect(_update_mobile_shadow_LOD)
	_update_mobile_shadow_LOD()


func _compute_distances() -> void:
	_cumulative_dist.clear()
	_total_length = 0.0
	for i in ROAD_WAYPOINTS.size():
		if i > 0:
			_total_length += ROAD_WAYPOINTS[i].distance_to(ROAD_WAYPOINTS[i - 1])
		_cumulative_dist.append(_total_length)


func get_total_length() -> float:
	return _total_length


func _load_forest_glb() -> void:
	var forest_scene: PackedScene = load("res://assets/models/forest.glb")
	if forest_scene == null:
		push_error("Failed to load res://assets/models/forest.glb")
		return
	_forest_root = forest_scene.instantiate()
	_forest_root.name = "ForestGLB"
	add_child(_forest_root)
	_configure_meshes(_forest_root)


func _configure_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var lower := mi.name.to_lower()
		# Selective collision ONLY on ground, road, rocks, cliffs, fences, and logs (never foliage/leaves/grass!)
		var is_road := lower.contains("dirt_road") or lower.contains("cobblestone") or lower.contains("gravel")
		var is_ground := lower.contains("ground_dirt") or lower.contains("terrain_far")
		var is_solid_obstacle := lower.contains("sloped_rock") or lower.contains("tall_cliff") or lower.contains("broken_rocks") or lower.contains("fence") or lower.contains("wood_log")

		if is_road or is_ground or is_solid_obstacle:
			var valid_trimesh := true
			if mi.mesh:
				for si in mi.mesh.get_surface_count():
					var arr := mi.mesh.surface_get_arrays(si)
					var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
					for iv in idxs:
						if iv < 0 or iv >= verts.size():
							valid_trimesh = false
							break
					if not valid_trimesh:
						break
			if valid_trimesh:
				mi.create_trimesh_collision()
			else:
				print("[ForestTrack] Skipped invalid trimesh on: ", mi.name)
			# Rename StaticBody3D child so bicycle surface classifier reads exact surface type
			for c in mi.get_children():
				if c is StaticBody3D:
					if lower.contains("cobble"):
						c.name = "Surface_Cobble"
					elif lower.contains("gravel"):
						c.name = "Surface_Gravel"
					elif lower.contains("terrain_far"):
						c.name = "Surface_Grass"
					else:
						c.name = "Surface_Dirt"

		# Mobile shadow optimization: only trunks, rocks, fences, and terrain cast shadows
		if lower.contains("trunk") or lower.contains("cliff") or lower.contains("rock") or lower.contains("fence") or lower.contains("log") or lower.contains("tree_atlas"):
			_shadow_casters.append(mi)
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for c in node.get_children():
		_configure_meshes(c)


func _update_mobile_shadow_LOD() -> void:
	var sh := SettingsManager.get_shadow_level()
	for mi in _shadow_casters:
		if not is_instance_valid(mi):
			continue
		var lower := mi.name.to_lower()
		if sh == 0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif sh == 1:
			# On Low shadow preset, only tree trunks cast shadows (skip dense leaf atlas shadow cost)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lower.contains("trunk") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func get_spawn_transform() -> Transform3D:
	var p0 := ROAD_WAYPOINTS[0]
	var p1 := ROAD_WAYPOINTS[1]
	var snapped := snap_to_road_surface(p0, p0.y)
	var dir := (p1 - p0)
	dir.y = 0.0
	dir = dir.normalized()
	var basis := Basis.looking_at(dir, Vector3.UP)
	return Transform3D(basis, snapped + Vector3(0.0, 0.08, 0.0))


func sample_at_distance(dist_m: float) -> Dictionary:
	var d := clampf(dist_m, 0.0, _total_length)
	for i in range(1, _cumulative_dist.size()):
		if d <= _cumulative_dist[i] or i == _cumulative_dist.size() - 1:
			var seg_start: float = _cumulative_dist[i - 1]
			var seg_len: float = maxf(_cumulative_dist[i] - seg_start, 0.001)
			var t := clampf((d - seg_start) / seg_len, 0.0, 1.0)
			var pos := ROAD_WAYPOINTS[i - 1].lerp(ROAD_WAYPOINTS[i], t)
			var tangent := (ROAD_WAYPOINTS[i] - ROAD_WAYPOINTS[i - 1]).normalized()
			return {"pos": pos, "tangent": tangent}
	return {"pos": ROAD_WAYPOINTS[0], "tangent": Vector3.FORWARD}


func snap_to_road_surface(pos: Vector3, fallback_y: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	if space == null:
		return Vector3(pos.x, fallback_y, pos.z)
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(pos.x, fallback_y + 8.0, pos.z),
		Vector3(pos.x, fallback_y - 12.0, pos.z),
		1
	)
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		return Vector3(pos.x, (hit["position"] as Vector3).y, pos.z)
	return Vector3(pos.x, fallback_y, pos.z)


func get_progress_along_road(world_pos: Vector3) -> Dictionary:
	var best_dist_sq := INF
	var best_along := 0.0
	var best_closest := ROAD_WAYPOINTS[0]

	for i in range(1, ROAD_WAYPOINTS.size()):
		var a := ROAD_WAYPOINTS[i - 1]
		var b := ROAD_WAYPOINTS[i]
		var ab := b - a
		var ab_xz := Vector2(ab.x, ab.z)
		var len_sq := ab_xz.length_squared()
		if len_sq < 0.0001:
			continue
		var ap_xz := Vector2(world_pos.x - a.x, world_pos.z - a.z)
		var t := clampf(ap_xz.dot(ab_xz) / len_sq, 0.0, 1.0)
		var proj := a.lerp(b, t)
		var d_sq := Vector2(world_pos.x - proj.x, world_pos.z - proj.z).length_squared()
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best_closest = proj
			best_along = _cumulative_dist[i - 1] + a.distance_to(b) * t

	return {
		"distance_m": best_along,
		"remaining_m": maxf(0.0, _total_length - best_along),
		"progress": clampf(best_along / maxf(_total_length, 1.0), 0.0, 1.0),
		"lateral_dist": sqrt(best_dist_sq),
		"closest_center": best_closest,
	}


func clamp_to_road_corridor(world_pos: Vector3) -> Dictionary:
	var info := get_progress_along_road(world_pos)
	var lat: float = float(info["lateral_dist"])
	if lat <= ROAD_CORRIDOR_HALF_WIDTH:
		return {"clamped": false, "pos": world_pos}
	var center: Vector3 = info["closest_center"]
	var off_xz := Vector2(world_pos.x - center.x, world_pos.z - center.z).normalized() * ROAD_CORRIDOR_HALF_WIDTH
	var new_pos := Vector3(center.x + off_xz.x, world_pos.y, center.z + off_xz.y)
	return {"clamped": true, "pos": new_pos}

