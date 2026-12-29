class_name TimeController
extends Node
## Global simulation clock (M00 foundation).
## One season = 180 s at 1x and counts as one representative day.
## People and animals age one year per season (Design Decisions §1).

signal season_changed(season_index: int, year: int)
signal time_scale_changed(scale: float)
signal pause_changed(paused: bool)

const SEASON_LENGTH_SECONDS := 180.0
const SEASONS: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const SPEED_STEPS: Array[float] = [1.0, 2.0, 4.0]

var season_elapsed: float = 0.0
var season_index: int = 0
var paused: bool = false
var time_scale: float = 1.0
var _speed_index: int = 0


func _process(delta: float) -> void:
	if paused:
		return
	season_elapsed += delta * time_scale
	while season_elapsed >= SEASON_LENGTH_SECONDS:
		season_elapsed -= SEASON_LENGTH_SECONDS
		season_index += 1
		season_changed.emit(season_index, year())


func year() -> int:
	return 1 + floori(season_index / float(SEASONS.size()))


func season_name() -> String:
	return SEASONS[season_index % SEASONS.size()]


func season_progress() -> float:
	return clampf(season_elapsed / SEASON_LENGTH_SECONDS, 0.0, 1.0)


func set_paused(value: bool) -> void:
	if paused == value:
		return
	paused = value
	pause_changed.emit(paused)


func toggle_pause() -> void:
	set_paused(not paused)


func skip_season() -> void:
	## End the current season immediately (playtesting / "End season" button).
	season_elapsed = 0.0
	season_index += 1
	season_changed.emit(season_index, year())


func cycle_speed() -> void:
	set_speed_index((_speed_index + 1) % SPEED_STEPS.size())


func set_speed_index(index: int) -> void:
	## Sets the time scale step (0 = 1x, 1 = 2x, 2 = 4x).
	_speed_index = clampi(index, 0, SPEED_STEPS.size() - 1)
	time_scale = SPEED_STEPS[_speed_index]
	time_scale_changed.emit(time_scale)


func speed_index() -> int:
	return _speed_index
