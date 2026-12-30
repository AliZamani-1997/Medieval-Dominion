class_name WorkerVisualManager
extends Node3D
## Visual layer of the living village (M08): one WorkerVisual per living Society person,
## placed by household and job, moving with the daily routine and switching to the
## soldier or militia model while MilitaryManager has them in active service.

const MODEL_DIR := "res://assets/models/"
const BASE_WALK_SPEED := 1.7
const CHILD_AGE := 14

## Visual village layout (matches the building placements in main.gd).
const VILLAGE_CENTER := Vector2(0.0, 2.0)
const HOUSE_POSITIONS: Array[Vector2] = [
	Vector2(-12, 6), Vector2(0, 12), Vector2(12, 6),
	Vector2(14, -8), Vector2(-14, -8), Vector2(-26, 2),
]
const FIELD_POSITIONS: Array[Vector2] = [
	Vector2(-24, 22), Vector2(-10, 26), Vector2(6, 24), Vector2(22, 20),
	Vector2(-38, 10), Vector2(34, 6), Vector2(6, 40),
]
const SAWMILL_POS := Vector2(28.0, -14.0)
const STONECUTTER_POS := Vector2(-28.0, -14.0)
const GUARD_POST := Vector2(2.0, -4.0)
const BUILDER_YARD := Vector2(-4.0, -2.0)
## S8 evening routine destinations (match the WorldDecor building placements).
const MARKET_POS := Vector2(26.0, -2.0)
const CHURCH_POS := Vector2(-2.0, -27.0)

const MODEL_SOLDIER := "CHR_Soldier_Infantry_Base"
const MODEL_MILITIA := "CHR_Militia_Spear_Base"
const MODEL_CHILD := "CHR_Civilian_Child_A"
const MODEL_FEMALE := "CHR_Civilian_Female_A"
const MODEL_MALE := "CHR_Civilian_Male_A"

var society: PopulationManager
var military: MilitaryManager
var workers: Dictionary = {}    # person_id -> WorkerVisual
var _scenes: Dictionary = {}    # model key -> PackedScene (or null when missing)


func setup(society_ref: PopulationManager, military_ref: MilitaryManager) -> void:
	society = society_ref
	military = military_ref
	if society != null and not society.state_changed.is_connected(sync):
		society.state_changed.connect(sync)
	if military != null and not military.state_changed.is_connected(sync):
		military.state_changed.connect(sync)
	sync()


func reset() -> void:
	## Rebuilds every body (after loading a save or changing scene state).
	for worker in workers.values():
		worker.queue_free()
	workers.clear()
	sync()


func sync() -> void:
	## Adds/removes/re-skins worker bodies so they match the living Society people.
	if society == null:
		return
	for person_id in workers.keys():
		var existing: PersonData = society.persons.get(person_id)
		if existing == null or not existing.alive or existing.departed:
			var stale: WorkerVisual = workers[person_id]
			workers.erase(person_id)
			stale.queue_free()
	for person in society.persons.values():
		if not person.alive or person.departed:
			continue
		var key := model_for(person)
		if not workers.has(person.id):
			var worker := WorkerVisual.new()
			worker.name = "Worker_%d" % person.id
			add_child(worker)
			worker.setup(person.id, _scene(key), key)
			worker.walk_speed = walk_speed_for(person)
			worker.teleport(home_for(person))
			workers[person.id] = worker
		else:
			var worker: WorkerVisual = workers[person.id]
			worker.walk_speed = walk_speed_for(person)
			if worker.model_key != key:
				worker.set_model(_scene(key), key)


func update_visuals(delta: float, _season_seconds: float = 0.0, focus: Vector2 = Vector2.ZERO,
		max_distance: float = 70.0) -> void:
	## Called every frame from the game scene: drives movement and animation state.
	## Workers farther than max_distance from the camera focus are not updated (distance LOD).
	if society == null or delta <= 0.0:
		return
	for person_id in workers:
		var person: PersonData = society.persons.get(person_id)
		var worker: WorkerVisual = workers[person_id]
		if person == null or not person.alive or person.departed:
			continue
		if Vector2(worker.position.x - focus.x, worker.position.z - focus.y).length() > max_distance:
			continue
		var activity: StringName = person.current_activity
		var home := home_for(person)
		var work_anim := work_animation_for(worker.model_key)
		var target := home
		var working := false
		var hide_when_arrived := false
		var on_duty := false
		if military != null:
			var profile := military.active_profile(person.id)
			on_duty = profile != null and (profile.service_status == MilitaryManager.STATUS_ACTIVE_PROFESSIONAL
				or profile.service_status == MilitaryManager.STATUS_ACTIVE_MILITIA)
		if activity == &"SLEEPING":
			target = home
			hide_when_arrived = true
		elif activity == &"EATING":
			target = home
		elif on_duty:
			target = guard_post_for(person)
			working = true
		elif activity == &"WORKING":
			target = workplace_for(person)
			working = true
		elif activity == &"WAITING":
			# Blocked job chain step: stays at the workplace without working.
			target = workplace_for(person)
		elif activity == &"TRAVELLING":
			target = workplace_for(person)
		elif activity == &"SHOPPING":
			target = market_spot_for(person)
		elif activity == &"WORSHIP":
			target = church_spot_for(person)
		# HOUSEHOLD_TASK, SOCIALIZING, RESTING and IDLE stay at home (default target).
		worker.update_visual(delta, target, working, work_anim, hide_when_arrived)


func model_for(person: PersonData) -> String:
	## Service overrides job; children, job variants and generic sex models follow.
	if military != null:
		var profile := military.active_profile(person.id)
		if profile != null:
			if profile.service_type == MilitaryManager.PROFESSIONAL:
				return MODEL_SOLDIER
			return MODEL_MILITIA
	if person.age < CHILD_AGE:
		return MODEL_CHILD
	match person.job_id:
		&"farmer":
			return "CHR_Civilian_Farmer_A"
		&"woodcutter":
			return "CHR_Civilian_Woodcutter_A"
		&"quarryman":
			return "CHR_Civilian_Quarryman_A"
		&"builder":
			return "CHR_Civilian_Builder_A"
		&"guard":
			return "CHR_Civilian_Guard_A"
	if person.sex == PersonData.Sex.FEMALE:
		return MODEL_FEMALE
	return MODEL_MALE


func work_animation_for(model_key: String) -> StringName:
	match model_key:
		"CHR_Civilian_Farmer_A":
			return &"hoe"
		"CHR_Civilian_Woodcutter_A":
			return &"chop"
		"CHR_Civilian_Quarryman_A":
			return &"mine"
		"CHR_Civilian_Builder_A":
			return &"smith"
		"CHR_Civilian_Guard_A", MODEL_SOLDIER, MODEL_MILITIA:
			return &"guard"
	return &"idle"


func walk_speed_for(person: PersonData) -> float:
	## Society System §10: walking speed = base x (0.8 + Speed / 250); children are slower.
	var speed := BASE_WALK_SPEED * (0.8 + person.attr("speed") / 250.0)
	if person.age < CHILD_AGE:
		speed *= 0.8
	return speed


func home_for(person: PersonData) -> Vector2:
	## Front door of the household's house (first houses in the village layout).
	var household_id: int = maxi(person.household_id, 1)
	var index := (household_id - 1) % HOUSE_POSITIONS.size()
	var base: Vector2 = HOUSE_POSITIONS[index]
	var ring := float((household_id - 1) / HOUSE_POSITIONS.size())
	var toward := VILLAGE_CENTER - base
	var door := base
	if toward.length() > 0.01:
		door += toward.normalized() * 3.6
	door += Vector2(ring * 3.0, 0.0)
	return door + _person_offset(person.id, 1.0)


func workplace_for(person: PersonData) -> Vector2:
	match person.job_id:
		&"farmer":
			var field: Vector2 = FIELD_POSITIONS[person.id % FIELD_POSITIONS.size()]
			return field + _person_offset(person.id, 2.4)
		&"woodcutter":
			return SAWMILL_POS + Vector2(-4.0, 2.5) + _person_offset(person.id, 1.2)
		&"quarryman":
			return STONECUTTER_POS + Vector2(4.0, 2.5) + _person_offset(person.id, 1.2)
		&"builder":
			return BUILDER_YARD + _person_offset(person.id, 1.2)
		&"guard":
			return guard_post_for(person)
	return home_for(person)


func guard_post_for(person: PersonData) -> Vector2:
	return GUARD_POST + _person_offset(person.id, 1.8)


func market_spot_for(person: PersonData) -> Vector2:
	## Evening shopping: stand in front of the market stalls.
	return MARKET_POS + Vector2(-3.2, 2.0) + _person_offset(person.id, 1.0)


func church_spot_for(person: PersonData) -> Vector2:
	## Evening worship: stand at the church door.
	return CHURCH_POS + Vector2(0.0, 3.6) + _person_offset(person.id, 1.0)


func _person_offset(person_id: int, radius: float) -> Vector2:
	## Deterministic golden-angle scatter so people never stand in the same spot.
	var angle := float(person_id) * 2.399963
	return Vector2(cos(angle), sin(angle)) * radius


func _scene(key: String) -> PackedScene:
	if _scenes.has(key):
		return _scenes[key]
	var path := MODEL_DIR + key + ".glb"
	var packed: PackedScene = null
	if ResourceLoader.exists(path):
		packed = load(path) as PackedScene
	if packed == null:
		push_warning("Missing character model: " + path)
	_scenes[key] = packed
	return packed
