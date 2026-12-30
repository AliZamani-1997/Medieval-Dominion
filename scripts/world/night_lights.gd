class_name NightLights
extends Node3D
## Graphics upgrade G4 (docs/quality/Graphics.md §5, §10): torches for the evening and night.
## Each point is a wooden post with a billboard flame (`shaders/flame.gdshader`) and a warm
## flickering OmniLight3D. The number of active points follows the quality preset so the
## lighting cost stays bounded on GL Compatibility. Driven by `DayCycle.night_factor`.
## Visual only.

const SHADER_PATH := "res://shaders/flame.gdshader"
const LIGHT_COUNTS: Array[int] = [2, 4, 6, 8]
## Torch positions [x, z] in front of the main buildings, ordered by importance.
const POINTS: Array[Vector2] = [
	Vector2(24.0, -4.0),      # market
	Vector2(5.0, -9.2),       # guard keep
	Vector2(-2.0, -24.6),     # church
	Vector2(19.0, -19.2),     # smithy
	Vector2(28.0, 24.4),      # bakery
	Vector2(26.0, -12.2),     # sawmill
	Vector2(-12.0, -19.2),    # builder yard
	Vector2(-42.0, -6.0),     # mill
]
const POST_HEIGHT := 2.1
const FLAME_OFFSET := 2.25
const LIGHT_RANGE := 8.0
const LIGHT_ENERGY := 2.2
const LIGHT_COLOR := Color(1.0, 0.62, 0.32)
const FLAME_SIZE := Vector2(0.5, 0.85)

var night_factor: float = 0.0
var _lights: Array[OmniLight3D] = []
var _flames: Array[MeshInstance3D] = []
var _flame_materials: Array[ShaderMaterial] = []
var _time: float = 0.0
var _active: int = 0
var _built: bool = false


func setup(quality: int = 2) -> void:
	if not _built:
		_build()
	apply_quality(quality)


func _build() -> void:
	_built = true
	var post_material := StandardMaterial3D.new()
	post_material.albedo_color = Color(0.20, 0.14, 0.09)
	post_material.roughness = 0.95
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.055
	post_mesh.bottom_radius = 0.08
	post_mesh.height = POST_HEIGHT
	post_mesh.radial_segments = 6
	post_mesh.material = post_material
	var flame_shader: Shader = null
	if ResourceLoader.exists(SHADER_PATH):
		flame_shader = load(SHADER_PATH) as Shader
	var flame_mesh := QuadMesh.new()
	flame_mesh.size = FLAME_SIZE
	flame_mesh.center_offset = Vector3(0.0, FLAME_SIZE.y * 0.42, 0.0)
	for index in POINTS.size():
		var point: Vector2 = POINTS[index]
		var post := MeshInstance3D.new()
		post.name = "TorchPost_%d" % index
		post.mesh = post_mesh
		post.position = Vector3(point.x, POST_HEIGHT * 0.5, point.y)
		add_child(post)
		var flame := MeshInstance3D.new()
		flame.name = "TorchFlame_%d" % index
		flame.mesh = flame_mesh
		flame.position = Vector3(point.x, FLAME_OFFSET - FLAME_SIZE.y * 0.42, point.y)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.visibility_range_end = 110.0
		var flame_material := ShaderMaterial.new()
		if flame_shader != null:
			flame_material.shader = flame_shader
		flame.material_override = flame_material
		flame.visible = false
		add_child(flame)
		_flames.append(flame)
		_flame_materials.append(flame_material)
		var light := OmniLight3D.new()
		light.name = "TorchLight_%d" % index
		light.position = Vector3(point.x, FLAME_OFFSET + 0.2, point.y)
		light.light_color = LIGHT_COLOR
		light.light_energy = 0.0
		light.omni_range = LIGHT_RANGE
		light.omni_attenuation = 1.4
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		_lights.append(light)


func apply_quality(level: int) -> void:
	_active = clampi(LIGHT_COUNTS[clampi(level, 0, 3)], 0, _lights.size())
	for index in _lights.size():
		var enabled := index < _active
		_lights[index].visible = enabled and night_factor > 0.05
		_flames[index].visible = enabled and night_factor > 0.12
	_refresh()


func set_night(night: float) -> void:
	## Sets the night factor (0 day .. 1 night) and refreshes light energy and flames.
	night_factor = clampf(night, 0.0, 1.0)
	for index in _lights.size():
		var enabled := index < _active
		_lights[index].visible = enabled and night_factor > 0.05
		_flames[index].visible = enabled and night_factor > 0.12
	_refresh()


func _process(delta: float) -> void:
	_time += delta
	_refresh()


func _refresh() -> void:
	for index in _active:
		var flicker := 0.82 + 0.12 * sin(_time * 11.0 + float(index) * 2.1) \
			+ 0.08 * sin(_time * 17.3 + float(index) * 0.7)
		_lights[index].light_energy = LIGHT_ENERGY * night_factor * flicker
		_flame_materials[index].set_shader_parameter("intensity", clampf(night_factor * flicker, 0.0, 1.5))


func active_light_count() -> int:
	return _active


func total_points() -> int:
	return _lights.size()


func is_lit() -> bool:
	return night_factor > 0.05 and _active > 0
