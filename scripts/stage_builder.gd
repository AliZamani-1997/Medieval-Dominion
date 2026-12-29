class_name StageBuilder
extends RefCounted
## Shared scene setup for the M00 scenes: low-contrast daylight, ground and GLB spawning.

const MODEL_DIR := "res://assets/models/"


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
	return true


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
