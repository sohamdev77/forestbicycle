class_name BoosterManager
extends Node3D
## Spawns animated Fast Pedal Booster energy strips along the forest road with trigger cooldowns and speed particles.

const BOOSTER_DISTANCES: Array[float] = [48.0, 108.0, 165.0, 228.0, 292.0, 355.0, 408.0]
const BOOST_DURATION := 5.0

var _shader_mat: ShaderMaterial
var _pylon_mat: StandardMaterial3D


func setup(track: ForestTrack) -> void:
	_build_materials()
	_spawn_boosters(track)


func _build_materials() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add;
uniform float speed = 2.8;
void fragment() {
	float v = fract(UV.y * 4.0 + TIME * speed);
	float chevron = abs(UV.x - 0.5) * 1.4;
	float band = smoothstep(0.45, 0.25, abs(v - chevron));
	float edge = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	float pulse = 0.75 + 0.25 * sin(TIME * 6.0);
	ALBEDO = mix(vec3(0.0, 0.85, 1.0), vec3(0.2, 1.0, 0.55), UV.x) * (1.2 + band * 1.8) * pulse;
	ALPHA = clamp((0.35 + band * 0.65) * edge, 0.0, 0.92);
}
"""
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = sh

	_pylon_mat = StandardMaterial3D.new()
	_pylon_mat.albedo_color = Color(0.1, 0.95, 1.0)
	_pylon_mat.emission_enabled = true
	_pylon_mat.emission = Color(0.1, 0.9, 1.0)
	_pylon_mat.emission_energy_multiplier = 2.2


func _spawn_boosters(track: ForestTrack) -> void:
	var strip_mesh := PlaneMesh.new()
	strip_mesh.size = Vector2(3.6, 8.5)
	strip_mesh.material = _shader_mat

	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.14, 0.28, 8.5)
	rail_mesh.material = _pylon_mat

	var particle_mat := ParticleProcessMaterial.new()
	particle_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	particle_mat.emission_box_extents = Vector3(1.6, 0.1, 3.8)
	particle_mat.direction = Vector3(0.0, 1.0, 0.0)
	particle_mat.spread = 14.0
	particle_mat.initial_velocity_min = 1.6
	particle_mat.initial_velocity_max = 3.2
	particle_mat.gravity = Vector3.ZERO

	var pmesh := SphereMesh.new()
	pmesh.radius = 0.055
	pmesh.height = 0.11
	var psmat := StandardMaterial3D.new()
	psmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	psmat.albedo_color = Color(0.25, 1.0, 0.92)
	pmesh.material = psmat

	for idx in BOOSTER_DISTANCES.size():
		var d: float = BOOSTER_DISTANCES[idx]
		var sample := track.sample_at_distance(d)
		var pos: Vector3 = sample["pos"]
		var tangent: Vector3 = sample["tangent"]
		var snapped := track.snap_to_road_surface(pos, pos.y)

		var zone := Area3D.new()
		zone.name = "BoosterZone_%d" % idx
		zone.position = snapped + Vector3(0.0, 0.10, 0.0)
		var flat_dir := Vector3(tangent.x, 0.0, tangent.z).normalized()
		zone.look_at_from_position(zone.position, zone.position + flat_dir, Vector3.UP)
		# Align strip tilt with road slope
		zone.rotation.x = asin(clampf(tangent.y, -0.5, 0.5))
		zone.collision_layer = 0
		zone.collision_mask = 4
		zone.monitoring = true
		zone.monitorable = false

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4.0, 2.2, 8.5)
		col.shape = box
		col.position = Vector3(0.0, 0.9, 0.0)
		zone.add_child(col)

		var strip := MeshInstance3D.new()
		strip.mesh = strip_mesh
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		zone.add_child(strip)

		for side in [-1.85, 1.85]:
			var rail := MeshInstance3D.new()
			rail.mesh = rail_mesh
			rail.position = Vector3(side, 0.14, 0.0)
			rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			zone.add_child(rail)

		var gp := GPUParticles3D.new()
		gp.amount = 14
		gp.lifetime = 0.85
		gp.process_material = particle_mat
		gp.draw_pass_1 = pmesh
		gp.visibility_range_end = 75.0
		zone.add_child(gp)

		var b_id := idx
		zone.body_entered.connect(func(body: Node) -> void:
			if body.is_in_group("player_bicycle") and body.has_method("activate_pedal_booster"):
				body.activate_pedal_booster(b_id, BOOST_DURATION)
		)
		add_child(zone)

