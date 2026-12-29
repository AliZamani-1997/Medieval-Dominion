class_name SocietyPanel
extends PanelContainer
## Job assignment and household overview panel for the Society MVP (M01).
## Shows treasury, households and every person with a job selector and fit stars.

var society: PopulationManager
var _summary: Label
var _household_box: VBoxContainer
var _people_box: VBoxContainer
var _household_labels: Dictionary = {}   # household id -> Label
var _name_labels: Dictionary = {}        # person id -> Label
var _job_buttons: Dictionary = {}        # person id -> OptionButton
var _fit_labels: Dictionary = {}         # person id -> Label
var _built_person_ids: Array[int] = []
var _built_household_ids: Array[int] = []
var _updating: bool = false


func setup(p_society: PopulationManager) -> void:
	society = p_society
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -620.0
	offset_right = -12.0
	offset_top = 12.0
	offset_bottom = 12.0
	mouse_filter = Control.MOUSE_FILTER_STOP

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 6)
	margin.add_child(root_box)

	var title := Label.new()
	title.text = "Village - Society (M04)"
	root_box.add_child(title)

	_summary = Label.new()
	root_box.add_child(_summary)

	root_box.add_child(HSeparator.new())
	_household_box = VBoxContainer.new()
	root_box.add_child(_household_box)
	root_box.add_child(HSeparator.new())

	var people_title := Label.new()
	people_title.text = "Jobs (select a job; stars show fit)"
	root_box.add_child(people_title)

	_people_box = VBoxContainer.new()
	_people_box.add_theme_constant_override("separation", 2)
	root_box.add_child(_people_box)

	_build_households()
	_built_household_ids = _active_household_ids()
	_built_person_ids = _alive_person_ids()
	_build_people()

	society.state_changed.connect(refresh)
	refresh()


func _active_household_ids() -> Array[int]:
	var ids: Array[int] = []
	for household in society.households.values():
		ids.append(household.id)
	ids.sort()
	return ids


func _rebuild_households() -> void:
	for child in _household_box.get_children():
		child.queue_free()
	_household_labels.clear()
	_built_household_ids = _active_household_ids()
	_build_households()


func _build_households() -> void:
	for household in society.households.values():
		var label := Label.new()
		_household_labels[household.id] = label
		_household_box.add_child(label)


func _alive_person_ids() -> Array[int]:
	var ids: Array[int] = []
	for person in society.persons.values():
		if person.alive and not person.departed:
			ids.append(person.id)
	ids.sort()
	return ids


func _rebuild_people() -> void:
	for child in _people_box.get_children():
		child.queue_free()
	_job_buttons.clear()
	_fit_labels.clear()
	_name_labels.clear()
	_built_person_ids = _alive_person_ids()
	_build_people()


func _build_people() -> void:
	for person in society.persons.values():
		if not person.alive or person.departed:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var name_label := Label.new()
		name_label.text = "%s (%s %d) %s" % [
			person.name,
			"M" if person.sex == PersonData.Sex.MALE else "F",
			person.age,
			str(person.current_activity),
		]
		name_label.custom_minimum_size = Vector2(240.0, 0.0)
		_name_labels[person.id] = name_label
		row.add_child(name_label)

		var button := OptionButton.new()
		button.custom_minimum_size = Vector2(130.0, 0.0)
		button.add_item("Idle", 0)
		var order: Array[StringName] = [&""]
		for job_id in PopulationManager.JOB_ORDER:
			if society.jobs.has(job_id):
				order.append(job_id)
				button.add_item(str(society.jobs[job_id].display_name), order.size() - 1)
		button.item_selected.connect(_on_job_selected.bind(person.id, order))
		_job_buttons[person.id] = button
		row.add_child(button)

		var fit := Label.new()
		fit.custom_minimum_size = Vector2(80.0, 0.0)
		_fit_labels[person.id] = fit
		row.add_child(fit)

		_people_box.add_child(row)


func _on_job_selected(index: int, person_id: int, order: Array[StringName]) -> void:
	if _updating or index < 0 or index >= order.size():
		return
	society.assign_job(person_id, order[index])


func refresh() -> void:
	if society == null:
		return
	_updating = true
	if _active_household_ids() != _built_household_ids:
		_rebuild_households()
	if _alive_person_ids() != _built_person_ids:
		_rebuild_people()
	_summary.text = "Treasury: %s coins   Population: %d / %d" % [
		_format_coins(society.treasury.balance("treasury")),
		society.population(),
		PopulationManager.POPULATION_GOAL,
	]
	for household in society.households.values():
		var label: Label = _household_labels.get(household.id)
		if label == null:
			continue
		label.text = "%s (%d): %s c | food %.0f | wood %.0f | stone %.0f | mood %.0f | LS %d%s" % [
			household.name,
			household.member_ids.size(),
			_format_coins(society.treasury.balance("house_%d" % household.id)),
			float(household.stock.get("food", 0.0)),
			float(household.stock.get("wood", 0.0)),
			float(household.stock.get("stone", 0.0)),
			household.satisfaction,
			household.living_standard,
			" [orphans]" if household.orphaned else "",
		]
	for person in society.persons.values():
		var name_label: Label = _name_labels.get(person.id)
		if name_label != null:
			name_label.text = "%s (%s %d) %s" % [
				person.name,
				"M" if person.sex == PersonData.Sex.MALE else "F",
				person.age,
				str(person.current_activity),
			]
		var button: OptionButton = _job_buttons.get(person.id)
		var fit: Label = _fit_labels.get(person.id)
		if button == null or fit == null:
			continue
		var selected := 0
		for item in button.item_count:
			var job_id: StringName = &"" if item == 0 else PopulationManager.JOB_ORDER[item - 1]
			if job_id == person.job_id:
				selected = item
				break
		button.select(selected)
		fit.text = society.fit_stars(person, person.job_id)
	_updating = false


static func _format_coins(hundredths: int) -> String:
	return "%.2f" % (hundredths / 100.0)
