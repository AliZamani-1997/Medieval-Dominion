class_name StageBuilder
extends RefCounted
## Shared scene setup for the M00 scenes: low-contrast daylight, ground and GLB spawning.
## S1: building spawns also get LOD1 distance swapping, a static collision box and a
## navigation obstacle; crops and other props only get the model.

const MODEL_DIR := "res://assets/models/"
const LOD_DISTANCE := 80.0            # camera distance where buildings swap to the _LOD1 proxy
const BUILDING_COLLISION_LAYER := 1
const BUILDING_NAV_OBSTACLE_HEIGHT_MIN := 1.0
## Graphics upgrade G4: procedural sky shader (clouds, stars, haze) with a procedural fallback.
const SKY_SHADER_PATH := "res://shaders/sky.gdshader"
const SKY_ZENITH := Color(0.22, 0.40, 0.72)
const SKY_HORIZON := Color(0.74, 0.84, 0.94)


static func setup_environment(parent: Node) -> void:
	# Graphics upgrade G4 (docs/quality/Graphics.md §5, §8, §13): procedural sky with clouds and
	# stars, soft sun shadows, controlled glow for fire and torches, balanced tone mapping and
	# depth fog (volumetric fog is not allowed on the GL Compatibility target).
	var sky := Sky.new()
	sky.sky_material = make_sky_material()
	sky.radiance_size = Sky.RADIANCE_SIZE_128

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
	env.adjustment_contrast = 1.0
	env.adjustment_saturation = 1.0
	# Controlled glow: only fire, torches, sun glints and bright water reflections bloom.
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 1.0
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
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
	sun.shadow_opacity = 0.72
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	sun.shadow_blur = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.50
	sun.directional_shadow_fade_start = 0.85
	parent.add_child(sun)


static func make_sky_material() -> Material:
	## G4: the procedural sky shader when present, else the plain procedural sky.
	if ResourceLoader.exists(SKY_SHADER_PATH):
		var shader := load(SKY_SHADER_PATH) as Shader
		if shader != null:
			var material := ShaderMaterial.new()
			material.shader = shader
			material.set_shader_parameter("zenith_color", SKY_ZENITH)
			material.set_shader_parameter("horizon_color", SKY_HORIZON)
			material.set_shader_parameter("sun_direction", Vector3(0.35, 0.70, 0.50))
			return material
	var fallback := ProceduralSkyMaterial.new()
	fallback.sky_top_color = Color(0.44, 0.58, 0.76)
	fallback.sky_horizon_color = Color(0.80, 0.86, 0.92)
	fallback.ground_horizon_color = Color(0.64, 0.68, 0.62)
	fallback.ground_bottom_color = Color(0.38, 0.41, 0.35)
	return fallback


static func sky_material(env: Environment) -> ShaderMaterial:
	## Returns the sky ShaderMaterial of an environment, or null when the fallback is used.
	if env == null or env.sky == null:
		return null
	return env.sky.sky_material as ShaderMaterial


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
