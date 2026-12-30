class_name TerrainRegion
extends Node3D
## S13 procedural region (Graphics §9.3, §17) + graphics upgrade G1 (docs/quality/Graphics.md §1):
## a deterministic heightmap terrain split into 4 x 4 chunks with a flat village plateau (all
## buildings, fields, pond, roads and the tree ring sit at y = 0), road corridors cut through
## the hills, a lake basin with an animated water surface, per-chunk MultiMesh trees and rocks
## and region grass. The ground uses `shaders/terrain.gdshader`: vertex-colour layer masks
## (R rock, G sand, B dirt / road corridor, grass base) are blended with world-space noise,
## biome palettes, season tint, wetness and snow cover. Visual only: never changes simulation.

const TERRAIN_SHADER_PATH := "res://shaders/terrain.gdshader"
const MAP_SIZE := 256.0
const HALF := 128.0
const CHUNK_SIZE := 64.0
const CHUNK_CELLS := 32
const CHUNKS_PER_SIDE := 4
## Flat village core: every existing placement (buildings, fields, pond, roads, tree ring) is
## inside this radius, so the terrain is exactly y = 0 there.
const PLATEAU_RADIUS := 66.0
const HILL_BLEND := 28.0
const LAKE_CENTER := Vector2(86.0, 18.0)
const LAKE_RADIUS := 14.0
const LAKE_DEPTH := 3.6
const LAKE_WATER_Y := -1.35
const ROAD_FLAT := 3.0
const ROAD_BLEND := 8.0
## Road paths continuing the village roads (WorldDecor.ROADS) out through the hills.
const ROAD_PATHS: Array = [
	[Vector2(24.0, -16.5), Vector2(58.0, -16.0), Vector2(92.0, -21.0), Vector2(128.0, -18.0)],
	[Vector2(-34.0, -20.5), Vector2(-52.0, -8.0), Vector2(-88.0, -10.0), Vector2(-128.0, -16.0)],
]
## Village pond footprint (matches WorldDecor.POND_CENTER / POND_RADIUS): no dirt track and a
## small sandy shore ring keep the region road mask away from the pond.
const VILLAGE_POND_CENTER := Vector2(-40.0, -26.0)
const VILLAGE_POND_RADIUS := 6.2
const VILLAGE_POND_SHORE := 1.8
const TREE_MODELS: Array[String] = ["VEG_Tree_Oak_A", "VEG_Tree_Pine_A", "VEG_Tree_Birch_A"]
const TREES_PER_CHUNK := 10
const ROCKS_PER_CHUNK := 2
const REGION_GRASS_PER_CHUNK := 22
const TREE_FACTORS: Array[float] = [0.25, 0.5, 0.8, 1.0]
const ROCK_FACTORS: Array[float] = [0.3, 0.6, 0.9, 1.0]
const GRASS_FACTORS: Array[float] = [0.0, 0.45, 0.8, 1.0]
const TREE_RANGES: Array[float] = [90.0, 120.0, 150.0, 180.0]
const GRASS_RANGE := 110.0
const GRASS_INNER_RADIUS := PLATEAU_RADIUS + 1.0
const GRASS_OUTER_RADIUS := 112.0
const GRASS_COLOR := Color(0.38, 0.44, 0.27)
## Biome palettes for the terrain shader (grass, rock, sand, dirt, mud).
const BIOMES: Dictionary = {
	"temperate": {
		"grass_a": Color(0.34, 0.44, 0.24), "grass_b": Color(0.42, 0.47, 0.25), "grass_dry": Color(0.56, 0.53, 0.31),
		"rock_color": Color(0.45, 0.43, 0.40), "rock_dark": Color(0.30, 0.29, 0.27),
		"sand_color": Color(0.72, 0.64, 0.46), "dirt_color": Color(0.40, 0.32, 0.22), "mud_color": Color(0.25, 0.21, 0.16),
	},
	"highland": {
		"grass_a": Color(0.30, 0.38, 0.26), "grass_b": Color(0.37, 0.42, 0.29), "grass_dry": Color(0.50, 0.48, 0.36),
		"rock_color": Color(0.47, 0.46, 0.45), "rock_dark": Color(0.28, 0.28, 0.29),
		"sand_color": Color(0.64, 0.60, 0.52), "dirt_color": Color(0.36, 0.31, 0.25), "mud_color": Color(0.22, 0.20, 0.18),
	},
	"dry": {
		"grass_a": Color(0.50, 0.47, 0.28), "grass_b": Color(0.56, 0.50, 0.30), "grass_dry": Color(0.66, 0.58, 0.36),
		"rock_color": Color(0.56, 0.48, 0.38), "rock_dark": Color(0.38, 0.32, 0.26),
		"sand_color": Color(0.80, 0.70, 0.50), "dirt_color": Color(0.50, 0.40, 0.27), "mud_color": Color(0.32, 0.26, 0.19),
	},
}

var noise: FastNoiseLite = null
var noise_detail: FastNoiseLite = null
var quality: int = 2
var biome: String = "temperate"
var ground_material: ShaderMaterial = null
var ground_tint: Color = GRASS_COLOR
var _chunk_nodes: Array[MeshInstance3D] = []
var _vegetation_nodes: Array[MultiMeshInstance3D] = []
var _tree_meshes: Array[Mesh] = []
var _rock_mesh: Mesh = null
var _tree_total: int = 0
var _rock_total: int = 0
var _grass_node: MultiMeshInstance3D = null
var _grass_total: int = 0
var _lake_water: MeshInstance3D = null
var _backdrop_material: ShaderMaterial = null


func setup(seed_value: int = 1) -> void:
	noise = FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.014
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise_detail = FastNoiseLite.new()
	noise_detail.seed = seed_value + 17
	noise_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise_detail.frequency = 0.05
	_make_material()
	_build_chunks()
	_build_roads()
	_build_lake()
	_build_backdrop()
	apply_quality(quality)


func _make_material() -> void:
	## G1: the ground is a procedural multi-layer shader; the palette comes from the biome.
	ground_material = ShaderMaterial.new()
	if ResourceLoader.exists(TERRAIN_SHADER_PATH):
		ground_material.shader = load(TERRAIN_SHADER_PATH) as Shader
	ground_material.set_shader_parameter("season_tint", ground_tint)
	ground_material.set_shader_parameter("wetness", 0.0)
	ground_material.set_shader_parameter("snow_cover", 0.0)
	set_biome("temperate")


func set_biome(biome_name: String) -> bool:
	## Switches the terrain palette (temperate / highland / dry); unknown names are ignored.
	if ground_material == null or not BIOMES.has(biome_name):
		return false
	biome = biome_name
	var palette: Dictionary = BIOMES[biome_name]
	for key in palette:
		ground_material.set_shader_parameter(key, palette[key])
	return true


func set_weather(wetness: float, snow_cover: float) -> void:
	## G1: rain darkens and glosses the ground; snow settles on flat, high ground.
	if ground_material == null:
		return
	ground_material.set_shader_parameter("wetness", clampf(wetness, 0.0, 1.0))
	ground_material.set_shader_parameter("snow_cover", clampf(snow_cover, 0.0, 1.0))


# ------------------------------------------------------------------ height function

func height_at(x: float, z: float) -> float:
	## Deterministic terrain height: exactly 0 on the village plateau and the road corridors,
	## rolling hills beyond, and a lake basin cut into the eastern hills.
	var p := Vector2(x, z)
	var d := p.length()
	if d <= PLATEAU_RADIUS:
		return 0.0
	var mask := smoothstep(PLATEAU_RADIUS, PLATEAU_RADIUS + HILL_BLEND, d)
	var n := noise.get_noise_2d(x, z) * 0.5 + 0.5
	var nd := noise_detail.get_noise_2d(x, z) * 0.5 + 0.5
	var h := mask * (1.0 + n * 5.4 + nd * 2.0)
	# Hills fall back to y = 0 at the map boundary so the far ground plane joins seamlessly.
	var edge := maxf(absf(x), absf(z))
	h *= 1.0 - smoothstep(HALF - 24.0, HALF, edge)
	var lake_d := p.distance_to(LAKE_CENTER)
	if lake_d < LAKE_RADIUS:
		var cut := 1.0 - smoothstep(LAKE_RADIUS * 0.35, LAKE_RADIUS, lake_d)
		h = lerpf(h, -LAKE_DEPTH, cut)
	var road := road_distance(p)
	if road < ROAD_BLEND:
		if road <= ROAD_FLAT:
			return 0.0
		h *= smoothstep(ROAD_FLAT, ROAD_BLEND, road)
	return h


func road_distance(p: Vector2) -> float:
	## Distance from a ground point to the nearest region road path.
	var best := 1.0e9
	for path in ROAD_PATHS:
		for index in path.size() - 1:
			var a: Vector2 = path[index]
			var b: Vector2 = path[index + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t))
	return best


func _vertex_color(x: float, z: float, h: float, normal: Vector3) -> Color:
	## G1 layer masks for the terrain shader: R = rock, G = sand, B = dirt / road corridor.
	## Grass is the base layer (masks 0,0,0). Steep or high ground turns to rock, the lake
	## shore to sand and the region road corridors to a dirt track.
	var slope := 1.0 - clampf(normal.y, 0.0, 1.0)
	var rock := clampf(slope * 4.5 + maxf(0.0, (h - 4.8) * 0.35), 0.0, 1.0)
	var lake_d := Vector2(x, z).distance_to(LAKE_CENTER)
	var sand := 0.0
	if lake_d < LAKE_RADIUS + 1.5:
		sand = clampf(1.0 - (lake_d - LAKE_RADIUS * 0.8) / (LAKE_RADIUS * 0.35), 0.0, 1.0)
	var pond_d := Vector2(x, z).distance_to(VILLAGE_POND_CENTER)
	if pond_d < VILLAGE_POND_RADIUS + VILLAGE_POND_SHORE:
		sand = maxf(sand, clampf(1.0 - (pond_d - VILLAGE_POND_RADIUS) / VILLAGE_POND_SHORE, 0.0, 1.0))
	var road := road_distance(Vector2(x, z))
	var dirt := 0.0
	if road < ROAD_BLEND and pond_d > VILLAGE_POND_RADIUS + VILLAGE_POND_SHORE:
		dirt = clampf(1.0 - (road - ROAD_FLAT) / (ROAD_BLEND - ROAD_FLAT), 0.0, 1.0)
	return Color(rock, sand, dirt, 1.0)


# ------------------------------------------------------------------ terrain mesh

func _build_chunks() -> void:
	for node in _chunk_nodes:
		node.queue_free()
	_chunk_nodes.clear()
	for cz in CHUNKS_PER_SIDE:
		for cx in CHUNKS_PER_SIDE:
			var instance := MeshInstance3D.new()
			instance.name = "Chunk_%d_%d" % [cx, cz]
			instance.mesh = _build_chunk_mesh(cx, cz)
			instance.material_override = ground_material
			add_child(instance)
			_chunk_nodes.append(instance)


func _build_chunk_mesh(cx: int, cz: int) -> ArrayMesh:
	var cells := CHUNK_CELLS
	var step := CHUNK_SIZE / float(cells)
	var origin_x := -HALF + cx * CHUNK_SIZE
	var origin_z := -HALF + cz * CHUNK_SIZE
	var side := cells + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(side * side)
	normals.resize(side * side)
	colors.resize(side * side)
	for iz in side:
		for ix in side:
			var x := origin_x + ix * step
			var z := origin_z + iz * step
			var h := height_at(x, z)
			var index := iz * side + ix
			vertices[index] = Vector3(x, h, z)
			var hl := height_at(x - step, z)
			var hr := height_at(x + step, z)
			var hd := height_at(x, z - step)
			var hu := height_at(x, z + step)
			var normal := Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
			normals[index] = normal
			colors[index] = _vertex_color(x, z, h, normal)
	for iz in cells:
		for ix in cells:
			var a := iz * side + ix
			var b := a + 1
			var c := a + side
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_roads() -> void:
	## Road strips continuing the village roads out through the hills (the corridors are flat
	## and the terrain shader already paints a dirt track there; the strips give the track a
	## crisp worn surface).
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.36, 0.29, 0.20)
	material.roughness = 1.0
	var index := 0
	for path in ROAD_PATHS:
		for seg in path.size() - 1:
			var a: Vector2 = path[seg]
			var b: Vector2 = path[seg + 1]
			var delta := b - a
			var length := delta.length()
			if length < 0.01:
				continue
			var mesh := BoxMesh.new()
			mesh.size = Vector3(length, 0.04, 1.7)
			mesh.material = material
			var node := MeshInstance3D.new()
			node.name = "RegionRoad_%d" % index
			index += 1
			node.mesh = mesh
			node.position = Vector3((a.x + b.x) * 0.5, 0.035, (a.y + b.y) * 0.5)
			node.rotation.y = atan2(-delta.y, delta.x)
			add_child(node)


func _build_backdrop() -> void:
	## Far ground strips around the region boundary so the horizon never shows the clear
	## colour. They use the terrain shader with grass-only masks (black vertex colours) so
	## they share the season tint, wetness and snow of the real terrain.
	_backdrop_material = ground_material
	var far := 700.0
	var strip := far - HALF
	# [centre x, centre z, size x, size z]
	var strips: Array = [
		[0.0, -(HALF + strip * 0.5), far * 2.0, strip],
		[0.0, HALF + strip * 0.5, far * 2.0, strip],
		[HALF + strip * 0.5, 0.0, strip, HALF * 2.0],
		[-(HALF + strip * 0.5), 0.0, strip, HALF * 2.0],
	]
	for index in strips.size():
		var entry: Array = strips[index]
		var node := MeshInstance3D.new()
		node.name = "FarGround_%d" % index
		node.mesh = _flat_quad(float(entry[2]), float(entry[3]))
		node.material_override = _backdrop_material
		node.position = Vector3(float(entry[0]), -0.01, float(entry[1]))
		add_child(node)


func _flat_quad(size_x: float, size_z: float) -> ArrayMesh:
	## Grass-only quad (layer masks 0,0,0, normal up) for the far ground strips.
	var hx := size_x * 0.5
	var hz := size_z * 0.5
	var vertices := PackedVector3Array([
		Vector3(-hx, 0.0, -hz), Vector3(hx, 0.0, -hz), Vector3(-hx, 0.0, hz), Vector3(hx, 0.0, hz),
	])
	var normals := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var colors := PackedColorArray([
		Color(0.0, 0.0, 0.0, 1.0), Color(0.0, 0.0, 0.0, 1.0),
		Color(0.0, 0.0, 0.0, 1.0), Color(0.0, 0.0, 0.0, 1.0),
	])
	var indices := PackedInt32Array([0, 1, 2, 1, 3, 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_lake() -> void:
	var water := MeshInstance3D.new()
	water.name = "LakeWater"
	var disc := CylinderMesh.new()
	disc.top_radius = LAKE_RADIUS - 0.8
	disc.bottom_radius = LAKE_RADIUS - 0.8
	disc.height = 0.05
	disc.radial_segments = 32
	disc.material = WaterMaterial.make(Color(0.07, 0.20, 0.30, 0.94), Color(0.18, 0.40, 0.48, 0.90), 0.45,
		LAKE_RADIUS - 0.8)
	water.mesh = disc
	water.position = Vector3(LAKE_CENTER.x, LAKE_WATER_Y, LAKE_CENTER.y)
	add_child(water)
	_lake_water = water


# ------------------------------------------------------------------ vegetation and quality

func apply_quality(level: int) -> void:
	quality = clampi(level, 0, 3)
	_rebuild_vegetation()


func set_ground_tint(color: Color) -> void:
	## Season / wetness tint from the world decor (multiplies every terrain layer).
	ground_tint = color
	if ground_material != null:
		ground_material.set_shader_parameter("season_tint", color)


func chunk_count() -> int:
	return _chunk_nodes.size()


func vegetation_counts() -> Dictionary:
	return {"trees": _tree_total, "rocks": _rock_total, "grass": _grass_total}


func lake_water() -> MeshInstance3D:
	return _lake_water


func region_grass_node() -> MultiMeshInstance3D:
	return _grass_node


func _can_plant(x: float, z: float, margin: float) -> bool:
	var p := Vector2(x, z)
	if p.length() < PLATEAU_RADIUS + margin:
		return false
	if p.distance_to(LAKE_CENTER) < LAKE_RADIUS + 1.5:
		return false
	if road_distance(p) < ROAD_FLAT + 2.5:
		return false
	return true


func _rebuild_vegetation() -> void:
	for node in _vegetation_nodes:
		remove_child(node)
		node.queue_free()
	_vegetation_nodes.clear()
	_tree_total = 0
	_rock_total = 0
	if _tree_meshes.is_empty():
		for model in TREE_MODELS:
			var mesh := StageBuilder.load_mesh("%s%s.glb" % [StageBuilder.MODEL_DIR, model])
			_tree_meshes.append(FoliageMaterial.prepare_tree_mesh(mesh, model))
	if _rock_mesh == null:
		var rock := SphereMesh.new()
		rock.radius = 0.8
		rock.height = 1.15
		rock.radial_segments = 7
		rock.rings = 4
		var rock_material := StandardMaterial3D.new()
		rock_material.albedo_color = Color(0.42, 0.40, 0.37)
		rock_material.roughness = 1.0
		rock.material = rock_material
		_rock_mesh = rock
	var tree_wanted := int(round(TREES_PER_CHUNK * TREE_FACTORS[quality]))
	var rock_wanted := int(round(ROCKS_PER_CHUNK * ROCK_FACTORS[quality]))
	var range_end := TREE_RANGES[quality]
	for cz in CHUNKS_PER_SIDE:
		for cx in CHUNKS_PER_SIDE:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([cx, cz, 2026, 17])
			var tree_mesh: Mesh = _tree_meshes[(cx + cz * 3) % _tree_meshes.size()]
			var tree_transforms: Array[Transform3D] = []
			var tree_colors: Array[Color] = []
			var attempts := 0
			while tree_transforms.size() < tree_wanted and attempts < tree_wanted * 8 and tree_mesh != null:
				attempts += 1
				var x := -HALF + cx * CHUNK_SIZE + rng.randf() * CHUNK_SIZE
				var z := -HALF + cz * CHUNK_SIZE + rng.randf() * CHUNK_SIZE
				if not _can_plant(x, z, 4.0):
					continue
				var h := height_at(x, z)
				if h < 0.6:
					continue
				var scale_factor := rng.randf_range(0.85, 1.3)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale_factor)
				tree_transforms.append(Transform3D(basis, Vector3(x, h, z)))
				tree_colors.append(_tree_tint(rng))
			if not tree_transforms.is_empty():
				_add_multimesh("RegionTrees_%d_%d" % [cx, cz], tree_mesh, tree_transforms, range_end, tree_colors)
				_tree_total += tree_transforms.size()
			var rock_transforms: Array[Transform3D] = []
			attempts = 0
			while rock_transforms.size() < rock_wanted and attempts < rock_wanted * 8:
				attempts += 1
				var x := -HALF + cx * CHUNK_SIZE + rng.randf() * CHUNK_SIZE
				var z := -HALF + cz * CHUNK_SIZE + rng.randf() * CHUNK_SIZE
				if not _can_plant(x, z, 3.0):
					continue
				var h := height_at(x, z)
				if h < 0.2:
					continue
				var s := rng.randf_range(0.7, 1.4)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(
					Vector3(s * rng.randf_range(1.0, 1.4), s * 0.7, s * rng.randf_range(0.8, 1.2)))
				rock_transforms.append(Transform3D(basis, Vector3(x, h + 0.2 * s, z)))
			if not rock_transforms.is_empty():
				_add_multimesh("RegionRocks_%d_%d" % [cx, cz], _rock_mesh, rock_transforms, range_end)
				_rock_total += rock_transforms.size()
	_rebuild_region_grass()


func _tree_tint(rng: RandomNumberGenerator) -> Color:
	## Per-tree colour variation (multiplies the leaf surface): slight light/dark and
	## warm/cool shifts so a stand never looks like copies of one tree.
	var value := rng.randf_range(0.86, 1.10)
	return Color(value, value * rng.randf_range(0.95, 1.05), value * rng.randf_range(0.88, 1.02))


func _rebuild_region_grass() -> void:
	## G2: wind-swept grass tufts on the hills around the plateau (one MultiMesh node).
	if _grass_node != null:
		remove_child(_grass_node)
		_grass_node.queue_free()
		_grass_node = null
	_grass_total = 0
	var wanted := int(round(REGION_GRASS_PER_CHUNK * CHUNKS_PER_SIDE * CHUNKS_PER_SIDE * GRASS_FACTORS[quality]))
	if wanted <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([2026, 41])
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var attempts := 0
	while transforms.size() < wanted and attempts < wanted * 10:
		attempts += 1
		var angle := rng.randf() * TAU
		var radius := rng.randf_range(GRASS_INNER_RADIUS, GRASS_OUTER_RADIUS)
		var x := cos(angle) * radius
		var z := sin(angle) * radius
		if Vector2(x, z).distance_to(LAKE_CENTER) < LAKE_RADIUS + 0.5:
			continue
		if road_distance(Vector2(x, z)) < ROAD_FLAT + 1.2:
			continue
		var h := height_at(x, z)
		if h < 0.15:
			continue
		var s := rng.randf_range(0.8, 1.5)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		transforms.append(Transform3D(basis, Vector3(x, h, z)))
		colors.append(_tree_tint(rng))
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = FoliageMaterial.grass_mesh()
	multimesh.instance_count = transforms.size()
	for index in transforms.size():
		multimesh.set_instance_transform(index, transforms[index])
		multimesh.set_instance_color(index, colors[index])
	_grass_node = MultiMeshInstance3D.new()
	_grass_node.name = "RegionGrass"
	_grass_node.multimesh = multimesh
	_grass_node.material_override = FoliageMaterial.grass_material()
	_grass_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grass_node.visibility_range_end = minf(range_end_for_grass(), GRASS_RANGE)
	add_child(_grass_node)
	_grass_total = transforms.size()


func range_end_for_grass() -> float:
	return TREE_RANGES[quality] + 15.0


func _add_multimesh(node_name: String, mesh: Mesh, transforms: Array[Transform3D], range_end: float,
		colors: Array[Color] = []) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = not colors.is_empty()
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in transforms.size():
		multimesh.set_instance_transform(index, transforms[index])
		if not colors.is_empty():
			multimesh.set_instance_color(index, colors[index])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	node.visibility_range_end = range_end
	add_child(node)
	_vegetation_nodes.append(node)
