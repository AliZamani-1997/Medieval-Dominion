extends SceneTree
## Graphics upgrade checks (docs/quality/Graphics.md §1, §2, §4-§8, §10-§14):
##   G1 terrain shader (layer masks, biomes, weather uniforms, backdrop, pond exclusion);
##   G2 foliage wind materials (tree surface rebuild, evergreen params, climate updates),
##      procedural grass mesh/material and grass MultiMeshes in village and region;
##   G4 sky shader, environment (glow, fog, shadows), day-cycle sky/night factor, night torches;
##   G5 weather wiring (clouds, wind, wetness, snow, season tints, snow plane rule);
##   G6 water (disc radius, foam, weather), G7 VFX + building damage overlay/debris/smoke;
##   G12 camera distance/smoothing/terrain follow.
## Run: godot --headless --path . --script res://tests/test_graphics_upgrade.gd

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


func shader_exists(path: String) -> bool:
	return ResourceLoader.exists(path) and load(path) is Shader


func make_society(seed_value: int) -> PopulationManager:
	var society := PopulationManager.new()
	society.setup(seed_value, true)
	return society


# ------------------------------------------------------------------ G1 terrain

func test_terrain_shader() -> void:
	check(shader_exists("res://shaders/terrain.gdshader"), "G1 terrain shader loads")
	var terrain := TerrainRegion.new()
	root.add_child(terrain)
	terrain.setup(1)
	check(terrain.ground_material is ShaderMaterial and terrain.ground_material.shader != null
		and terrain.ground_material.shader.resource_path == "res://shaders/terrain.gdshader",
		"the terrain ground material uses the terrain shader")
	check(terrain.ground_material.get_shader_parameter("wetness") == 0.0
		and terrain.ground_material.get_shader_parameter("snow_cover") == 0.0,
		"the terrain shader starts dry and snow-free")
	terrain.set_weather(0.8, 0.5)
	check(approx(float(terrain.ground_material.get_shader_parameter("wetness")), 0.8)
		and approx(float(terrain.ground_material.get_shader_parameter("snow_cover")), 0.5),
		"set_weather feeds wetness and snow cover to the terrain shader")
	# Biomes: palettes swap the shader colours; unknown names are ignored.
	var temperate_grass: Color = terrain.ground_material.get_shader_parameter("grass_a")
	check(terrain.set_biome("dry") and terrain.biome == "dry"
		and terrain.ground_material.get_shader_parameter("grass_a") != temperate_grass,
		"set_biome swaps the terrain palette (dry)")
	check(not terrain.set_biome("no_such_biome") and terrain.biome == "dry",
		"an unknown biome is ignored")
	check(terrain.set_biome("temperate") and terrain.ground_material.get_shader_parameter("grass_a") == temperate_grass,
		"the temperate palette is restored")
	# Far ground strips share the terrain shader with grass-only masks.
	var far := terrain.get_node_or_null("FarGround_0") as MeshInstance3D
	check(far != null and far.material_override == terrain.ground_material, "the far ground strips share the terrain shader")
	var far_mesh := far.mesh as ArrayMesh
	var far_colors: PackedColorArray = far_mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	check(far_colors.size() == 4 and far_colors[0].r == 0.0 and far_colors[0].g == 0.0 and far_colors[0].b == 0.0,
		"the far ground strips use grass-only layer masks")
	# Layer masks: road corridors dirt, lake shore sand, pond exclusion, open grass clean.
	check(terrain._vertex_color(100.0, -21.0, 0.0, Vector3.UP).b > 0.5, "region road corridors carry the dirt mask")
	check(terrain._vertex_color(86.0, 18.0, 0.0, Vector3.UP).g > 0.5, "the lake shore carries the sand mask")
	var pond := terrain._vertex_color(TerrainRegion.VILLAGE_POND_CENTER.x, TerrainRegion.VILLAGE_POND_CENTER.y, 0.0, Vector3.UP)
	check(pond.b == 0.0 and pond.g > 0.5, "the village pond carries sand and no dirt mask")
	var steep := terrain._vertex_color(90.0, 60.0, 6.0, Vector3(0.6, 0.5, 0.6).normalized())
	check(steep.r > 0.5, "steep high ground carries the rock mask")
	var lake_material := terrain.lake_water().mesh.surface_get_material(0) as ShaderMaterial
	check(approx(float(lake_material.get_shader_parameter("disc_radius")), TerrainRegion.LAKE_RADIUS - 0.8),
		"the lake water disc radius matches the lake mesh")
	# Region trees use prepared (bark + foliage) meshes with per-instance colour variation.
	var tree_node: MultiMeshInstance3D = null
	for child in terrain.get_children():
		if child is MultiMeshInstance3D and str(child.name).begins_with("RegionTrees_"):
			tree_node = child as MultiMeshInstance3D
			break
	check(tree_node != null and tree_node.multimesh.use_colors, "region trees carry per-instance colours")
	check(tree_node != null and tree_node.multimesh.mesh.get_surface_count() == 2,
		"region tree meshes keep only bark and foliage surfaces (G2)")
	terrain.free()


# ------------------------------------------------------------------ G2 foliage and grass

func test_foliage_and_grass() -> void:
	check(shader_exists("res://shaders/foliage.gdshader"), "G2 foliage shader loads")
	check(shader_exists("res://shaders/grass.gdshader"), "G2 grass shader loads")
	var oak_source := StageBuilder.load_mesh("res://assets/models/VEG_Tree_Oak_A.glb")
	check(oak_source != null and oak_source.get_surface_count() > 2, "the imported oak still carries its diorama base surfaces")
	var oak := FoliageMaterial.prepare_tree_mesh(oak_source, "VEG_Tree_Oak_A") as ArrayMesh
	check(oak != null and oak.get_surface_count() == 2, "prepared oak keeps bark and foliage only (%d surfaces)" % (oak.get_surface_count() if oak != null else 0))
	var leaf: ShaderMaterial = null
	var bark: StandardMaterial3D = null
	for index in oak.get_surface_count():
		var material := oak.surface_get_material(index)
		if material is ShaderMaterial:
			leaf = material as ShaderMaterial
		elif material is StandardMaterial3D:
			bark = material as StandardMaterial3D
	check(leaf != null and leaf.shader != null and leaf.shader.resource_path == "res://shaders/foliage.gdshader",
		"the leaf surface uses the wind foliage shader")
	check(bark != null and bark.normal_texture != null, "the bark surface keeps its imported triplanar material")
	check(approx(float(leaf.get_shader_parameter("tint_strength")), 1.0) and approx(float(leaf.get_shader_parameter("snow_cap")), FoliageMaterial.LEAF_SNOW_CAP),
		"deciduous leaves follow the season tint and hold moderate snow")
	check(FoliageMaterial.prepare_tree_mesh(oak_source, "VEG_Tree_Oak_A") == oak, "prepared tree meshes are cached")
	var pine_source := StageBuilder.load_mesh("res://assets/models/VEG_Tree_Pine_A.glb")
	var pine := FoliageMaterial.prepare_tree_mesh(pine_source, "VEG_Tree_Pine_A")
	var pine_leaf: ShaderMaterial = null
	for index in pine.get_surface_count():
		if pine.surface_get_material(index) is ShaderMaterial:
			pine_leaf = pine.surface_get_material(index) as ShaderMaterial
	check(pine_leaf != null and approx(float(pine_leaf.get_shader_parameter("tint_strength")), FoliageMaterial.EVERGREEN_TINT)
		and approx(float(pine_leaf.get_shader_parameter("snow_cap")), FoliageMaterial.EVERGREEN_SNOW_CAP),
		"evergreen pines keep most of their colour and hold more snow")
	# Grass mesh: six blades x (4 verts + tip) = 30 vertices, 18 triangles, normals up.
	var grass := FoliageMaterial.grass_mesh()
	var arrays := grass.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	check(vertices.size() == FoliageMaterial.GRASS_BLADES * 5 and indices.size() == FoliageMaterial.GRASS_BLADES * 9,
		"the grass tuft mesh has %d vertices and %d triangles" % [vertices.size(), indices.size() / 3])
	check(normals[0].y > 0.99 and normals[normals.size() - 1].y > 0.99, "grass normals point up for soft ground lighting")
	var grass_material := FoliageMaterial.grass_material()
	check(grass_material.shader != null and grass_material.shader.resource_path == "res://shaders/grass.gdshader"
		and approx(float(grass_material.get_shader_parameter("blade_height")), FoliageMaterial.GRASS_HEIGHT),
		"the grass material uses the grass shader with the tuft height")
	# Climate updates reach every leaf material and the grass material.
	FoliageMaterial.set_climate(Color(1.2, 0.8, 0.4), 1.5, 0.6)
	var climate := FoliageMaterial.climate()
	check(approx(float(leaf.get_shader_parameter("wind_strength")), FoliageMaterial.LEAF_WIND * 1.5)
		and approx(float(pine_leaf.get_shader_parameter("wind_strength")), FoliageMaterial.EVERGREEN_WIND * 1.5),
		"set_climate scales the wind strength of every leaf material")
	check(leaf.get_shader_parameter("season_tint") == Color(1.2, 0.8, 0.4) and approx(float(leaf.get_shader_parameter("snow_amount")), 0.6)
		and grass_material.get_shader_parameter("season_tint") == Color(1.2, 0.8, 0.4),
		"set_climate feeds season tint and snow to leaves and grass")
	check(climate["wind"] == 1.5 and climate["snow_cover"] == 0.6, "climate state is readable")
	FoliageMaterial.set_climate(Color(1, 1, 1), 0.6, 0.0)
	# Village decor: grass node, prepared trees, quality scaling.
	var weather := WeatherController.new()
	root.add_child(weather)
	weather.setup(1)
	weather.set_weather(WeatherController.CLEAR, "SPRING")
	var world := Node3D.new()
	root.add_child(world)
	await process_frame
	StageBuilder.setup_environment(world)
	var env := (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun := world.get_node("Sun") as DirectionalLight3D
	var decor := WorldDecor.new()
	world.add_child(decor)
	decor.setup(weather, env, sun)
	decor.apply_quality(2)
	var grass_node := decor.get_node_or_null("Grass") as MultiMeshInstance3D
	check(grass_node != null and grass_node.multimesh.instance_count == WorldDecor.GRASS_COUNTS[2],
		"High quality plants %d wind grass tufts in the village" % WorldDecor.GRASS_COUNTS[2])
	check(grass_node != null and grass_node.material_override == grass_material and grass_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"village grass uses the grass shader and casts no shadows")
	check(grass_node != null and grass_node.multimesh.use_colors, "village grass carries per-tuft colour variation")
	var trees_ok := true
	for child in decor.get_children():
		if child is MultiMeshInstance3D and str(child.name).begins_with("Trees_"):
			var mm := (child as MultiMeshInstance3D).multimesh
			if not mm.use_colors or mm.mesh.get_surface_count() != 2:
				trees_ok = false
	check(trees_ok, "village trees use prepared bark+foliage meshes with per-instance colours")
	decor.apply_quality(0)
	check(decor.get_node_or_null("Grass") == null, "Low quality removes the village grass tufts")
	decor.apply_quality(2)
	world.free()
	weather.free()


# ------------------------------------------------------------------ G4 sky, environment, day cycle, torches

func test_sky_environment_and_day_cycle() -> void:
	check(shader_exists("res://shaders/sky.gdshader"), "G4 sky shader loads")
	check(shader_exists("res://shaders/flame.gdshader"), "G4 flame shader loads")
	var world := Node3D.new()
	root.add_child(world)
	StageBuilder.setup_environment(world)
	var env := (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun := world.get_node("Sun") as DirectionalLight3D
	var sky_material := StageBuilder.sky_material(env)
	check(sky_material != null and sky_material.shader != null and sky_material.shader.resource_path == "res://shaders/sky.gdshader",
		"the environment uses the procedural sky shader")
	check(env.glow_enabled and env.glow_hdr_threshold >= 1.0 and env.glow_intensity > 0.0,
		"glow is enabled with a high threshold for fire, torches and glints only")
	check(env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH and env.adjustment_enabled,
		"depth fog and colour adjustments stay on (no volumetric fog)")
	check(sun.shadow_enabled and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		and sun.directional_shadow_split_1 < sun.directional_shadow_split_2
		and sun.directional_shadow_split_2 < sun.directional_shadow_split_3,
		"the sun uses four cascaded shadow splits with increasing ranges")
	var weather := WeatherController.new()
	root.add_child(weather)
	weather.setup(1)
	weather.set_weather(WeatherController.CLEAR, "SPRING")
	var cycle := DayCycle.new()
	cycle.setup(weather, env, sun)
	cycle.apply(100.0)
	check(cycle.phase == "day" and cycle.night_factor < 0.01, "daytime has no night factor")
	var day_zenith: Color = sky_material.get_shader_parameter("zenith_color")
	var day_sun_energy: float = float(sky_material.get_shader_parameter("sun_energy"))
	var to_sun: Vector3 = sky_material.get_shader_parameter("sun_direction")
	check(to_sun.distance_to(sun.transform.basis.z) < 0.001 and approx(to_sun.length(), 1.0, 0.01),
		"the sky sun direction follows the sun light")
	check(day_sun_energy > 0.9, "the sky sun energy is full in daylight (%.2f)" % day_sun_energy)
	cycle.apply(170.0)
	check(cycle.phase == "night" and cycle.night_factor > 0.95, "night reaches a full night factor (%.2f)" % cycle.night_factor)
	var night_zenith: Color = sky_material.get_shader_parameter("zenith_color")
	check(night_zenith.get_luminance() < day_zenith.get_luminance() * 0.35, "the night sky is much darker than the day sky")
	check(float(sky_material.get_shader_parameter("sun_energy")) < 0.5, "the night sky dims the sun disc and glow")
	check(float(sky_material.get_shader_parameter("night_factor")) > 0.95, "the sky shader receives the night factor (stars, dim clouds)")
	cycle.apply(0.0)
	var dawn_night := cycle.night_factor
	check(dawn_night > 0.05 and dawn_night < 0.5, "dawn is in between day and night (%.2f)" % dawn_night)
	check(sky_material.get_shader_parameter("haze_color") == cycle.fog_color, "the sky haze follows the day-cycle fog tint")
	# Night torches: quality-scaled lights and flames driven by the night factor.
	var lights := NightLights.new()
	root.add_child(lights)
	lights.setup(2)
	check(lights.total_points() == NightLights.POINTS.size() and lights.active_light_count() == NightLights.LIGHT_COUNTS[2],
		"High quality lights %d of %d torch points" % [lights.active_light_count(), lights.total_points()])
	lights.set_night(1.0)
	check(lights.is_lit(), "torches light up at night")
	var first_light := lights.get_node("TorchLight_0") as OmniLight3D
	var first_flame := lights.get_node("TorchFlame_0") as MeshInstance3D
	check(first_light.visible and first_light.light_energy > 1.0 and first_light.light_color.r > first_light.light_color.b,
		"the first torch casts a warm light at night")
	check(first_flame.visible and first_flame.material_override is ShaderMaterial
		and (first_flame.material_override as ShaderMaterial).shader.resource_path == "res://shaders/flame.gdshader",
		"the first torch shows its billboard flame")
	lights.set_night(0.0)
	check(not lights.is_lit() and not first_light.visible and not first_flame.visible and first_light.light_energy == 0.0,
		"torches go dark in daylight")
	lights.apply_quality(0)
	check(lights.active_light_count() == NightLights.LIGHT_COUNTS[0], "Low quality keeps only %d torch lights" % NightLights.LIGHT_COUNTS[0])
	lights.apply_quality(3)
	check(lights.active_light_count() == NightLights.LIGHT_COUNTS[3], "Ultra quality lights all %d torch points" % NightLights.LIGHT_COUNTS[3])
	lights.free()
	weather.free()
	world.free()


# ------------------------------------------------------------------ G5 weather wiring + G6 water

func test_weather_and_water() -> void:
	var weather := WeatherController.new()
	root.add_child(weather)
	weather.setup(1)
	var world := Node3D.new()
	root.add_child(world)
	await process_frame
	StageBuilder.setup_environment(world)
	var env := (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun := world.get_node("Sun") as DirectionalLight3D
	var terrain := TerrainRegion.new()
	terrain.name = "TerrainRegion"
	world.add_child(terrain)
	terrain.setup(1)
	var decor := WorldDecor.new()
	world.add_child(decor)
	decor.setup(weather, env, sun)
	decor.apply_quality(2)
	var sky_material := StageBuilder.sky_material(env)
	var pond_material := decor.pond_water_material
	check(pond_material != null and approx(float(pond_material.get_shader_parameter("disc_radius")), WorldDecor.POND_RADIUS),
		"the pond water material knows its disc radius")
	check(pond_material.get_shader_parameter("foam_color") is Color and pond_material.get_shader_parameter("reflection_color") is Color,
		"the water shader carries foam and reflection colours (G6)")
	weather.set_weather(WeatherController.CLEAR, "SPRING")
	decor.apply_weather()
	check(approx(float(sky_material.get_shader_parameter("cloud_cover")), WorldDecor.WEATHER_CLOUDS[&"CLEAR"]),
		"clear weather gives a light cloud cover")
	check(approx(float(FoliageMaterial.climate()["wind"]), WorldDecor.WEATHER_WIND[&"CLEAR"]), "clear weather sets a light wind")
	check(FoliageMaterial.climate()["season_tint"] == WorldDecor.SEASON_FOLIAGE["SPRING"], "spring foliage tint is applied")
	check(terrain.ground_material.get_shader_parameter("season_tint") == decor.terrain_region.ground_material.get_shader_parameter("season_tint")
		and terrain.ground_material.get_shader_parameter("season_tint") != TerrainRegion.GRASS_COLOR,
		"the terrain receives the spring season tint")
	check(approx(float(terrain.ground_material.get_shader_parameter("wetness")), 0.0), "clear spring weather leaves the ground dry")
	check(not decor.snow_plane.visible, "the flat snow cover plane stays hidden while the terrain shader handles snow")
	weather.set_weather(WeatherController.HEAVY_RAIN, "SPRING")
	decor.apply_weather()
	check(approx(float(sky_material.get_shader_parameter("cloud_cover")), WorldDecor.WEATHER_CLOUDS[&"HEAVY_RAIN"]),
		"heavy rain brings near-full cloud cover")
	check(approx(float(FoliageMaterial.climate()["wind"]), WorldDecor.WEATHER_WIND[&"HEAVY_RAIN"]), "heavy rain raises the wind")
	check(approx(float(terrain.ground_material.get_shader_parameter("wetness")), 1.0), "heavy rain wets the terrain shader")
	check(approx(float(pond_material.get_shader_parameter("foam_width")), 0.20, 0.001), "rain widens the water foam ring")
	check(decor.rain_particles.emitting and decor.rain_particles.amount > 0, "rain particles emit")
	weather.set_weather(WeatherController.SNOWSTORM, "WINTER")
	weather.set_weather(WeatherController.SNOWSTORM, "WINTER")    # 0.8 + 0.8 -> full snow cover
	decor.apply_weather()
	check(approx(weather.snow_cover, 1.0), "a full snowstorm builds the snow cover to 1.0")
	check(approx(float(sky_material.get_shader_parameter("cloud_cover")), 1.0), "a snowstorm covers the sky completely")
	check(approx(float(FoliageMaterial.climate()["wind"]), WorldDecor.WEATHER_WIND[&"SNOWSTORM"]), "a snowstorm drives the strongest wind")
	check(approx(float(terrain.ground_material.get_shader_parameter("snow_cover")), 1.0), "a snowstorm snows the terrain shader")
	check(approx(float(FoliageMaterial.climate()["snow_cover"]), 1.0) and FoliageMaterial.climate()["season_tint"] == WorldDecor.SEASON_FOLIAGE["WINTER"],
		"a snowstorm dusts the foliage and applies the winter tint")
	check(decor.snow_particles.emitting and decor.snow_particles.amount > 0, "snow particles emit")
	weather.set_weather(WeatherController.CLEAR, "AUTUMN")
	decor.apply_weather()
	check(FoliageMaterial.climate()["season_tint"] == WorldDecor.SEASON_FOLIAGE["AUTUMN"]
		and terrain.ground_material.get_shader_parameter("season_tint") == WorldDecor.SEASON_GROUND["AUTUMN"],
		"autumn applies the golden ground and foliage tints")
	# The snow cover plane is only used when there is no terrain region (standalone decor).
	world.remove_child(terrain)
	decor.terrain_region = null
	weather.set_weather(WeatherController.SNOW, "WINTER")
	decor.apply_weather()
	check(decor.snow_plane.visible, "without a terrain region the snow cover plane still shows snow")
	decor.free()
	terrain.free()
	world.free()
	weather.free()


# ------------------------------------------------------------------ G7 VFX and building damage

func test_vfx_and_damage() -> void:
	check(shader_exists("res://shaders/damage_overlay.gdshader"), "G7 damage overlay shader loads")
	var fire := BattleVfx.fire(Vector3.ZERO, 1.0)
	var fire_small := BattleVfx.fire(Vector3.ZERO, 0.5)
	check(fire is CPUParticles3D and fire.amount > 0 and fire.color_ramp != null and fire.mesh is QuadMesh,
		"fire is a CPUParticles3D with a colour ramp and billboard quad")
	check(fire_small.amount < fire.amount, "the fire emitter scales its particle count")
	var smoke := BattleVfx.smoke(Vector3.ZERO)
	check(smoke is CPUParticles3D and smoke.amount > 0 and smoke.lifetime > fire.lifetime, "smoke is a longer-lived emitter than fire")
	var sparks := BattleVfx.sparks(Vector3.ZERO)
	check(sparks is CPUParticles3D and sparks.amount > 0 and sparks.gravity.y < -5.0, "sparks fall under gravity")
	var dust := BattleVfx.dust(Vector3.ZERO)
	check(dust is CPUParticles3D and dust.amount > 0, "dust is a CPUParticles3D")
	fire.free()
	fire_small.free()
	smoke.free()
	sparks.free()
	dust.free()
	# Building damage: overlay, debris and smoke follow the damage value.
	var holder := Node3D.new()
	root.add_child(holder)
	await process_frame
	StageBuilder.spawn_model(holder, "BLD_House_L2", Vector2.ZERO, 0.0)
	var house := holder.get_node("BLD_House_L2") as Node3D
	BuildingDamage.apply(house, 0.25)
	check(approx(BuildingDamage.damage_of(house), 0.25), "light damage is stored on the overlay material")
	var overlay_ok := true
	var mesh_count := 0
	for node in house.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.get_parent() != null and str(mesh.get_parent().name) == "LOD1":
			continue
		mesh_count += 1
		if not (mesh.material_overlay is ShaderMaterial) or (mesh.material_overlay as ShaderMaterial).shader.resource_path != "res://shaders/damage_overlay.gdshader":
			overlay_ok = false
	check(mesh_count > 0 and overlay_ok, "light damage puts the soot/crack overlay on every building mesh (%d meshes)" % mesh_count)
	check(not BuildingDamage.has_debris(house) and not BuildingDamage.has_smoke(house), "light damage adds no debris or smoke")
	BuildingDamage.apply(house, 0.6)
	check(BuildingDamage.has_debris(house) and not BuildingDamage.has_smoke(house), "heavy damage adds rubble debris but no fire yet")
	var debris := house.get_node("DamageDebris")
	check(debris.get_child_count() == BuildingDamage.DEBRIS_COUNT, "rubble debris holds %d chunks" % BuildingDamage.DEBRIS_COUNT)
	BuildingDamage.apply(house, 0.9)
	check(BuildingDamage.has_smoke(house) and house.get_node_or_null("DamageFire") != null, "near-ruined buildings burn and smoke")
	BuildingDamage.apply(house, 0.9)
	check(house.find_children("DamageSmoke", "", true, false).size() == 1, "re-applying damage does not duplicate the smoke emitter")
	BuildingDamage.apply(house, 0.02)
	check(not BuildingDamage.has_debris(house) and not BuildingDamage.has_smoke(house) and BuildingDamage.damage_of(house) < 0.1
		and (house.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_overlay == null,
		"a repaired building loses overlay, debris and smoke")
	holder.free()


# ------------------------------------------------------------------ G12 camera

func test_camera() -> void:
	var world := Node3D.new()
	root.add_child(world)
	await process_frame
	var camera := IsometricCamera.new()
	world.add_child(camera)
	check(camera.camera_distance_for(34.0) >= IsometricCamera.CAMERA_DISTANCE - 0.01, "the camera keeps its minimum distance at the default view")
	check(camera.camera_distance_for(100.0) >= 100.0 * IsometricCamera.DISTANCE_PER_VIEW, "the camera distance grows with the view")
	check(camera.camera_distance_for(100.0) > camera.camera_distance_for(50.0) and camera.camera_distance_for(50.0) > camera.camera_distance_for(20.0),
		"the camera distance is monotonic in the view size")
	camera.target = Vector3.ZERO
	camera.view_size = 100.0
	camera._apply()
	var expected_distance := camera.camera_distance_for(100.0)
	check(camera.global_position.distance_to(Vector3.ZERO) > expected_distance - 0.5
		and camera.global_position.distance_to(Vector3.ZERO) < expected_distance + 0.5,
		"the camera sits at the zoom-dependent distance for view 100 (%.1f m)" % camera.global_position.distance_to(Vector3.ZERO))
	check(approx(camera.size, 100.0), "the orthographic size follows the view size")
	# Smoothing: a new target is approached over frames, not snapped.
	camera.view_size = 34.0
	camera.target = Vector3.ZERO
	camera._apply()
	camera.target = Vector3(12.0, 0.0, 0.0)
	camera._process(0.016)
	var partial := camera.smoothed_target()
	check(partial.x > 0.1 and partial.x < 11.5, "a new target is eased, not snapped (x = %.2f after one frame)" % partial.x)
	for frame in 120:
		camera._process(0.016)
	check(camera.smoothed_target().distance_to(Vector3(12.0, 0.0, 0.0)) < 0.05, "the camera converges on the target")
	# Terrain follow: the camera target rises with the hills.
	var terrain := TerrainRegion.new()
	terrain.name = "TerrainRegion"
	world.add_child(terrain)
	terrain.setup(1)
	var hill := Vector2.ZERO
	for gx in range(-128, 129, 6):
		for gz in range(-128, 129, 6):
			if terrain.height_at(float(gx), float(gz)) > 2.0:
				hill = Vector2(gx, gz)
				break
		if hill != Vector2.ZERO:
			break
	var hill_height := terrain.height_at(hill.x, hill.y)
	camera.target = Vector3(hill.x, 0.0, hill.y)
	camera._apply()
	check(hill != Vector2.ZERO and approx(camera.target.y, hill_height, 0.01) and camera.target.y > 2.0,
		"the camera target follows the terrain height on the hills (%.2f m at %s)" % [camera.target.y, str(hill)])
	world.free()


# ------------------------------------------------------------------ main scene integration

func test_main_scene() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	var decor := scene.get_node_or_null("WorldDecor") as WorldDecor
	check(decor != null and decor.night_lights != null and decor.night_lights.total_points() == NightLights.POINTS.size(),
		"the main scene builds the night torch set")
	check(decor != null and decor.sky_material != null, "the main scene feeds the sky shader from the decor")
	check(decor != null and decor.get_node_or_null("ChimneySmoke_Bakery") != null and decor.get_node_or_null("ChimneySmoke_Smithy") != null,
		"the bakery and smithy carry chimney smoke plumes")
	var houses: Array = scene.get("_house_nodes")
	check(houses != null and houses.size() == 6, "the main scene records its six house models (%d)" % (houses.size() if houses != null else 0))
	var society := scene.get("society") as PopulationManager
	var ids: Array[int] = []
	for household_id in society.households:
		ids.append(int(household_id))
	ids.sort()
	society.households[ids[0]].house_condition = 0.2
	scene.call("_update_house_damage")
	var first_house := houses[0] as Node3D
	check(approx(BuildingDamage.damage_of(first_house), 0.8, 0.01) and BuildingDamage.has_smoke(first_house),
		"a worn household shows burning damage on its house model")
	check(not BuildingDamage.has_debris(houses[1] as Node3D) and BuildingDamage.damage_of(houses[1] as Node3D) < 0.01,
		"healthy households keep their houses clean")
	society.households[ids[0]].house_condition = 1.0
	scene.call("_update_house_damage")
	check(not BuildingDamage.has_smoke(first_house) and BuildingDamage.damage_of(first_house) < 0.01,
		"a repaired household clears the damage visuals")
	var camera := scene.get_node("IsometricCamera") as IsometricCamera
	var day_cycle := scene.get_node("DayCycle") as DayCycle
	check(camera != null and day_cycle != null and camera.camera_distance_for(100.0) > 130.0,
		"the main camera uses the zoom-dependent distance")
	scene.queue_free()
	await process_frame


func _init() -> void:
	await test_terrain_shader()
	await test_foliage_and_grass()
	await test_sky_environment_and_day_cycle()
	await test_weather_and_water()
	await test_vfx_and_damage()
	await test_camera()
	await test_main_scene()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
