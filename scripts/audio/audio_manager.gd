extends Node
## Centralized audio manager handling bicycle mechanical audio, forest ambience, race SFX, and music.

var _music_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _birds_player: AudioStreamPlayer
var _insects_player: AudioStreamPlayer
var _leaves_player: AudioStreamPlayer

var _chain_player: AudioStreamPlayer
var _freewheel_player: AudioStreamPlayer
var _tyre_dirt_player: AudioStreamPlayer
var _tyre_gravel_player: AudioStreamPlayer
var _brake_friction_player: AudioStreamPlayer
var _boost_sustain_player: AudioStreamPlayer

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _last_coin_ms: int = 0
var _last_pedal_ms: int = 0
var _last_impact_ms: int = 0
var _last_rattle_ms: int = 0
var _gameplay_audio_active: bool = false

var _streams: Dictionary = {}


func _ready() -> void:
	_preload_streams()
	_setup_players()
	apply_volumes()
	start_music()


func _preload_streams() -> void:
	var paths := {
		"chain_loop": "res://assets/audio/bicycle/chain_loop.ogg",
		"pedal_stroke": "res://assets/audio/bicycle/pedal_stroke.ogg",
		"freewheel_click": "res://assets/audio/bicycle/freewheel_click.ogg",
		"tyre_dirt": "res://assets/audio/bicycle/tyre_dirt.ogg",
		"tyre_gravel": "res://assets/audio/bicycle/tyre_gravel.ogg",
		"brake_lever": "res://assets/audio/bicycle/brake_lever.ogg",
		"brake_friction": "res://assets/audio/bicycle/brake_friction.ogg",
		"frame_rattle": "res://assets/audio/bicycle/frame_rattle.ogg",
		"suspension_impact": "res://assets/audio/bicycle/suspension_impact.ogg",
		"wind_loop": "res://assets/audio/environment/wind_loop.ogg",
		"birds_ambience": "res://assets/audio/environment/birds_ambience.ogg",
		"insects_ambience": "res://assets/audio/environment/insects_ambience.ogg",
		"leaves_rustle": "res://assets/audio/environment/leaves_rustle.ogg",
		"coin_pickup": "res://assets/audio/coins/coin_pickup.ogg",
		"boost_activate": "res://assets/audio/boosters/boost_activate.ogg",
		"boost_sustain": "res://assets/audio/boosters/boost_sustain.ogg",
		"boost_deactivate": "res://assets/audio/boosters/boost_deactivate.ogg",
		"countdown_tick": "res://assets/audio/race/countdown_tick.ogg",
		"countdown_go": "res://assets/audio/race/countdown_go.ogg",
		"checkpoint": "res://assets/audio/race/checkpoint.ogg",
		"race_complete": "res://assets/audio/race/race_complete.ogg",
		"race_fail": "res://assets/audio/race/race_fail.ogg",
		"music_forest": "res://assets/audio/music/forest_adventure.ogg",
	}
	for k in paths.keys():
		if ResourceLoader.exists(paths[k]):
			var s := load(paths[k])
			if s is AudioStreamOggVorbis:
				if k.ends_with("_loop") or k.ends_with("_ambience") or k.begins_with("tyre_") or k in ["freewheel_click", "brake_friction", "boost_sustain", "leaves_rustle", "music_forest"]:
					s.loop = true
			_streams[k] = s


func _make_loop_player(stream_key: String, bus_name: StringName, initial_db: float = -80.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	p.volume_db = initial_db
	if _streams.has(stream_key):
		p.stream = _streams[stream_key]
	add_child(p)
	return p


func _setup_players() -> void:
	_music_player = _make_loop_player("music_forest", &"Music", -4.0)
	_wind_player = _make_loop_player("wind_loop", &"Environment", -40.0)
	_birds_player = _make_loop_player("birds_ambience", &"Environment", -10.0)
	_insects_player = _make_loop_player("insects_ambience", &"Environment", -18.0)
	_leaves_player = _make_loop_player("leaves_rustle", &"Environment", -16.0)

	_chain_player = _make_loop_player("chain_loop", &"Bicycle", -60.0)
	_freewheel_player = _make_loop_player("freewheel_click", &"Bicycle", -60.0)
	_tyre_dirt_player = _make_loop_player("tyre_dirt", &"Bicycle", -60.0)
	_tyre_gravel_player = _make_loop_player("tyre_gravel", &"Bicycle", -60.0)
	_brake_friction_player = _make_loop_player("brake_friction", &"Bicycle", -60.0)
	_boost_sustain_player = _make_loop_player("boost_sustain", &"SFX", -60.0)

	for i in 12:
		var sp := AudioStreamPlayer.new()
		sp.bus = &"SFX"
		add_child(sp)
		_sfx_pool.append(sp)


func apply_volumes() -> void:
	var a := SaveManager.audio_settings
	var muted := bool(a.get("muted", false))
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), muted)
	_set_bus_linear(&"Music", float(a.get("music_volume", 0.65)))
	_set_bus_linear(&"SFX", float(a.get("sfx_volume", 0.90)))
	_set_bus_linear(&"Environment", float(a.get("environment_volume", 0.85)))
	_set_bus_linear(&"Bicycle", float(a.get("bicycle_volume", 0.90)))


func _set_bus_linear(bus_name: StringName, val: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped := clampf(val, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(clamped, 0.001)))


func start_music() -> void:
	if _music_player and _music_player.stream and not _music_player.playing:
		_music_player.play()


func set_gameplay_audio_active(active: bool) -> void:
	_gameplay_audio_active = active
	var loop_players := [
		_wind_player, _birds_player, _insects_player, _leaves_player,
		_chain_player, _freewheel_player, _tyre_dirt_player, _tyre_gravel_player,
		_brake_friction_player, _boost_sustain_player
	]
	for p in loop_players:
		if not p or not p.stream:
			continue
		if active and not p.playing:
			p.volume_db = -60.0
			p.play()
		elif not active and p.playing:
			p.stop()


func update_dynamic_audio(speed_mps: float, is_pedaling: bool, is_braking: bool, is_grounded: bool, surface_type: String, is_boosting: bool, pedal_intensity: float) -> void:
	if not _gameplay_audio_active:
		return
	var speed_ratio := clampf(speed_mps / 14.0, 0.0, 1.3)
	var is_night := SettingsManager.is_night_mode()

	# Environmental ambience
	_wind_player.volume_db = lerpf(-28.0, -3.0, clampf(speed_ratio, 0.0, 1.0))
	_wind_player.pitch_scale = lerpf(0.85, 1.35, clampf(speed_ratio, 0.0, 1.0))
	_leaves_player.volume_db = lerpf(-22.0, -10.0, clampf(speed_ratio * 0.7, 0.0, 1.0))
	_birds_player.volume_db = -26.0 if is_night else -11.0
	_insects_player.volume_db = -10.0 if is_night else -22.0

	# Chain & freewheel
	if is_pedaling and speed_mps > 0.4:
		_chain_player.volume_db = lerpf(-18.0, -5.0, clampf(pedal_intensity, 0.2, 1.0))
		_chain_player.pitch_scale = lerpf(0.8, 1.45, clampf(pedal_intensity, 0.0, 1.0))
		_freewheel_player.volume_db = -60.0
		var now := Time.get_ticks_msec()
		if now - _last_pedal_ms > int(lerpf(420.0, 210.0, clampf(pedal_intensity, 0.0, 1.0))):
			_last_pedal_ms = now
			play_bicycle_one_shot("pedal_stroke", -12.0, randf_range(0.92, 1.08))
	elif speed_mps > 1.2:
		# Coasting -> freewheel clicks!
		_chain_player.volume_db = -60.0
		_freewheel_player.volume_db = lerpf(-20.0, -7.0, clampf(speed_ratio, 0.0, 1.0))
		_freewheel_player.pitch_scale = lerpf(0.75, 1.35, clampf(speed_ratio, 0.0, 1.0))
	else:
		_chain_player.volume_db = -60.0
		_freewheel_player.volume_db = -60.0

	# Tyre rolling by surface
	if is_grounded and speed_mps > 0.5:
		var roll_db := lerpf(-26.0, -4.0, clampf(speed_ratio, 0.0, 1.0))
		var roll_pitch := lerpf(0.75, 1.35, clampf(speed_ratio, 0.0, 1.0))
		if surface_type == "gravel" or surface_type == "cobble":
			_tyre_dirt_player.volume_db = roll_db - 10.0
			_tyre_gravel_player.volume_db = roll_db
			_tyre_gravel_player.pitch_scale = roll_pitch
		elif surface_type == "grass":
			_tyre_dirt_player.volume_db = roll_db - 4.0
			_tyre_gravel_player.volume_db = roll_db - 8.0
		else:
			_tyre_dirt_player.volume_db = roll_db
			_tyre_dirt_player.pitch_scale = roll_pitch
			_tyre_gravel_player.volume_db = -60.0
	else:
		_tyre_dirt_player.volume_db = -60.0
		_tyre_gravel_player.volume_db = -60.0

	# Brake friction only while actively braking and moving
	if is_braking and is_grounded and speed_mps > 0.8:
		_brake_friction_player.volume_db = lerpf(-22.0, -4.0, clampf(speed_ratio, 0.0, 1.0))
		_brake_friction_player.pitch_scale = lerpf(0.85, 1.15, clampf(speed_ratio, 0.0, 1.0))
	else:
		_brake_friction_player.volume_db = -60.0

	# Booster sustain loop
	_boost_sustain_player.volume_db = -7.0 if is_boosting else -60.0


func play_sfx(key: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	_play_pooled(key, &"SFX", volume_db, pitch)


func play_bicycle_one_shot(key: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	_play_pooled(key, &"Bicycle", volume_db, pitch)


func play_coin_pickup() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_coin_ms < 75:
		return
	_last_coin_ms = now
	play_sfx("coin_pickup", -1.0, randf_range(0.97, 1.05))


func play_brake_lever() -> void:
	play_bicycle_one_shot("brake_lever", -5.0, randf_range(0.96, 1.04))


func play_suspension_impact(strength: float = 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_impact_ms < 180:
		return
	_last_impact_ms = now
	play_bicycle_one_shot("suspension_impact", lerpf(-12.0, -1.0, clampf(strength, 0.0, 1.0)), randf_range(0.92, 1.08))


func play_frame_rattle() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_rattle_ms < 260:
		return
	_last_rattle_ms = now
	play_bicycle_one_shot("frame_rattle", -8.0, randf_range(0.95, 1.05))


func play_boost_activate() -> void:
	play_sfx("boost_activate", 0.0, 1.0)


func play_boost_deactivate() -> void:
	play_sfx("boost_deactivate", -3.0, 1.0)


func _play_pooled(key: String, bus_name: StringName, volume_db: float, pitch: float) -> void:
	if not _streams.has(key):
		return
	var p := _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	p.stop()
	p.bus = bus_name
	p.stream = _streams[key]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()

