class_name BattleVfx
extends RefCounted
## Graphics upgrade G7 (docs/quality/Graphics.md §10): reusable, budgeted battlefield effects
## built from CPUParticles3D (the GL Compatibility renderer has no GPU particles): fire,
## smoke, sparks and dust. Every effect is a plain CPUParticles3D the caller parents and can
## scale, pool or free; materials are shared. Visual only, never touches simulation state.

static var _materials: Dictionary = {}


static func fire(pos: Vector3, scale_factor: float = 1.0) -> CPUParticles3D:
	## Flames: short-lived additive sprites rising from a small base, shrinking and cooling.
	var particles := CPUParticles3D.new()
	particles.amount = maxi(8, int(round(64.0 * scale_factor)))
	particles.lifetime = 0.85
	particles.preprocess = 0.4
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.35 * scale_factor
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.spread = 14.0
	particles.gravity = Vector3(0.0, 1.8, 0.0)
	particles.initial_velocity_min = 0.9
	particles.initial_velocity_max = 2.0 * scale_factor
	particles.scale_amount_min = 0.7 * scale_factor
	particles.scale_amount_max = 1.3 * scale_factor
	particles.color_ramp = _gradient([
		[0.0, Color(1.0, 0.92, 0.62, 0.95)],
		[0.35, Color(1.0, 0.55, 0.18, 0.85)],
		[0.75, Color(0.72, 0.20, 0.05, 0.45)],
		[1.0, Color(0.20, 0.08, 0.04, 0.0)],
	])
	particles.mesh = _quad(Vector2(0.62, 0.62) * scale_factor, true)
	particles.position = pos
	return particles


static func smoke(pos: Vector3, scale_factor: float = 1.0) -> CPUParticles3D:
	## Rising dark smoke column with a slow drift; fades out as it grows.
	var particles := CPUParticles3D.new()
	particles.amount = maxi(10, int(round(84.0 * scale_factor)))
	particles.lifetime = 3.4
	particles.preprocess = 1.6
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.4 * scale_factor
	particles.direction = Vector3(0.15, 1.0, 0.05)
	particles.spread = 10.0
	particles.gravity = Vector3(0.22, 0.30, 0.05)
	particles.initial_velocity_min = 0.7
	particles.initial_velocity_max = 1.5
	particles.scale_amount_min = 1.1 * scale_factor
	particles.scale_amount_max = 2.4 * scale_factor
	particles.color_ramp = _gradient([
		[0.0, Color(0.22, 0.21, 0.20, 0.0)],
		[0.12, Color(0.30, 0.29, 0.28, 0.55)],
		[0.6, Color(0.42, 0.41, 0.40, 0.35)],
		[1.0, Color(0.55, 0.55, 0.55, 0.0)],
	])
	particles.mesh = _quad(Vector2(1.25, 1.25) * scale_factor, false)
	particles.position = pos
	return particles


static func sparks(pos: Vector3, scale_factor: float = 1.0) -> CPUParticles3D:
	## Bright metal sparks thrown out in a cone and pulled down by gravity.
	var particles := CPUParticles3D.new()
	particles.amount = maxi(6, int(round(36.0 * scale_factor)))
	particles.lifetime = 0.45
	particles.one_shot = false
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.12
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.spread = 70.0
	particles.gravity = Vector3(0.0, -9.5, 0.0)
	particles.initial_velocity_min = 2.4
	particles.initial_velocity_max = 5.2
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.1
	particles.color_ramp = _gradient([
		[0.0, Color(1.0, 0.95, 0.75, 1.0)],
		[0.5, Color(1.0, 0.62, 0.22, 0.9)],
		[1.0, Color(0.6, 0.2, 0.05, 0.0)],
	])
	particles.mesh = _quad(Vector2(0.09, 0.09), true)
	particles.position = pos
	return particles


static func dust(pos: Vector3, scale_factor: float = 1.0) -> CPUParticles3D:
	## Low, wide dust puff for footfalls, impacts and rubble.
	var particles := CPUParticles3D.new()
	particles.amount = maxi(6, int(round(22.0 * scale_factor)))
	particles.lifetime = 1.5
	particles.preprocess = 0.3
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.35 * scale_factor
	particles.direction = Vector3(0.0, 0.4, 0.0)
	particles.spread = 85.0
	particles.gravity = Vector3(0.1, 0.15, 0.0)
	particles.initial_velocity_min = 0.35
	particles.initial_velocity_max = 0.95
	particles.scale_amount_min = 0.7 * scale_factor
	particles.scale_amount_max = 1.5 * scale_factor
	particles.color_ramp = _gradient([
		[0.0, Color(0.62, 0.56, 0.45, 0.0)],
		[0.2, Color(0.66, 0.60, 0.49, 0.38)],
		[1.0, Color(0.70, 0.66, 0.58, 0.0)],
	])
	particles.mesh = _quad(Vector2(0.85, 0.85) * scale_factor, false)
	particles.position = pos
	return particles


static func _gradient(stops: Array) -> Gradient:
	var gradient := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for stop in stops:
		offsets.append(float(stop[0]))
		colors.append(stop[1] as Color)
	gradient.offsets = offsets
	gradient.colors = colors
	return gradient


static func _quad(size: Vector2, additive: bool) -> QuadMesh:
	## Shared billboard particle quad (additive for fire/sparks, alpha for smoke/dust).
	var key := "add" if additive else "mix"
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.vertex_color_use_as_albedo = true
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
		material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[key] = material
	var mesh := QuadMesh.new()
	mesh.size = size
	mesh.material = _materials[key]
	return mesh
