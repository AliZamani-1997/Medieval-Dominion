class_name GameSettings
extends RefCounted
## Persisted user interface settings (M07): default game speed, fullscreen and FPS counter.
## Stored with ConfigFile in user://settings.cfg.

const SETTINGS_PATH := "user://settings.cfg"
const SPEED_LABELS: Array[String] = ["1x", "2x", "4x"]
const QUALITY_LABELS: Array[String] = ["Low", "Medium", "High", "Ultra"]
const MAX_SPEED_INDEX := 2
const MAX_QUALITY_INDEX := 3

static var default_speed_index: int = 0
static var fullscreen: bool = false
static var show_fps: bool = false
static var graphics_quality: int = 2
static var _loaded: bool = false


static func ensure_loaded() -> void:
	if _loaded:
		return
	load_settings()


static func load_settings(path: String = SETTINGS_PATH) -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	_loaded = true
	if err != OK:
		default_speed_index = 0
		fullscreen = false
		show_fps = false
		graphics_quality = 2
		return
	default_speed_index = clampi(int(cfg.get_value("ui", "default_speed_index", 0)), 0, MAX_SPEED_INDEX)
	fullscreen = bool(cfg.get_value("ui", "fullscreen", false))
	show_fps = bool(cfg.get_value("ui", "show_fps", false))
	graphics_quality = clampi(int(cfg.get_value("ui", "graphics_quality", 2)), 0, MAX_QUALITY_INDEX)


static func save_settings(path: String = SETTINGS_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("ui", "default_speed_index", default_speed_index)
	cfg.set_value("ui", "fullscreen", fullscreen)
	cfg.set_value("ui", "show_fps", show_fps)
	cfg.set_value("ui", "graphics_quality", graphics_quality)
	return cfg.save(path)


static func apply_display() -> void:
	## Applies fullscreen/windowed mode to the real display server (skipped when headless).
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)
