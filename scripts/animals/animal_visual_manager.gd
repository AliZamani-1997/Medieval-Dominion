class_name AnimalVisualManager
extends Node3D
## Visual layer for active animals (M05/M06): one node per living active animal using the
## CHR_Animal_* GLBs. Positions come from AnimalManager; this node only moves and animates.

const MODEL_DIR := "res://assets/models/"
const MOVE_SPEED := 2.4

var animals: AnimalManager = null
var visuals: Dictionary = {}    # animal_id -> Node3D
var _scenes: Dictionary = {}    # model key -> PackedScene
var _anims: Dictionary = {}     # animal_id -> AnimationPlayer
var _current_anim: Dictionary = {}


func setup(animals_ref: AnimalManager) -> void:
	animals = animals_ref
	if animals != null and not animals.animals_changed.is_connected(sync):
		animals.animals_changed.connect(sync)
	sync()


func reset() -> void:
	for node in visuals.values():
		node.queue_free()
	visuals.clear()
	_anims.clear()
	_current_anim.clear()
	sync()


func sync() -> void:
	if animals == null:
		return
	var seen := {}
	for animal in animals.animals.values():
		if not animal.alive or animal.simulation_level != AnimalData.LEVEL_ACTIVE:
			continue
		seen[animal.animal_id] = true
		if visuals.has(animal.animal_id):
			continue
		var definition: AnimalSpeciesDefinition = animals.species.get(animal.species_id)
		if definition == null or definition.model_key == "":
			continue
		var scene := _scene(definition.model_key)
		if scene == null:
			continue
		var node := scene.instantiate() as Node3D
		if node == null:
			continue
		add_child(node)
		node.position = Vector3(animal.position.x, 0.0, animal.position.y)
		node.rotation.y = float(animal.animal_id) * 1.7
		visuals[animal.animal_id] = node
		var player := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_anims[animal.animal_id] = player
		_current_anim[animal.animal_id] = &""
		_play(animal.animal_id, &"idle")
	for animal_id in visuals.keys():
		if not seen.has(animal_id):
			var stale: Node3D = visuals[animal_id]
			visuals.erase(animal_id)
			_anims.erase(animal_id)
			_current_anim.erase(animal_id)
			stale.queue_free()


func update_visuals(delta: float, focus: Vector2 = Vector2.ZERO, max_distance: float = 70.0) -> void:
	if animals == null or delta <= 0.0:
		return
	for animal_id in visuals:
		var animal: AnimalData = animals.animals.get(animal_id)
		var node: Node3D = visuals[animal_id]
		if animal == null or not animal.alive:
			continue
		var target := Vector3(animal.position.x, 0.0, animal.position.y)
		var flat := Vector2(target.x - node.position.x, target.z - node.position.z)
		var distance_to_focus := Vector2(node.position.x - focus.x, node.position.z - focus.y).length()
		if flat.length() > 0.12:
			node.position = node.position.move_toward(target, MOVE_SPEED * delta)
			if distance_to_focus <= max_distance:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(flat.x, flat.y),
					clampf(delta * 5.0, 0.0, 1.0))
			_play(animal_id, &"walk")
		else:
			_play(animal_id, &"idle")


func _play(animal_id: int, anim: StringName) -> void:
	var player: AnimationPlayer = _anims.get(animal_id)
	if player == null:
		return
	if _current_anim.get(animal_id, &"") == anim:
		return
	if not player.has_animation(anim):
		return
	_current_anim[animal_id] = anim
	player.play(anim)


func _scene(key: String) -> PackedScene:
	if _scenes.has(key):
		return _scenes[key]
	var path := MODEL_DIR + key + ".glb"
	var packed: PackedScene = null
	if ResourceLoader.exists(path):
		packed = load(path) as PackedScene
	if packed == null:
		push_warning("Missing animal model: " + path)
	_scenes[key] = packed
	return packed
