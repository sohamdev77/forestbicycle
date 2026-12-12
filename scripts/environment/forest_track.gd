class_name ForestTrack
extends Node3D
## Loads forest.glb with mobile-optimized selective collision meshes and provides exact road spline & surface queries.

# Extracted centerline waypoints along forest.glb's Dirt_Road_0 (from start crest down to finish valley)
const ROAD_WAYPOINTS: Array[Vector3] = [
	Vector3(-22.84, 172.76, 72.24),
	Vector3(-12.21, 173.05, 62.58),
	Vector3(1.44, 173.22, 57.13),
	Vector3(12.21, 173.22, 46.50),
	Vector3(23.05, 173.14, 41.60),
	Vector3(34.03, 173.25, 41.15),
	Vector3(41.88, 173.15, 40.65),
	Vector3(54.41, 172.37, 40.40),
	Vector3(68.84, 170.48, 41.66),
	Vector3(82.27, 168.39, 39.60),
	Vector3(87.21, 167.52, 36.85),
	Vector3(89.99, 166.75, 32.28),
	Vector3(90.75, 165.66, 25.24),
	Vector3(89.02, 164.36, 17.40),
	Vector3(85.77, 163.23, 10.76),
	Vector3(78.92, 161.31, 1.07),
	Vector3(71.43, 158.82, -11.27),
	Vector3(68.69, 156.98, -20.18),
	Vector3(65.13, 154.97, -29.50),
	Vector3(58.02, 153.06, -36.67),
	Vector3(52.85, 152.07, -38.76),
	Vector3(45.68, 150.91, -37.96),
	Vector3(38.45, 149.79, -35.33),
	Vector3(32.36, 148.77, -30.97),
	Vector3(27.01, 147.89, -24.86),
	Vector3(17.51, 146.50, -14.61),
	Vector3(10.12, 146.07, -12.30),
	Vector3(4.09, 145.83, -12.49),
	Vector3(-2.02, 145.33, -15.59),
	Vector3(-7.25, 144.55, -20.89),
	Vector3(-11.81, 143.64, -27.59),
	Vector3(-17.80, 142.24, -39.30),
	Vector3(-21.90, 141.26, -47.47),
	Vector3(-28.32, 140.02, -55.85),
	Vector3(-33.71, 139.08, -60.93),
	Vector3(-40.19, 138.05, -65.07),
	Vector3(-47.28, 137.04, -68.32),
	Vector3(-58.95, 135.61, -71.31),
	Vector3(-66.31, 134.94, -71.97),
	Vector3(-73.72, 134.32, -71.63),
	Vector3(-87.56, 133.26, -68.93),
	Vector3(-96.25, 132.83, -65.75),
	Vector3(-105.26, 132.59, -60.93),
	Vector3(-111.94, 132.53, -55.76),
	Vector3(-118.88, 132.69, -48.51),
	Vector3(-124.89, 133.03, -40.11),
]

const ROAD_CORRIDOR_HALF_WIDTH := 2.85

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
		# Selective collision on ground, road, rocks, cliffs, fences, logs, mud piles, and tree trunks (exclude dense foliage/grass)
		var is_road := lower.contains("dirt_road") or lower.contains("cobblestone") or lower.contains("gravel")
		var is_ground := lower.contains("ground_dirt") or lower.contains("terrain_far")
		var is_solid_obstacle := lower.contains("sloped_rock") or lower.contains("tall_cliff") or lower.contains("broken_rocks") or lower.contains("fence") or lower.contains("wood_log") or lower.contains("mud_pile") or lower.contains("trunk")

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
			# Enable backface collision, set physics layer (1=ground/road, 2=solid obstacles), and classify surface
			for c in mi.get_children():
				if c is StaticBody3D:
					var sb := c as StaticBody3D
					if is_road or is_ground:
						sb.collision_layer = 1
					else:
						sb.collision_layer = 2
					for sc in sb.get_children():
						if sc is CollisionShape3D and sc.shape is ConcavePolygonShape3D:
							(sc.shape as ConcavePolygonShape3D).backface_collision = true
					if lower.contains("cobble"):
						sb.name = "Surface_Cobble"
					elif lower.contains("gravel"):
						sb.name = "Surface_Gravel"
					elif lower.contains("terrain_far"):
						sb.name = "Surface_Grass"
					else:
						sb.name = "Surface_Dirt"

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
	var candidate := Vector3(center.x + off_xz.x, world_pos.y, center.z + off_xz.y)
	var snapped := snap_to_road_surface(candidate, center.y)
	var safe_y := maxf(world_pos.y, snapped.y + 0.04)
	if absf(safe_y - snapped.y) > 1.5:
		safe_y = snapped.y + 0.04
	return {"clamped": true, "pos": Vector3(candidate.x, safe_y, candidate.z)}

