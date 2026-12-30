class_name SocietyPanel
extends PanelContainer
## Icon-driven society panel (M01 data, M07 layout): household stock/mood chips and a
## per-person row with activity icon, job icon, job selector and fit stars.

signal close_requested

const HOUSEHOLD_SCROLL_HEIGHT := 132.0
const PEOPLE_SCROLL_HEIGHT := 236.0

var society: PopulationManager
var _summary_coins: PanelContainer
var _summary_pop: PanelContainer
var _service_buttons: Dictionary = {}
var _household_box: VBoxContainer
var _people_box: VBoxContainer
var _signature: String = ""
var _updating: bool = false


func setup(p_society: PopulationManager) -> void:
	society = p_society
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -572.0
	offset_right = -12.0
	offset_top = 66.0
	offset_bottom = 66.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme_type_variation = &"CardPanel"

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	root.add_child(title_row)
	title_row.add_child(UiIcons.icon_rect("people", UiTheme.COLOR_ACCENT, 22.0))
	var title := Label.new()
	title.theme_type_variation = &"HeadingLabel"
	title.text = "Village"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var close_button := UiIcons.icon_button("close", "Close society panel (C)")
	close_button.pressed.connect(func() -> void: close_requested.emit())
	title_row.add_child(close_button)

	var summary_row := HBoxContainer.new()
	summary_row.add_theme_constant_override("separation", 6)
	root.add_child(summary_row)
	_summary_coins = UiIcons.chip("coin", "0.00", UiIcons.resource_color("coin"), "Treasury coins")
	summary_row.add_child(_summary_coins)
	_summary_pop = UiIcons.chip("people", "0 / 20", UiTheme.COLOR_INFO, "Population / village goal")
	summary_row.add_child(_summary_pop)

	# S6 public services: the player pays from the treasury once, then the service is open.
	var service_row := HBoxContainer.new()
	service_row.add_theme_constant_override("separation", 4)
	root.add_child(service_row)
	var service_label := Label.new()
	service_label.theme_type_variation = &"ChipLabel"
	service_label.text = "Services"
	service_label.tooltip_text = "Public services: one-time treasury payment, then open for the whole village"
	service_label.mouse_filter = Control.MOUSE_FILTER_PASS
	service_row.add_child(service_label)
	for service_id in PopulationManager.SERVICE_ORDER:
		var service_button := Button.new()
		service_button.name = "Service_%s" % str(service_id)
		service_button.theme_type_variation = &"SmallButton"
		UiIcons.set_button_icon(service_button, str(UiIcons.SERVICE_ICONS[service_id]))
		service_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		service_button.pressed.connect(_on_service_pressed.bind(service_id))
		service_row.add_child(service_button)
		_service_buttons[service_id] = service_button

	root.add_child(HSeparator.new())
	var household_title := HBoxContainer.new()
	household_title.add_theme_constant_override("separation", 6)
	root.add_child(household_title)
	household_title.add_child(UiIcons.icon_rect("house", UiTheme.COLOR_ACCENT, 18.0))
	var household_label := Label.new()
	household_label.theme_type_variation = &"HeadingLabel"
	household_label.text = "Households"
	household_title.add_child(household_label)
	_household_box = _make_scroll_list(root, HOUSEHOLD_SCROLL_HEIGHT)

	root.add_child(HSeparator.new())
	var people_title := HBoxContainer.new()
	people_title.add_theme_constant_override("separation", 6)
	root.add_child(people_title)
	people_title.add_child(UiIcons.icon_rect("person", UiTheme.COLOR_ACCENT, 18.0))
	var people_label := Label.new()
	people_label.theme_type_variation = &"HeadingLabel"
	people_label.text = "People and Jobs"
	people_title.add_child(people_label)
	_people_box = _make_scroll_list(root, PEOPLE_SCROLL_HEIGHT)

	society.state_changed.connect(refresh)
	refresh()


func _make_scroll_list(parent: VBoxContainer, height: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0.0, height)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return box


func _signature_now() -> String:
	var household_ids: Array[int] = []
	for household in society.households.values():
		household_ids.append(household.id)
	household_ids.sort()
	var person_ids: Array[int] = []
	for person in society.persons.values():
		if person.alive and not person.departed:
			person_ids.append(person.id)
	person_ids.sort()
	return "%s|%s" % [str(household_ids), str(person_ids)]


func _clear_list(box: VBoxContainer) -> void:
	## Detaches old rows immediately (safe inside a row button's own signal handler) and frees them.
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _rebuild() -> void:
	_clear_list(_household_box)
	_clear_list(_people_box)
	var household_ids: Array[int] = []
	for household in society.households.values():
		household_ids.append(household.id)
	household_ids.sort()
	for household_id in household_ids:
		_household_box.add_child(_build_household_row(society.households[household_id]))
	for person in society.persons.values():
		if person.alive and not person.departed:
			_people_box.add_child(_build_person_row(person))


func _stat(icon_name: String, icon_color: Color, tooltip: String, value_name: String,
		width: float) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.tooltip_text = tooltip
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(UiIcons.icon_rect(icon_name, icon_color, 16.0))
	var value := Label.new()
	value.name = value_name
	value.theme_type_variation = &"ChipLabel"
	value.custom_minimum_size = Vector2(width, 0.0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(value)
	return box


func _build_household_row(household: HouseholdData) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.set_meta("household_id", household.id)
	var house_icon := UiIcons.icon_rect("house", UiTheme.COLOR_ACCENT, 18.0)
	house_icon.name = "HouseIcon"
	house_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(house_icon)
	# House condition is shown by a coloured dot (full-colour icons are never tinted).
	var condition_dot := Label.new()
	condition_dot.name = "ConditionDot"
	condition_dot.text = "●"
	condition_dot.theme_type_variation = &"ChipLabel"
	condition_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	condition_dot.mouse_filter = Control.MOUSE_FILTER_PASS
	condition_dot.tooltip_text = "House condition"
	row.add_child(condition_dot)
	var name_label := Label.new()
	name_label.name = "HouseName"
	name_label.text = household.name
	name_label.custom_minimum_size = Vector2(96.0, 0.0)
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(name_label)
	row.add_child(_stat("coin", UiIcons.resource_color("coin"), "Household coins", "Coins", 54.0))
	row.add_child(_stat("food", UiIcons.resource_color("food"), "Food stock", "Food", 34.0))
	row.add_child(_stat("wood", UiIcons.resource_color("wood"), "Wood stock", "Wood", 32.0))
	row.add_child(_stat("stone", UiIcons.resource_color("stone"), "Stone stock", "Stone", 30.0))
	row.add_child(_stat("mood", UiTheme.COLOR_TEXT, "Satisfaction", "Mood", 32.0))
	row.add_child(_stat("star", UiTheme.COLOR_ACCENT, "Living standard tier (1-5)", "LS", 22.0))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var orphan_icon := UiIcons.icon_rect("alert", UiTheme.COLOR_WARN, 16.0)
	orphan_icon.name = "OrphanIcon"
	orphan_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	orphan_icon.tooltip_text = "Orphan household under a guardian"
	row.add_child(orphan_icon)
	return row


func _build_person_row(person: PersonData) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.set_meta("person_id", person.id)
	var activity_icon := UiIcons.icon_rect(UiIcons.activity_icon(person.current_activity), UiTheme.COLOR_INFO, 18.0)
	activity_icon.name = "ActivityIcon"
	activity_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	activity_icon.tooltip_text = "Current activity (visual daily routine)"
	row.add_child(activity_icon)
	var job_icon := UiIcons.icon_rect(UiIcons.job_icon(person.job_id), UiTheme.COLOR_ACCENT, 18.0)
	job_icon.name = "JobIcon"
	row.add_child(job_icon)
	var name_label := Label.new()
	name_label.name = "NameLabel"
	name_label.custom_minimum_size = Vector2(150.0, 0.0)
	name_label.clip_text = true
	row.add_child(name_label)
	var button := OptionButton.new()
	button.name = "JobButton"
	button.custom_minimum_size = Vector2(132.0, 0.0)
	button.tooltip_text = "Assign job"
	button.add_item("Idle", 0)
	var order: Array[StringName] = [&""]
	for job_id in PopulationManager.JOB_ORDER:
		if society.jobs.has(job_id):
			order.append(job_id)
			button.add_item(str(society.jobs[job_id].display_name), order.size() - 1)
	button.item_selected.connect(_on_job_selected.bind(person.id, order))
	row.add_child(button)
	var fit := Label.new()
	fit.name = "FitLabel"
	fit.custom_minimum_size = Vector2(78.0, 0.0)
	fit.tooltip_text = "Job fit (aptitude stars)"
	fit.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(fit)
	row.add_child(_stat("mood", UiTheme.COLOR_TEXT,
		"Personal satisfaction (food, rest, warmth, health, social contact)", "PersonalMood", 26.0))
	return row


func _ambition_text(person: PersonData) -> String:
	## Character Behaviour System §7: one wish per adult.
	match person.ambition:
		BehaviourRules.AMBITION_OWN_HOUSE:
			return "own a house"
		BehaviourRules.AMBITION_MASTER_CRAFT:
			return "master %s" % String(person.ambition_job)
		BehaviourRules.AMBITION_SEND_CHILD_SCHOOL:
			return "send a child to school"
	return "none"


func _on_job_selected(index: int, person_id: int, order: Array[StringName]) -> void:
	if _updating or index < 0 or index >= order.size():
		return
	society.assign_job(person_id, order[index])


func _set_stat(row: Node, value_name: String, text: String, color: Color = Color(0, 0, 0, 0)) -> void:
	var label := row.find_child(value_name, true, false) as Label
	if label == null:
		return
	label.text = text
	if color.a > 0.0:
		label.add_theme_color_override("font_color", color)


func refresh() -> void:
	if society == null or _updating:
		return
	_updating = true
	var signature := _signature_now()
	if signature != _signature:
		_signature = signature
		_rebuild()
	UiIcons.set_chip(_summary_coins, _format_coins(society.treasury.balance("treasury")))
	UiIcons.set_chip(_summary_pop, "%d / %d" % [society.population(), society.population_goal()])
	_refresh_services()
	for row in _household_box.get_children():
		var household: HouseholdData = society.households.get(int(row.get_meta("household_id", -1)))
		if household == null:
			continue
		_set_stat(row, "Coins", _format_coins(society.treasury.balance("house_%d" % household.id)))
		_set_stat(row, "Food", "%.0f" % float(household.stock.get("food", 0.0)))
		_set_stat(row, "Wood", "%.0f" % float(household.stock.get("wood", 0.0)))
		_set_stat(row, "Stone", "%.0f" % float(household.stock.get("stone", 0.0)))
		_set_stat(row, "Mood", "%.0f" % household.satisfaction, UiTheme.mood_color(household.satisfaction))
		_set_stat(row, "LS", "%d" % household.living_standard)
		var house_icon := row.find_child("HouseIcon", true, false) as TextureRect
		if house_icon != null:
			house_icon.tooltip_text = "House condition %.0f%%" % (household.house_condition * 100.0)
		var condition_dot := row.find_child("ConditionDot", true, false) as Label
		if condition_dot != null:
			condition_dot.add_theme_color_override("font_color", UiTheme.mood_color(household.house_condition * 100.0))
			condition_dot.tooltip_text = "House condition %.0f%%" % (household.house_condition * 100.0)
		var house_name := row.find_child("HouseName", true, false) as Label
		if house_name != null:
			house_name.tooltip_text = "%s — %d members, house L%d, condition %.0f%%, housing score %.0f" % [
				household.name, household.member_ids.size(), household.house_level,
				household.house_condition * 100.0, society.housing_score(household)]
		var orphan_icon := row.find_child("OrphanIcon", true, false) as TextureRect
		if orphan_icon != null:
			orphan_icon.visible = household.orphaned
	for row in _people_box.get_children():
		var person: PersonData = society.persons.get(int(row.get_meta("person_id", -1)))
		if person == null:
			continue
		var activity_icon := row.find_child("ActivityIcon", true, false) as TextureRect
		if activity_icon != null:
			UiIcons.apply_color(activity_icon, UiIcons.activity_icon(person.current_activity), UiTheme.COLOR_INFO)
			activity_icon.tooltip_text = "Current activity: %s" % (
				person.activity_reason if person.activity_reason != "" else String(person.current_activity))
		var job_icon := row.find_child("JobIcon", true, false) as TextureRect
		if job_icon != null:
			UiIcons.apply_color(job_icon, UiIcons.job_icon(person.job_id), UiTheme.COLOR_ACCENT)
		var name_label := row.find_child("NameLabel", true, false) as Label
		if name_label != null:
			name_label.text = "%s (%s %d)" % [
				person.name, "M" if person.sex == PersonData.Sex.MALE else "F", person.age]
			name_label.tooltip_text = "Needs — hunger %.0f, fatigue %.0f, warmth %.0f, health %.0f, social %.0f\nMode %s | energy %.0f | spirit %.0f | ambition %s%s%s" % [
				person.hunger, person.fatigue, person.warmth, person.health, person.social_need,
				String(person.mode), person.energy, person.spirit, _ambition_text(person),
				" (granted)" if person.ambition_done else "",
				(" | titles: " + ", ".join(person.titles)) if not person.titles.is_empty() else ""]
		_set_stat(row, "PersonalMood", "%.0f" % person.personal_satisfaction,
			UiTheme.mood_color(person.personal_satisfaction))
		var button := row.find_child("JobButton", true, false) as OptionButton
		if button != null:
			var selected := 0
			for item in button.item_count:
				var job_id: StringName = &"" if item == 0 else PopulationManager.JOB_ORDER[item - 1]
				if job_id == person.job_id:
					selected = item
					break
			button.select(selected)
		var fit := row.find_child("FitLabel", true, false) as Label
		if fit != null:
			fit.text = society.fit_stars(person, person.job_id)
	_updating = false


static func _format_coins(hundredths: int) -> String:
	return "%.2f" % (hundredths / 100.0)


func _on_service_pressed(service_id: StringName) -> void:
	if society == null:
		return
	society.open_service(service_id)
	refresh()


func _refresh_services() -> void:
	for service_id in _service_buttons:
		var button: Button = _service_buttons[service_id]
		var title := str(service_id).capitalize()
		var open: bool = society.service_open(service_id)
		var cost: int = society.service_cost(service_id)
		var balance: int = society.treasury.balance("treasury")
		button.disabled = open or balance < cost
		button.clip_text = true
		if open:
			button.text = "Open"
			button.tooltip_text = "%s is open: %s" % [title, _service_effect(service_id)]
			button.modulate = UiTheme.COLOR_GOOD
		else:
			button.text = _format_coins(cost)
			button.modulate = Color(1.0, 1.0, 1.0, 1.0)
			if balance >= cost:
				button.tooltip_text = "Open the %s for %s coins: %s" % [
					str(service_id), _format_coins(cost), _service_effect(service_id)]
			else:
				button.tooltip_text = "The treasury needs %s more coins to open the %s" % [
					_format_coins(cost - balance), str(service_id)]


static func _service_effect(service_id: StringName) -> String:
	match service_id:
		&"school":
			return "children aged 6-17 learn literacy and knowledge; every household +5 satisfaction"
		&"church":
			return "devout households no longer lose 10 satisfaction; religiousness drifts up from age 6"
		&"healer":
			return "fewer deaths from age 55; every household +5 satisfaction"
	return ""
