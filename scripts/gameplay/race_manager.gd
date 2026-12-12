class_name RaceManager
extends Node
## Orchestrates race countdown, timer, progress tracking, coin/checkpoint validation, and race results.

signal countdown_updated(text: String)
signal race_started
signal race_notice(text: String, is_warning: bool)
signal race_finished(results: Dictionary)

enum State { IDLE, COUNTDOWN, RACING, FINISHED }

var state: State = State.IDLE
var elapsed_time: float = 0.0
var _speed_sum: float = 0.0
var _speed_samples: int = 0
var _last_warning_ms: int = 0
var _countdown_id: int = 0

var track: ForestTrack
var bicycle: BicycleController
var coin_manager: CoinManager
var checkpoint_manager: CheckpointManager


func setup(p_track: ForestTrack, p_bike: BicycleController, p_coins: CoinManager, p_checkpoints: CheckpointManager) -> void:
	track = p_track
	bicycle = p_bike
	coin_manager = p_coins
	checkpoint_manager = p_checkpoints
	if not checkpoint_manager.checkpoint_passed.is_connected(_on_checkpoint_passed):
		checkpoint_manager.checkpoint_passed.connect(_on_checkpoint_passed)
	if not checkpoint_manager.finish_line_crossed.is_connected(_on_finish_line_crossed):
		checkpoint_manager.finish_line_crossed.connect(_on_finish_line_crossed)


func start_new_race() -> void:
	_countdown_id += 1
	var my_id := _countdown_id
	state = State.COUNTDOWN
	elapsed_time = 0.0
	_speed_sum = 0.0
	_speed_samples = 0
	bicycle.set_controls_locked(true)
	bicycle.reset_for_race(track.get_spawn_transform())
	coin_manager.reset_coins()
	checkpoint_manager.reset_checkpoints()
	AudioManager.set_gameplay_audio_active(true)
	_run_countdown(my_id)


func _run_countdown(my_id: int) -> void:
	var steps := ["3", "2", "1"]
	for s in steps:
		if my_id != _countdown_id or state != State.COUNTDOWN:
			countdown_updated.emit("")
			return
		countdown_updated.emit(s)
		AudioManager.play_sfx("countdown_tick", 0.0)
		await get_tree().create_timer(0.95).timeout

	if my_id != _countdown_id or state != State.COUNTDOWN:
		countdown_updated.emit("")
		return
	countdown_updated.emit("GO!")
	AudioManager.play_sfx("countdown_go", 1.0)
	state = State.RACING
	bicycle.set_controls_locked(false)
	race_started.emit()
	await get_tree().create_timer(0.85).timeout
	if my_id == _countdown_id:
		countdown_updated.emit("")


func _process(delta: float) -> void:
	if state != State.RACING:
		return
	elapsed_time += delta
	_speed_sum += bicycle.get_speed_kmh()
	_speed_samples += 1


func _on_checkpoint_passed(idx: int, total: int) -> void:
	race_notice.emit("CHECKPOINT %d / %d" % [idx, total], false)


func _on_finish_line_crossed() -> void:
	if state != State.RACING:
		return

	var need_coins := CoinManager.REQUIRED_COINS - coin_manager.collected_count
	if need_coins > 0:
		var now := Time.get_ticks_msec()
		if now - _last_warning_ms > 2000:
			_last_warning_ms = now
			AudioManager.play_sfx("race_fail", 0.0)
			race_notice.emit("NEED %d MORE COINS TO FINISH!" % need_coins, true)
		return

	if not checkpoint_manager.all_checkpoints_passed():
		var now2 := Time.get_ticks_msec()
		if now2 - _last_warning_ms > 2000:
			_last_warning_ms = now2
			AudioManager.play_sfx("race_fail", 0.0)
			race_notice.emit("PASS ALL CHECKPOINTS FIRST!", true)
		return

	# Race Completed!
	state = State.FINISHED
	bicycle.set_controls_locked(true)
	AudioManager.play_sfx("race_complete", 1.0)

	var avg_speed := _speed_sum / float(maxi(_speed_samples, 1))
	var max_spd := bicycle.max_speed_kmh
	var boosts := bicycle.boosts_activated_count
	var coins := coin_manager.collected_count
	var is_new_best := SaveManager.record_race_result(elapsed_time, coins, max_spd, boosts, bicycle.distance_traveled_m)

	var results := {
		"time_sec": elapsed_time,
		"coins": coins,
		"total_coins": CoinManager.TOTAL_COINS,
		"avg_speed_kmh": avg_speed,
		"max_speed_kmh": max_spd,
		"boosts": boosts,
		"best_time_sec": float(SaveManager.stats["best_time_sec"]),
		"is_new_best": is_new_best,
	}
	race_finished.emit(results)

