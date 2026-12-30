class_name TerrainRegion
extends Node3D
## S13 procedural region (Graphics §9.3, §17): a deterministic heightmap terrain split into
## 4 x 4 chunks with a flat village plateau (all buildings, fields, pond, roads and the
## tree ring sit at y = 0), road corridors cut through the hills, a lake basin with an
## animated water surface and per-chunk MultiMesh trees and rocks. Visual only: never
## changes simulation state.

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
	[Vector2(-36.5, -22.5), Vector2(-68.0, -26.0), Vector2(-100.0, -23.0), Vector2(-128.0, -28.0)],
]
const TREE_MODELS: Array[String] = ["VEG_Tree_Oak_A", "VEG_Tree_Pine_A", "VEG_Tree_Birch_A"]
const TREES_PER_CHUNK := 10
const ROCKS_PER_CHUNK := 2
const TREE_FACTORS: Array[float] = [0.25, 0.5, 0.8, 1.0]
const ROCK_FACTORS: Array[float] = [0.3, 0.6, 0.9, 1.0]
const TREE_RANGES: Array[float] = [90.0, 120.0, 150.0, 180.0]
const GRASS_COLOR := Color(0.38, 0.44, 0.27)

var noise: FastNoiseLite = null
var noise_detail: FastNoiseLite = null
var quality: int = 2
var ground_material: StandardMaterial3D = null
var _chunk_nodes: Array[MeshInstance3D] = []
var _vegetation_nodes: Array[MultiMeshInstance3D] = []
var _tree_meshes: Array[Mesh] = []
var _rock_mesh: Mesh = null
var _tree_total: int = 0
var _rock_total: int = 0
var _lake_water: MeshInstance3D = null
var _backdrop_material: StandardMaterial3D = null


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
	ground_material = StandardMaterial3D.new()
	ground_material.albedo_color = GRASS_COLOR
	ground_material.vertex_color_use_as_albedo = true
	ground_material.roughness = 1.0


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
	## Grass is white (the season tint comes from the material albedo); steep or high ground
	## turns to rock grey and the lake shore to sand.
	var slope := 1.0 - clampf(normal.y, 0.0, 1.0)
	var rock := clampf(slope * 4.5 + maxf(0.0, (h - 4.8) * 0.35), 0.0, 1.0)
	var lake_d := Vector2(x, z).distance_to(LAKE_CENTER)
	var sand := 0.0
	if lake_d < LAKE_RADIUS + 1.5:
		sand = clampf(1.0 - (lake_d - LAKE_RADIUS * 0.8) / (LAKE_RADIUS * 0.35), 0.0, 1.0)
	var color := Color(1.0, 1.0, 1.0).lerp(Color(0.80, 0.76, 0.70), rock)
	return color.lerp(Color(0.96, 0.86, 0.62), sand * (1.0 - rock))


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
	## Road strips continuing the village roads out through the hills (the corridors are flat).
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
	## colour. They stay outside the map so the lake basin and the hills are never covered.
	_backdrop_material = StandardMaterial3D.new()
	_backdrop_material.albedo_color = GRASS_COLOR.darkened(0.12)
	_backdrop_material.roughness = 1.0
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
		var plane := PlaneMesh.new()
		plane.size = Vector2(float(entry[2]), float(entry[3]))
		plane.material = _backdrop_material
		var node := MeshInstance3D.new()
		node.name = "FarGround_%d" % index
		node.mesh = plane
		node.position = Vector3(float(entry[0]), -0.01, float(entry[1]))
		add_child(node)


func _build_lake() -> void:
	var water := MeshInstance3D.new()
	water.name = "LakeWater"
	var disc := CylinderMesh.new()
	disc.top_radius = LAKE_RADIUS - 0.8
	disc.bottom_radius = LAKE_RADIUS - 0.8
	disc.height = 0.05
	disc.radial_segments = 32
	disc.material = WaterMaterial.make(Color(0.07, 0.20, 0.30, 0.94), Color(0.18, 0.40, 0.48, 0.90), 0.45)
	water.mesh = disc
	water.position = Vector3(LAKE_CENTER.x, LAKE_WATER_Y, LAKE_CENTER.y)
	add_child(water)
	_lake_water = water


# ------------------------------------------------------------------ vegetation and quality

func apply_quality(level: int) -> void:
	quality = clampi(level, 0, 3)
	_rebuild_vegetation()


func set_ground_tint(color: Color) -> void:
	## Season / wetness tint from the world decor (multiplies the vertex colours).
	if ground_material != null:
		ground_material.albedo_color = color
	if _backdrop_material != null:
		_backdrop_material.albedo_color = color.darkened(0.12)


func chunk_count() -> int:
	return _chunk_nodes.size()


func vegetation_counts() -> Dictionary:
	return {"trees": _tree_total, "rocks": _rock_total}


func lake_water() -> MeshInstance3D:
	return _lake_water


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
		node.queue_free()
	_vegetation_nodes.clear()
	_tree_total = 0
	_rock_total = 0
	if _tree_meshes.is_empty():
		for model in TREE_MODELS:
			_tree_meshes.append(StageBuilder.load_mesh("%s%s.glb" % [StageBuilder.MODEL_DIR, model]))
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
			if not tree_transforms.is_empty():
				_add_multimesh("RegionTrees_%d_%d" % [cx, cz], tree_mesh, tree_transforms, range_end)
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


func _add_multimesh(node_name: String, mesh: Mesh, transforms: Array[Transform3D], range_end: float) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in transforms.size():
		multimesh.set_instance_transform(index, transforms[index])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	node.visibility_range_end = range_end
	add_child(node)
	_vegetation_nodes.append(node)
