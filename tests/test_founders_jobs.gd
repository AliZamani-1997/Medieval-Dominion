extends SceneTree
## S3 gate checks (founders and jobs): coin accounts instead of a single Gold value, eight
## founders with the documented attribute ranges, Worker bodies linked to person_id with the
## walking-speed formula, the five JobDefinition resources, the star-rated assignment panel,
## and the gate flow: the player assigns all eight through the panel, they walk and work,
## and the state survives save/load.
## Run: godot --headless --path . --script res://tests/test_founders_jobs.gd

const EXPECTED_JOBS: Dictionary = {
	&"farmer": {"base_output": 30.0, "product": &"food", "state_resource": &"land", "wage": 0, "tool": &"tool_hoe"},
	&"woodcutter": {"base_output": 20.0, "product": &"wood", "state_resource": &"forest", "wage": 0, "tool": &"tool_axe"},
	&"quarryman": {"base_output": 15.0, "product": &"stone", "state_resource": &"quarry", "wage": 0, "tool": &"tool_pickaxe"},
	&"builder": {"base_output": 0.0, "product": &"", "state_resource": &"", "wage": 2500, "tool": &"tool_hammer"},
	&"guard": {"base_output": 0.0, "product": &"", "state_resource": &"", "wage": 2500, "tool": &""},
}
const JOB_MODELS: Dictionary = {
	&"farmer": "CHR_Civilian_Farmer_A", &"woodcutter": "CHR_Civilian_Woodcutter_A",
	&"quarryman": "CHR_Civilian_Quarryman_A", &"builder": "CHR_Civilian_Builder_A",
	&"guard": "CHR_Civilian_Guard_A",
}
const WORK_ANIMS: Dictionary = {
	&"farmer": &"hoe", &"woodcutter": &"chop", &"quarryman": &"mine",
	&"builder": &"smith", &"guard": &"guard",
}
const TABLE_PLAN: Array[StringName] = [
	&"woodcutter", &"farmer", &"quarryman", &"farmer",
	&"builder", &"farmer", &"guard", &"farmer",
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


func make_society(seed_value: int, with_stock: bool) -> PopulationManager:
	var society := PopulationManager.new()
	society.setup(seed_value, with_stock)
	return society


func backup_save() -> Variant:
	if FileAccess.file_exists(SaveManager.SAVE_PATH):
		return FileAccess.get_file_as_bytes(SaveManager.SAVE_PATH)
	return null


func restore_save(backup: Variant) -> void:
	if backup == null:
		if FileAccess.file_exists(SaveManager.SAVE_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.SAVE_PATH))
		return
	DirAccess.make_dir_recursive_absolute(SaveManager.SAVE_DIR)
	var file := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_buffer(backup)
		file.close()


func rows_with_meta(node: Node, key: String, out: Array) -> void:
	for child in node.get_children():
		if child.has_meta(key):
			out.append(child)
		rows_with_meta(child, key, out)


# ------------------------------------------------------------------ 1. coin accounts, no single Gold value

func test_coin_accounts() -> void:
	var society := make_society(7, true)
	var accounts: Dictionary = society.treasury.accounts
	check(accounts.has("treasury") and accounts.has("trader"), "treasury and external trader accounts exist")
	var houses_ok := true
	for household in society.households.values():
		if not accounts.has("house_%d" % household.id):
			houses_ok = false
	check(houses_ok, "every household has its own coin account")
	check(not accounts.has("gold") and not accounts.has("village_gold"), "there is no single shared Gold account")
	var no_gold_field := true
	for household in society.households.values():
		if "gold" in household or "money" in household or "money_balance" in household:
			no_gold_field = false
	check(no_gold_field, "households hold no embedded gold value; money lives only in the ledger accounts")
	check(society.treasury.balance("treasury") == 100000 and society.treasury.balance("house_1") == 0,
		"treasury starts at 1000 coins and households at 0")
	var total_before := society.treasury.total_village_coins()
	check(society.treasury.transfer("treasury", "house_1", 2500, "test_grant"), "coin transfer between accounts")
	check(society.treasury.balance("house_1") == 2500 and society.treasury.balance("treasury") == 97500,
		"accounts move exactly by the transferred amount")
	check(society.treasury.total_village_coins() == total_before, "the transfer creates no money")
	check(society.treasury.ledger.size() == 1 and str(society.treasury.ledger[0]["reason"]) == "test_grant",
		"the transfer is logged with its reason")
	society.free()


# ------------------------------------------------------------------ 2. eight founders and attribute ranges

func test_founder_ranges() -> void:
	var seeds := 30
	var founders := 0
	var ages_ok := true
	var born_ok := true
	var strength_ok := true
	var literacy_ok := true
	var knowledge_ok := true
	var religiousness_ok := true
	var household_ok := true
	var male_over_80 := 0
	var female_over_80 := 0
	var male_strength_min := 1000
	var female_strength_max := 0
	var distinct := {}
	for seed_value in range(1, seeds + 1):
		var society := make_society(seed_value, false)
		if society.persons.size() != 8 or society.households.size() != 4:
			household_ok = false
		for household in society.households.values():
			if household.member_ids.size() != 2:
				household_ok = false
				continue
			var sexes: Array[int] = []
			for member_id in household.member_ids:
				var person: PersonData = society.persons[member_id]
				sexes.append(int(person.sex))
				founders += 1
				if person.age < 18 or person.age > 25:
					ages_ok = false
				var attrs: Dictionary = person.attributes
				for key in ["speed", "technical", "intellect", "resilience"]:
					var value := int(attrs[key])
					if value < 20 or value > 80:
						born_ok = false
				var strength := int(attrs["strength"])
				if person.sex == PersonData.Sex.MALE:
					if strength < 25 or strength > 85:
						strength_ok = false
					male_strength_min = mini(male_strength_min, strength)
					if strength > 80:
						male_over_80 += 1
				else:
					if strength < 20 or strength > 80:
						strength_ok = false
					female_strength_max = maxi(female_strength_max, strength)
					if strength > 80:
						female_over_80 += 1
				var literacy := int(attrs["literacy"])
				var knowledge := int(attrs["knowledge"])
				var religiousness := int(attrs["religiousness"])
				if literacy < 0 or literacy > 40:
					literacy_ok = false
				if knowledge < 10 or knowledge > 40:
					knowledge_ok = false
				if religiousness < 0 or religiousness > 100:
					religiousness_ok = false
				for key in attrs:
					if int(attrs[key]) < 0 or int(attrs[key]) > 100:
						born_ok = false
				distinct["%d:%d" % [strength, literacy]] = true
			sexes.sort()
			if sexes != [0, 1]:
				household_ok = false
		society.free()
	check(founders == seeds * 8, "every seed founds eight people (%d founders over %d seeds)" % [founders, seeds])
	check(household_ok, "four households, each a couple of one man and one woman")
	check(ages_ok, "all founders are aged 18-25")
	check(born_ok, "born-with attributes are 20-80 and every attribute stays 0-100")
	check(strength_ok, "strength respects the male +5 offset (male 25-85, female 20-80)")
	check(male_over_80 > 0 and female_over_80 == 0,
		"male strength can exceed 80 through the offset (%d cases), female never (%d)" % [male_over_80, female_over_80])
	check(literacy_ok, "literacy is 0-40")
	check(knowledge_ok, "knowledge is 10-40")
	check(religiousness_ok, "religiousness is 0-100")
	check(distinct.size() > 20, "founders vary between seeds (%d distinct strength/literacy pairs)" % distinct.size())


# ------------------------------------------------------------------ 3. Worker bodies linked to person_id, walk speed formula

func test_worker_link_and_walk_speed() -> void:
	var society := make_society(3, true)
	var military := MilitaryManager.new()
	military.setup(society, 3, false)
	var manager := WorkerVisualManager.new()
	root.add_child(manager)
	manager.setup(society, military)
	check(manager.workers.size() == 8, "one Worker body per founder (%d)" % manager.workers.size())
	var linked := true
	for person in society.persons.values():
		var worker: WorkerVisual = manager.workers.get(person.id)
		if worker == null or worker.person_id != person.id or worker.name != "Worker_%d" % person.id:
			linked = false
	check(linked, "every Worker body is linked to its person_id")
	var person: PersonData = society.persons[1]
	person.attributes["speed"] = 50
	check(absf(manager.walk_speed_for(person) - 1.7) < 0.001,
		"Speed 50 gives base x (0.8 + 50/250) = 1.7 (%.3f)" % manager.walk_speed_for(person))
	person.attributes["speed"] = 100
	check(absf(manager.walk_speed_for(person) - 1.7 * 1.2) < 0.001,
		"Speed 100 gives 2.04 (%.3f)" % manager.walk_speed_for(person))
	person.attributes["speed"] = 0
	check(absf(manager.walk_speed_for(person) - 1.7 * 0.8) < 0.001,
		"Speed 0 gives 1.36 (%.3f)" % manager.walk_speed_for(person))
	person.attributes["speed"] = 100
	manager.sync()
	check(absf(manager.workers[1].walk_speed - 2.04) < 0.001, "the body's walk speed follows the Speed attribute after sync")
	manager.queue_free()
	military.free()
	society.free()
	await process_frame


# ------------------------------------------------------------------ 4. JobDefinition resources

func test_job_resources() -> void:
	var society := make_society(5, false)
	check(society.jobs.size() == 5, "five job definitions are loaded (%d)" % society.jobs.size())
	check(PopulationManager.JOB_ORDER == [&"farmer", &"woodcutter", &"quarryman", &"builder", &"guard"],
		"job order is farmer, woodcutter, quarryman, builder, guard")
	for job_id in EXPECTED_JOBS:
		var path := "res://resources/jobs/%s.tres" % str(job_id)
		check(ResourceLoader.exists(path), "job resource exists: %s" % path)
		var job := load(path) as JobDefinition
		check(job != null and job.id == job_id and job.display_name != "", "JobDefinition loads with id and name: %s" % str(job_id))
		if job == null:
			continue
		var expected: Dictionary = EXPECTED_JOBS[job_id]
		check(absf(job.base_output - float(expected["base_output"])) < 0.001,
			"%s base output is %.0f" % [str(job_id), float(expected["base_output"])])
		check(job.product == expected["product"] and job.state_resource == expected["state_resource"],
			"%s produces '%s' from state resource '%s'" % [str(job_id), str(expected["product"]), str(expected["state_resource"])])
		check(job.wage == int(expected["wage"]), "%s wage is %d hundredths" % [str(job_id), int(expected["wage"])])
		check(job.required_tool == expected["tool"], "%s requires tool '%s'" % [str(job_id), str(expected["tool"])])
		var weight_sum := 0.0
		for key in job.weights:
			weight_sum += float(job.weights[key])
		check(absf(weight_sum - 1.0) < 0.001, "%s aptitude weights sum to 1.0" % str(job_id))
	check(society.jobs.has(&"farmer") and society.jobs.has(&"woodcutter") and society.jobs.has(&"quarryman")
		and society.jobs.has(&"builder") and society.jobs.has(&"guard"), "society exposes all five jobs")
	for job_id in EXPECTED_JOBS:
		var stars := society.fit_stars(society.persons[1], job_id)
		var star_ok := stars.length() == 5
		for i in stars.length():
			if stars[i] != "★" and stars[i] != "☆":
				star_ok = false
		check(star_ok, "fit stars for %s are five star glyphs (%s)" % [str(job_id), stars])
	society.free()


# ------------------------------------------------------------------ 5. gate flow: assign all eight through the panel, walk, work, save/load

func test_gate_flow() -> void:
	var backup: Variant = backup_save()
	if FileAccess.file_exists(SaveManager.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.SAVE_PATH))
	var original_settings := [GameSettings.default_speed_index, GameSettings.fullscreen, GameSettings.show_fps,
		GameSettings.graphics_quality]
	GameSettings.default_speed_index = 0
	GameSettings.fullscreen = false
	GameSettings.show_fps = false
	GameSettings.graphics_quality = 2
	var packed := load("res://scenes/main.tscn") as PackedScene
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var society := scene.get("society") as PopulationManager
	var manager := scene.get("_workers") as WorkerVisualManager
	var panel := scene.get("_panel") as SocietyPanel
	var clock := scene.get_node("TimeController") as TimeController
	check(manager != null and manager.workers.size() == 8, "the running village shows eight Worker bodies")
	scene.call("_toggle_society_panel")
	check(panel.visible, "the society assignment panel opens")
	var rows: Array = []
	rows_with_meta(panel, "person_id", rows)
	check(rows.size() == 8, "the panel lists all eight founders (%d rows)" % rows.size())
	var row_by_person := {}
	for row in rows:
		row_by_person[int(row.get_meta("person_id"))] = row
	var buttons_ok := true
	for person_id in range(1, 9):
		var row: Node = row_by_person.get(person_id)
		var button: OptionButton = null
		if row != null:
			button = row.find_child("JobButton", true, false) as OptionButton
		if button == null or button.item_count != 6:
			buttons_ok = false
	check(buttons_ok, "every person row has a job selector with Idle and the five jobs")
	# The player assigns all eight through the panel's job selectors.
	for person_id in range(1, 9):
		var row: Node = row_by_person[person_id]
		var button := row.find_child("JobButton", true, false) as OptionButton
		var index := PopulationManager.JOB_ORDER.find(TABLE_PLAN[person_id - 1]) + 1
		button.select(index)
		button.item_selected.emit(index)
	var assigned_ok := true
	for person_id in range(1, 9):
		if society.persons[person_id].job_id != TABLE_PLAN[person_id - 1]:
			assigned_ok = false
	check(assigned_ok, "selecting a job in the panel assigns it to the person")
	var stars_ok := true
	var models_ok := true
	var anims_ok := true
	for person_id in range(1, 9):
		var person: PersonData = society.persons[person_id]
		var row: Node = row_by_person[person_id]
		var fit := row.find_child("FitLabel", true, false) as Label
		if fit == null or fit.text != society.fit_stars(person, person.job_id) or fit.text.length() != 5:
			stars_ok = false
		var worker: WorkerVisual = manager.workers[person_id]
		if worker.model_key != str(JOB_MODELS[person.job_id]):
			models_ok = false
		if manager.work_animation_for(worker.model_key) != WORK_ANIMS[person.job_id]:
			anims_ok = false
	check(stars_ok, "the panel shows a live star rating for every assigned job")
	check(models_ok, "every founder's body swapped to the model of their job")
	check(anims_ok, "every job model has its work clip (hoe, chop, mine, smith, guard)")
	# They walk to work ...
	society.set_schedule_time(25.0)
	var before := {}
	for person_id in manager.workers:
		var worker: WorkerVisual = manager.workers[person_id]
		before[person_id] = Vector2(worker.position.x, worker.position.z)
	manager.update_visuals(1.0, 25.0)
	var walked := 0
	var walking_anim := 0
	for person_id in manager.workers:
		var worker: WorkerVisual = manager.workers[person_id]
		if Vector2(worker.position.x, worker.position.z).distance_to(before[person_id]) > 0.5:
			walked += 1
		if worker._current_anim == &"walk":
			walking_anim += 1
	check(walked == 8 and walking_anim == 8, "all eight founders walk toward work with the walk clip (%d/%d)" % [walked, walking_anim])
	manager.update_visuals(60.0, 25.0)
	var arrived := 0
	for person_id in manager.workers:
		var person: PersonData = society.persons[person_id]
		var worker: WorkerVisual = manager.workers[person_id]
		if Vector2(worker.position.x, worker.position.z).distance_to(manager.workplace_for(person)) < 0.3:
			arrived += 1
	check(arrived == 8, "all eight founders arrive at their workplaces (%d/8)" % arrived)
	# ... and they work there.
	society.set_schedule_time(50.0)
	manager.update_visuals(0.1, 50.0)
	var working := 0
	var work_anim_ok := 0
	for person_id in manager.workers:
		var person: PersonData = society.persons[person_id]
		var worker: WorkerVisual = manager.workers[person_id]
		if person.current_activity == &"WORKING":
			working += 1
		if worker._current_anim == WORK_ANIMS[person.job_id]:
			work_anim_ok += 1
	check(working == 8, "all eight founders are WORKING during the work phase (%d/8)" % working)
	check(work_anim_ok == 8, "all eight founders play their job work clip (%d/8)" % work_anim_ok)
	# One season passes, then the player saves.
	clock.skip_season()
	await process_frame
	var skill_before := float(society.persons[1].skills.get(&"woodcutter", 0.0))
	check(skill_before > 0.0, "the woodcutter learned the job skill during the season (%.1f)" % skill_before)
	check(bool(scene.call("_save")), "the player saves with all eight assigned")
	# Change the state after saving.
	society.assign_job(1, &"")
	society.assign_job(2, &"guard")
	check(society.persons[1].job_id == &"" and society.persons[2].job_id == &"guard", "state changed after saving")
	check(manager.workers[1].model_key == WorkerVisualManager.MODEL_MALE, "clearing the job restores the generic body")
	# Load: assignments, skills and bodies come back.
	check(bool(scene.call("_load")), "the save loads")
	var restored_ok := true
	for person_id in range(1, 9):
		if society.persons[person_id].job_id != TABLE_PLAN[person_id - 1]:
			restored_ok = false
	check(restored_ok, "all eight assignments survive save/load")
	check(absf(float(society.persons[1].skills.get(&"woodcutter", 0.0)) - skill_before) < 0.001,
		"job skill survives save/load (%.1f)" % float(society.persons[1].skills.get(&"woodcutter", 0.0)))
	check(clock.season_index == 1, "the saved season is restored")
	check(manager.workers.size() == 8, "eight Worker bodies are rebuilt after load")
	var bodies_ok := true
	for person_id in range(1, 9):
		var worker: WorkerVisual = manager.workers.get(person_id)
		if worker == null or worker.person_id != person_id or worker.model_key != str(JOB_MODELS[TABLE_PLAN[person_id - 1]]):
			bodies_ok = false
	check(bodies_ok, "every body shows the job model again after load")
	scene.queue_free()
	await process_frame
	GameSettings.default_speed_index = original_settings[0]
	GameSettings.fullscreen = original_settings[1]
	GameSettings.show_fps = original_settings[2]
	GameSettings.graphics_quality = original_settings[3]
	GameSettings.save_settings()
	GameSession.reset()
	restore_save(backup)


func _init() -> void:
	test_coin_accounts()
	test_founder_ranges()
	await test_worker_link_and_walk_speed()
	test_job_resources()
	await test_gate_flow()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
