class_name CoinManager
extends Node3D
## Manages object-pooled collectible golden coins along the forest track with pickup VFX and audio.

signal coins_changed(collected: int, total: int, required: int)

const REQUIRED_COINS := 15
const TOTAL_COINS := 42

var collected_count: int = 0
var _coins: Array[Area3D] = []
var _coin_meshes: Array[MeshInstance3D] = []
var _coin_base_y: Array[float] = []
var _coin_collected: Array[bool] = []
var _burst_pool: Array[GPUParticles3D] = []
var _burst_idx: int = 0
var _spin_time: float = 0.0
var _shared_coin_mesh: CylinderMesh
var _shared_rim_mesh: TorusMesh


func setup(track: ForestTrack) -> void:
	_build_shared_assets()
	_build_burst_pool()
	_spawn_coins_along_track(track)
	reset_coins()


func _build_shared_assets() -> void:
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(1.0, 0.82, 0.18)
	gold_mat.metallic = 0.92
	gold_mat.roughness = 0.22
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(1.0, 0.72, 0.08)
	gold_mat.emission_energy_multiplier = 0.55

	_shared_coin_mesh = CylinderMesh.new()
	_shared_coin_mesh.top_radius = 0.42
	_shared_coin_mesh.bottom_radius = 0.42
	_shared_coin_mesh.height = 0.09
	_shared_coin_mesh.radial_segments = 16
	_shared_coin_mesh.material = gold_mat

	_shared_rim_mesh = TorusMesh.new()
	_shared_rim_mesh.inner_radius = 0.34
	_shared_rim_mesh.outer_radius = 0.44
	_shared_rim_mesh.rings = 14
	_shared_rim_mesh.ring_segments = 6
	_shared_rim_mesh.material = gold_mat


func _build_burst_pool() -> void:
	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 160.0
	pmat.initial_velocity_min = 2.5
	pmat.initial_velocity_max = 5.5
	pmat.gravity = Vector3(0.0, -7.0, 0.0)
	pmat.scale_min = 0.6
	pmat.scale_max = 1.2

	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.07
	spark_mesh.height = 0.14
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.88, 0.25)
	spark_mesh.material = smat

	for i in 4:
		var gp := GPUParticles3D.new()
		gp.name = "CoinBurst_%d" % i
		gp.amount = 14
		gp.lifetime = 0.45
		gp.one_shot = true
		gp.explosiveness = 0.95
		gp.emitting = false
		gp.process_material = pmat
		gp.draw_pass_1 = spark_mesh
		add_child(gp)
		_burst_pool.append(gp)


func _spawn_coins_along_track(track: ForestTrack) -> void:
	var total_len := track.get_total_length()
	var start_d := 22.0
	var end_d := total_len - 20.0
	var step := (end_d - start_d) / float(TOTAL_COINS - 1)

	for i in TOTAL_COINS:
		var d := start_d + step * float(i)
		var sample := track.sample_at_distance(d)
		var pos: Vector3 = sample["pos"]
		var tangent: Vector3 = sample["tangent"]
		var right := tangent.cross(Vector3.UP).normalized()

		# Sinusoidal racing-line offset across the dirt road (-2.2m to +2.2m)
		var lat := sin(float(i) * 0.65) * 2.1
		var world_xz := pos + right * lat
		var snapped := track.snap_to_road_surface(world_xz, pos.y)
		var base_y := snapped.y + 1.05

		var area := Area3D.new()
		area.name = "Coin_%02d" % i
		area.position = Vector3(snapped.x, base_y, snapped.z)
		area.collision_layer = 0
		area.collision_mask = 1
		area.monitoring = true
		area.monitorable = false

		var col := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 1.45
		col.shape = sp
		area.add_child(col)

		var visual := MeshInstance3D.new()
		visual.mesh = _shared_coin_mesh
		visual.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		area.add_child(visual)

		var rim := MeshInstance3D.new()
		rim.mesh = _shared_rim_mesh
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(rim)

		var idx := i
		area.body_entered.connect(func(body: Node) -> void:
			_on_coin_body_entered(idx, body)
		)

		add_child(area)
		_coins.append(area)
		_coin_meshes.append(visual)
		_coin_base_y.append(base_y)
		_coin_collected.append(false)


func reset_coins() -> void:
	collected_count = 0
	for i in _coins.size():
		_coin_collected[i] = false
		_coins[i].visible = true
		_coins[i].set_deferred("monitoring", true)
	coins_changed.emit(collected_count, _coins.size(), REQUIRED_COINS)


func _on_coin_body_entered(idx: int, body: Node) -> void:
	if _coin_collected[idx]:
		return
	if not body.is_in_group("player_bicycle"):
		return

	_coin_collected[idx] = true
	collected_count += 1
	_coins[idx].visible = false
	_coins[idx].set_deferred("monitoring", false)

	# Pooled sparkle burst
	var burst := _burst_pool[_burst_idx]
	_burst_idx = (_burst_idx + 1) % _burst_pool.size()
	burst.global_position = _coins[idx].global_position
	burst.restart()
	burst.emitting = true

	AudioManager.play_coin_pickup()
	coins_changed.emit(collected_count, _coins.size(), REQUIRED_COINS)


func _process(delta: float) -> void:
	_spin_time += delta
	var rot_y := fmod(_spin_time * 2.6, TAU)
	for i in _coins.size():
		if _coin_collected[i]:
			continue
		var phase := _spin_time * 3.0 + float(i) * 0.45
		_coins[i].position.y = _coin_base_y[i] + sin(phase) * 0.14
		_coin_meshes[i].rotation.y = rot_y

