extends SceneTree
## Headless checks for S1 (asset pipeline slice): building material budget (10 or fewer
## per building), triangle budgets, LOD1 proxies, static collision and navigation
## obstacles added by StageBuilder, and the shared material files under res://materials/.
## Run: godot --headless --path . --script res://tests/test_assets.gd

const BUILDINGS: Array[Dictionary] = [
	{"name": "BLD_House_L1", "level": 1},
	{"name": "BLD_House_L2", "level": 2},
	{"name": "BLD_House_L3", "level": 3},
	{"name": "BLD_Sawmill_L1", "level": 1},
	{"name": "BLD_Sawmill_L2", "level": 2},
	{"name": "BLD_Sawmill_L3", "level": 3},
	{"name": "BLD_Stonecutter_L1", "level": 1},
	{"name": "BLD_Stonecutter_L2", "level": 2},
	{"name": "BLD_Stonecutter_L3", "level": 3},
	{"name": "BLD_Church_L2", "level": 2},
	{"name": "BLD_School_L1", "level": 1},
	{"name": "BLD_Healer_L1", "level": 1},
	{"name": "BLD_Market_L2", "level": 2},
	{"name": "BLD_Smithy_L1", "level": 1},
	{"name": "BLD_Builder_L1", "level": 1},
	{"name": "BLD_Guard_L2", "level": 2},
	{"name": "BLD_Mill_L2", "level": 2},
	{"name": "BLD_Bakery_L1", "level": 1},
]
const LEVEL_BUDGET: Dictionary = {1: 19000, 2: 31000, 3: 58000}
const MAX_BUILDING_MATERIALS := 10
const MAX_LOD1_MATERIALS := 4

var checks: int = 0
var failures: int = 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


func mesh_instances(root_node: Node, skip_name: String = "") -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			result.append(current as MeshInstance3D)
		for child in current.get_children():
			if skip_name != "" and child.name == skip_name:
				continue
			stack.append(child)
	return result


func model_stats(model_name: String) -> Dictionary:
	## Triangles and unique saved materials of a GLB in assets/models.
	var packed := load("res://assets/models/%s.glb" % model_name) as PackedScene
	if packed == null:
		return {}
	var node := packed.instantiate()
	var tris := 0
	var materials := {}
	var missing_file := 0
	for mesh_instance in mesh_instances(node):
		var mesh := mesh_instance.mesh
		if mesh == null:
			continue
		tris += mesh.get_faces().size() / 3
		for i in mesh.get_surface_count():
			var mat: Material = mesh_instance.get_active_material(i)
			if mat == null:
				continue
			materials[mat.resource_path] = true
			if mat.resource_path == "" or not ResourceLoader.exists(mat.resource_path):
				missing_file += 1
	node.free()
	return {"tris": tris, "materials": materials.size(), "missing_files": missing_file}


# ------------------------------------------------------------------ 1. material and triangle budgets

func test_building_budgets() -> void:
	for entry in BUILDINGS:
		var name := str(entry["name"])
		var stats := model_stats(name)
		check(not stats.is_empty(), "building loads: %s" % name)
		if stats.is_empty():
			continue
		var budget: int = LEVEL_BUDGET[int(entry["level"])]
		check(int(stats["materials"]) <= MAX_BUILDING_MATERIALS,
			"%s uses %d materials (max %d)" % [name, int(stats["materials"]), MAX_BUILDING_MATERIALS])
		check(int(stats["tris"]) <= budget,
			"%s has %d triangles (budget %d)" % [name, int(stats["tris"]), budget])
		check(int(stats["missing_files"]) == 0,
			"%s materials are saved shared files in res://materials/" % name)


# ------------------------------------------------------------------ 2. LOD1 proxies

func test_lod1_proxies() -> void:
	for entry in BUILDINGS:
		var name := str(entry["name"])
		var full := model_stats(name)
		var lod_path := "res://assets/models/%s_LOD1.glb" % name
		check(ResourceLoader.exists(lod_path), "LOD1 proxy exists: %s_LOD1" % name)
		if not ResourceLoader.exists(lod_path) or full.is_empty():
			continue
		var lod := model_stats(name + "_LOD1")
		check(int(lod["materials"]) <= MAX_LOD1_MATERIALS,
			"%s_LOD1 uses %d materials (max %d)" % [name, int(lod["materials"]), MAX_LOD1_MATERIALS])
		check(int(lod["tris"]) > 0 and int(lod["tris"]) <= int(full["tris"]) / 3,
			"%s_LOD1 has %d of %d triangles" % [name, int(lod["tris"]), int(full["tris"])])


# ------------------------------------------------------------------ 3. collision, obstacles and LOD nodes

func test_spawn_building_extras() -> void:
	var world := Node3D.new()
	root.add_child(world)
	for entry in BUILDINGS:
		var name := str(entry["name"])
		var ok := StageBuilder.spawn_model(world, name, Vector2.ZERO, 0.0)
		check(ok, "spawn_model places %s" % name)
		if not ok:
			continue
		var node := world.get_node_or_null(name) as Node3D
		var body := node.get_node_or_null("Collision") as StaticBody3D
		check(body != null and body.collision_layer == StageBuilder.BUILDING_COLLISION_LAYER,
			"%s has a static collision body on the building layer" % name)
		var shape: CollisionShape3D = null
		if body != null:
			shape = body.get_node_or_null("Footprint") as CollisionShape3D
		var box: BoxShape3D = null
		if shape != null:
			box = shape.shape as BoxShape3D
		check(box != null and box.size.x > 1.0 and box.size.z > 1.0 and box.size.y > 1.0,
			"%s collider is a footprint box" % name)
		var obstacle := node.get_node_or_null("NavObstacle") as NavigationObstacle3D
		check(obstacle != null and obstacle.radius > 1.0 and obstacle.height >= 1.0
			and obstacle.affect_navigation_mesh and not obstacle.avoidance_enabled,
			"%s has a navigation obstacle that affects navmesh baking" % name)
		var proxy := node.get_node_or_null("LOD1") as Node3D
		check(proxy != null, "%s has a LOD1 proxy child" % name)
		var full_meshes := mesh_instances(node, "LOD1")
		var full_range_ok := not full_meshes.is_empty()
		for mesh_instance in full_meshes:
			if not is_equal_approx(mesh_instance.visibility_range_end, StageBuilder.LOD_DISTANCE):
				full_range_ok = false
		check(full_range_ok, "%s detailed meshes hide past %s m" % [name, StageBuilder.LOD_DISTANCE])
		var lod_meshes: Array[MeshInstance3D] = []
		if proxy != null:
			lod_meshes = mesh_instances(proxy)
		var lod_range_ok := not lod_meshes.is_empty()
		for mesh_instance in lod_meshes:
			if not is_equal_approx(mesh_instance.visibility_range_begin, StageBuilder.LOD_DISTANCE):
				lod_range_ok = false
		check(lod_range_ok, "%s LOD1 proxy shows past %s m" % [name, StageBuilder.LOD_DISTANCE])
		world.remove_child(node)
		node.queue_free()
	# Crops and props stay plain models without building extras.
	check(StageBuilder.spawn_model(world, "VEG_Crop_Wheat_S3", Vector2.ZERO, 0.0), "spawn_model places a crop plant")
	var plant := world.get_node_or_null("VEG_Crop_Wheat_S3")
	check(plant != null and plant.get_node_or_null("Collision") == null
		and plant.get_node_or_null("LOD1") == null and plant.get_node_or_null("NavObstacle") == null,
		"crop plants get no collision, obstacle or LOD proxy")
	world.queue_free()
	await process_frame


func _init() -> void:
	test_building_budgets()
	test_lod1_proxies()
	await test_spawn_building_extras()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
