extends Node3D
## M00 foundation scene for Medieval Dominion.
## Sets up the isometric camera, lighting, ground and a sample village built from
## the Blender-exported GLBs, plus time controls and the save/load skeleton.

const MODEL_DIR := "res://assets/models/"

## model name, ground position (x, z), yaw in degrees
const PLACEMENTS: Array[Dictionary] = [
	{"model": "BLD_House_L1", "pos": Vector2(-12, 6), "yaw": 0.0},
	{"model": "BLD_House_L2", "pos": Vector2(0, 12), "yaw": 180.0},
	{"model": "BLD_House_L3", "pos": Vector2(12, 6), "yaw": 90.0},
	{"model": "BLD_House_L2", "pos": Vector2(14, -8), "yaw": -90.0},
	{"model": "BLD_House_L1", "pos": Vector2(-14, -8), "yaw": 90.0},
	{"model": "BLD_House_L1", "pos": Vector2(-26, 2), "yaw": 180.0},
	{"model": "BLD_Sawmill_L1", "pos": Vector2(28, -14), "yaw": 0.0},
	{"model": "BLD_Stonecutter_L1", "pos": Vector2(-28, -14), "yaw": 0.0},
	{"model": "BLD_Farm_Wheat_L1_S3", "pos": Vector2(-24, 22), "yaw": 0.0},
	{"model": "BLD_Farm_Carrot_L1_S3", "pos": Vector2(-10, 26), "yaw": 0.0},
	{"model": "BLD_Farm_Cabbage_L1_S3", "pos": Vector2(6, 24), "yaw": 0.0},
	{"model": "BLD_Farm_Wheat_L1_S3", "pos": Vector2(22, 20), "yaw": 90.0},
	{"model": "BLD_Farm_Carrot_L1_S3", "pos": Vector2(-38, 10), "yaw": 90.0},
	{"model": "BLD_Farm_Cabbage_L1_S3", "pos": Vector2(34, 6), "yaw": 0.0},
	{"model": "BLD_Farm_Wheat_L1_S3", "pos": Vector2(6, 40), "yaw": 180.0},
]

@onready var camera: IsometricCamera = $IsometricCamera
@onready var time_controller: TimeController = $TimeController

var _hud: Label
var _spawned: int = 0
var _message: String = ""


func _ready() -> void:
	_setup_environment()
	_setup_ground()
	_spawn_village()
	_setup_hud()


func _setup_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.30, 0.46, 0.72)
	sky_material.sky_horizon_color = Color(0.74, 0.82, 0.90)
	sky_material.ground_horizon_color = Color(0.55, 0.58, 0.52)
	sky_material.ground_bottom_color = Color(0.20, 0.23, 0.18)
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	# Depth fog only: volumetric fog is not allowed on the GL Compatibility target.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.72, 0.79, 0.87)
	env.fog_depth_begin = 70.0
	env.fog_depth_end = 220.0
	env.fog_density = 0.7

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)


func _setup_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(240.0, 240.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.27, 0.35, 0.17)
	material.roughness = 1.0
	plane.material = material
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = plane
	add_child(ground)


func _spawn_village() -> void:
	for entry in PLACEMENTS:
		_spawn(str(entry["model"]), entry["pos"], float(entry["yaw"]))


func _spawn(model_name: String, pos: Vector2, yaw: float) -> void:
	var path := MODEL_DIR + model_name + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("Missing model: " + path)
		return
	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("Not a PackedScene: " + path)
		return
	var node := packed.instantiate() as Node3D
	if node == null:
		push_warning("Model root is not Node3D: " + path)
		return
	node.name = model_name
	node.position = Vector3(pos.x, 0.0, pos.y)
	node.rotation_degrees = Vector3(0.0, yaw, 0.0)
	add_child(node)
	_spawned += 1


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(12.0, 10.0)
	layer.add_child(_hud)
	_update_hud()


func _process(_delta: float) -> void:
	_update_hud()


func _update_hud() -> void:
	if _hud == null:
		return
	var paused_text := "PAUSED" if time_controller.paused else "%.0fx" % time_controller.time_scale
	var lines := PackedStringArray([
		"Medieval Dominion - M00 foundation (%d models)" % _spawned,
		"WASD/arrows pan | wheel zoom | middle-drag pan",
		"Space pause | T speed | F5 save | F9 load | Home reset view",
		"Year %d  %s  %d%%  %s" % [
			time_controller.year(),
			time_controller.season_name(),
			int(time_controller.season_progress() * 100.0),
			paused_text,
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
	_message = "Loaded."
