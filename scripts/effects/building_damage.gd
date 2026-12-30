class_name BuildingDamage
extends RefCounted
## Graphics upgrade G7 (docs/quality/Graphics.md §11): visual damage progression for
## buildings, driven by the existing gameplay state (house_condition -> damage = 1 - condition).
## No new gameplay mechanic: it only renders soot and cracks (overlay shader), rubble debris
## and smoke/fire once the damage crosses the thresholds. Visual only.

const SHADER_PATH := "res://shaders/damage_overlay.gdshader"
const LIGHT_DAMAGE := 0.12
const HEAVY_DAMAGE := 0.50
const BURNING_DAMAGE := 0.78
const DEBRIS_COUNT := 7

static var _shader: Shader = null


static func apply(building: Node3D, damage: float, effects: bool = true) -> void:
	## damage 0 = untouched, 1 = ruined. Below LIGHT_DAMAGE the building is cleared again.
	if building == null:
		return
	var clamped := clampf(damage, 0.0, 1.0)
	if clamped < LIGHT_DAMAGE:
		clear(building)
		return
	var overlay := _overlay_for(building)
	if overlay != null:
		overlay.set_shader_parameter("damage", clamped)
		for mesh in _meshes(building):
			mesh.material_overlay = overlay
	if not effects:
		return
	if clamped >= HEAVY_DAMAGE and building.get_node_or_null("DamageDebris") == null:
		_add_debris(building)
	if clamped >= BURNING_DAMAGE and building.get_node_or_null("DamageSmoke") == null:
		_add_fire_and_smoke(building)


static func clear(building: Node3D) -> void:
	if building == null:
		return
	for mesh in _meshes(building):
		mesh.material_overlay = null
	if building.has_meta("damage_overlay"):
		(building.get_meta("damage_overlay") as ShaderMaterial).set_shader_parameter("damage", 0.0)
	for child_name in ["DamageDebris", "DamageSmoke", "DamageFire"]:
		var child := building.get_node_or_null(child_name)
		if child != null:
			building.remove_child(child)
			child.queue_free()


static func damage_of(building: Node3D) -> float:
	if building == null or not building.has_meta("damage_overlay"):
		return 0.0
	var overlay: Variant = building.get_meta("damage_overlay")
	if overlay is ShaderMaterial:
		return float((overlay as ShaderMaterial).get_shader_parameter("damage"))
	return 0.0


static func has_debris(building: Node3D) -> bool:
	return building != null and building.get_node_or_null("DamageDebris") != null


static func has_smoke(building: Node3D) -> bool:
	return building != null and building.get_node_or_null("DamageSmoke") != null


static func _overlay_for(building: Node3D) -> ShaderMaterial:
	if building.has_meta("damage_overlay"):
		return building.get_meta("damage_overlay") as ShaderMaterial
	if _shader == null and ResourceLoader.exists(SHADER_PATH):
		_shader = load(SHADER_PATH) as Shader
	if _shader == null:
		return null
	var material := ShaderMaterial.new()
	material.shader = _shader
	material.set_shader_parameter("damage", 0.0)
	building.set_meta("damage_overlay", material)
	return material


static func _meshes(building: Node3D) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var stack: Array[Node] = [building]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			result.append(node as MeshInstance3D)
		if str(node.name) == "LOD1":
			continue
		for child in node.get_children():
			stack.append(child)
	return result


static func _add_debris(building: Node3D) -> void:
	## A handful of static stone and timber chunks at the foot of the building (rubble).
	var bounds := StageBuilder._mesh_bounds(building)
	var radius := maxf(bounds.size.x, bounds.size.z) * 0.45
	var center := Vector3(bounds.get_center().x, 0.0, bounds.get_center().z)
	var debris := Node3D.new()
	debris.name = "DamageDebris"
	building.add_child(debris)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(building.name)) + 77
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.42, 0.40, 0.37)
	stone.roughness = 0.95
	var timber := StandardMaterial3D.new()
	timber.albedo_color = Color(0.24, 0.17, 0.11)
	timber.roughness = 0.9
	for index in DEBRIS_COUNT:
		var mesh := BoxMesh.new()
		var is_timber := index % 3 == 0
		mesh.size = Vector3(0.5, 0.22, 0.34) if is_timber else Vector3(0.42, 0.3, 0.38)
		mesh.material = timber if is_timber else stone
		var chunk := MeshInstance3D.new()
		chunk.mesh = mesh
		var angle := rng.randf() * TAU
		var distance := radius * rng.randf_range(0.75, 1.25)
		chunk.position = Vector3(center.x + cos(angle) * distance, rng.randf_range(0.08, 0.22),
			center.z + sin(angle) * distance)
		chunk.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
		chunk.scale = Vector3.ONE * rng.randf_range(0.7, 1.5)
		debris.add_child(chunk)


static func _add_fire_and_smoke(building: Node3D) -> void:
	var bounds := StageBuilder._mesh_bounds(building)
	var height := maxf(bounds.size.y, 2.5)
	var center := Vector3(bounds.get_center().x, 0.0, bounds.get_center().z)
	var fire := BattleVfx.fire(Vector3(center.x, height * 0.35, center.z), 1.0)
	fire.name = "DamageFire"
	fire.visibility_range_end = 120.0
	building.add_child(fire)
	var smoke := BattleVfx.smoke(Vector3(center.x, height * 0.8, center.z), 0.9)
	smoke.name = "DamageSmoke"
	smoke.visibility_range_end = 140.0
	building.add_child(smoke)
