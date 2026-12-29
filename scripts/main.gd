extends Node3D
## M00 foundation scene for Medieval Dominion.
## Uses StageBuilder for the shared environment, places a sample village from the
## Blender-exported GLBs, plants crops with MultiMesh, and provides time controls
## and the save/load skeleton.

## building model name, ground position (x, z), yaw in degrees
const PLACEMENTS: Array[Dictionary] = [
	{"model": "BLD_House_L1", "pos": Vector2(-12, 6), "yaw": 0.0},
	{"model": "BLD_House_L2", "pos": Vector2(0, 12), "yaw": 180.0},
	{"model": "BLD_House_L3", "pos": Vector2(12, 6), "yaw": 90.0},
	{"model": "BLD_House_L2", "pos": Vector2(14, -8), "yaw": -90.0},
	{"model": "BLD_House_L1", "pos": Vector2(-14, -8), "yaw": 90.0},
	{"model": "BLD_House_L1", "pos": Vector2(-26, 2), "yaw": 180.0},
	{"model": "BLD_Sawmill_L1", "pos": Vector2(28, -14), "yaw": 0.0},
	{"model": "BLD_Stonecutter_L1", "pos": Vector2(-28, -14), "yaw": 0.0},
]

## crop, growth stage (0..4), plot centre (x, z), grid and spacing
const PLOTS: Array[Dictionary] = [
	{"crop": "Wheat", "stage": 3, "pos": Vector2(-24, 22), "cols": 12, "rows": 6, "spacing": Vector2(0.25, 0.40)},
	{"crop": "Carrot", "stage": 3, "pos": Vector2(-10, 26), "cols": 8, "rows": 4, "spacing": Vector2(0.375, 0.60)},
	{"crop": "Cabbage", "stage": 3, "pos": Vector2(6, 24), "cols": 5, "rows": 3, "spacing": Vector2(0.60, 0.80)},
	{"crop": "Wheat", "stage": 1, "pos": Vector2(22, 20), "cols": 12, "rows": 6, "spacing": Vector2(0.25, 0.40)},
	{"crop": "Carrot", "stage": 2, "pos": Vector2(-38, 10), "cols": 8, "rows": 4, "spacing": Vector2(0.375, 0.60)},
	{"crop": "Cabbage", "stage": 0, "pos": Vector2(34, 6), "cols": 5, "rows": 3, "spacing": Vector2(0.60, 0.80)},
	{"crop": "Wheat", "stage": 4, "pos": Vector2(6, 40), "cols": 12, "rows": 6, "spacing": Vector2(0.25, 0.40)},
]

@onready var camera: IsometricCamera = $IsometricCamera
@onready var time_controller: TimeController = $TimeController
@onready var society: PopulationManager = $Society

var military: MilitaryManager
var _hud: Label
var _panel: SocietyPanel
var _military_panel: MilitaryPanel
var _spawned: int = 0
var _plot_count: int = 0
var _message: String = ""


func _ready() -> void:
	StageBuilder.setup_environment(self)
	StageBuilder.setup_ground(self)
	_spawn_village()
	_spawn_plots()
	society.setup(1, true)
	military = MilitaryManager.new()
	military.name = "Military"
	add_child(military)
	military.setup(society, 1, true)
	time_controller.season_changed.connect(_on_season_changed)
	_setup_hud()


func _spawn_village() -> void:
	for entry in PLACEMENTS:
		if StageBuilder.spawn_model(self, str(entry["model"]), entry["pos"], float(entry["yaw"])):
			_spawned += 1


func _spawn_plots() -> void:
	for entry in PLOTS:
		_spawn_plot(entry)


func _spawn_plot(entry: Dictionary) -> void:
	var mesh := StageBuilder.load_mesh(
		"%sVEG_Crop_%s_S%d.glb" % [StageBuilder.MODEL_DIR, entry["crop"], entry["stage"]])
	if mesh == null:
		return
	var cols := int(entry["cols"])
	var rows := int(entry["rows"])
	var spacing: Vector2 = entry["spacing"]
	var center: Vector2 = entry["pos"]

	# Soil plate under the crop grid.
	var soil := BoxMesh.new()
	soil.size = Vector3(cols * spacing.x + 0.3, 0.08, rows * spacing.y + 0.3)
	var soil_material := StandardMaterial3D.new()
	soil_material.albedo_color = Color(0.24, 0.17, 0.10)
	soil_material.roughness = 1.0
	soil.material = soil_material
	var plate := MeshInstance3D.new()
	plate.name = "Soil_%s_S%d" % [entry["crop"], entry["stage"]]
	plate.mesh = soil
	plate.position = Vector3(center.x, 0.02, center.y)
	add_child(plate)

	# Crops: one MultiMesh per plot built from the single-plant GLB.
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = cols * rows
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(entry["crop"]) + int(entry["stage"]) * 977 + cols * 31 + rows
	var index := 0
	for j in rows:
		for i in cols:
			var x := center.x + (i - (cols - 1) * 0.5) * spacing.x
			var z := center.y + (j - (rows - 1) * 0.5) * spacing.y
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			multimesh.set_instance_transform(index, Transform3D(basis, Vector3(x, 0.0, z)))
			index += 1
	var inst := MultiMeshInstance3D.new()
	inst.name = "Plot_%s_S%d" % [entry["crop"], entry["stage"]]
	inst.multimesh = multimesh
	add_child(inst)
	_plot_count += 1


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(12.0, 10.0)
	layer.add_child(_hud)
	_panel = SocietyPanel.new()
	layer.add_child(_panel)
	_panel.setup(society)
	_military_panel = MilitaryPanel.new()
	layer.add_child(_military_panel)
	_military_panel.setup(military, society)
	_military_panel.visible = false
	_update_hud()


func _on_season_changed(season_index: int, _year: int) -> void:
	## The season that just ended is the one before the new season index.
	var ended_index := season_index - 1
	var ended_season: String = TimeController.SEASONS[ended_index % TimeController.SEASONS.size()]
	var ended_year := 1 + floori(ended_index / float(TimeController.SEASONS.size()))
	var summary := society.process_season(ended_season, ended_year)
	_message = "Ended %d %s - treasury %s c | pop %d | births %d deaths %d | bought %d repairs %d | soldiers %d wages %s" % [
		ended_year, ended_season,
		SocietyPanel._format_coins(int(summary["treasury"])),
		int(summary.get("population", society.population())),
		int(summary.get("births", 0)), int(summary.get("deaths", 0)),
		int(summary.get("bought", 0)), int(summary.get("repairs", 0)),
		int(summary.get("soldiers_active", military.active_count())),
		SocietyPanel._format_coins(int(summary.get("soldier_wages", 0)))]


func _process(delta: float) -> void:
	society.set_schedule_time(time_controller.season_elapsed)
	# Simulation-time progress for training, production and repair; paused time passes 0.
	military.advance(0.0 if time_controller.paused else delta * time_controller.time_scale)
	_update_hud()


func _update_hud() -> void:
	if _hud == null:
		return
	var paused_text := "PAUSED" if time_controller.paused else "%.0fx" % time_controller.time_scale
	var lines := PackedStringArray([
		"Medieval Dominion - M04 military (%d models, %d crop plots)" % [_spawned, _plot_count],
		"WASD/arrows pan | wheel zoom | middle-drag pan",
		"Space pause | T speed | N end season | M military | F5 save | F9 load | Home reset view",
		"Year %d  %s  %d%%  %s" % [
			time_controller.year(),
			time_controller.season_name(),
			int(time_controller.season_progress() * 100.0),
			paused_text,
		],
		"Treasury %s coins | Population %d / %d | Soldiers %d (prof %d, militia %d)" % [
			SocietyPanel._format_coins(society.treasury.balance("treasury")),
			society.population(),
			PopulationManager.POPULATION_GOAL,
			military.active_count(),
			military.professional_count(),
			military.militia_count(),
		],
	])
	if _message != "":
		lines.append(_message)
	_hud.text = "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_SPACE:
			time_controller.toggle_pause()
		KEY_T:
			time_controller.cycle_speed()
		KEY_N:
			time_controller.skip_season()
		KEY_M:
			_military_panel.visible = not _military_panel.visible
		KEY_F5:
			_save()
		KEY_F9:
			_load()
		KEY_HOME:
			camera.target = Vector3.ZERO
			camera.view_size = 34.0
			camera._apply()


func _save() -> void:
	var state := {
		"season_index": time_controller.season_index,
		"season_elapsed": time_controller.season_elapsed,
		"camera_target": [camera.target.x, camera.target.y, camera.target.z],
		"camera_size": camera.view_size,
		"society": society.to_dict(),
		"military": military.to_dict(),
	}
	var err := SaveManager.save_game(state)
	_message = "Saved." if err == OK else "Save failed (%d)." % err


func _load() -> void:
	var state := SaveManager.load_game()
	if state.is_empty():
		_message = "No save found."
		return
	time_controller.season_index = int(state.get("season_index", 0))
	time_controller.season_elapsed = float(state.get("season_elapsed", 0.0))
	var cam_target: Array = state.get("camera_target", [0.0, 0.0, 0.0])
	if cam_target.size() == 3:
		camera.target = Vector3(float(cam_target[0]), float(cam_target[1]), float(cam_target[2]))
	camera.view_size = float(state.get("camera_size", 34.0))
	camera._apply()
	if state.has("society"):
		society.from_dict(state["society"])
		if state.has("military"):
			military.from_dict(state["military"])
		_panel.refresh()
		_military_panel.refresh()
	_message = "Loaded."
