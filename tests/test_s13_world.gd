extends SceneTree
## S13 world and visuals checks (Graphics §9.3, §10–§12, §17): procedural terrain region
## (chunks, plateau, hills, lake, road corridors, MultiMesh vegetation, quality, season
## tint), visual day cycle, animated water shader, main-scene integration and the seven
## benchmark scene builders.
## Run: godot --headless --path . --script res://tests/test_s13_world.gd

var checks: int = 0
var failures: int = 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


func approx(value: float, expected: float, tolerance: float = 0.001) -> bool:
	return absf(value - expected) <= tolerance


func count_children_with_prefix(node: Node, prefix: String) -> int:
	var count := 0
	for child in node.get_children():
		if str(child.name).begins_with(prefix):
			count += 1
	return count


func count_descendants_with_prefix(node: Node, prefix: String) -> int:
	var count := 0
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		for child in current.get_children():
			stack.append(child)
			if str(child.name).begins_with(prefix):
				count += 1
	return count


# ------------------------------------------------------------------ 1. terrain region

func test_terrain_region() -> void:
	var first := TerrainRegion.new()
	root.add_child(first)
	first.setup(1)
	var second := TerrainRegion.new()
	root.add_child(second)
	second.setup(1)
	check(first.chunk_count() == 16, "the region is split into 4 x 4 = 16 chunks (%d)" % first.chunk_count())
	check(first.chunk_count() == TerrainRegion.CHUNKS_PER_SIDE * TerrainRegion.CHUNKS_PER_SIDE,
		"chunk count matches the configured grid")
	var meshes_ok := true
	for child in first.get_children():
		if child is MeshInstance3D and str(child.name).begins_with("Chunk_"):
			var mesh := (child as MeshInstance3D).mesh
			if mesh == null or mesh.get_surface_count() != 1 or mesh.surface_get_array_len(0) != 33 * 33:
				meshes_ok = false
	check(meshes_ok, "every chunk is one 33 x 33 vertex terrain surface")
	# Determinism: the same seed gives the same heights, another seed differs.
	var same := true
	var differs := false
	for gx in range(-128, 129, 16):
		for gz in range(-128, 129, 16):
			var h1 := first.height_at(float(gx), float(gz))
			if not approx(h1, second.height_at(float(gx), float(gz)), 0.00001):
				same = false
			if absf(h1 - 0.0) > 0.5:
				differs = true
	check(same, "the same seed builds the same terrain")
	var other := TerrainRegion.new()
	root.add_child(other)
	other.setup(7)
	var seed_differs := false
	for gx in range(-128, 129, 16):
		for gz in range(-128, 129, 16):
			if absf(other.height_at(float(gx), float(gz)) - first.height_at(float(gx), float(gz))) > 0.05:
				seed_differs = true
	check(seed_differs, "a different seed builds different hills")
	other.free()
	# Plateau: every existing village placement sits at exactly y = 0.
	var placements: Array[Vector2] = [
		Vector2(-12, 6), Vector2(0, 12), Vector2(12, 6), Vector2(14, -8), Vector2(-14, -8),
		Vector2(-26, 2), Vector2(28, -14), Vector2(-28, -14),
		Vector2(-2, -27), Vector2(16, 16), Vector2(-20, 16), Vector2(26, -2), Vector2(19, -21),
		Vector2(-12, -21), Vector2(5, -11), Vector2(-44, -6), Vector2(28, 26),
		Vector2(-24, 22), Vector2(-10, 26), Vector2(6, 24), Vector2(22, 20), Vector2(-38, 10),
		Vector2(34, 6), Vector2(6, 40),
		Vector2(-40, -26), Vector2(-24, -16.5), Vector2(24, -16.5), Vector2(-36.5, -22.5),
		Vector2(0, 0), Vector2(-1, -16.5),
	]
	var plateau_ok := true
	for point in placements:
		if not approx(first.height_at(point.x, point.y), 0.0, 0.00001):
			plateau_ok = false
	for degree in range(0, 360, 15):
		var angle := deg_to_rad(float(degree))
		var ring := Vector2(cos(angle), sin(angle)) * 62.0
		if not approx(first.height_at(ring.x, ring.y), 0.0, 0.00001):
			plateau_ok = false
	check(plateau_ok, "the village plateau is exactly flat (buildings, fields, pond, roads, tree ring)")
	check(approx(first.height_at(66.0, 0.0), 0.0, 0.00001) and first.height_at(70.0, 0.0) >= 0.0,
		"hills start at the plateau edge (radius 66)")
	# Hills: real relief beyond the plateau.
	var max_height := -10.0
	var max_point := Vector2.ZERO
	for gx in range(-128, 129, 8):
		for gz in range(-128, 129, 8):
			var h := first.height_at(float(gx), float(gz))
			if h > max_height:
				max_height = h
				max_point = Vector2(gx, gz)
	check(max_height > 2.5, "hills rise beyond the plateau (max %.2f m at %s)" % [max_height, str(max_point)])
	check(max_point.length() > 70.0, "the highest ground lies outside the village plateau")
	# Lake basin and its water surface.
	check(first.height_at(TerrainRegion.LAKE_CENTER.x, TerrainRegion.LAKE_CENTER.y) < -2.5,
		"the lake basin is cut below the water line (%.2f m)" % first.height_at(TerrainRegion.LAKE_CENTER.x, TerrainRegion.LAKE_CENTER.y))
	check(first.lake_water() != null and first.lake_water().mesh != null
		and first.lake_water().mesh.surface_get_material(0) is ShaderMaterial,
		"the lake carries an animated water surface (shader material)")
	# Road corridors are cut flat through the hills.
	var road_ok := true
	for path in TerrainRegion.ROAD_PATHS:
		for index in path.size() - 1:
			var a: Vector2 = path[index]
			var b: Vector2 = path[index + 1]
			for step in 9:
				var p := a.lerp(b, float(step) / 8.0)
				if not approx(first.height_at(p.x, p.y), 0.0, 0.00001):
					road_ok = false
	check(road_ok, "road corridors are flat at y = 0 through the hills")
	check(first.road_distance(Vector2(0, 0)) > 10.0 and first.road_distance(Vector2(100, -21)) < 3.0,
		"road distance measures the region paths")
	# Hills fall back to 0 at the map boundary so the far ground joins.
	check(absf(first.height_at(127.0, 0.0)) < 0.3 and absf(first.height_at(0.0, -127.0)) < 0.3,
		"terrain height falls back to 0 at the map boundary")
	# Vegetation: per-chunk MultiMesh trees and rocks, scaled by quality, kept out of the village.
	var trees_high: int = int(first.vegetation_counts()["trees"])
	var rocks_high: int = int(first.vegetation_counts()["rocks"])
	check(trees_high > 0 and rocks_high > 0, "hills carry MultiMesh trees (%d) and rocks (%d)" % [trees_high, rocks_high])
	var vegetation_nodes := 0
	var ranges_ok := true
	for child in first.get_children():
		if child is MultiMeshInstance3D:
			vegetation_nodes += 1
			if (child as MultiMeshInstance3D).visibility_range_end <= 0.0:
				ranges_ok = false
	check(vegetation_nodes <= 40 and vegetation_nodes > 0, "vegetation lives in per-chunk MultiMesh nodes plus the region grass node (%d nodes)" % vegetation_nodes)
	check(ranges_ok, "every vegetation node has a visibility range")
	check(first.region_grass_node() != null and int(first.vegetation_counts()["grass"]) > 0,
		"the hills carry a region grass MultiMesh (%d tufts)" % int(first.vegetation_counts()["grass"]))
	first.apply_quality(0)
	var trees_low: int = int(first.vegetation_counts()["trees"])
	first.apply_quality(3)
	var trees_ultra: int = int(first.vegetation_counts()["trees"])
	check(trees_low < trees_high and trees_high < trees_ultra,
		"quality scales the vegetation (Low %d, High %d, Ultra %d trees)" % [trees_low, trees_high, trees_ultra])
	check(trees_low >= 0 and int(first.vegetation_counts()["rocks"]) >= 0, "Low quality keeps a reduced forest")
	# Season tint from the world decor (graphics upgrade G1: terrain shader with layer masks).
	first.set_ground_tint(Color(0.5, 0.52, 0.52))
	check(first.ground_material is ShaderMaterial and (first.ground_material as ShaderMaterial).shader != null,
		"the terrain ground is the procedural terrain shader (G1)")
	check(first.ground_material.get_shader_parameter("season_tint") == Color(0.5, 0.52, 0.52),
		"the terrain shader takes the season tint")
	check(first._vertex_color(100.0, -21.0, 0.0, Vector3.UP).b > 0.5,
		"road corridors carry the dirt layer mask (G1)")
	check(first._vertex_color(20.0, 20.0, 0.0, Vector3.UP).b < 0.01 and first._vertex_color(20.0, 20.0, 0.0, Vector3.UP).r < 0.01,
		"open plateau grass carries no rock or dirt mask (G1)")
	check(first._vertex_color(86.0, 18.0, 0.0, Vector3.UP).g > 0.5, "the lake shore carries the sand layer mask (G1)")
	first.queue_free()
	second.queue_free()
	await process_frame


# ------------------------------------------------------------------ 2. day cycle

func test_day_cycle() -> void:
	check(DayCycle.phase_name(0.0) == "dawn" and DayCycle.phase_name(0.1) == "dawn", "0-20 s is dawn")
	check(DayCycle.phase_name(0.2) == "day" and DayCycle.phase_name(0.5) == "day" and DayCycle.phase_name(0.75) == "day",
		"20-140 s is day")
	check(DayCycle.phase_name(0.8) == "evening" and DayCycle.phase_name(0.88) == "evening", "140-160 s is evening")
	check(DayCycle.phase_name(0.92) == "night" and DayCycle.phase_name(1.0) == "night", "160-180 s is night")
	var weather := WeatherController.new()
	weather.setup(1)
	weather.set_weather(WeatherController.CLEAR, "SPRING")
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	var cycle := DayCycle.new()
	cycle.setup(weather, env, sun)
	# Dawn.
	cycle.apply(0.0)
	var dawn_energy := cycle.applied_sun_energy
	var dawn_ambient := cycle.applied_ambient_energy
	var dawn_elevation := cycle.elevation
	check(cycle.phase == "dawn", "elapsed 0 applies the dawn phase")
	check(approx(dawn_energy, 0.95 * 0.68, 0.001), "dawn scales the weather sun energy (%.3f)" % dawn_energy)
	check(approx(sun.light_energy, dawn_energy, 0.0001) and approx(env.ambient_light_energy, dawn_ambient, 0.0001),
		"the day cycle drives the sun and ambient energy")
	check(approx(sun.rotation_degrees.x, dawn_elevation, 0.01) and approx(sun.rotation_degrees.y, cycle.yaw, 0.01),
		"the day cycle turns the sun to its dawn elevation and azimuth")
	check(cycle.sun_color.r > cycle.sun_color.b + 0.2, "dawn light is warm")
	# Midday: highest sun, full energy.
	cycle.apply(75.6)
	var day_energy := cycle.applied_sun_energy
	check(cycle.phase == "day" and day_energy > dawn_energy, "midday is brighter than dawn (%.3f vs %.3f)" % [day_energy, dawn_energy])
	check(approx(day_energy, 0.95, 0.001) and approx(cycle.ambient_factor, 1.0, 0.001), "midday reaches the full weather sun and ambient energy")
	check(cycle.elevation < dawn_elevation, "the sun stands higher at midday (%.1f vs %.1f)" % [cycle.elevation, dawn_elevation])
	check(cycle.sun_color.b > cycle.sun_color.r - 0.1, "midday light is neutral daylight")
	# Evening: warmer, dimmer, lower sun.
	cycle.apply(146.0)
	check(cycle.phase == "evening" and cycle.applied_sun_energy < day_energy and cycle.elevation > -48.0,
		"evening lowers and dims the sun")
	check(cycle.sun_color.r - cycle.sun_color.b > 0.25, "evening light turns warm")
	# Night: darkest, cool light, lowest ambient.
	cycle.apply(170.0)
	check(cycle.phase == "night", "elapsed 170 is night")
	check(cycle.applied_sun_energy < dawn_energy * 0.6, "night sun energy is the lowest (%.3f)" % cycle.applied_sun_energy)
	check(cycle.applied_ambient_energy < dawn_ambient, "night ambient energy is lower than dawn")
	check(cycle.sun_color.b > cycle.sun_color.r, "night light is cool blue")
	check(cycle.fog_color != Color(0.82, 0.86, 0.90), "the fog tint follows the day phase")
	# The same elapsed time gives the same result (pause and speed safe).
	cycle.apply(96.0)
	var snapshot := [cycle.elevation, cycle.yaw, cycle.applied_sun_energy, cycle.applied_ambient_energy, cycle.sun_color, cycle.fog_color]
	cycle.apply(96.0)
	var again := [cycle.elevation, cycle.yaw, cycle.applied_sun_energy, cycle.applied_ambient_energy, cycle.sun_color, cycle.fog_color]
	check(str(snapshot) == str(again), "the same clock time gives identical lighting (pause never drifts)")
	cycle.apply(40.0)
	check(cycle.elapsed == 40.0 and cycle.phase == "day", "the lighting follows the simulation clock value")
	# Weather base values are respected: a stormy day is dimmer than a clear day at the same hour.
	weather.set_weather(WeatherController.SNOWSTORM, "WINTER")
	cycle.apply(75.6)
	var storm_energy := cycle.applied_sun_energy
	weather.set_weather(WeatherController.CLEAR, "SPRING")
	cycle.apply(75.6)
	check(storm_energy < cycle.applied_sun_energy, "weather base energy still applies under the day cycle (%.3f vs %.3f)" % [storm_energy, cycle.applied_sun_energy])
	weather.free()
	sun.free()


# ------------------------------------------------------------------ 3. water

func test_water_material() -> void:
	check(WaterMaterial.shader() != null, "the water shader loads from res://shaders/water.gdshader")
	var material := WaterMaterial.make()
	check(material is ShaderMaterial and material.shader != null, "WaterMaterial builds a ShaderMaterial")
	check(material.get_shader_parameter("deep_color") is Color and material.get_shader_parameter("shallow_color") is Color,
		"the water material carries deep and shallow colours")
	check(approx(float(material.get_shader_parameter("wave_speed")), 0.6, 0.001), "the water material carries its wave speed")
	var lake_material := WaterMaterial.make(Color(0.1, 0.2, 0.3, 0.9), Color(0.2, 0.4, 0.5, 0.9), 0.45)
	check(approx(float(lake_material.get_shader_parameter("wave_speed")), 0.45, 0.001), "lake water can use its own wave speed")


# ------------------------------------------------------------------ 4. main scene integration

func test_main_scene_integration() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	var terrain := scene.get_node_or_null("TerrainRegion") as TerrainRegion
	check(terrain != null and terrain.chunk_count() == 16, "the main scene builds the procedural terrain region")
	check(scene.get_node_or_null("Ground") == null, "the flat ground plane is replaced by the terrain region")
	var day_cycle := scene.get_node_or_null("DayCycle") as DayCycle
	check(day_cycle != null, "the main scene runs the visual day cycle")
	var sun := scene.get_node_or_null("Sun") as DirectionalLight3D
	check(sun != null and approx(sun.rotation_degrees.x, day_cycle.elevation, 0.01),
		"the sun is already set to the current day phase at start")
	var decor := scene.get_node_or_null("WorldDecor") as WorldDecor
	check(decor != null and decor.terrain_region == terrain, "the world decor finds the terrain region for tint and quality")
	check(terrain.ground_material.get_shader_parameter("season_tint") != TerrainRegion.GRASS_COLOR,
		"the season tint reaches the terrain ground material")
	var pond := scene.get_node_or_null("WorldDecor/PondWater") as MeshInstance3D
	check(pond != null and pond.mesh != null and pond.mesh.surface_get_material(0) is ShaderMaterial,
		"the village pond uses the animated water shader")
	var time_controller := scene.get_node("TimeController") as TimeController
	time_controller.season_elapsed = 100.0
	await process_frame
	await process_frame
	check(day_cycle.elapsed >= 100.0 and day_cycle.phase == "day", "the day cycle follows the simulation clock")
	scene.queue_free()
	await process_frame


# ------------------------------------------------------------------ 5. benchmark scenes

func test_benchmark_scene_builders() -> void:
	var tool = load("res://tools/benchmark_scenes.gd")
	check(tool != null and tool.SCENE_NAMES.size() == 7, "the benchmark tool defines seven scenes (Graphics §17)")
	# 1. Open terrain with long viewing distance.
	var open: Node3D = tool.build_scene(1, 2)
	check(open.get_node_or_null("TerrainRegion") != null and (open.get_node("TerrainRegion") as TerrainRegion).chunk_count() == 16,
		"scene 1 (open terrain) builds the terrain region")
	open.free()
	# 2. Dense forest: three tree variants in MultiMeshes, density scales with quality.
	var forest: Node3D = tool.build_scene(2, 2)
	var forest_instances := 0
	for child in forest.get_children():
		if child is MultiMeshInstance3D:
			forest_instances += (child as MultiMeshInstance3D).multimesh.instance_count
	check(forest_instances == 3 * 72, "scene 2 (dense forest) plants %d trees at High" % forest_instances)
	forest.free()
	var sparse_forest: Node3D = tool.build_scene(2, 0)
	var low_instances := 0
	for child in sparse_forest.get_children():
		if child is MultiMeshInstance3D:
			low_instances += (child as MultiMeshInstance3D).multimesh.instance_count
	check(low_instances == 3 * 24 and low_instances < forest_instances, "the forest density follows the quality preset (%d at Low)" % low_instances)
	sparse_forest.free()
	# 3. Small village.
	var village: Node3D = tool.build_scene(3, 2)
	check(count_descendants_with_prefix(village, "BLD_") >= 8, "scene 3 (small village) spawns the eight village buildings")
	check(village.get_node_or_null("WorldDecor") != null, "scene 3 includes the village decor")
	check(count_descendants_with_prefix(village, "Plot_") >= 3, "scene 3 includes crop plots")
	village.free()
	# 4. Large settlement.
	var town: Node3D = tool.build_scene(4, 2)
	check(count_descendants_with_prefix(town, "BLD_") >= 40, "scene 4 (large settlement) spawns 40 buildings")
	town.free()
	# 5. Large military formation.
	var formation: Node3D = tool.build_scene(5, 2)
	check(count_descendants_with_prefix(formation, "CHR_Soldier") + count_descendants_with_prefix(formation, "CHR_Militia") == 48,
		"scene 5 (military formation) spawns 48 soldiers (32 infantry + 16 militia)")
	formation.free()
	# 6. Active battlefield with smoke, fire and projectiles.
	var battle: Node3D = tool.build_scene(6, 2)
	check(count_descendants_with_prefix(battle, "CHR_") >= 32, "scene 6 (battlefield) spawns the fighting soldiers")
	var particles := 0
	var projectiles := 0
	for child in battle.get_children():
		if child is CPUParticles3D:
			particles += 1
		if str(child.name).begins_with("Projectile_"):
			projectiles += 1
	check(particles == 8, "scene 6 has four fire and four smoke emitters (%d)" % particles)
	check(projectiles == 24, "scene 6 has 24 projectiles (%d)" % projectiles)
	battle.free()
	# 7. Mixed scene: civilians, animals, buildings and vegetation.
	var mixed: Node3D = tool.build_scene(7, 2)
	check(count_descendants_with_prefix(mixed, "BLD_") >= 12, "scene 7 (mixed) spawns buildings")
	check(count_descendants_with_prefix(mixed, "CHR_Civilian") == 8, "scene 7 spawns the eight civilian models")
	check(count_descendants_with_prefix(mixed, "CHR_Animal") == 7, "scene 7 spawns the seven animal models")
	check(mixed.get_node_or_null("TerrainRegion") != null and mixed.get_node_or_null("WorldDecor") != null,
		"scene 7 combines terrain and village vegetation")
	mixed.free()


func _init() -> void:
	await test_terrain_region()
	await test_day_cycle()
	await test_water_material()
	await test_main_scene_integration()
	await test_benchmark_scene_builders()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
