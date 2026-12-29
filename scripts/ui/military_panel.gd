class_name MilitaryPanel
extends PanelContainer
## Military overview panel (M04): soldiers, citizen candidates, workshop store and
## produce/buy actions. Displays authoritative manager data and submits validated commands.

const RANK_NAMES: Array[String] = ["Private", "Corporal", "Sergeant"]
const MATERIALS: Array[String] = ["wood", "iron", "leather", "cloth"]

var military: MilitaryManager
var society: PopulationManager
var _summary: Label
var _store_label: Label
var _message_label: Label
var _soldier_box: VBoxContainer
var _candidate_box: VBoxContainer
var _recipe_picker: OptionButton
var _soldier_labels: Dictionary = {}     # profile id -> Label
var _candidate_labels: Dictionary = {}   # person id -> Label
var _signature: String = ""
var _message: String = ""
var _updating: bool = false


func setup(p_military: MilitaryManager, p_society: PopulationManager) -> void:
	military = p_military
	society = p_society
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = 12.0
	offset_right = 520.0
	offset_top = 176.0
	offset_bottom = 176.0
	mouse_filter = Control.MOUSE_FILTER_STOP

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	margin.add_child(root)

	var title := Label.new()
	title.text = "Military (M04) - press M to toggle"
	root.add_child(title)

	_summary = Label.new()
	root.add_child(_summary)
	_store_label = Label.new()
	root.add_child(_store_label)
	root.add_child(HSeparator.new())

	var soldiers_title := Label.new()
	soldiers_title.text = "Soldiers"
	root.add_child(soldiers_title)
	_soldier_box = VBoxContainer.new()
	_soldier_box.add_theme_constant_override("separation", 2)
	root.add_child(_soldier_box)
	root.add_child(HSeparator.new())

	var candidate_title := Label.new()
	candidate_title.text = "Citizens (Recruit professional / Mobilize militia)"
	root.add_child(candidate_title)
	_candidate_box = VBoxContainer.new()
	_candidate_box.add_theme_constant_override("separation", 2)
	root.add_child(_candidate_box)
	root.add_child(HSeparator.new())

	var workshop_title := Label.new()
	workshop_title.text = "Workshop: produce equipment / buy materials"
	root.add_child(workshop_title)
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 4)
	root.add_child(action_row)
	_recipe_picker = OptionButton.new()
	var index := 0
	for recipe_id in military.equipment.recipes:
		var recipe: ProductionRecipe = military.equipment.recipes[recipe_id]
		_recipe_picker.add_item(str(recipe.display_name))
		_recipe_picker.set_item_metadata(index, recipe_id)
		index += 1
	action_row.add_child(_recipe_picker)
	var produce := Button.new()
	produce.text = "Produce"
	produce.pressed.connect(_on_produce)
	action_row.add_child(produce)
	for good in MATERIALS:
		var buy := Button.new()
		buy.text = "+5 %s" % good
		buy.pressed.connect(_on_buy_material.bind(good))
		action_row.add_child(buy)

	_message_label = Label.new()
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_message_label)

	military.state_changed.connect(refresh)
	society.state_changed.connect(refresh)
	refresh()


func _active_profile_ids() -> Array[int]:
	var ids: Array[int] = []
	for profile in military.profiles.values():
		if profile.is_active():
			ids.append(profile.service_profile_id)
	ids.sort()
	return ids


func _candidate_ids() -> Array[int]:
	var ids: Array[int] = []
	for person in society.persons.values():
		if not person.alive or person.departed:
			continue
		if person.age < military.policy.professional_min_age:
			continue
		if military.active_profile(person.id) != null:
			continue
		ids.append(person.id)
	ids.sort()
	return ids


func _signature_now() -> String:
	return "%s|%s|%d" % [str(_active_profile_ids()), str(_candidate_ids()), military.equipment.recipes.size()]


func _rebuild() -> void:
	for child in _soldier_box.get_children():
		child.queue_free()
	for child in _candidate_box.get_children():
		child.queue_free()
	_soldier_labels.clear()
	_candidate_labels.clear()
	for profile_id in _active_profile_ids():
		var profile: SoldierServiceProfile = military.profiles[profile_id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var label := Label.new()
		label.custom_minimum_size = Vector2(370.0, 0.0)
		_soldier_labels[profile_id] = label
		row.add_child(label)
		var drill := Button.new()
		drill.text = "Drill"
		drill.pressed.connect(_on_drill.bind(profile.person_id))
		row.add_child(drill)
		var end_button := Button.new()
		end_button.text = "Discharge" if profile.service_type == MilitaryManager.PROFESSIONAL else "Demobilize"
		end_button.pressed.connect(_on_end_service.bind(profile.person_id))
		row.add_child(end_button)
		_soldier_box.add_child(row)
	for person_id in _candidate_ids():
		var person: PersonData = society.persons[person_id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var label := Label.new()
		label.custom_minimum_size = Vector2(300.0, 0.0)
		_candidate_labels[person_id] = label
		row.add_child(label)
		var recruit := Button.new()
		recruit.text = "Recruit"
		recruit.pressed.connect(_on_recruit.bind(person_id))
		row.add_child(recruit)
		var mobilize := Button.new()
		mobilize.text = "Militia"
		mobilize.pressed.connect(_on_mobilize.bind(person_id))
		row.add_child(mobilize)
		_candidate_box.add_child(row)


func refresh() -> void:
	if military == null or society == null or _updating:
		return
	_updating = true
	var signature := _signature_now()
	if signature != _signature:
		_signature = signature
		_rebuild()
	_summary.text = "Soldiers: %d (professional %d, militia %d) | Equipment items: %d | Jobs: %d" % [
		military.active_count(), military.professional_count(), military.militia_count(),
		military.equipment.active_instance_count(), military.equipment.jobs.size(),
	]
	_store_label.text = "Store: wood %.0f iron %.0f leather %.0f cloth %.0f | Treasury %s c" % [
		float(military.equipment.store.get("wood", 0.0)), float(military.equipment.store.get("iron", 0.0)),
		float(military.equipment.store.get("leather", 0.0)), float(military.equipment.store.get("cloth", 0.0)),
		SocietyPanel._format_coins(society.treasury.balance("treasury")),
	]
	for profile in military.profiles.values():
		var label: Label = _soldier_labels.get(profile.service_profile_id)
		if label == null or not profile.is_active():
			continue
		var person: PersonData = society.persons.get(profile.person_id)
		var role_name := "No role"
		if profile.assigned_role_id != &"" and military.roles.has(profile.assigned_role_id):
			role_name = military.roles[profile.assigned_role_id].display_name
		var summary := military.soldier_summary(profile.person_id)
		var rank_name: String = RANK_NAMES[clampi(profile.rank_index, 0, RANK_NAMES.size() - 1)]
		label.text = "%s (%s %s) | role %s | %s | morale %.0f | power %.0f | eq %d | pay %s%s" % [
			person.name if person != null else "?",
			rank_name if profile.service_type == MilitaryManager.PROFESSIONAL else "Militia",
			str(profile.service_status), role_name, str(profile.readiness_state),
			profile.morale(), float(summary.get("power", 0.0)),
			int(summary.get("equipment_count", 0)),
			SocietyPanel._format_coins(int(summary.get("wage", 0))),
			" | unpaid %s" % SocietyPanel._format_coins(profile.unpaid_wages) if profile.unpaid_wages > 0 else "",
		]
	for person_id in _candidate_ids():
		var label: Label = _candidate_labels.get(person_id)
		if label == null:
			continue
		var person: PersonData = society.persons[person_id]
		var job_name := "Idle"
		if person.job_id != &"" and society.jobs.has(person.job_id):
			job_name = society.jobs[person.job_id].display_name
		label.text = "%s (%d, %s)" % [person.name, person.age, job_name]
	_message_label.text = _message
	_updating = false


func _on_recruit(person_id: int) -> void:
	var result := military.recruit_professional(person_id)
	_message = "Recruited." if bool(result.get("ok", false)) else "Recruit refused: %s" % str(result.get("reason", ""))
	refresh()


func _on_mobilize(person_id: int) -> void:
	var result := military.mobilize_militia(person_id)
	_message = "Mobilized." if bool(result.get("ok", false)) else "Militia refused: %s" % str(result.get("reason", ""))
	refresh()


func _on_drill(person_id: int) -> void:
	var result := military.start_training(person_id, &"training_basic_drill")
	_message = "Basic drill started." if bool(result.get("ok", false)) else "Training refused: %s" % str(result.get("reason", ""))
	refresh()


func _on_end_service(person_id: int) -> void:
	var profile := military.active_profile(person_id)
	if profile == null:
		return
	if profile.service_type == MilitaryManager.PROFESSIONAL:
		var result := military.discharge_professional(person_id)
		if bool(result.get("ok", false)):
			_message = "Discharged."
		else:
			_message = "Discharge refused: %s" % str(result.get("reason", ""))
	else:
		var result := military.demobilize_militia(person_id)
		if bool(result.get("ok", false)):
			_message = "Demobilized (compensation %s)." % SocietyPanel._format_coins(int(result.get("compensation", 0)))
		else:
			_message = "Demobilize refused: %s" % str(result.get("reason", ""))
	refresh()


func _on_produce() -> void:
	if _recipe_picker.selected < 0:
		return
	var recipe_id: StringName = _recipe_picker.get_item_metadata(_recipe_picker.selected)
	var recipe: ProductionRecipe = military.equipment.recipes.get(recipe_id)
	if recipe == null:
		return
	var workshop_id: StringName = &""
	for candidate in military.equipment.workshops:
		if StringName(military.equipment.workshops[candidate]["type"]) == recipe.required_workshop_type:
			workshop_id = candidate
			break
	var job_id := military.equipment.queue_job(recipe_id, workshop_id)
	if job_id >= 0:
		_message = "Queued %s (job %d)." % [recipe.display_name, job_id]
	else:
		_message = "Cannot produce %s: missing materials or workshop." % recipe.display_name
	refresh()


func _on_buy_material(good: String) -> void:
	if military.equipment.buy_material(good, 5):
		_message = "Bought 5 %s." % good
	else:
		_message = "Cannot buy %s: treasury cannot pay." % good
	refresh()
