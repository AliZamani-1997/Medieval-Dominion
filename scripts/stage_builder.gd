class_name StageBuilder
extends RefCounted
## Shared scene setup for the M00 scenes: low-contrast daylight, ground and GLB spawning.
## S1: building spawns also get LOD1 distance swapping, a static collision box and a
## navigation obstacle; crops and other props only get the model.

const MODEL_DIR := "res://assets/models/"
const LOD_DISTANCE := 80.0            # camera distance where buildings swap to the _LOD1 proxy
const BUILDING_COLLISION_LAYER := 1
const BUILDING_NAV_OBSTACLE_HEIGHT_MIN := 1.0


static func setup_environment(parent: Node) -> void:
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
	env.fog_depth_begin = 90.0
	env.fog_depth_end = 220.0
	env.fog_density = 0.25

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	parent.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.90)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.65
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	parent.add_child(sun)


static func setup_ground(parent: Node, extent: float = 240.0) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(extent, extent)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.38, 0.44, 0.27)
	material.roughness = 1.0
	plane.material = material
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = plane
	parent.add_child(ground)


static func spawn_model(parent: Node, model_name: String, pos: Vector2, yaw: float) -> bool:
	var path := MODEL_DIR + model_name + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("Missing model: " + path)
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("Not a PackedScene: " + path)
		return false
	var node := packed.instantiate() as Node3D
	if node == null:
		push_warning("Model root is not Node3D: " + path)
		return false
	node.name = model_name
	node.position = Vector3(pos.x, 0.0, pos.y)
	node.rotation_degrees = Vector3(0.0, yaw, 0.0)
	parent.add_child(node)
	if model_name.begins_with("BLD_"):
		_apply_building_extras(node, model_name)
	return true


static func _apply_building_extras(node: Node3D, model_name: String) -> void:
	## S1: detailed mesh visible up to LOD_DISTANCE, reduced _LOD1 proxy beyond it,
	## static box collider for the footprint and a navigation obstacle for future baking.
	var bounds := _mesh_bounds(node)
	for mesh_instance in _mesh_instances(node):
		mesh_instance.visibility_range_end = LOD_DISTANCE
	if bounds.size != Vector3.ZERO:
		_add_collision(node, bounds)
		_add_navigation_obstacle(node, bounds)
	_add_lod1(node, model_name)


static func _mesh_instances(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			result.append(current as MeshInstance3D)
		for child in current.get_children():
			stack.append(child)
	return result


static func _mesh_bounds(node: Node3D) -> AABB:
	## Combined local-space bounds of every mesh under the building node.
	var result := AABB()
	var has_bounds := false
	for mesh_instance in _mesh_instances(node):
		var local := mesh_instance.transform
		var parent := mesh_instance.get_parent()
		while parent != null and parent != node:
			if parent is Node3D:
				local = (parent as Node3D).transform * local
			parent = parent.get_parent()
		var box: AABB = local * mesh_instance.get_aabb()
		result = box if not has_bounds else result.merge(box)
		has_bounds = true
	return result


static func _add_collision(node: Node3D, bounds: AABB) -> void:
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = BUILDING_COLLISION_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.name = "Footprint"
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(bounds.size.x, 0.5), maxf(bounds.size.y, 0.5), maxf(bounds.size.z, 0.5))
	shape.shape = box
	shape.position = bounds.get_center()
	body.add_child(shape)
	node.add_child(body)


static func _add_navigation_obstacle(node: Node3D, bounds: AABB) -> void:
	var obstacle := NavigationObstacle3D.new()
	obstacle.name = "NavObstacle"
	obstacle.radius = maxf(bounds.size.x, bounds.size.z) * 0.5
	obstacle.height = maxf(bounds.size.y, BUILDING_NAV_OBSTACLE_HEIGHT_MIN)
	obstacle.position = Vector3(bounds.get_center().x, 0.0, bounds.get_center().z)
	obstacle.avoidance_enabled = false
	obstacle.affect_navigation_mesh = true
	node.add_child(obstacle)


static func _add_lod1(node: Node3D, model_name: String) -> void:
	## Reduced proxy (about a quarter of the triangles, 4 materials) shown past LOD_DISTANCE.
	var path := MODEL_DIR + model_name + "_LOD1.glb"
	if not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var proxy := packed.instantiate() as Node3D
	if proxy == null:
		return
	proxy.name = "LOD1"
	node.add_child(proxy)
	for mesh_instance in _mesh_instances(proxy):
		mesh_instance.visibility_range_begin = LOD_DISTANCE


static func load_mesh(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		push_warning("Missing mesh: " + path)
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
