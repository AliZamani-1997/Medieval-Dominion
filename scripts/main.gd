extends Node3D
## M00 foundation scene for Medieval Dominion.
## Sets up the isometric camera, lighting, ground and a sample village built from
## the Blender-exported GLBs, places crops with MultiMesh from single-plant GLBs,
## and provides time controls and the save/load skeleton.

const MODEL_DIR := "res://assets/models/"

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

var _hud: Label
var _spawned: int = 0
var _plot_count: int = 0
var _message: String = ""


func _ready() -> void:
	_setup_environment()
	_setup_ground()
	_spawn_village()
	_spawn_plots()
	_setup_hud()


func _setup_environment() -> void:
	# Low-contrast daylight: soft sky, strong ambient fill, gentle sun and AgX tonemapping.
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.44, 0.58, 0.76)
	sky_material.sky_horizon_color = Color(0.80, 0.86, 0.92)
	sky_material.ground_horizon_color = Color(0.64, 0.68, 0.62)
	sky_material.ground_bottom_color = Color(0.38, 0.41, 0.35)
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.78, 0.82, 0.88)
	env.ambient_light_energy = 1.0
	env.ambient_light_sky_contribution = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 0.9
	env.adjustment_saturation = 0.9
	# Depth fog only: volumetric fog is not allowed on the GL Compatibility target.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.80, 0.85, 0.90)
	env.fog_light_energy = 0.8
	env.fog_depth_begin = 80.0
	env.fog_depth_end = 240.0
	env.fog_density = 0.45

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.90)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.65
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)


func _setup_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(240.0, 240.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.38, 0.44, 0.27)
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


func _spawn_plots() -> void:
	for entry in PLOTS:
		_spawn_plot(entry)


func _spawn_plot(entry: Dictionary) -> void:
	var mesh := _plant_mesh(str(entry["crop"]), int(entry["stage"]))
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


func _plant_mesh(crop: String, stage: int) -> Mesh:
	var path := "%sVEG_Crop_%s_S%d.glb" % [MODEL_DIR, crop, stage]
	if not ResourceLoader.exists(path):
		push_warning("Missing plant: " + path)
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var root := packed.instantiate()
	var mesh: Mesh = null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			mesh = (node as MeshInstance3D).mesh
			break
		for child in node.get_children():
			stack.append(child)
	root.free()
	return mesh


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
		"Medieval Dominion - M00 foundation (%d models, %d crop plots)" % [_spawned, _plot_count],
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
