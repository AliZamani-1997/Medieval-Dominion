class_name FoliageMaterial
extends RefCounted
## Graphics upgrade G2 (docs/quality/Graphics.md §2): shared wind + climate materials for
## repeated vegetation. Trees arrive from Blender with their leaf surface named
## "MH_Foliage"; `prepare_tree_mesh()` swaps only that surface for `shaders/foliage.gdshader`
## (wind sway, season tint, per-instance colour, snow dusting) while bark and ground props
## keep their imported StandardMaterial3D. Grass tufts are built in Godot and use
## `shaders/grass.gdshader`. Visual only: materials are shared and updated together by
## `set_climate()`.

const FOLIAGE_SHADER_PATH := "res://shaders/foliage.gdshader"
const GRASS_SHADER_PATH := "res://shaders/grass.gdshader"
const FOLIAGE_MARKERS: Array[String] = ["Foliage", "Leaf", "Leaves", "Needle"]
const TREE_SURFACE_MARKERS: Array[String] = ["Bark", "Foliage", "Leaf", "Leaves", "Needle"]
const GRASS_BLADES := 6
const GRASS_HEIGHT := 0.46
const LEAF_WIND := 0.42
const EVERGREEN_WIND := 0.30
const EVERGREEN_TINT := 0.25
const LEAF_SNOW_CAP := 0.55
const EVERGREEN_SNOW_CAP := 0.90

static var _tree_cache: Dictionary = {}
static var _leaf_materials: Array[ShaderMaterial] = []
static var _grass_material: ShaderMaterial = null
static var _grass_mesh: ArrayMesh = null
static var _season_tint: Color = Color(1.0, 1.0, 1.0, 1.0)
static var _wind: float = 0.6
static var _snow: float = 0.0


static func shader(path: String) -> Shader:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Shader


static func prepare_tree_mesh(mesh: Mesh, model_name: String = "") -> Mesh:
	## Returns a tree mesh ready for MultiMesh instancing (cached per source mesh and species
	## type; evergreen trees keep most of their colour and hold more snow). The Blender tree
	## GLB also carries a diorama base (gravel patch, tufts, moss, mushrooms, a default grey
	## surface); those surfaces are dropped here so the tree sits directly on real terrain and
	## the tree keeps only bark and foliage. The leaf surface gets the wind shader.
	if mesh == null:
		return null
	var evergreen := model_name.contains("Pine") or model_name.contains("Fir")
	var key := "%d_%s" % [mesh.get_instance_id(), "e" if evergreen else "d"]
	if _tree_cache.has(key):
		return _tree_cache[key]
	var prepared: Mesh = mesh
	if mesh is ArrayMesh and shader(FOLIAGE_SHADER_PATH) != null:
		var source_mesh := mesh as ArrayMesh
		var kept: Array[Dictionary] = []
		for index in source_mesh.get_surface_count():
			var source := source_mesh.surface_get_material(index) as StandardMaterial3D
			if source != null and _is_tree_surface(source.resource_name):
				kept.append({"index": index, "material": source})
		if not kept.is_empty():
			var copy := ArrayMesh.new()
			for entry in kept:
				var source_index := int(entry["index"])
				var source := entry["material"] as StandardMaterial3D
				copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source_mesh.surface_get_arrays(source_index))
				var target_index := copy.get_surface_count() - 1
				if _is_foliage(source.resource_name):
					copy.surface_set_material(target_index, _leaf_material(source, evergreen))
				else:
					copy.surface_set_material(target_index, source)
			prepared = copy
	_tree_cache[key] = prepared
	return prepared


static func _is_tree_surface(material_name: String) -> bool:
	for marker in TREE_SURFACE_MARKERS:
		if material_name.contains(marker):
			return true
	return false


static func _is_foliage(material_name: String) -> bool:
	for marker in FOLIAGE_MARKERS:
		if material_name.contains(marker):
			return true
	return false


static func _leaf_material(source: StandardMaterial3D, evergreen: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader(FOLIAGE_SHADER_PATH)
	material.set_shader_parameter("albedo_color", source.albedo_color)
	material.set_shader_parameter("roughness_value", source.roughness)
	material.set_shader_parameter("use_texture", source.albedo_texture != null)
	if source.albedo_texture != null:
		material.set_shader_parameter("albedo_texture", source.albedo_texture)
	material.set_shader_parameter("tint_strength", EVERGREEN_TINT if evergreen else 1.0)
	material.set_shader_parameter("snow_cap", EVERGREEN_SNOW_CAP if evergreen else LEAF_SNOW_CAP)
	material.set_meta("base_wind", EVERGREEN_WIND if evergreen else LEAF_WIND)
	_leaf_materials.append(material)
	_apply_climate(material)
	return material


static func grass_material() -> ShaderMaterial:
	if _grass_material == null:
		_grass_material = ShaderMaterial.new()
		_grass_material.shader = shader(GRASS_SHADER_PATH)
		_grass_material.set_shader_parameter("blade_height", GRASS_HEIGHT)
		_grass_material.set_meta("base_wind", 1.0)
		_apply_climate(_grass_material)
	return _grass_material


static func grass_mesh() -> ArrayMesh:
	if _grass_mesh != null:
		return _grass_mesh
	## Six tapered, leaning blades per tuft: base quad + tip triangle, normals up so the
	## tuft lights like the ground under it, white vertex colours (instance colour tints).
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for blade in GRASS_BLADES:
		var angle := rng.randf() * TAU
		var offset := Vector2(rng.randf_range(-0.10, 0.10), rng.randf_range(-0.10, 0.10))
		var height := GRASS_HEIGHT * rng.randf_range(0.75, 1.15)
		var width := rng.randf_range(0.045, 0.075)
		var lean := rng.randf_range(0.10, 0.32) * height
		var dir := Vector2(cos(angle), sin(angle))
		var side := Vector2(-dir.y, dir.x) * width
		var mid_x := offset.x + dir.x * lean * 0.45
		var mid_z := offset.y + dir.y * lean * 0.45
		var mid_y := height * 0.52
		var tip_x := offset.x + dir.x * lean
		var tip_z := offset.y + dir.y * lean
		var base := vertices.size()
		vertices.append(Vector3(offset.x - side.x, 0.0, offset.y - side.y))
		vertices.append(Vector3(offset.x + side.x, 0.0, offset.y + side.y))
		vertices.append(Vector3(mid_x - side.x * 0.6, mid_y, mid_z - side.y * 0.6))
		vertices.append(Vector3(mid_x + side.x * 0.6, mid_y, mid_z + side.y * 0.6))
		vertices.append(Vector3(tip_x, height, tip_z))
		for i in 5:
			normals.append(Vector3.UP)
			colors.append(Color(1.0, 1.0, 1.0, 1.0))
		uvs.append_array([Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(0.0, 0.5), Vector2(1.0, 0.5), Vector2(0.5, 0.0)])
		indices.append_array([base, base + 1, base + 2, base + 1, base + 3, base + 2, base + 2, base + 3, base + 4])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	_grass_mesh = ArrayMesh.new()
	_grass_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _grass_mesh


static func set_climate(season_tint: Color, wind: float, snow_cover: float) -> void:
	## Season colour, wind amount (0..2) and snow cover (0..1) for every vegetation material.
	_season_tint = season_tint
	_wind = maxf(wind, 0.0)
	_snow = clampf(snow_cover, 0.0, 1.0)
	for material in _leaf_materials:
		_apply_climate(material)
	if _grass_material != null:
		_apply_climate(_grass_material)


static func _apply_climate(material: ShaderMaterial) -> void:
	material.set_shader_parameter("season_tint", _season_tint)
	material.set_shader_parameter("snow_amount", _snow)
	material.set_shader_parameter("wind_strength", float(material.get_meta("base_wind", 1.0)) * _wind)


static func climate() -> Dictionary:
	return {"season_tint": _season_tint, "wind": _wind, "snow_cover": _snow}


static func leaf_material_count() -> int:
	return _leaf_materials.size()


static func reset_cache() -> void:
	## Test helper: forget cached meshes and materials (the game never calls this).
	_tree_cache.clear()
	_leaf_materials.clear()
	_grass_material = null
	_grass_mesh = null
