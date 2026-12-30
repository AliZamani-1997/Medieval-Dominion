extends SceneTree
## S13 benchmark scenes (Graphics §17): builds the seven repeatable validation scenes and
## measures frame time (average, 1% low, max), draw calls, rendered objects, primitives and
## static memory with the real renderer.
## Usage:
##   godot --path . --rendering-driver opengl3 --resolution 1600x900 \
##     --script res://tools/benchmark_scenes.gd -- [all | 1..7] [frames 120] [quality 2]
## Scenes: 1 open terrain (long view), 2 dense forest, 3 small village, 4 large settlement,
## 5 large military formation, 6 active battlefield (smoke, fire, projectiles), 7 mixed scene
## (civilians, animals, buildings, vegetation).

const SCENE_NAMES: Array[String] = [
	"open_terrain", "dense_forest", "small_village", "large_settlement",
	"military_formation", "active_battlefield", "mixed_scene",
]
const CURATED_MODELS: Array[String] = [
	"BLD_House_L1", "BLD_House_L2", "BLD_House_L3",
	"BLD_Sawmill_L1", "BLD_Sawmill_L2", "BLD_Sawmill_L3",
	"BLD_Stonecutter_L1", "BLD_Stonecutter_L2", "BLD_Stonecutter_L3",
	"BLD_Church_L2", "BLD_School_L1", "BLD_Healer_L1", "BLD_Market_L2",
	"BLD_Smithy_L1", "BLD_Builder_L1", "BLD_Guard_L2", "BLD_Mill_L2", "BLD_Bakery_L1",
]
const MAIN_BUILDINGS: Array[Dictionary] = [
	{"model": "BLD_House_L1", "pos": Vector2(-12, 6)}, {"model": "BLD_House_L2", "pos": Vector2(0, 12)},
	{"model": "BLD_House_L3", "pos": Vector2(12, 6)}, {"model": "BLD_House_L2", "pos": Vector2(14, -8)},
	{"model": "BLD_House_L1", "pos": Vector2(-14, -8)}, {"model": "BLD_House_L1", "pos": Vector2(-26, 2)},
	{"model": "BLD_Sawmill_L1", "pos": Vector2(28, -14)}, {"model": "BLD_Stonecutter_L1", "pos": Vector2(-28, -14)},
]
const CIVILIANS: Array[String] = [
	"CHR_Civilian_Farmer_A", "CHR_Civilian_Woodcutter_A", "CHR_Civilian_Quarryman_A",
	"CHR_Civilian_Builder_A", "CHR_Civilian_Guard_A", "CHR_Civilian_Male_A",
	"CHR_Civilian_Female_A", "CHR_Civilian_Child_A",
]
const ANIMALS: Array[String] = [
	"CHR_Animal_Cow_A", "CHR_Animal_Sheep_A", "CHR_Animal_Chicken_A", "CHR_Animal_Deer_A",
	"CHR_Animal_Rabbit_A", "CHR_Animal_Boar_A", "CHR_Animal_Wolf_A",
]
const TREE_MODELS: Array[String] = ["VEG_Tree_Oak_A", "VEG_Tree_Pine_A", "VEG_Tree_Birch_A"]
## Trees per variant (3 variants): a dense stand of about one tree per 40 m2 at Ultra.
const FOREST_COUNTS: Array[int] = [24, 48, 72, 96]
const SOLDIERS := 48
const MILITIA := 16
const PROJECTILES := 24


static func build_scene(index: int, quality: int = 2) -> Node3D:
	## Builds one benchmark scene (no simulation attached) and returns its root node.
	var level := clampi(quality, 0, 3)
	var world := Node3D.new()
	world.name = "BenchScene_%d" % index
	StageBuilder.setup_environment(world)
	match index:
		1:
			_build_open_terrain(world, level)
		2:
			_build_dense_forest(world, level)
		3:
			_build_small_village(world, level)
		4:
			_build_large_settlement(world, level)
		5:
			_build_military_formation(world, level)
		6:
			_build_battlefield(world, level)
		7:
			_build_mixed_scene(world, level)
	_add_camera(world, _view_size(index))
	return world


static func _view_size(index: int) -> float:
	match index:
		1:
			return 100.0
		2:
			return 46.0
		3:
			return 42.0
		4:
			return 90.0
		5:
			return 52.0
		6:
			return 60.0
	return 72.0


static func _add_camera(world: Node3D, view: float, target: Vector3 = Vector3.ZERO) -> void:
	var camera := IsometricCamera.new()
	camera.name = "IsometricCamera"
	world.add_child(camera)
	camera.target = target
	camera.view_size = view


static func _add_terrain(world: Node3D, quality: int) -> TerrainRegion:
	var terrain := TerrainRegion.new()
	terrain.name = "TerrainRegion"
	world.add_child(terrain)
	terrain.setup(1)
	terrain.apply_quality(quality)
	return terrain


static func _add_decor(world: Node3D, quality: int, season: String = "SPRING") -> WorldDecor:
	var weather := WeatherController.new()
	weather.name = "Weather"
	world.add_child(weather)
	weather.setup(1)
	weather.set_weather(WeatherController.CLEAR, season)
	var world_env := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var sun := world.get_node_or_null("Sun") as DirectionalLight3D
	var decor := WorldDecor.new()
	decor.name = "WorldDecor"
	world.add_child(decor)
	decor.setup(weather, world_env.environment if world_env != null else null, sun)
	decor.apply_quality(quality)
	return decor


static func _add_crop_plot(world: Node3D, crop: String, stage: int, center: Vector2, cols: int, rows: int,
		spacing: Vector2) -> void:
	var mesh := StageBuilder.load_mesh("%sVEG_Crop_%s_S%d.glb" % [StageBuilder.MODEL_DIR, crop, stage])
	if mesh == null:
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = cols * rows
	var index := 0
	for j in rows:
		for i in cols:
			var x := center.x + (i - (cols - 1) * 0.5) * spacing.x
			var z := center.y + (j - (rows - 1) * 0.5) * spacing.y
			multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z)))
			index += 1
	var node := MultiMeshInstance3D.new()
	node.name = "Plot_%s_S%d" % [crop, stage]
	node.multimesh = multimesh
	node.visibility_range_end = 110.0
	world.add_child(node)


static func _add_tree_forest(world: Node3D, count_per_variant: int, area: float, visibility: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4041
	for variant in TREE_MODELS.size():
		var mesh := StageBuilder.load_mesh("%s%s.glb" % [StageBuilder.MODEL_DIR, TREE_MODELS[variant]])
		if mesh == null:
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = count_per_variant
		for index in count_per_variant:
			var x := rng.randf_range(-area, area)
			var z := rng.randf_range(-area, area)
			var scale_factor := rng.randf_range(0.85, 1.35)
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale_factor)
			multimesh.set_instance_transform(index, Transform3D(basis, Vector3(x, 0.0, z)))
		var node := MultiMeshInstance3D.new()
		node.name = "Forest_%s" % TREE_MODELS[variant]
		node.multimesh = multimesh
		node.visibility_range_end = visibility
		world.add_child(node)


static func _build_open_terrain(world: Node3D, quality: int) -> void:
	_add_terrain(world, quality)


static func _build_dense_forest(world: Node3D, quality: int) -> void:
	StageBuilder.setup_ground(world, 260.0)
	var visibility: float = [110.0, 140.0, 170.0, 200.0][quality]
	_add_tree_forest(world, FOREST_COUNTS[quality], 46.0, visibility)


static func _build_small_village(world: Node3D, quality: int) -> void:
	_add_terrain(world, quality)
	for entry in MAIN_BUILDINGS:
		StageBuilder.spawn_model(world, str(entry["model"]), entry["pos"], 0.0)
	_add_crop_plot(world, "Wheat", 3, Vector2(-24, 22), 12, 6, Vector2(0.25, 0.40))
	_add_crop_plot(world, "Carrot", 3, Vector2(-10, 26), 8, 4, Vector2(0.375, 0.60))
	_add_crop_plot(world, "Cabbage", 3, Vector2(6, 24), 5, 3, Vector2(0.60, 0.80))
	_add_decor(world, quality)


static func _build_large_settlement(world: Node3D, quality: int) -> void:
	StageBuilder.setup_ground(world, 300.0)
	var columns := 8
	var spacing := 18.0
	for index in 40:
		var model: String = CURATED_MODELS[index % CURATED_MODELS.size()]
		var col := index % columns
		var row := index / columns
		var pos := Vector2((col - (columns - 1) * 0.5) * spacing, (row - 2.0) * spacing)
		StageBuilder.spawn_model(world, model, pos, 0.0)
	_add_decor(world, quality)


static func _spawn_soldiers(world: Node3D, total: int, militia: int, center: Vector2 = Vector2.ZERO) -> int:
	var spawned := 0
	var columns := 8
	for index in total:
		var model := "CHR_Soldier_Infantry_Base" if index < total - militia else "CHR_Militia_Spear_Base"
		var col := index % columns
		var row := index / columns
		var pos := center + Vector2((col - (columns - 1) * 0.5) * 1.7, (row - 2.0) * 1.9)
		if StageBuilder.spawn_model(world, model, pos, 180.0):
			# Unique names so each soldier stays identifiable (duplicates would be auto-renamed).
			world.get_child(world.get_child_count() - 1).name = "%s_%d" % [model, index]
			spawned += 1
	return spawned


static func _build_military_formation(world: Node3D, _quality: int) -> void:
	StageBuilder.setup_ground(world, 240.0)
	_spawn_soldiers(world, SOLDIERS, MILITIA)


static func _add_effect_particles(world: Node3D, pos: Vector3, fire: bool) -> void:
	var particles := CPUParticles3D.new()
	particles.name = "Fire" if fire else "Smoke"
	particles.amount = 60 if fire else 90
	particles.lifetime = 0.9 if fire else 2.6
	particles.preprocess = 0.5
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.4
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.spread = 12.0
	particles.gravity = Vector3(0.0, 1.2 if fire else 0.5, 0.0)
	particles.initial_velocity_min = 0.8
	particles.initial_velocity_max = 1.8
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.2
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.5, 0.5) if fire else Vector2(1.1, 1.1)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_color = Color(1.0, 0.55, 0.18, 0.85) if fire else Color(0.35, 0.34, 0.33, 0.5)
	mesh.material = material
	particles.mesh = mesh
	particles.position = pos
	particles.visibility_range_end = 110.0
	world.add_child(particles)


static func _build_battlefield(world: Node3D, quality: int) -> void:
	StageBuilder.setup_ground(world, 260.0)
	_spawn_soldiers(world, 32, 12)
	StageBuilder.spawn_model(world, "BLD_Bakery_L1", Vector2(-9, -6), 0.0)
	StageBuilder.spawn_model(world, "BLD_Sawmill_L1", Vector2(10, -7), 0.0)
	for spot in [Vector2(-9, -6), Vector2(10, -7), Vector2(-3, 2), Vector2(4, 3)]:
		_add_effect_particles(world, Vector3(spot.x, 1.4, spot.y), true)
		_add_effect_particles(world, Vector3(spot.x, 2.6, spot.y), false)
	var arrow_mesh := BoxMesh.new()
	arrow_mesh.size = Vector3(0.06, 0.06, 0.7)
	var arrow_material := StandardMaterial3D.new()
	arrow_material.albedo_color = Color(0.30, 0.24, 0.16)
	arrow_mesh.material = arrow_material
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for index in PROJECTILES:
		var arrow := MeshInstance3D.new()
		arrow.name = "Projectile_%d" % index
		arrow.mesh = arrow_mesh
		arrow.position = Vector3(rng.randf_range(-12.0, 12.0), rng.randf_range(0.8, 3.5), rng.randf_range(-10.0, 6.0))
		arrow.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.0, TAU), rng.randf_range(-0.3, 0.3))
		world.add_child(arrow)


static func _build_mixed_scene(world: Node3D, quality: int) -> void:
	_add_terrain(world, quality)
	var index := 0
	for entry in MAIN_BUILDINGS:
		StageBuilder.spawn_model(world, str(entry["model"]), entry["pos"], 0.0)
		index += 1
	for extra in ["BLD_Church_L2", "BLD_School_L1", "BLD_Market_L2", "BLD_Smithy_L1"]:
		var angle := float(index) * 0.9
		StageBuilder.spawn_model(world, extra, Vector2(cos(angle) * 30.0, sin(angle) * 26.0), 0.0)
		index += 1
	for civilian_index in CIVILIANS.size():
		var angle := float(civilian_index) * TAU / float(CIVILIANS.size())
		StageBuilder.spawn_model(world, CIVILIANS[civilian_index], Vector2(cos(angle) * 9.0, sin(angle) * 8.0), 0.0)
	for animal_index in ANIMALS.size():
		var angle := float(animal_index) * TAU / float(ANIMALS.size()) + 0.4
		StageBuilder.spawn_model(world, ANIMALS[animal_index], Vector2(cos(angle) * 18.0, sin(angle) * 16.0), 90.0)
	_add_crop_plot(world, "Wheat", 3, Vector2(-24, 22), 12, 6, Vector2(0.25, 0.40))
	_add_crop_plot(world, "Carrot", 3, Vector2(-10, 26), 8, 4, Vector2(0.375, 0.60))
	_add_decor(world, quality)


# ------------------------------------------------------------------ measurement

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var which := args[0] if args.size() >= 1 else "all"
	var frames := int(args[1]) if args.size() >= 2 else 120
	var quality := clampi(int(args[2]) if args.size() >= 3 else 2, 0, 3)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	GameSettings.graphics_quality = quality
	var indices: Array[int] = []
	if which == "all":
		indices = [1, 2, 3, 4, 5, 6, 7]
	else:
		indices = [clampi(int(which), 1, 7)]
	for index in indices:
		var world := build_scene(index, quality)
		root.add_child(world)
		for i in 30:
			await process_frame
		var times: Array[float] = []
		var draw_calls := 0
		var primitives := 0
		var objects := 0
		var last := Time.get_ticks_usec()
		for i in frames:
			await process_frame
			var now := Time.get_ticks_usec()
			times.append(float(now - last) / 1000.0)
			last = now
			draw_calls = maxi(draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			primitives = maxi(primitives, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
			objects = maxi(objects, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		times.sort()
		var total := 0.0
		for value in times:
			total += value
		var average := total / float(maxi(times.size(), 1))
		var p99_index := clampi(int(ceil(float(times.size()) * 0.99)) - 1, 0, times.size() - 1)
		var memory_mb := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0
		print("SCENE %d %-19s quality=%-6s frames=%d avg_ms=%.2f p99_ms=%.2f max_ms=%.2f fps=%.1f draw_calls=%d objects=%d primitives=%d mem_mb=%.1f" % [
			index, SCENE_NAMES[index - 1], WorldDecor.QUALITY_NAMES[quality], times.size(), average,
			times[p99_index], times[times.size() - 1], 1000.0 / maxf(average, 0.001),
			draw_calls, objects, primitives, memory_mb])
		world.queue_free()
		await process_frame
		await process_frame
	quit(0)
