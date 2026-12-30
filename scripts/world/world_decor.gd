class_name WorldDecor
extends Node3D
## M06 environment prototype: extra town buildings (church, school, healer, market, smithy,
## builder yard, guard keep, mill, bakery), forest ring, grass, rocks, pond, roads, snow
## cover, rain/snow particles, weather visuals and Low/Medium/High/Ultra quality presets.
## Visual only: never changes simulation state.

const QUALITY_NAMES: Array[String] = ["Low", "Medium", "High", "Ultra"]
const TREE_COUNTS: Array[int] = [14, 28, 44, 60]
const GRASS_COUNTS: Array[int] = [0, 420, 950, 1700]
const PARTICLE_FACTORS: Array[float] = [0.4, 0.7, 1.0, 1.25]
const SHADOW_DISTANCES: Array[float] = [0.0, 80.0, 110.0, 140.0]
const SHADOW_SPLIT_1: Array[float] = [0.06, 0.08, 0.08, 0.10]
const SHADOW_SPLIT_2: Array[float] = [0.18, 0.20, 0.22, 0.24]
const SHADOW_SPLIT_3: Array[float] = [0.45, 0.48, 0.50, 0.55]
const GLOW_INTENSITY: Array[float] = [0.0, 0.25, 0.35, 0.45]
const RAIN_BASE := 520
const SNOW_BASE := 360
const TREE_MODELS: Array[String] = ["VEG_Tree_Oak_A", "VEG_Tree_Pine_A", "VEG_Tree_Birch_A"]
## Graphics upgrade G1/G2/G4/G5: season multiplier for the terrain shader layers, season
## tint for the foliage, and per-weather cloud cover and wind for the sky and vegetation.
const SEASON_GROUND: Dictionary = {
	"SPRING": Color(0.96, 1.04, 0.90), "SUMMER": Color(1.06, 1.02, 0.86),
	"AUTUMN": Color(1.14, 0.92, 0.56), "WINTER": Color(0.80, 0.85, 0.92),
}
const SEASON_FOLIAGE: Dictionary = {
	"SPRING": Color(0.88, 1.00, 0.80), "SUMMER": Color(1.00, 1.00, 0.90),
	"AUTUMN": Color(1.22, 0.80, 0.36), "WINTER": Color(0.76, 0.74, 0.66),
}
const WEATHER_CLOUDS: Dictionary = {
	&"CLEAR": 0.15, &"CLOUDY": 0.60, &"RAIN": 0.85, &"HEAVY_RAIN": 0.96,
	&"FOG": 0.50, &"SNOW": 0.85, &"SNOWSTORM": 1.0,
}
const WEATHER_WIND: Dictionary = {
	&"CLEAR": 0.55, &"CLOUDY": 0.75, &"RAIN": 0.95, &"HEAVY_RAIN": 1.30,
	&"FOG": 0.30, &"SNOW": 0.85, &"SNOWSTORM": 1.65,
}

const EXTRA_BUILDINGS: Array[Dictionary] = [
	{"model": "BLD_Church_L2", "pos": Vector2(-2, -27), "yaw": 0.0},
	{"model": "BLD_School_L1", "pos": Vector2(16, 16), "yaw": 0.0},
	{"model": "BLD_Healer_L1", "pos": Vector2(-20, 16), "yaw": 0.0},
	{"model": "BLD_Market_L2", "pos": Vector2(26, -2), "yaw": 0.0},
	{"model": "BLD_Smithy_L1", "pos": Vector2(19, -21), "yaw": 0.0},
	{"model": "BLD_Builder_L1", "pos": Vector2(-12, -21), "yaw": 0.0},
	{"model": "BLD_Guard_L2", "pos": Vector2(5, -11), "yaw": 0.0},
	{"model": "BLD_Mill_L2", "pos": Vector2(-44, -6), "yaw": 0.0},
	{"model": "BLD_Bakery_L1", "pos": Vector2(28, 26), "yaw": 0.0},
]
const HOUSE_CENTERS: Array[Vector2] = [
	Vector2(-12, 6), Vector2(0, 12), Vector2(12, 6), Vector2(14, -8), Vector2(-14, -8),
	Vector2(-26, 2), Vector2(28, -14), Vector2(-28, -14),
]
const FIELD_CENTERS: Array[Vector2] = [
	Vector2(-24, 22), Vector2(-10, 26), Vector2(6, 24), Vector2(22, 20), Vector2(-38, 10),
	Vector2(34, 6), Vector2(6, 40),
]
const POND_CENTER := Vector2(-40, -26)
const POND_RADIUS := 5.5
const ROADS: Array = [
	[Vector2(-24, -16.5), Vector2(24, -16.5)],
	[Vector2(-24, -16.5), Vector2(-34.0, -20.5)],
	[Vector2(0, 0), Vector2(-1, -16.5)],
]
const ROCK_SPOTS: Array[Vector2] = [
	Vector2(-34, 18), Vector2(-36, 16.5), Vector2(38, 12), Vector2(36, 14),
	Vector2(-30, -30), Vector2(-31.5, -29), Vector2(40, -20), Vector2(20, 34),
]

var weather: WeatherController = null
var env: Environment = null
var sun: DirectionalLight3D = null
## S13 procedural terrain region (optional): receives the season tint and quality changes.
var terrain_region: TerrainRegion = null
var quality: int = 2
var ground_material: StandardMaterial3D = null
var snow_material: StandardMaterial3D = null
var snow_plane: MeshInstance3D = null
var rain_particles: CPUParticles3D = null
var snow_particles: CPUParticles3D = null
## Graphics upgrade G4: sky shader material, torches for the night and the pond water material.
var sky_material: ShaderMaterial = null
var night_lights: NightLights = null
var pond_water_material: ShaderMaterial = null
var _tree_nodes: Array[MultiMeshInstance3D] = []
var _grass_node: MultiMeshInstance3D = null
var _grass_mesh: Mesh = null
var _smoke_plumes: Array[CPUParticles3D] = []


func setup(weather_ref: WeatherController, env_ref: Environment, sun_ref: DirectionalLight3D) -> void:
	weather = weather_ref
	env = env_ref
	sun = sun_ref
	sky_material = StageBuilder.sky_material(env)
	var parent := get_parent()
	if parent != null:
		terrain_region = parent.get_node_or_null("TerrainRegion") as TerrainRegion
	_place_extra_buildings()
	_build_roads()
	_build_pond()
	_build_rocks()
	_build_grass_mesh()
	_build_snow_cover()
	_build_particles()
	_build_smoke_plumes()
	night_lights = NightLights.new()
	night_lights.name = "NightLights"
	add_child(night_lights)
	night_lights.setup(quality)
	_capture_ground()
	apply_quality(quality)
	apply_weather()


func _capture_ground() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var ground := parent.get_node_or_null("Ground") as MeshInstance3D
	if ground != null and ground.mesh != null and ground.mesh.surface_get_material(0) is StandardMaterial3D:
		ground_material = ground.mesh.surface_get_material(0) as StandardMaterial3D


func _place_extra_buildings() -> void:
	for entry in EXTRA_BUILDINGS:
		StageBuilder.spawn_model(self, str(entry["model"]), entry["pos"], float(entry["yaw"]))


func _build_roads() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.36, 0.29, 0.20)
	material.roughness = 1.0
	for segment in ROADS:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var delta := b - a
		var length := delta.length()
		if length < 0.01:
			continue
		var mesh := BoxMesh.new()
		mesh.size = Vector3(length, 0.04, 1.7)
		mesh.material = material
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = Vector3((a.x + b.x) * 0.5, 0.03, (a.y + b.y) * 0.5)
		node.rotation.y = atan2(-delta.y, delta.x)
		node.name = "Road"
		add_child(node)


func _build_pond() -> void:
	var rim_material := StandardMaterial3D.new()
	rim_material.albedo_color = Color(0.42, 0.38, 0.28)
	rim_material.roughness = 1.0
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = POND_RADIUS + 0.7
	rim_mesh.bottom_radius = POND_RADIUS + 0.9
	rim_mesh.height = 0.04
	rim_mesh.radial_segments = 24
	rim_mesh.material = rim_material
	var rim := MeshInstance3D.new()
	rim.name = "PondRim"
	rim.mesh = rim_mesh
	rim.position = Vector3(POND_CENTER.x, 0.015, POND_CENTER.y)
	add_child(rim)

	# S13: animated water shader shared with the region lake (WaterMaterial); G6 adds radial
	# depth, fresnel reflection and shoreline foam.
	var water_mesh := CylinderMesh.new()
	water_mesh.top_radius = POND_RADIUS
	water_mesh.bottom_radius = POND_RADIUS
	water_mesh.height = 0.04
	water_mesh.radial_segments = 24
	pond_water_material = WaterMaterial.make(Color(0.06, 0.19, 0.28, 0.94), Color(0.20, 0.44, 0.50, 0.90), 0.6, POND_RADIUS)
	water_mesh.material = pond_water_material
	var water := MeshInstance3D.new()
	water.name = "PondWater"
	water.mesh = water_mesh
	water.position = Vector3(POND_CENTER.x, 0.035, POND_CENTER.y)
	add_child(water)


func _build_rocks() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.42, 0.40, 0.37)
	material.roughness = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for spot in ROCK_SPOTS:
		var mesh := SphereMesh.new()
		mesh.radius = 0.75
		mesh.height = 1.1
		mesh.radial_segments = 7
		mesh.rings = 4
		mesh.material = material
		var rock := MeshInstance3D.new()
		rock.name = "Rock"
		rock.mesh = mesh
		var scale_factor := rng.randf_range(0.7, 1.3)
		rock.scale = Vector3(scale_factor * rng.randf_range(1.0, 1.5), scale_factor * 0.7,
			scale_factor * rng.randf_range(0.8, 1.2))
		rock.position = Vector3(spot.x, 0.22 * scale_factor, spot.y)
		rock.rotation.y = rng.randf_range(0.0, TAU)
		add_child(rock)


func _build_grass_mesh() -> void:
	## G2: procedural wind-swept grass tufts (six tapered blades per tuft) instead of the
	## old flat prism, shaded by FoliageMaterial.grass_material().
	_grass_mesh = FoliageMaterial.grass_mesh()


func _build_snow_cover() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(170.0, 170.0)
	snow_material = StandardMaterial3D.new()
	snow_material.albedo_color = Color(0.92, 0.94, 0.97, 0.0)
	snow_material.roughness = 1.0
	snow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	plane.material = snow_material
	snow_plane = MeshInstance3D.new()
	snow_plane.name = "SnowCover"
	snow_plane.mesh = plane
	snow_plane.position = Vector3(0.0, 0.06, 8.0)
	snow_plane.visible = false
	add_child(snow_plane)


func _build_particles() -> void:
	rain_particles = CPUParticles3D.new()
	rain_particles.name = "Rain"
	rain_particles.amount = RAIN_BASE
	rain_particles.lifetime = 0.8
	rain_particles.preprocess = 0.4
	rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents = Vector3(32.0, 0.5, 32.0)
	rain_particles.position = Vector3(0.0, 26.0, 8.0)
	rain_particles.direction = Vector3(0.12, -1.0, 0.05)
	rain_particles.spread = 4.0
	rain_particles.gravity = Vector3(0.0, -38.0, 0.0)
	rain_particles.initial_velocity_min = 22.0
	rain_particles.initial_velocity_max = 28.0
	var rain_mesh := QuadMesh.new()
	rain_mesh.size = Vector2(0.025, 0.55)
	var rain_material := StandardMaterial3D.new()
	rain_material.albedo_color = Color(0.72, 0.80, 0.92, 0.55)
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mesh.material = rain_material
	rain_particles.mesh = rain_mesh
	rain_particles.emitting = false
	rain_particles.visibility_range_end = 120.0
	add_child(rain_particles)

	snow_particles = CPUParticles3D.new()
	snow_particles.name = "Snow"
	snow_particles.amount = SNOW_BASE
	snow_particles.lifetime = 5.0
	snow_particles.preprocess = 2.0
	snow_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow_particles.emission_box_extents = Vector3(32.0, 1.0, 32.0)
	snow_particles.position = Vector3(0.0, 24.0, 8.0)
	snow_particles.direction = Vector3(0.2, -1.0, 0.0)
	snow_particles.spread = 25.0
	snow_particles.gravity = Vector3(0.0, -1.6, 0.0)
	snow_particles.initial_velocity_min = 1.5
	snow_particles.initial_velocity_max = 3.0
	snow_particles.scale_amount_min = 0.6
	snow_particles.scale_amount_max = 1.2
	var snow_mesh := QuadMesh.new()
	snow_mesh.size = Vector2(0.12, 0.12)
	var snow_particle_material := StandardMaterial3D.new()
	snow_particle_material.albedo_color = Color(0.95, 0.97, 1.0, 0.9)
	snow_particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	snow_particle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	snow_mesh.material = snow_particle_material
	snow_particles.mesh = snow_mesh
	snow_particles.emitting = false
	snow_particles.visibility_range_end = 120.0
	add_child(snow_particles)


func _build_smoke_plumes() -> void:
	## G7: steady chimney smoke for the bakery and the smithy (hidden on Low quality).
	_smoke_plumes.clear()
	var entries: Array[Dictionary] = [
		{"name": "ChimneySmoke_Bakery", "pos": Vector3(28.0, 4.6, 24.6)},
		{"name": "ChimneySmoke_Smithy", "pos": Vector3(19.0, 4.4, -19.4)},
	]
	for entry in entries:
		var plume := BattleVfx.smoke(entry["pos"], 0.45)
		plume.name = entry["name"]
		plume.amount = 26
		plume.lifetime = 4.0
		plume.visibility_range_end = 90.0
		add_child(plume)
		_smoke_plumes.append(plume)


# ------------------------------------------------------------------ weather and quality

func apply_weather() -> void:
	## Graphics upgrade G5: feeds the weather and season to every visual system — fog, sun,
	## cloud cover and wind, terrain tint/wetness/snow, foliage tint/wind/snow, water foam,
	## the snow cover plane and the rain/snow particles.
	if weather == null:
		return
	var profile := weather.profile()
	var cloud_cover := float(WEATHER_CLOUDS.get(weather.current_weather, 0.3))
	var wind := float(WEATHER_WIND.get(weather.current_weather, 0.6))
	if env != null:
		env.fog_density = float(profile["fog_density"])
		env.fog_light_color = profile["fog_color"]
		env.ambient_light_energy = float(profile["ambient_energy"])
	if sun != null:
		sun.light_energy = float(profile["sun_energy"])
	var season_tint: Color = SEASON_GROUND.get(weather.current_season, SEASON_GROUND["SPRING"])
	var tinted: Color = season_tint.lerp(season_tint.darkened(0.15), weather.wetness * 0.4)
	if terrain_region != null:
		terrain_region.set_ground_tint(tinted)
		terrain_region.set_weather(weather.wetness, weather.snow_cover)
	var foliage_tint: Color = SEASON_FOLIAGE.get(weather.current_season, SEASON_FOLIAGE["SPRING"])
	FoliageMaterial.set_climate(foliage_tint, wind, weather.snow_cover)
	if sky_material != null:
		sky_material.set_shader_parameter("cloud_cover", cloud_cover)
		sky_material.set_shader_parameter("cloud_speed", 0.008 + 0.02 * wind)
		sky_material.set_shader_parameter("haze_color", profile["fog_color"])
		sky_material.set_shader_parameter("haze_strength", clampf(float(profile["fog_density"]) * 0.6, 0.15, 0.75))
	if pond_water_material != null:
		WaterMaterial.set_weather(pond_water_material, weather.wetness, weather.snow_cover)
	if terrain_region != null and terrain_region.lake_water() != null and terrain_region.lake_water().mesh != null:
		var lake_material := terrain_region.lake_water().mesh.surface_get_material(0) as ShaderMaterial
		WaterMaterial.set_weather(lake_material, weather.wetness, weather.snow_cover)
	if ground_material != null:
		ground_material.albedo_color = tinted
	if snow_plane != null:
		# G1: the terrain shader snows the real ground (noise, slope-aware); the flat snow
		# cover plane is only used when there is no terrain region to receive the snow.
		var cover := weather.snow_cover
		snow_plane.visible = cover > 0.02 and terrain_region == null
		if snow_material != null:
			snow_material.albedo_color.a = clampf(cover * 0.8, 0.0, 0.85)
	var factor: float = PARTICLE_FACTORS[clampi(quality, 0, 3)]
	if rain_particles != null:
		var rain_amount := float(profile["rain"])
		rain_particles.emitting = rain_amount > 0.0
		if rain_amount > 0.0:
			rain_particles.amount = maxi(1, int(RAIN_BASE * rain_amount * factor))
			rain_particles.direction = Vector3(0.10 + 0.06 * wind, -1.0, 0.05)
	if snow_particles != null:
		var snow_amount := float(profile["snow"])
		snow_particles.emitting = snow_amount > 0.0
		if snow_amount > 0.0:
			snow_particles.amount = maxi(1, int(SNOW_BASE * snow_amount * factor))
			snow_particles.direction = Vector3(0.15 + 0.10 * wind, -1.0, 0.05)


func apply_day(day_cycle: DayCycle) -> void:
	## G4: forwards the day phase to the torches (called every frame by the main scene).
	if night_lights != null and day_cycle != null:
		night_lights.set_night(day_cycle.night_factor)


func apply_quality(level: int) -> void:
	quality = clampi(level, 0, 3)
	_rebuild_trees()
	_rebuild_grass()
	if terrain_region != null:
		terrain_region.apply_quality(quality)
	if sun != null:
		var distance: float = SHADOW_DISTANCES[quality]
		sun.shadow_enabled = distance > 0.0
		if distance > 0.0:
			sun.directional_shadow_max_distance = distance
			sun.directional_shadow_split_1 = SHADOW_SPLIT_1[quality]
			sun.directional_shadow_split_2 = SHADOW_SPLIT_2[quality]
			sun.directional_shadow_split_3 = SHADOW_SPLIT_3[quality]
	if env != null:
		env.glow_enabled = GLOW_INTENSITY[quality] > 0.0
		env.glow_intensity = GLOW_INTENSITY[quality]
	if night_lights != null:
		night_lights.apply_quality(quality)
	for plume in _smoke_plumes:
		plume.emitting = quality >= 1
	apply_weather()


func _is_reserved(pos: Vector2, building_radius: float, field_radius: float) -> bool:
	for center in HOUSE_CENTERS:
		if pos.distance_to(center) < building_radius:
			return true
	for entry in EXTRA_BUILDINGS:
		if pos.distance_to(entry["pos"]) < building_radius:
			return true
	for center in FIELD_CENTERS:
		if pos.distance_to(center) < field_radius:
			return true
	if pos.distance_to(POND_CENTER) < POND_RADIUS + 1.5:
		return true
	return false


func _rebuild_trees() -> void:
	for node in _tree_nodes:
		remove_child(node)
		node.queue_free()
	_tree_nodes.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var count: int = TREE_COUNTS[quality]
	var transforms: Array = [[], [], []]
	var colors: Array = [[], [], []]
	var placed := 0
	var attempts := 0
	while placed < count and attempts < count * 6:
		attempts += 1
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(34.0, 62.0)
		var pos := Vector2(0.0, 6.0) + Vector2(cos(angle), sin(angle)) * radius
		if _is_reserved(pos, 7.0, 6.0):
			continue
		var variant := placed % TREE_MODELS.size()
		var scale_factor := rng.randf_range(0.85, 1.3)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale_factor)
		transforms[variant].append(Transform3D(basis, Vector3(pos.x, 0.0, pos.y)))
		var value := rng.randf_range(0.86, 1.10)
		colors[variant].append(Color(value, value * rng.randf_range(0.95, 1.05), value * rng.randf_range(0.88, 1.02)))
		placed += 1
	for variant in TREE_MODELS.size():
		var entries: Array = transforms[variant]
		if entries.is_empty():
			continue
		var mesh := FoliageMaterial.prepare_tree_mesh(
			StageBuilder.load_mesh("%s%s.glb" % [StageBuilder.MODEL_DIR, TREE_MODELS[variant]]), TREE_MODELS[variant])
		if mesh == null:
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = mesh
		multimesh.instance_count = entries.size()
		for index in entries.size():
			multimesh.set_instance_transform(index, entries[index])
			multimesh.set_instance_color(index, colors[variant][index])
		var node := MultiMeshInstance3D.new()
		node.name = "Trees_%s" % TREE_MODELS[variant]
		node.multimesh = multimesh
		node.visibility_range_end = 130.0
		add_child(node)
		_tree_nodes.append(node)


func _rebuild_grass() -> void:
	## G2: wind-swept grass tufts across the village plateau (density by quality preset).
	if _grass_node != null:
		remove_child(_grass_node)
		_grass_node.queue_free()
		_grass_node = null
	var count: int = GRASS_COUNTS[quality]
	if count <= 0 or _grass_mesh == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _grass_mesh
	var entries: Array[Transform3D] = []
	var colors: Array[Color] = []
	var attempts := 0
	while entries.size() < count and attempts < count * 5:
		attempts += 1
		var angle := rng.randf_range(0.0, TAU)
		var radius := rng.randf_range(4.0, 58.0)
		var pos := Vector2(0.0, 8.0) + Vector2(cos(angle), sin(angle)) * radius
		if _is_reserved(pos, 4.6, 4.0):
			continue
		var scale_factor := rng.randf_range(0.75, 1.55)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale_factor)
		entries.append(Transform3D(basis, Vector3(pos.x, 0.0, pos.y)))
		var value := rng.randf_range(0.85, 1.12)
		colors.append(Color(value, value * rng.randf_range(0.95, 1.05), value * rng.randf_range(0.85, 1.0)))
	multimesh.instance_count = entries.size()
	for index in entries.size():
		multimesh.set_instance_transform(index, entries[index])
		multimesh.set_instance_color(index, colors[index])
	_grass_node = MultiMeshInstance3D.new()
	_grass_node.name = "Grass"
	_grass_node.multimesh = multimesh
	_grass_node.material_override = FoliageMaterial.grass_material()
	_grass_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grass_node.visibility_range_end = 80.0
	add_child(_grass_node)
