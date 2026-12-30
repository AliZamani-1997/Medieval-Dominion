extends SceneTree
## S14 release checks (New_Roadmap S14):
##   * guided tutorial: step order, advance conditions, skip, save round trip, overlay card;
##   * save migration: a v1 save file loads as v2 with the tutorial finished, v2 round-trips;
##   * large-village stress: 64 households / 248 people run 12 full seasons with the economy
##     invariants intact, per-season time under budget and an identical reloaded copy;
##   * export setup: `export_presets.cfg` is a valid Windows Desktop preset that keeps
##     tests and tools out of the build, `tools/export_game.gd` parses and reads the preset.
## Run: godot --headless --path . --script res://tests/test_s14_release.gd

const SEASONS: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const VILLAGE_ROLES: Array[StringName] = [
	&"farmer", &"farmer", &"woodcutter", &"farmer", &"quarryman",
	&"farmer", &"builder", &"farmer", &"guard", &"farmer",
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


# ------------------------------------------------------------------ 1. guided tutorial

func test_tutorial_sequence() -> void:
	var tutorial := TutorialManager.new()
	check(tutorial.is_active() and str(tutorial.current_step().get("id", "")) == "jobs",
		"tutorial starts at the jobs step")
	check(tutorial.progress_text() == "1 / 4", "tutorial starts at progress 1 / 4")
	check(TutorialManager.STEPS.size() == 4, "tutorial has four steps")
	check(not tutorial.update({"idle_adults": 2, "working_adults": 0}) and tutorial.step_index == 0,
		"idle founders keep the tutorial on the jobs step")
	check(not tutorial.update({"idle_adults": 0, "working_adults": 0}) and tutorial.step_index == 0,
		"no working adult does not complete the jobs step")
	check(tutorial.update({"idle_adults": 0, "working_adults": 3}) and str(tutorial.current_step().get("id", "")) == "end_season",
		"every adult employed advances to the season step")
	check(tutorial.progress_text() == "2 / 4", "progress shows 2 / 4 after the first step")
	check(not tutorial.update({"idle_adults": 0, "working_adults": 3, "seasons_ended": 0}) and str(tutorial.current_step().get("id", "")) == "end_season",
		"an unfinished first season keeps the season step")
	check(tutorial.update({"seasons_ended": 1}) and str(tutorial.current_step().get("id", "")) == "workshop",
		"ending the first season advances to the workshop step")
	check(not tutorial.update({"seasons_ended": 1, "production_runs": 0}) and str(tutorial.current_step().get("id", "")) == "workshop",
		"no workshop order keeps the workshop step")
	check(tutorial.update({"seasons_ended": 1, "production_runs": 1}) and str(tutorial.current_step().get("id", "")) == "challenges",
		"a finished workshop order advances to the challenges step")
	check(not tutorial.update({"challenges_opened": 0}) and tutorial.is_active(),
		"an unopened challenges panel keeps the last step")
	check(tutorial.update({"challenges_opened": 1}) and tutorial.finished and not tutorial.is_active(),
		"opening the challenges panel finishes the tutorial")
	check(tutorial.current_step().is_empty() and tutorial.progress_text() == "done",
		"a finished tutorial has no current step and reads done")
	check(not tutorial.update({"idle_adults": 0, "working_adults": 3, "seasons_ended": 9, "production_runs": 9, "challenges_opened": 9}),
		"update is a no-op once finished")
	var eager := TutorialManager.new()
	check(eager.update({"idle_adults": 0, "working_adults": 3, "seasons_ended": 2, "production_runs": 1, "challenges_opened": 1})
		and eager.finished and eager.step_index == TutorialManager.STEPS.size(),
		"a state meeting every condition finishes the tutorial in one update")
	var skipper := TutorialManager.new()
	skipper.skip()
	check(skipper.skipped and not skipper.is_active() and skipper.current_step().is_empty() and skipper.progress_text() == "skipped",
		"skip hides the tutorial and reads skipped")
	check(not skipper.update({"idle_adults": 0, "working_adults": 3, "seasons_ended": 5, "production_runs": 5, "challenges_opened": 5}) and not skipper.finished,
		"a skipped tutorial does not advance or finish")
	var mid := TutorialManager.new()
	mid.update({"idle_adults": 0, "working_adults": 3})
	mid.update({"seasons_ended": 1})
	var restored := TutorialManager.new()
	restored.from_dict(JSON.parse_string(JSON.stringify(mid.to_dict())))
	check(restored.step_index == 2 and str(restored.current_step().get("id", "")) == "workshop" and not restored.finished and not restored.skipped,
		"tutorial state survives a JSON save round trip at the workshop step")
	var clamped := TutorialManager.new()
	clamped.from_dict({"step_index": 99, "finished": false, "skipped": false})
	check(clamped.step_index == TutorialManager.STEPS.size() and clamped.finished and not clamped.is_active(),
		"a saved step beyond the list is clamped and treated as finished")


func test_tutorial_overlay() -> void:
	var tutorial := TutorialManager.new()
	var overlay := TutorialOverlay.new()
	overlay.setup(tutorial)
	var title := overlay.find_child("TutorialTitle", true, false) as Label
	var progress := overlay.find_child("TutorialProgress", true, false) as Label
	var text := overlay.find_child("TutorialText", true, false) as Label
	var hint := overlay.find_child("TutorialHint", true, false) as Label
	check(overlay.visible and title != null and text != null and progress != null and hint != null,
		"overlay shows the card with title, text, hint and progress")
	check(title.text == str(TutorialManager.STEPS[0]["title"]) and progress.text == "1 / 4",
		"overlay shows the first step title and 1 / 4")
	check(text.text == str(TutorialManager.STEPS[0]["text"]) and hint.text.contains("Village panel"),
		"overlay shows the step text and the hotkey hint")
	var skipped := [0]
	overlay.skip_requested.connect(func() -> void: skipped[0] += 1)
	var button := overlay.find_child("TutorialSkip", true, false) as Button
	button.pressed.emit()
	check(skipped[0] == 1, "Skip button emits skip_requested once")
	tutorial.skip()
	overlay.refresh()
	check(not overlay.visible, "overlay hides once the tutorial is skipped")
	overlay.free()


# ------------------------------------------------------------------ 2. save migration v1 -> v2

func test_save_migration() -> void:
	var v1 := {"version": 1, "saved_at": "2026-01-01T00:00:00", "state": {"season_index": 4, "seed": 77}}
	var migrated := SaveManager.migrate(v1)
	check(int(migrated.get("version", 0)) == 2, "a v1 payload migrates to version 2")
	var migrated_state: Dictionary = migrated.get("state", {})
	check(int(migrated_state.get("season_index", -1)) == 4 and int(migrated_state.get("seed", 0)) == 77,
		"migration keeps the v1 state values")
	var tutorial_state: Dictionary = migrated_state.get("tutorial", {})
	check(bool(tutorial_state.get("finished", false)) and bool(tutorial_state.get("skipped", false)),
		"a v1 save gets the tutorial marked finished and skipped")
	check(int(v1.get("version", 0)) == 1 and not (v1["state"] as Dictionary).has("tutorial"),
		"migration does not mutate the payload it was given")
	var with_tutorial := SaveManager.migrate({"version": 1, "state": {"tutorial": {"step_index": 2, "finished": false, "skipped": false}}})
	check(int(with_tutorial.get("state", {}).get("tutorial", {}).get("step_index", -1)) == 2,
		"a v1 payload that already has a tutorial step keeps it")
	var v2 := {"version": 2, "state": {"tutorial": {"step_index": 1, "finished": false, "skipped": false}}}
	var same := SaveManager.migrate(v2)
	check(int(same.get("version", 0)) == 2 and int(same.get("state", {}).get("tutorial", {}).get("step_index", -1)) == 1,
		"a v2 payload passes through unchanged")
	check(SaveManager.migrate({"version": 3, "state": {}}).is_empty(), "a future save version is rejected")
	check(SaveManager.migrate({"version": 1, "state": "broken"}).get("state", {}) == "broken",
		"a broken v1 state is kept for the state shape check")
	# File-level check: write a real v1 save file, load it through SaveManager.load_game, then
	# put back whatever save file the player had.
	var had_saves_dir := DirAccess.dir_exists_absolute(SaveManager.SAVE_DIR)
	var had_save := FileAccess.file_exists(SaveManager.SAVE_PATH)
	var backup := ""
	if had_save:
		backup = FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	DirAccess.make_dir_recursive_absolute(SaveManager.SAVE_DIR)
	var file := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(v1))
	file.close()
	var loaded := SaveManager.load_game()
	check(not loaded.is_empty() and int(loaded.get("seed", 0)) == 77 and int(loaded.get("season_index", -1)) == 4,
		"a v1 save file loads with its state intact")
	var loaded_tutorial := TutorialManager.new()
	loaded_tutorial.from_dict(loaded.get("tutorial", {}))
	check(not loaded_tutorial.is_active() and loaded_tutorial.finished and loaded_tutorial.current_step().is_empty(),
		"a v1 save file loads without showing the first-steps card")
	var state := {"season_index": 9, "seed": 5, "tutorial": {"step_index": 2, "finished": false, "skipped": false}}
	check(SaveManager.save_game(state) == OK, "save_game writes the v2 payload")
	var reloaded := SaveManager.load_game()
	check(int(reloaded.get("season_index", -1)) == 9 and int(reloaded.get("tutorial", {}).get("step_index", -1)) == 2
		and not bool(reloaded.get("tutorial", {}).get("finished", true)),
		"a v2 save file round-trips the tutorial step")
	if had_save:
		var restore := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
		restore.store_string(backup)
		restore.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.SAVE_PATH))
	if not had_saves_dir and DirAccess.dir_exists_absolute(SaveManager.SAVE_DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.SAVE_DIR))


# ------------------------------------------------------------------ 3. large village stress run

func make_society(seed_value: int, with_stock: bool = true) -> PopulationManager:
	var society := PopulationManager.new()
	society.setup(seed_value, with_stock)
	return society


func add_person(society: PopulationManager, sex: PersonData.Sex, age: int, household_id: int,
		family_id: int, father_id: int = -1, mother_id: int = -1) -> PersonData:
	var person := PersonData.new()
	person.id = society.next_person_id
	society.next_person_id += 1
	person.name = "Villager%d" % person.id
	person.sex = sex
	person.age = age
	person.father_id = father_id
	person.mother_id = mother_id
	person.household_id = household_id
	person.family_id = family_id
	person.attributes = {
		"strength": 50, "speed": 50, "technical": 50, "intellect": 50, "resilience": 50,
		"literacy": 0, "knowledge": 50, "religiousness": 50,
	}
	person.skills = {}
	person.pregnant = false
	society.persons[person.id] = person
	var household: HouseholdData = society.households[household_id]
	household.member_ids.append(person.id)
	return person


func new_household(society: PopulationManager, household_name: String) -> HouseholdData:
	var household := HouseholdData.new()
	household.id = society.next_household_id
	society.next_household_id += 1
	household.name = household_name
	household.satisfaction = PopulationManager.START_SATISFACTION
	household.house_level = 1
	household.stock = {"food": 40.0, "wood": 12.0, "stone": 0.0}
	society.treasury.open_account("house_%d" % household.id, 0)
	society.households[household.id] = household
	return household


func build_large_village(seed_value: int, extra_households: int) -> PopulationManager:
	## Four founder households plus `extra_households` borough households of two parents and
	## two children each (4 + 4 * extra_households people), every adult employed.
	var society := make_society(seed_value, true)
	for index in extra_households:
		var household := new_household(society, "Borough %d" % (index + 1))
		var family_id := society._new_family("Family Borough %d" % (index + 1))
		var husband := add_person(society, PersonData.Sex.MALE, 24 + (index % 9), household.id, family_id)
		var wife := add_person(society, PersonData.Sex.FEMALE, 22 + (index % 9), household.id, family_id)
		husband.partner_id = wife.id
		wife.partner_id = husband.id
		var first_sex := PersonData.Sex.MALE if index % 2 == 0 else PersonData.Sex.FEMALE
		var second_sex := PersonData.Sex.FEMALE if index % 2 == 0 else PersonData.Sex.MALE
		add_person(society, first_sex, 4 + (index % 4), household.id, family_id, husband.id, wife.id)
		add_person(society, second_sex, 8 + (index % 4), household.id, family_id, husband.id, wife.id)
	assign_village_jobs(society)
	return society


func assign_village_jobs(society: PopulationManager) -> void:
	## Every adult without a job gets the next role of the village plan (6 farmers in 10).
	var cursor := 0
	for person in society.persons.values():
		if not person.alive or person.departed or person.age < PopulationManager.ADULT_AGE:
			continue
		if person.job_id == &"":
			society.assign_job(person.id, VILLAGE_ROLES[cursor % VILLAGE_ROLES.size()])
		cursor += 1


func check_economy_invariants(society: PopulationManager, label: String) -> void:
	var accounts_ok := true
	for account_id in society.treasury.accounts:
		if account_id != "trader" and society.treasury.balance(account_id) < 0:
			accounts_ok = false
	var stock_ok := true
	for household in society.households.values():
		for good in household.stock:
			if float(household.stock[good]) < -0.0001:
				stock_ok = false
		if household.satisfaction < 0.0 or household.satisfaction > 100.0:
			stock_ok = false
	var household_ok := true
	for person in society.persons.values():
		if not person.alive or person.departed:
			continue
		if not society.households.has(person.household_id):
			household_ok = false
		elif not (society.households[person.household_id] as HouseholdData).member_ids.has(person.id):
			household_ok = false
	check(accounts_ok, "%s: no household or treasury account is negative" % label)
	check(stock_ok, "%s: household stocks non-negative and satisfaction in 0-100" % label)
	check(household_ok, "%s: every living resident belongs to an active household" % label)


func normalized_state(society: PopulationManager) -> String:
	var data: Dictionary = society.to_dict()
	data.erase("current_phase")
	for person in data.get("persons", []):
		(person as Dictionary).erase("current_activity")
	return JSON.stringify(data)


func test_large_village() -> void:
	var society := build_large_village(77, 60)
	var initial_population := society.population()
	check(initial_population >= 240, "large village starts with 240+ people (%d)" % initial_population)
	check(society.households.size() == 64, "large village has 64 households (%d)" % society.households.size())
	var adults := 0
	var idle := 0
	for person in society.persons.values():
		if person.alive and not person.departed and person.age >= PopulationManager.ADULT_AGE:
			adults += 1
			if person.job_id == &"":
				idle += 1
	check(adults >= 120 and idle == 0, "every adult of the large village has a job (%d adults, %d idle)" % [adults, idle])
	var weather := WeatherController.new()
	root.add_child(weather)
	weather.setup(77)
	var animals := AnimalManager.new()
	root.add_child(animals)
	animals.setup(society, 77, true)
	society.attach_animals(animals)
	var challenges := ChallengeManager.new()
	root.add_child(challenges)
	challenges.setup(society, null, weather, animals, 77)
	challenges.set_no_game_over(true)
	var seasons := 12
	var conservation_ok := true
	var invariant_ok := true
	var total_ms := 0
	var max_ms := 0
	var births := 0
	var min_population := initial_population
	for step in seasons:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		weather.roll_for_season(season, year)
		var village_before := society.treasury.total_village_coins()
		var trader_before := society.treasury.balance("trader")
		var started := Time.get_ticks_msec()
		var summary := society.process_season(season, year)
		animals.process_season(season, year, summary)
		challenges.process_season(season, year, summary)
		var elapsed := Time.get_ticks_msec() - started
		total_ms += elapsed
		max_ms = maxi(max_ms, elapsed)
		var village_delta := society.treasury.total_village_coins() - village_before
		var trader_delta := society.treasury.balance("trader") - trader_before
		if village_delta != -trader_delta:
			conservation_ok = false
		births += int(summary.get("births", 0))
		min_population = mini(min_population, society.population())
		assign_village_jobs(society)
		if (step + 1) % 4 == 0:
			var before := failures
			check_economy_invariants(society, "large village season %d" % (step + 1))
			if failures > before:
				invariant_ok = false
	check(conservation_ok, "large village: every season village coins change only through the trader")
	check(invariant_ok, "large village: economy invariants hold every year for %d seasons" % seasons)
	check(society.population() >= 200, "large village keeps 200+ people after %d seasons (%d)" % [seasons, society.population()])
	check(min_population >= 200, "large village never drops below 200 people (min %d)" % min_population)
	check(births > 0, "large village had births during the stress run (%d)" % births)
	var average_ms := float(total_ms) / float(seasons)
	check(max_ms < 2000, "large village: slowest season stays under 2000 ms (%d ms)" % max_ms)
	check(average_ms < 500.0, "large village: average season stays under 500 ms (%.1f ms)" % average_ms)
	var snapshot := JSON.stringify(society.to_dict())
	var copy := make_society(999, true)
	copy.from_dict(JSON.parse_string(snapshot))
	check(normalized_state(copy) == normalized_state(society), "large village: save/load round trip keeps the full state")
	check(copy.population() == society.population() and copy.households.size() == society.households.size(),
		"large village: reloaded copy keeps population and households")
	var next_season: String = SEASONS[seasons % 4]
	var next_year := 1 + seasons / 4
	weather.roll_for_season(next_season, next_year)
	var original_summary := society.process_season(next_season, next_year)
	animals.process_season(next_season, next_year, original_summary)
	challenges.process_season(next_season, next_year, original_summary)
	var copy_summary := copy.process_season(next_season, next_year)
	var same := true
	for key in ["treasury", "household_coins", "population", "births", "deaths", "arrivals", "wages", "tax", "fees", "closed_households"]:
		if str(original_summary.get(key, null)) != str(copy_summary.get(key, null)):
			same = false
	check(same, "large village: the reloaded copy plays the next season with identical results")
	print("INFO S14 large village: population=%d households=%d seasons=%d avg_ms=%.1f max_ms=%d births=%d" % [
		society.population(), society.households.size(), seasons, average_ms, max_ms, births])
	challenges.queue_free()
	animals.queue_free()
	weather.queue_free()
	copy.free()
	society.free()


# ------------------------------------------------------------------ 4. export setup

func test_export_setup() -> void:
	check(FileAccess.file_exists("res://export_presets.cfg"), "export_presets.cfg is tracked at the project root")
	var config := ConfigFile.new()
	check(config.load("res://export_presets.cfg") == OK, "export_presets.cfg parses as a Godot config file")
	check(str(config.get_value("preset.0", "name", "")) == "Windows Desktop", "preset 0 is named Windows Desktop")
	check(str(config.get_value("preset.0", "platform", "")) == "Windows Desktop", "preset 0 targets the Windows Desktop platform")
	check(str(config.get_value("preset.0", "export_path", "")) == "export/windows/MedievalDominion.exe",
		"preset 0 exports to export/windows/MedievalDominion.exe")
	check(bool(config.get_value("preset.0.options", "binary_format/embed_pck", false)),
		"the Windows preset embeds the PCK in the executable")
	check(str(config.get_value("preset.0.options", "binary_format/architecture", "")) == "x86_64",
		"the Windows preset builds x86_64")
	var excluded := str(config.get_value("preset.0", "exclude_filter", ""))
	check(excluded.contains("tests/*") and excluded.contains("tools/*"), "tests and tools stay out of the exported build")
	check(excluded.contains("report/*") and excluded.contains("docs/*"), "reports and docs stay out of the exported build")
	check(FileAccess.file_exists("res://export/.gdignore"), "export/.gdignore keeps build output out of the project scan")
	var export_script = load("res://tools/export_game.gd")
	check(export_script != null and export_script.can_instantiate(), "tools/export_game.gd parses and can run")
	var info: Dictionary = export_script.preset_info("Windows Desktop")
	check(str(info.get("platform", "")) == "Windows Desktop" and str(info.get("export_path", "")) == "export/windows/MedievalDominion.exe",
		"the export tool reads the Windows preset from export_presets.cfg")
	check(export_script.preset_info("No Such Preset").is_empty(), "the export tool reports unknown presets as missing")
	check(export_script.template_name("Windows Desktop") == "windows_release_x86_64.exe",
		"the export tool expects the x86_64 Windows release template")
	var major := str(Engine.get_version_info().get("major", 4))
	check(export_script.template_version().begins_with(major + "."),
		"the export tool looks for templates of the running Godot version (%s)" % export_script.template_version())
	var balance_script = load("res://tools/balance_sim.gd")
	check(balance_script != null and balance_script.can_instantiate(), "tools/balance_sim.gd parses and can run")


func _init() -> void:
	test_tutorial_sequence()
	test_tutorial_overlay()
	test_save_migration()
	test_large_village()
	test_export_setup()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
