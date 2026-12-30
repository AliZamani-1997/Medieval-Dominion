extends Node3D
## Main game scene (M00-M08): village from imported GLBs, MultiMesh crop plots, society +
## military + animals + weather + challenges simulation, living village visuals, icon HUD,
## panels, pause menu, game-over overlay and quality presets.

## building model name, ground position (x, z), yaw in degrees
const PLACEMENTS: Array[Dictionary] = [
	{"model": "BLD_House_L1", "pos": Vector2(-12, 6), "yaw": 0.0},
	{"model": "BLD_House_L2", "pos": Vector2(0, 12), "yaw": 180.0},
	{"model": "BLD_House_L3", "pos": Vector2(12, 6), "yaw": 90.0},
	{"model": "BLD_House_L2", "pos": Vector2(14, -8), "yaw": -90.0},
	{"model": "BLD_House_L1", "pos": Vector2(-14, -8), "yaw": 90.0},
	{"model": "BLD_House_L1", "pos": Vector2(-26, 2), "yaw": 180.0},
	{"model": "BLD_Sawmill_L1", "pos": Vector2(28, -14), "yaw": 0.0},
	{"model": "BLD_Stonecutter_L1", "pos": Vector2(-28, -14), "yaw": 0.0},
]

## crop, growth stage (0..4), plot centre (x, z), grid and spacing
const PLOTS: Array[Dictionary] = [
	{"crop": "Wheat", "stage": 3, "pos": Vector2(-24, 22), "cols": 12, "rows": 6, "spacing": Vector2(0.25, 0.40)},
	{"crop": "Carrot", "stage": 3, "pos": Vector2(-10, 26), "cols": 8, "rows": 4, "spacing": Vector2(0.375, 0.60)},
	{"crop": "Cabbage", "stage": 3, "pos": Vector2(6, 24), "cols": 5, "rows": 3, "spacing": Vector2(0.60, 0.80)},
	{"crop": "Wheat", "stage": 1, "pos": Vector2(22, 20), "cols": 12, "rows": 6, "spacing": Vector2(0.25, 0.40)},
	{"crop": "Carrot", "stage": 2, "pos": Vector2(-38, 10), "cols": 8, "rows": 4, "spacing": Vector2(0.375, 0.60)},
	{"crop": "Cabbage", "stage": 0, "pos": Vector2(34, 6), "cols": 5, "rows": 3, "spacing": Vector2(0.60, 0.80)},
	{"crop": "Wheat", "stage": 4, "pos": Vector2(6, 40), "cols": 12, "rows": 6, "spacing": Vector2(0.25, 0.40)},
]

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"

@onready var camera: IsometricCamera = $IsometricCamera
@onready var time_controller: TimeController = $TimeController
@onready var society: PopulationManager = $Society

var military: MilitaryManager
var training: TrainingManager
var combat: CombatManager
var weather: WeatherController
var animals: AnimalManager
var challenges: ChallengeManager
var production: ProductionManager
var behaviour: BehaviourManager
var tutorial: TutorialManager
var _workers: WorkerVisualManager
var _decor: WorldDecor
var _terrain: TerrainRegion
var _day_cycle: DayCycle
var _animal_visuals: AnimalVisualManager
var _hud: GameHud
var _panel: SocietyPanel
var _military_panel: MilitaryPanel
var _challenges_panel: ChallengePanel
var _production_panel: ProductionPanel
var _animal_panel: AnimalPanel
var _pause_menu: PauseMenu
var _game_over_panel: GameOverPanel
var _tutorial_overlay: TutorialOverlay
var _challenges_opened: bool = false
var _spawned: int = 0
var _plot_count: int = 0
## Graphics upgrade G7: house model nodes in placement order (visual damage follows the
## existing household house_condition; no new gameplay state).
var _house_nodes: Array[Node3D] = []
var _was_paused: bool = false
var _applied_quality: int = -1


func _ready() -> void:
	StageBuilder.setup_environment(self)
	# S13: procedural terrain region replaces the flat ground plane; the village plateau is flat.
	_terrain = TerrainRegion.new()
	_terrain.name = "TerrainRegion"
	add_child(_terrain)
	_terrain.setup(1)
	_spawn_village()
	_spawn_plots()
	society.setup(1, true)
	society.begin_season(time_controller.season_name(), time_controller.year())
	# Character Behaviour System: control modes, priority decision loop, job chains, work share.
	behaviour = BehaviourManager.new()
	behaviour.name = "Behaviour"
	add_child(behaviour)
	behaviour.setup(society, 1)
	society.attach_behaviour(behaviour)
	behaviour.activity_reported.connect(_on_activity_reported)
	military = MilitaryManager.new()
	military.name = "Military"
	add_child(military)
	military.setup(society, 1, true)
	# Character Behaviour System §5-§6: call to arms / combat and guard-building training.
	training = TrainingManager.new()
	training.name = "Training"
	add_child(training)
	training.setup(society, military)
	society.attach_training(training)
	combat = CombatManager.new()
	combat.name = "Combat"
	add_child(combat)
	combat.setup(society, military, behaviour, 1)
	combat.training = training
	society.attach_combat(combat)
	production = ProductionManager.new()
	production.name = "Production"
	add_child(production)
	production.setup(society)
	# S10: processed industry materials (iron, leather, cloth) can be delivered to the armoury.
	production.equipment = military.equipment
	_workers = WorkerVisualManager.new()
	_workers.name = "VillageVisuals"
	add_child(_workers)
	_workers.setup(society, military)

	weather = WeatherController.new()
	weather.name = "Weather"
	add_child(weather)
	weather.setup(1)
	weather.roll_for_season(time_controller.season_name(), time_controller.year())
	animals = AnimalManager.new()
	animals.name = "Animals"
	add_child(animals)
	animals.setup(society, 1, true)
	society.attach_animals(animals)
	challenges = ChallengeManager.new()
	challenges.name = "Challenges"
	add_child(challenges)
	challenges.setup(society, military, weather, animals, 1)
	var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	_decor = WorldDecor.new()
	_decor.name = "WorldDecor"
	add_child(_decor)
	_decor.setup(weather, world_env.environment if world_env != null else null, sun)
	# S13: visual day cycle (sun arc, colour, ambient and fog tint) on top of the weather base.
	_day_cycle = DayCycle.new()
	_day_cycle.name = "DayCycle"
	add_child(_day_cycle)
	_day_cycle.setup(weather, world_env.environment if world_env != null else null, sun)
	_day_cycle.apply(time_controller.season_elapsed)
	_animal_visuals = AnimalVisualManager.new()
	_animal_visuals.name = "AnimalVisuals"
	add_child(_animal_visuals)
	_animal_visuals.setup(animals)

	GameSettings.ensure_loaded()
	time_controller.set_speed_index(GameSettings.default_speed_index)
	GameSettings.apply_display()
	time_controller.season_changed.connect(_on_season_changed)
	tutorial = TutorialManager.new()
	_setup_hud()
	if GameSession.load_on_start:
		GameSession.reset()
		_load()


func _spawn_village() -> void:
	for entry in PLACEMENTS:
		if StageBuilder.spawn_model(self, str(entry["model"]), entry["pos"], float(entry["yaw"])):
			_spawned += 1
			if str(entry["model"]).begins_with("BLD_House_"):
				_house_nodes.append(get_child(get_child_count() - 1) as Node3D)


func _spawn_plots() -> void:
	for entry in PLOTS:
		_spawn_plot(entry)


func _spawn_plot(entry: Dictionary) -> void:
	var mesh := StageBuilder.load_mesh(
		"%sVEG_Crop_%s_S%d.glb" % [StageBuilder.MODEL_DIR, entry["crop"], entry["stage"]])
	if mesh == null:
		return
	var cols := int(entry["cols"])
	var rows := int(entry["rows"])
	var spacing: Vector2 = entry["spacing"]
	var center: Vector2 = entry["pos"]

	# Soil plate under the crop grid.
	var soil := BoxMesh.new()
	soil.size = Vector3(cols * spacing.x + 0.3, 0.08, rows * spacing.y + 0.3)
	var soil_material := StandardMaterial3D.new()
	soil_material.albedo_color = Color(0.24, 0.17, 0.10)
	soil_material.roughness = 1.0
	soil.material = soil_material
	var plate := MeshInstance3D.new()
	plate.name = "Soil_%s_S%d" % [entry["crop"], entry["stage"]]
	plate.mesh = soil
	plate.position = Vector3(center.x, 0.02, center.y)
	add_child(plate)

	# Crops: one MultiMesh per plot built from the single-plant GLB.
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = cols * rows
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(entry["crop"]) + int(entry["stage"]) * 977 + cols * 31 + rows
	var index := 0
	for j in rows:
		for i in cols:
			var x := center.x + (i - (cols - 1) * 0.5) * spacing.x
			var z := center.y + (j - (rows - 1) * 0.5) * spacing.y
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			multimesh.set_instance_transform(index, Transform3D(basis, Vector3(x, 0.0, z)))
			index += 1
	var inst := MultiMeshInstance3D.new()
	inst.name = "Plot_%s_S%d" % [entry["crop"], entry["stage"]]
	inst.multimesh = multimesh
	add_child(inst)
	_plot_count += 1


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	_hud = GameHud.new()
	_hud.name = "GameHud"
	layer.add_child(_hud)
	_hud.setup(society, military, time_controller, weather)
	_hud.society_toggle_requested.connect(_toggle_society_panel)
	_hud.military_toggle_requested.connect(_toggle_military_panel)
	_hud.challenges_toggle_requested.connect(_toggle_challenges_panel)
	_hud.production_toggle_requested.connect(_toggle_production_panel)
	_hud.animals_toggle_requested.connect(_toggle_animal_panel)

	_panel = SocietyPanel.new()
	layer.add_child(_panel)
	_panel.setup(society)
	_panel.visible = false
	_panel.close_requested.connect(_toggle_society_panel)

	_military_panel = MilitaryPanel.new()
	layer.add_child(_military_panel)
	_military_panel.setup(military, society, combat, training)
	_military_panel.visible = false
	_military_panel.close_requested.connect(_toggle_military_panel)

	_challenges_panel = ChallengePanel.new()
	layer.add_child(_challenges_panel)
	_challenges_panel.setup(challenges)
	_challenges_panel.visible = false
	_challenges_panel.close_requested.connect(_toggle_challenges_panel)

	_production_panel = ProductionPanel.new()
	layer.add_child(_production_panel)
	_production_panel.setup(production)
	_production_panel.visible = false
	_production_panel.close_requested.connect(_toggle_production_panel)

	_animal_panel = AnimalPanel.new()
	layer.add_child(_animal_panel)
	_animal_panel.setup(animals)
	_animal_panel.visible = false
	_animal_panel.close_requested.connect(_toggle_animal_panel)

	_pause_menu = PauseMenu.new()
	_pause_menu.name = "PauseMenu"
	layer.add_child(_pause_menu)
	_pause_menu.setup()
	_pause_menu.resume_requested.connect(_close_pause_menu)
	_pause_menu.save_requested.connect(_on_pause_save)
	_pause_menu.load_requested.connect(_on_pause_load)
	_pause_menu.main_menu_requested.connect(_on_pause_main_menu)
	_pause_menu.quit_requested.connect(_on_pause_quit)

	_game_over_panel = GameOverPanel.new()
	_game_over_panel.name = "GameOverPanel"
	layer.add_child(_game_over_panel)
	_game_over_panel.setup()
	_game_over_panel.load_requested.connect(_on_game_over_load)
	_game_over_panel.main_menu_requested.connect(_on_pause_main_menu)

	# S14 tutorial card: first steps for a new game, hidden once finished or skipped.
	_tutorial_overlay = TutorialOverlay.new()
	_tutorial_overlay.name = "TutorialOverlay"
	layer.add_child(_tutorial_overlay)
	_tutorial_overlay.setup(tutorial)
	_tutorial_overlay.skip_requested.connect(_on_tutorial_skip)

	challenges.challenge_started.connect(_on_challenge_started)
	challenges.challenge_resolved.connect(_on_challenge_resolved)
	challenges.game_over.connect(_on_game_over)
	_sync_panel_state()


func _toggle_society_panel() -> void:
	var opening := not _panel.visible
	_panel.visible = opening
	if opening:
		_military_panel.visible = false
		_challenges_panel.visible = false
		_production_panel.visible = false
		_animal_panel.visible = false
	_sync_panel_state()


func _toggle_military_panel() -> void:
	var opening := not _military_panel.visible
	_military_panel.visible = opening
	if opening:
		_panel.visible = false
		_challenges_panel.visible = false
		_production_panel.visible = false
		_animal_panel.visible = false
	_sync_panel_state()


func _toggle_challenges_panel() -> void:
	var opening := not _challenges_panel.visible
	_challenges_panel.visible = opening
	if opening:
		_challenges_opened = true
		_panel.visible = false
		_military_panel.visible = false
		_production_panel.visible = false
		_animal_panel.visible = false
	_sync_panel_state()


func _toggle_production_panel() -> void:
	var opening := not _production_panel.visible
	_production_panel.visible = opening
	if opening:
		_panel.visible = false
		_military_panel.visible = false
		_challenges_panel.visible = false
		_animal_panel.visible = false
	_sync_panel_state()


func _toggle_animal_panel() -> void:
	var opening := not _animal_panel.visible
	_animal_panel.visible = opening
	if opening:
		_panel.visible = false
		_military_panel.visible = false
		_challenges_panel.visible = false
		_production_panel.visible = false
		_animal_panel.refresh()
	_sync_panel_state()


func _sync_panel_state() -> void:
	if _hud != null:
		_hud.set_panel_state(_panel.visible, _military_panel.visible, _challenges_panel.visible,
			_production_panel.visible, _animal_panel.visible)


func _open_pause_menu() -> void:
	if _pause_menu.visible:
		return
	_was_paused = time_controller.paused
	time_controller.set_paused(true)
	_pause_menu.open()


func _close_pause_menu() -> void:
	if not _pause_menu.visible:
		return
	_pause_menu.close()
	if not _was_paused:
		time_controller.set_paused(false)


func _on_pause_save() -> void:
	if _save():
		_pause_menu.open()


func _on_pause_load() -> void:
	if _load():
		_pause_menu.open()


func _on_pause_main_menu() -> void:
	GameSession.reset()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _on_pause_quit() -> void:
	get_tree().quit()


func _ring_bell(signal_name: StringName) -> void:
	## Village bell (Character Behaviour System §7): alarm (B), gathering (V) or fire (F).
	## The alarm bell is also the call to arms (§5.2): militia answer at once.
	if behaviour.ring_bell(signal_name, time_controller.season_elapsed):
		_hud.show_message("Village bell: %s" % String(BehaviourRules.BELL_TEXT.get(signal_name, str(signal_name))), "alert", 5.0)
		if signal_name == &"alarm" and combat != null:
			var result := combat.call_to_arms()
			_hud.show_message("To arms! %d answered the call, %d defending home." % [
				int(result.get("called", 0)), (result.get("home_defence", []) as Array).size()], "alert", 6.0)


func _on_activity_reported(report: Dictionary) -> void:
	_hud.show_message(str(report.get("message", "A worker is blocked.")), "alert", 6.0)


func _update_house_damage() -> void:
	## Graphics upgrade G7 (docs/quality/Graphics.md §11): the founding house models show the
	## wear of their households — damage = 1 - house_condition (Closed Living Economy §12).
	## The mapping only reads existing gameplay state; repair and decay rules are untouched.
	if society == null or _house_nodes.is_empty():
		return
	var household_ids: Array[int] = []
	for household_id in society.households:
		household_ids.append(int(household_id))
	household_ids.sort()
	for index in mini(household_ids.size(), _house_nodes.size()):
		var node := _house_nodes[index]
		if node == null or not society.households.has(household_ids[index]):
			continue
		var household: HouseholdData = society.households[household_ids[index]]
		BuildingDamage.apply(node, 1.0 - household.house_condition)


func _on_tutorial_skip() -> void:
	if tutorial == null:
		return
	tutorial.skip()
	_tutorial_overlay.refresh()
	_hud.show_message("Tutorial skipped.", "info", 4.0)


func _update_tutorial() -> void:
	## Feeds the first-steps checklist with the current world state (read-only).
	if tutorial == null or _tutorial_overlay == null:
		return
	var idle_adults := 0
	var working_adults := 0
	for person in society.persons.values():
		if not person.alive or person.departed or not person.is_adult():
			continue
		if person.job_id == &"":
			idle_adults += 1
		else:
			working_adults += 1
	var state := {
		"idle_adults": idle_adults,
		"working_adults": working_adults,
		"seasons_ended": time_controller.season_index,
		"production_runs": production.production_records.size(),
		"challenges_opened": 1 if _challenges_opened else 0,
	}
	if tutorial.update(state):
		_tutorial_overlay.refresh()
		if tutorial.finished:
			_hud.show_message("Tutorial complete — the village is yours.", "check", 6.0)
	_tutorial_overlay.visible = tutorial.is_active()


func _on_challenge_started(instance: ChallengeInstance) -> void:
	var def := challenges.definition_of(instance)
	var title := def.title if def != null else String(instance.definition_id)
	var positive := def != null and def.positive
	if positive:
		_hud.show_message("Opportunity: %s" % title, "star", 7.0)
	else:
		_hud.show_message("Challenge: %s (%s)" % [title, instance.severity_name()], "alert", 7.0)


func _on_challenge_resolved(instance: ChallengeInstance) -> void:
	var def := challenges.definition_of(instance)
	var title := def.title if def != null else String(instance.definition_id)
	_hud.show_message("Resolved: %s" % title, "check", 5.0)


func _on_game_over(category: StringName) -> void:
	time_controller.set_paused(true)
	var reason := _failure_reason(category)
	_game_over_panel.open(reason)
	_hud.show_message("Game over: %s" % reason, "cross", 10.0)


func _failure_reason(category: StringName) -> String:
	match category:
		&"SURVIVAL":
			return "The village could no longer sustain its people."
		&"ECONOMIC":
			return "The treasury ran dry for too long."
		&"MILITARY":
			return "The village could not defend itself."
		&"SOCIAL":
			return "The village emptied as families left."
	return "The settlement has fallen."


func _on_game_over_load() -> void:
	if _load():
		_game_over_panel.close()
		time_controller.set_paused(false)


func _on_season_changed(season_index: int, _year: int) -> void:
	## The season that just ended is the one before the new season index.
	var ended_index := season_index - 1
	var ended_season: String = TimeController.SEASONS[ended_index % TimeController.SEASONS.size()]
	var ended_year := 1 + floori(ended_index / float(TimeController.SEASONS.size()))
	var summary := society.process_season(ended_season, ended_year)
	animals.process_season(ended_season, ended_year, summary)
	weather.roll_for_season(ended_season, ended_year)
	challenges.process_season(ended_season, ended_year, summary)
	# The new season's representative day starts: its food ration leaves household stock once.
	var next_season: String = TimeController.SEASONS[season_index % TimeController.SEASONS.size()]
	var next_year := 1 + floori(season_index / float(TimeController.SEASONS.size()))
	society.begin_season(next_season, next_year)
	_decor.apply_weather()
	_update_house_damage()
	_hud.show_message("Ended %d %s — treasury %s | pop %d | births %d, deaths %d | challenges %d" % [
		ended_year, ended_season,
		SocietyPanel._format_coins(int(summary["treasury"])),
		int(summary.get("population", society.population())),
		int(summary.get("births", 0)), int(summary.get("deaths", 0)),
		int(summary.get("challenges_active", challenges.active_count())),
	], "clock", 8.0)


func _process(delta: float) -> void:
	var sim_delta := 0.0 if time_controller.paused else delta * time_controller.time_scale
	society.set_schedule_time(time_controller.season_elapsed)
	# Behaviour decisions, energy, lost work time and job chains run on simulation time.
	behaviour.advance(sim_delta, time_controller.season_elapsed)
	# Call to arms mustering and the fixed-tick combat simulation run on simulation time too.
	combat.advance(sim_delta)
	# Visual daily routine: villagers walk to work, work, eat at home and sleep indoors.
	var focus := Vector2(camera.target.x, camera.target.z)
	_workers.update_visuals(sim_delta, time_controller.season_elapsed, focus)
	animals.update_animals(sim_delta)
	_animal_visuals.update_visuals(sim_delta, focus)
	# Simulation-time progress for training, production and repair; paused time passes 0.
	military.advance(sim_delta)
	production.advance(sim_delta)
	_hud.refresh()
	if GameSettings.graphics_quality != _applied_quality:
		_applied_quality = GameSettings.graphics_quality
		_decor.apply_quality(_applied_quality)
	# Day cycle follows the simulation clock, so pause and time scale are respected.
	if _day_cycle != null:
		_day_cycle.apply(time_controller.season_elapsed)
		_decor.apply_day(_day_cycle)
	_update_tutorial()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_ESCAPE:
		_handle_escape()
		get_viewport().set_input_as_handled()
		return
	if _pause_menu.visible:
		return
	match key.physical_keycode:
		KEY_SPACE:
			time_controller.toggle_pause()
		KEY_T:
			time_controller.cycle_speed()
		KEY_N:
			time_controller.skip_season()
		KEY_C:
			_toggle_society_panel()
		KEY_M:
			_toggle_military_panel()
		KEY_K:
			_toggle_challenges_panel()
		KEY_P:
			_toggle_production_panel()
		KEY_A:
			_toggle_animal_panel()
		KEY_B:
			_ring_bell(&"alarm")
		KEY_V:
			_ring_bell(&"gathering")
		KEY_F:
			_ring_bell(&"fire")
		KEY_F5:
			_save()
		KEY_F9:
			_load()
		KEY_HOME:
			camera.target = Vector3.ZERO
			camera.view_size = 34.0
			camera._apply()


func _handle_escape() -> void:
	if _pause_menu.visible:
		if _pause_menu.handle_back():
			return
		_close_pause_menu()
	else:
		_open_pause_menu()


func _save() -> bool:
	var state := {
		"season_index": time_controller.season_index,
		"season_elapsed": time_controller.season_elapsed,
		"camera_target": [camera.target.x, camera.target.y, camera.target.z],
		"camera_size": camera.view_size,
		"society": society.to_dict(),
		"military": military.to_dict(),
		"weather": weather.to_dict(),
		"animals": animals.to_dict(),
		"challenges": challenges.to_dict(),
		"production": production.to_dict(),
		"behaviour": behaviour.to_dict(),
		"combat": combat.to_dict(),
		"training": training.to_dict(),
		"tutorial": tutorial.to_dict(),
	}
	var err := SaveManager.save_game(state)
	if err == OK:
		_hud.show_message("Village saved.", "save")
	else:
		_hud.show_message("Save failed (%d)." % err, "alert")
	return err == OK


func _load() -> bool:
	var state := SaveManager.load_game()
	if state.is_empty():
		_hud.show_message("No save file found.", "alert")
		return false
	time_controller.season_index = int(state.get("season_index", 0))
	time_controller.season_elapsed = float(state.get("season_elapsed", 0.0))
	var cam_target: Array = state.get("camera_target", [0.0, 0.0, 0.0])
	if cam_target.size() == 3:
		camera.target = Vector3(float(cam_target[0]), float(cam_target[1]), float(cam_target[2]))
	camera.view_size = float(state.get("camera_size", 34.0))
	camera._apply()
	if state.has("society"):
		society.from_dict(state["society"])
		if state.has("military"):
			military.from_dict(state["military"])
		if state.has("weather"):
			weather.from_dict(state["weather"])
		if state.has("animals"):
			animals.from_dict(state["animals"])
		if state.has("challenges"):
			challenges.from_dict(state["challenges"])
		if state.has("production"):
			production.from_dict(state["production"])
		if state.has("behaviour"):
			behaviour.from_dict(state["behaviour"])
		if state.has("training"):
			training.from_dict(state["training"])
		if state.has("combat"):
			combat.from_dict(state["combat"])
		if state.has("tutorial"):
			tutorial.from_dict(state["tutorial"])
		_tutorial_overlay.refresh()
		_panel.refresh()
		_military_panel.refresh()
		_challenges_panel.refresh()
		_production_panel.refresh()
		_animal_panel.refresh()
		_workers.reset()
		_animal_visuals.reset()
		_decor.apply_weather()
		_update_house_damage()
		_game_over_panel.close()
	_hud.refresh()
	_hud.show_message("Village loaded.", "load")
	return true
