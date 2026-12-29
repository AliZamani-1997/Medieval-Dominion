extends SceneTree
## Headless checks for M08: villager and soldier visual layer (character GLBs, model
## selection by sex/job/service, daily-routine movement, animations, lifecycle, save/load).
## Run: godot --headless --path . --script res://tests/test_visuals.gd

const EXPECTED_MODELS: Array[String] = [
	"CHR_Civilian_Male_A", "CHR_Civilian_Female_A", "CHR_Civilian_Child_A",
	"CHR_Civilian_Farmer_A", "CHR_Civilian_Woodcutter_A", "CHR_Civilian_Quarryman_A",
	"CHR_Civilian_Builder_A", "CHR_Civilian_Guard_A", "CHR_Soldier_Infantry_Base",
	"CHR_Militia_Spear_Base",
]

var checks: int = 0
var failures: int = 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


func set_average(person: PersonData, speed: float = 50.0) -> void:
	person.age = 25
	person.attributes = {
		"strength": 50, "speed": int(speed), "technical": 50, "intellect": 50,
		"resilience": 50, "literacy": 0, "knowledge": 50, "religiousness": 50,
	}
	person.skills = {}
	person.pregnant = false


func make_world(seed_value: int) -> Dictionary:
	var society := PopulationManager.new()
	society.setup(seed_value, true)
	var military := MilitaryManager.new()
	military.setup(society, seed_value, false)
	var manager := WorkerVisualManager.new()
	root.add_child(manager)
	manager.setup(society, military)
	return {"society": society, "military": military, "manager": manager}


func free_world(world: Dictionary) -> void:
	var manager: WorkerVisualManager = world["manager"]
	var military: MilitaryManager = world["military"]
	var society: PopulationManager = world["society"]
	manager.queue_free()
	military.queue_free()
	society.queue_free()


func find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := find_anim_player(child)
		if found != null:
			return found
	return null


func count_meshes(node: Node) -> int:
	var count := 0
	if node is MeshInstance3D:
		count += 1
	for child in node.get_children():
		count += count_meshes(child)
	return count


# ------------------------------------------------------------------ 1. character models

func test_character_models() -> void:
	for model_name in EXPECTED_MODELS:
		var path := "res://assets/models/%s.glb" % model_name
		check(ResourceLoader.exists(path), "character model exists: %s" % model_name)
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var node := packed.instantiate()
		var player := find_anim_player(node)
		check(player != null and player.has_animation(&"idle") and player.has_animation(&"walk"),
			"%s has an AnimationPlayer with idle and walk clips" % model_name)
		check(count_meshes(node) >= 1, "%s contains skinned meshes" % model_name)
		if model_name == "CHR_Civilian_Farmer_A":
			check(player.has_animation(&"hoe"), "farmer model has the hoe work clip")
		elif model_name == "CHR_Civilian_Woodcutter_A":
			check(player.has_animation(&"chop"), "woodcutter model has the chop work clip")
		elif model_name == "CHR_Civilian_Quarryman_A":
			check(player.has_animation(&"mine"), "quarryman model has the mine work clip")
		elif model_name == "CHR_Civilian_Builder_A":
			check(player.has_animation(&"smith"), "builder model has the smith work clip")
		elif model_name == "CHR_Civilian_Guard_A" or model_name == "CHR_Militia_Spear_Base":
			check(player.has_animation(&"guard"), "%s has the guard clip" % model_name)
		elif model_name == "CHR_Soldier_Infantry_Base":
			check(player.has_animation(&"guard") and player.has_animation(&"thrust"),
				"soldier model has guard and thrust clips")
		node.free()


# ------------------------------------------------------------------ 2. spawn and model selection

func test_worker_spawn_and_models() -> void:
	var world := make_world(1)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var manager: WorkerVisualManager = world["manager"]
	check(manager.workers.size() == 8, "one worker body per living founder (%d)" % manager.workers.size())
	var models_ok := true
	var at_home_ok := true
	for person in society.persons.values():
		var worker: WorkerVisual = manager.workers.get(person.id)
		if worker == null or worker.model_node() == null or worker._animation == null:
			models_ok = false
			continue
		var expected := WorkerVisualManager.MODEL_FEMALE if person.sex == PersonData.Sex.FEMALE \
			else WorkerVisualManager.MODEL_MALE
		if worker.model_key != expected:
			models_ok = false
		var home := manager.home_for(person)
		if Vector2(worker.position.x, worker.position.z).distance_to(home) > 0.01:
			at_home_ok = false
	check(models_ok, "founders wear the male/female civilian models by sex")
	check(at_home_ok, "workers start at their household door")
	var first: WorkerVisual = manager.workers[1]
	check(first._current_anim == &"idle", "workers start with the idle animation")
	# Job models and work clips
	var job_models := {
		&"farmer": ["CHR_Civilian_Farmer_A", &"hoe"],
		&"woodcutter": ["CHR_Civilian_Woodcutter_A", &"chop"],
		&"quarryman": ["CHR_Civilian_Quarryman_A", &"mine"],
		&"builder": ["CHR_Civilian_Builder_A", &"smith"],
		&"guard": ["CHR_Civilian_Guard_A", &"guard"],
	}
	var jobs_ok := true
	for job_id in job_models:
		society.assign_job(1, job_id)
		var worker: WorkerVisual = manager.workers[1]
		var expected_key: String = job_models[job_id][0]
		var expected_anim: StringName = job_models[job_id][1]
		if worker.model_key != expected_key or not worker.has_animation(expected_anim):
			jobs_ok = false
	check(jobs_ok, "every civilian job switches to its tool-carrying model and work clip")
	# Military service models
	check(bool(military.recruit_professional(1)["ok"]), "recruit soldier 1")
	check(manager.workers[1].model_key == WorkerVisualManager.MODEL_SOLDIER, "professional soldier wears the infantry model")
	check(bool(military.mobilize_militia(2)["ok"]), "mobilize militia 2")
	check(manager.workers[2].model_key == WorkerVisualManager.MODEL_MILITIA, "militia member wears the militia model")
	check(bool(military.demobilize_militia(2)["ok"]), "demobilize militia 2")
	check(manager.workers[2].model_key == WorkerVisualManager.MODEL_FEMALE, "demobilized citizen returns to the civilian model")
	check(bool(military.discharge_professional(1)["ok"]), "discharge soldier 1")
	check(manager.workers[1].model_key == "CHR_Civilian_Guard_A", "discharged soldier returns to the restored civilian job model")
	# Children and dead/departed people
	var child := PersonData.new()
	child.id = 900
	child.name = "Child"
	child.sex = PersonData.Sex.MALE
	child.age = 8
	child.household_id = 1
	child.family_id = 1
	society.persons[900] = child
	manager.sync()
	check(manager.workers.has(900) and manager.workers[900].model_key == WorkerVisualManager.MODEL_CHILD,
		"child under 14 wears the child model")
	child.alive = false
	manager.sync()
	check(not manager.workers.has(900), "dead or departed people lose their worker body")
	society.persons.erase(900)
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 3. daily routine movement

func test_daily_routine_movement() -> void:
	var world := make_world(2)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var manager: WorkerVisualManager = world["manager"]
	for person in society.persons.values():
		set_average(person, 50.0)
	society.assign_job(1, &"woodcutter")
	society.assign_job(2, &"farmer")
	var worker: WorkerVisual = manager.workers[1]
	var workplace := manager.workplace_for(society.persons[1])
	var home := manager.home_for(society.persons[1])
	check(workplace.distance_to(home) > 5.0, "woodcutter workplace is away from home")
	check(absf(worker.walk_speed - 1.7) < 0.001, "walking speed = base x (0.8 + Speed/250) = 1.7 at Speed 50")
	# Travelling phase: worker walks toward the workplace
	society.set_schedule_time(25.0)
	check(society.persons[1].current_activity == &"TRAVELLING", "25 s is the travelling phase")
	var before := Vector2(worker.position.x, worker.position.z)
	manager.update_visuals(1.0, 25.0)
	var after := Vector2(worker.position.x, worker.position.z)
	check(after.distance_to(before) > 1.0, "worker moves during the travelling phase")
	check(after.distance_to(workplace) < before.distance_to(workplace), "worker moves toward the workplace")
	check(worker._current_anim == &"walk", "worker plays the walk clip while moving")
	manager.update_visuals(60.0, 25.0)
	check(Vector2(worker.position.x, worker.position.z).distance_to(workplace) < 0.3, "worker arrives at the workplace")
	# Working phase: work animation at the workplace
	society.set_schedule_time(50.0)
	check(society.persons[1].current_activity == &"WORKING", "50 s is a working phase")
	manager.update_visuals(0.1, 50.0)
	check(worker._current_anim == &"chop", "woodcutter plays the chop clip at work")
	check(not worker.visible == false, "worker is visible while working")
	# Farmer works in a field
	society.set_schedule_time(50.0)
	manager.update_visuals(60.0, 50.0)
	var farmer: WorkerVisual = manager.workers[2]
	var field := manager.workplace_for(society.persons[2])
	var in_field := false
	for field_pos in WorkerVisualManager.FIELD_POSITIONS:
		if field.distance_to(field_pos) < 3.0:
			in_field = true
	check(in_field, "farmer workplace is one of the crop fields")
	manager.update_visuals(0.1, 50.0)
	check(farmer._current_anim == &"hoe", "farmer plays the hoe clip at work")
	# Breakfast at home
	society.set_schedule_time(5.0)
	manager.update_visuals(60.0, 5.0)
	manager.update_visuals(0.1, 5.0)
	check(Vector2(worker.position.x, worker.position.z).distance_to(home) < 0.3, "worker returns home for breakfast")
	check(worker._current_anim == &"idle" and worker.visible, "worker idles visibly at home during meals")
	# Sleep: walk home, then hide inside
	society.set_schedule_time(170.0)
	check(society.persons[1].current_activity == &"SLEEPING", "170 s is the sleep phase")
	manager.update_visuals(60.0, 170.0)
	manager.update_visuals(0.1, 170.0)
	check(not worker.visible, "sleeping worker hides inside the house")
	society.set_schedule_time(5.0)
	manager.update_visuals(0.1, 5.0)
	check(worker.visible, "worker reappears at home in the morning")
	# Children stay home and idle
	society.assign_job(2, &"")
	manager.update_visuals(60.0, 50.0)
	check(manager.workers[2]._current_anim == &"idle", "jobless citizens idle at home during work hours")
	# On-duty soldiers stand at the guard post and play guard
	check(bool(military.recruit_professional(1)["ok"]), "recruit soldier 1")
	check(bool(military.recruit_professional(3)["ok"]), "recruit soldier 3")
	society.set_schedule_time(50.0)
	manager.update_visuals(60.0, 50.0)
	manager.update_visuals(0.1, 50.0)
	var soldier: WorkerVisual = manager.workers[1]
	var soldier3: WorkerVisual = manager.workers[3]
	var post := manager.guard_post_for(society.persons[1])
	check(Vector2(soldier.position.x, soldier.position.z).distance_to(post) < 0.3, "on-duty soldier walks to the guard post")
	check(soldier._current_anim == &"guard", "on-duty soldier plays the guard clip")
	var post3 := manager.guard_post_for(society.persons[3])
	check(post.distance_to(post3) > 0.5, "soldiers stand on separate spots at the post")
	# Leave sends the soldier home; meals take everyone home too
	check(military.start_leave(1), "soldier 1 goes on leave")
	manager.update_visuals(60.0, 50.0)
	manager.update_visuals(0.1, 50.0)
	check(Vector2(soldier.position.x, soldier.position.z).distance_to(home) < 0.3, "soldier on leave stays home")
	check(soldier._current_anim == &"idle", "soldier on leave idles at home")
	# Speed formula with a faster citizen and a child
	set_average(society.persons[4], 100.0)
	manager.sync()
	check(absf(manager.workers[4].walk_speed - 2.04) < 0.001, "Speed 100 gives walking speed 2.04")
	var child := PersonData.new()
	child.id = 901
	child.age = 9
	child.household_id = 2
	child.attributes = {"speed": 50}
	society.persons[901] = child
	manager.sync()
	check(absf(manager.workers[901].walk_speed - 1.36) < 0.001, "children walk slower (0.8 x adult speed)")
	society.persons.erase(901)
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 4. lifecycle, layout and reset

func test_lifecycle_layout_and_reset() -> void:
	var world := make_world(3)
	var society: PopulationManager = world["society"]
	var military: MilitaryManager = world["military"]
	var manager: WorkerVisualManager = world["manager"]
	for person in society.persons.values():
		set_average(person)
	# Households live near different houses
	var homes: Array[Vector2] = []
	for household_id in society.households:
		var household: HouseholdData = society.households[household_id]
		var member: PersonData = society.persons[household.member_ids[0]]
		var home := manager.home_for(member)
		check(absf(home.x) < 50.0 and absf(home.y) < 50.0, "household %d home is inside the village area" % household_id)
		var unique := true
		for other in homes:
			if home.distance_to(other) < 3.0:
				unique = false
		check(unique, "household %d home does not overlap another household" % household_id)
		homes.append(home)
	# Woodcutter near the sawmill, quarryman near the stonecutter, builder and guard near the centre
	society.assign_job(1, &"woodcutter")
	society.assign_job(3, &"quarryman")
	society.assign_job(4, &"builder")
	society.assign_job(5, &"guard")
	check(manager.workplace_for(society.persons[1]).distance_to(WorkerVisualManager.SAWMILL_POS) < 8.0,
		"woodcutter works next to the sawmill")
	check(manager.workplace_for(society.persons[3]).distance_to(WorkerVisualManager.STONECUTTER_POS) < 8.0,
		"quarryman works next to the stonecutter")
	check(manager.workplace_for(society.persons[4]).distance_to(WorkerVisualManager.BUILDER_YARD) < 3.0,
		"builder works at the building yard")
	check(manager.workplace_for(society.persons[5]).distance_to(WorkerVisualManager.GUARD_POST) < 3.0,
		"guard job stands at the guard post")
	# Death removes the body through the Society hook + sync
	var dying: PersonData = society.persons[6]
	society._kill_person(dying, {"deaths": 0})
	manager.sync()
	check(not manager.workers.has(6), "dead person's worker body is removed")
	check(manager.workers.size() == 7, "seven workers remain after one death")
	# Reset rebuilds every body from scratch
	manager.reset()
	check(manager.workers.size() == 7, "reset rebuilds the bodies for every living person")
	var rebuilt: WorkerVisual = manager.workers[1]
	check(rebuilt != null and rebuilt.model_key == "CHR_Civilian_Woodcutter_A", "reset keeps the job model selection")
	# Save/load round trip keeps the visual mapping in sync
	check(bool(military.recruit_professional(1)["ok"]), "recruit soldier 1 before saving")
	check(bool(military.mobilize_militia(2)["ok"]), "mobilize militia 2 before saving")
	var society_data: Variant = JSON.parse_string(JSON.stringify(society.to_dict()))
	var military_data: Variant = JSON.parse_string(JSON.stringify(military.to_dict()))
	var copy_society := PopulationManager.new()
	copy_society.setup(99, true)
	var copy_military := MilitaryManager.new()
	copy_military.setup(copy_society, 99, false)
	copy_society.from_dict(society_data)
	copy_military.from_dict(military_data)
	var copy_manager := WorkerVisualManager.new()
	root.add_child(copy_manager)
	copy_manager.setup(copy_society, copy_military)
	check(copy_manager.workers.size() == 7, "loaded village spawns one body per living person")
	check(copy_manager.workers[1].model_key == WorkerVisualManager.MODEL_SOLDIER,
		"loaded soldier keeps the infantry model")
	check(copy_manager.workers[2].model_key == WorkerVisualManager.MODEL_MILITIA,
		"loaded militia keeps the militia model")
	copy_manager.queue_free()
	copy_military.queue_free()
	copy_society.queue_free()
	free_world(world)
	await process_frame


# ------------------------------------------------------------------ 5. main scene integration

func test_main_scene_integration() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var manager := scene.get("_workers") as WorkerVisualManager
	var society := scene.get("society") as PopulationManager
	var military := scene.get("military") as MilitaryManager
	check(manager != null, "main scene creates the village visual manager")
	check(manager != null and manager.workers.size() == 8, "main scene shows all eight founders in the world")
	var all_have_bodies := true
	for worker in manager.workers.values():
		if worker.model_node() == null or worker._animation == null:
			all_have_bodies = false
	check(all_have_bodies, "every founder has a visible animated body in the main scene")
	var worker: WorkerVisual = manager.workers[1]
	check(society.assign_job(1, &"woodcutter"), "assign woodcutter job in the main scene")
	check(worker.model_key == "CHR_Civilian_Woodcutter_A", "job change swaps the model in the running scene")
	check(bool(military.recruit_professional(1)["ok"]), "recruit soldier in the main scene")
	check(worker.model_key == WorkerVisualManager.MODEL_SOLDIER, "recruiting swaps to the soldier model in the running scene")
	var clock := scene.get_node("TimeController") as TimeController
	clock.skip_season()
	check(manager.workers.size() == society.population(), "worker count matches the living population after a season")
	scene.queue_free()
	await process_frame


func _init() -> void:
	test_character_models()
	await test_worker_spawn_and_models()
	await test_daily_routine_movement()
	await test_lifecycle_layout_and_reset()
	await test_main_scene_integration()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
