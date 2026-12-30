class_name MilitaryPanel
extends PanelContainer
## Icon-driven military panel (M04 data, M07 layout): soldier roster with role/readiness
## icons, citizen candidates, workshop store and produce/buy actions. Submits validated commands.

signal close_requested

const RANK_NAMES: Array[String] = ["Private", "Corporal", "Sergeant"]
const MATERIALS: Array[String] = ["wood", "iron", "leather", "cloth"]
const SOLDIER_SCROLL_HEIGHT := 98.0
const CANDIDATE_SCROLL_HEIGHT := 176.0

var military: MilitaryManager
var society: PopulationManager
var combat: CombatManager
var training: TrainingManager
var _prof_chip: PanelContainer
var _militia_chip: PanelContainer
var _equipment_chip: PanelContainer
var _jobs_chip: PanelContainer
var _training_chip: PanelContainer
var _store_chips: Dictionary = {}
var _soldier_box: VBoxContainer
var _candidate_box: VBoxContainer
var _recipe_picker: OptionButton
var _message_icon: TextureRect
var _message_label: Label
var _signature: String = ""
var _message: String = ""
var _updating: bool = false


func setup(p_military: MilitaryManager, p_society: PopulationManager,
		p_combat: CombatManager = null, p_training: TrainingManager = null) -> void:
	military = p_military
	society = p_society
	combat = p_combat
	training = p_training
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = 66.0
	offset_right = 626.0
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
	title_row.add_child(UiIcons.icon_rect("soldier", UiTheme.COLOR_ACCENT, 22.0))
	var title := Label.new()
	title.theme_type_variation = &"HeadingLabel"
	title.text = "Military"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var close_button := UiIcons.icon_button("close", "Close military panel (M)")
	close_button.pressed.connect(func() -> void: close_requested.emit())
	title_row.add_child(close_button)

	var summary_row := HBoxContainer.new()
	summary_row.add_theme_constant_override("separation", 6)
	root.add_child(summary_row)
	_prof_chip = UiIcons.chip("soldier", "0", UiTheme.COLOR_ACCENT, "Professional soldiers")
	summary_row.add_child(_prof_chip)
	_militia_chip = UiIcons.chip("militia", "0", UiTheme.COLOR_INFO, "Militia members")
	summary_row.add_child(_militia_chip)
	_equipment_chip = UiIcons.chip("pack", "0", UiTheme.COLOR_TEXT, "Active equipment items")
	summary_row.add_child(_equipment_chip)
	_jobs_chip = UiIcons.chip("workshop", "0", UiTheme.COLOR_TEXT, "Production jobs")
	summary_row.add_child(_jobs_chip)

	# Character Behaviour System §5-§6: call to arms and guard training at a glance.
	var muster_row := HBoxContainer.new()
	muster_row.add_theme_constant_override("separation", 6)
	root.add_child(muster_row)
	var to_arms := UiIcons.small_icon_button("sword",
		"Call to arms: militia rally with what is in hand or fetch armoury gear (B rings the alarm)",
		&"SmallButton", UiTheme.COLOR_BAD, 16.0)
	to_arms.name = "Btn_to_arms"
	to_arms.text = "To arms"
	to_arms.pressed.connect(_on_to_arms)
	muster_row.add_child(to_arms)
	var stand_down := UiIcons.small_icon_button("militia",
		"Stand down: orders end, government gear returns, militia compensation settles",
		&"SmallButton", UiTheme.COLOR_INFO, 16.0)
	stand_down.name = "Btn_stand_down"
	stand_down.text = "Stand down"
	stand_down.pressed.connect(_on_stand_down)
	muster_row.add_child(stand_down)
	_training_chip = UiIcons.chip("militia", "0/0", UiTheme.COLOR_ACCENT,
		"Guard training: enrolled trainees / training places of the current guard building")
	muster_row.add_child(_training_chip)

	var store_row := HBoxContainer.new()
	store_row.add_theme_constant_override("separation", 6)
	root.add_child(store_row)
	for good in MATERIALS:
		var chip := UiIcons.chip(UiIcons.resource_icon(good), "0", UiIcons.resource_color(good),
			"Government workshop store: %s" % good)
		_store_chips[good] = chip
		store_row.add_child(chip)

	root.add_child(HSeparator.new())
	root.add_child(_section_title("soldier", "Soldiers"))
	_soldier_box = _make_scroll_list(root, SOLDIER_SCROLL_HEIGHT)

	root.add_child(HSeparator.new())
	root.add_child(_section_title("person", "Citizens"))
	_candidate_box = _make_scroll_list(root, CANDIDATE_SCROLL_HEIGHT)

	root.add_child(HSeparator.new())
	root.add_child(_section_title("workshop", "Workshop"))
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 5)
	root.add_child(action_row)
	_recipe_picker = OptionButton.new()
	_recipe_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_picker.tooltip_text = "Equipment recipe"
	var index := 0
	for recipe_id in military.equipment.recipes:
		var recipe: ProductionRecipe = military.equipment.recipes[recipe_id]
		_recipe_picker.add_item(str(recipe.display_name))
		_recipe_picker.set_item_metadata(index, recipe_id)
		index += 1
	action_row.add_child(_recipe_picker)
	var produce := Button.new()
	produce.theme_type_variation = &"SmallButton"
	produce.icon = UiIcons.texture("workshop")
	produce.expand_icon = true
	produce.custom_minimum_size = Vector2(86.0, 30.0)
	produce.text = "Produce"
	produce.tooltip_text = "Queue a workshop production job (consumes store materials)"
	produce.pressed.connect(_on_produce)
	action_row.add_child(produce)
	for good in MATERIALS:
		var buy := Button.new()
		buy.theme_type_variation = &"SmallButton"
		buy.icon = UiIcons.texture(UiIcons.resource_icon(good))
		buy.expand_icon = true
		buy.custom_minimum_size = Vector2(52.0, 30.0)
		buy.text = "+5"
		buy.tooltip_text = "Buy 5 %s (%s coins)" % [
			good, SocietyPanel._format_coins(5 * int(EquipmentManager.MATERIAL_PRICES[good]))]
		buy.pressed.connect(_on_buy_material.bind(good))
		action_row.add_child(buy)

	var message_row := HBoxContainer.new()
	message_row.add_theme_constant_override("separation", 5)
	root.add_child(message_row)
	_message_icon = UiIcons.icon_rect("info", UiTheme.COLOR_MUTED, 16.0)
	message_row.add_child(_message_icon)
	_message_label = Label.new()
	_message_label.theme_type_variation = &"MutedLabel"
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_row.add_child(_message_label)

	military.state_changed.connect(refresh)
	society.state_changed.connect(refresh)
	refresh()


func _section_title(icon_name: String, text: String) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(UiIcons.icon_rect(icon_name, UiTheme.COLOR_ACCENT, 18.0))
	var label := Label.new()
	label.theme_type_variation = &"HeadingLabel"
	label.text = text
	box.add_child(label)
	return box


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


func _mini_stat(icon_name: String, icon_color: Color, tooltip: String, value_name: String,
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


func _clear_list(box: VBoxContainer) -> void:
	## Detaches old rows immediately (safe inside a row button's own signal handler) and frees them.
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _rebuild() -> void:
	_clear_list(_soldier_box)
	_clear_list(_candidate_box)
	for profile_id in _active_profile_ids():
		_soldier_box.add_child(_build_soldier_row(military.profiles[profile_id]))
	for person_id in _candidate_ids():
		_candidate_box.add_child(_build_candidate_row(person_id))


func _build_soldier_row(profile: SoldierServiceProfile) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.set_meta("profile_id", profile.service_profile_id)
	var professional := profile.service_type == MilitaryManager.PROFESSIONAL
	var type_icon := UiIcons.icon_rect("soldier" if professional else "militia",
		UiTheme.COLOR_ACCENT if professional else UiTheme.COLOR_INFO, 18.0)
	type_icon.tooltip_text = "Professional soldier" if professional else "Militia member"
	type_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(type_icon)
	var name_label := Label.new()
	name_label.name = "NameLabel"
	name_label.custom_minimum_size = Vector2(96.0, 0.0)
	name_label.clip_text = true
	row.add_child(name_label)
	var role_icon := UiIcons.icon_rect(UiIcons.role_icon(profile.assigned_role_id), UiTheme.COLOR_TEXT, 18.0)
	role_icon.name = "RoleIcon"
	role_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(role_icon)
	var readiness_icon := UiIcons.icon_rect(UiIcons.readiness_icon(profile.readiness_state),
		UiTheme.readiness_color(profile.readiness_state), 18.0)
	readiness_icon.name = "ReadinessIcon"
	readiness_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(readiness_icon)
	row.add_child(_mini_stat("flame", UiTheme.COLOR_WARN, "Morale (0-100)", "Morale", 22.0))
	row.add_child(_mini_stat("bolt", UiTheme.COLOR_ACCENT, "Power (derived performance)", "Power", 24.0))
	row.add_child(_mini_stat("pack", UiTheme.COLOR_TEXT, "Assigned equipment items", "Equip", 16.0))
	row.add_child(_mini_stat("coin", UiIcons.resource_color("coin"), "Wage per season", "Wage", 44.0))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var drill := UiIcons.small_icon_button("target", "Start Basic Drill (40 s, 5.00 coins)",
		&"SmallButton", UiTheme.COLOR_TEXT, 16.0)
	drill.pressed.connect(_on_drill.bind(profile.person_id))
	row.add_child(drill)
	var end_button := UiIcons.small_icon_button("cross", "Discharge (settles wages and returns equipment)",
		&"DangerButton", UiTheme.COLOR_BAD, 16.0)
	end_button.pressed.connect(_on_end_service.bind(profile.person_id))
	row.add_child(end_button)
	return row


func _build_candidate_row(person_id: int) -> HBoxContainer:
	var person: PersonData = society.persons[person_id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.set_meta("person_id", person_id)
	var job_icon := UiIcons.icon_rect(UiIcons.job_icon(person.job_id), UiTheme.COLOR_ACCENT, 18.0)
	job_icon.name = "JobIcon"
	job_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(job_icon)
	var name_label := Label.new()
	name_label.name = "NameLabel"
	name_label.custom_minimum_size = Vector2(140.0, 0.0)
	name_label.clip_text = true
	row.add_child(name_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var recruit := UiIcons.small_icon_button("soldier",
		"Recruit as professional soldier (%s coins / season)" % SocietyPanel._format_coins(military.policy.professional_wage),
		&"SmallButton", UiTheme.COLOR_ACCENT, 18.0)
	recruit.pressed.connect(_on_recruit.bind(person_id))
	row.add_child(recruit)
	var mobilize := UiIcons.small_icon_button("militia",
		"Mobilize as militia (half civilian work, %s coins per season served)" % SocietyPanel._format_coins(military.policy.militia_compensation_per_season),
		&"SmallButton", UiTheme.COLOR_INFO, 18.0)
	mobilize.pressed.connect(_on_mobilize.bind(person_id))
	row.add_child(mobilize)
	return row


func _set_stat(row: Node, value_name: String, text: String, color: Color = Color(0, 0, 0, 0)) -> void:
	var label := row.find_child(value_name, true, false) as Label
	if label == null:
		return
	label.text = text
	if color.a > 0.0:
		label.add_theme_color_override("font_color", color)


func refresh() -> void:
	if military == null or society == null or _updating:
		return
	_updating = true
	var signature := _signature_now()
	if signature != _signature:
		_signature = signature
		_rebuild()
	UiIcons.set_chip(_prof_chip, "%d" % military.professional_count())
	UiIcons.set_chip(_militia_chip, "%d" % military.militia_count())
	UiIcons.set_chip(_equipment_chip, "%d" % military.equipment.active_instance_count())
	UiIcons.set_chip(_jobs_chip, "%d" % military.equipment.jobs.size())
	if _training_chip != null:
		if training != null:
			UiIcons.set_chip(_training_chip, "%d/%d" % [training.enrollment_count(), training.places()])
		else:
			UiIcons.set_chip(_training_chip, "0/0")
	for good in MATERIALS:
		UiIcons.set_chip(_store_chips[good], "%.0f" % float(military.equipment.store.get(good, 0.0)))
	for row in _soldier_box.get_children():
		var profile: SoldierServiceProfile = military.profiles.get(int(row.get_meta("profile_id", -1)))
		if profile == null or not profile.is_active():
			continue
		var person: PersonData = society.persons.get(profile.person_id)
		var professional := profile.service_type == MilitaryManager.PROFESSIONAL
		var name_label := row.find_child("NameLabel", true, false) as Label
		if name_label != null:
			var rank_name: String = RANK_NAMES[clampi(profile.rank_index, 0, RANK_NAMES.size() - 1)]
			name_label.text = "%s (%s)" % [person.name if person != null else "?",
				rank_name if professional else "Militia"]
		var role_name := "No role"
		if profile.assigned_role_id != &"" and military.roles.has(profile.assigned_role_id):
			role_name = military.roles[profile.assigned_role_id].display_name
		var role_icon := row.find_child("RoleIcon", true, false) as TextureRect
		if role_icon != null:
			role_icon.texture = UiIcons.texture(UiIcons.role_icon(profile.assigned_role_id))
			role_icon.modulate = UiTheme.COLOR_TEXT if profile.assigned_role_id != &"" else UiTheme.COLOR_MUTED
			role_icon.tooltip_text = "Role: %s" % role_name
		var readiness_icon := row.find_child("ReadinessIcon", true, false) as TextureRect
		if readiness_icon != null:
			readiness_icon.texture = UiIcons.texture(UiIcons.readiness_icon(profile.readiness_state))
			readiness_icon.modulate = UiTheme.readiness_color(profile.readiness_state)
			readiness_icon.tooltip_text = "Readiness: %s" % str(profile.readiness_state)
		var summary := military.soldier_summary(profile.person_id)
		_set_stat(row, "Morale", "%.0f" % profile.morale(), UiTheme.mood_color(profile.morale()))
		_set_stat(row, "Power", "%.0f" % float(summary.get("power", 0.0)))
		_set_stat(row, "Equip", "%d" % int(summary.get("equipment_count", 0)))
		_set_stat(row, "Wage", SocietyPanel._format_coins(int(summary.get("wage", 0))))
		var end_button := row.find_child("Btn_cross", true, false) as Button
		if end_button != null:
			end_button.tooltip_text = "Discharge (settles wages and returns equipment)" if professional \
				else "Demobilize (settles compensation and returns equipment)"
	for row in _candidate_box.get_children():
		var person_id := int(row.get_meta("person_id", -1))
		var person: PersonData = society.persons.get(person_id)
		if person == null:
			continue
		var job_icon := row.find_child("JobIcon", true, false) as TextureRect
		if job_icon != null:
			job_icon.texture = UiIcons.texture(UiIcons.job_icon(person.job_id))
		var name_label := row.find_child("NameLabel", true, false) as Label
		if name_label != null:
			name_label.text = "%s (%d)" % [person.name, person.age]
	_message_label.text = _message
	var is_problem := _message.find("refused") >= 0 or _message.find("Cannot") >= 0
	_message_icon.texture = UiIcons.texture("alert" if is_problem else "info")
	_message_icon.modulate = UiTheme.COLOR_WARN if is_problem else UiTheme.COLOR_MUTED
	_updating = false


func _on_recruit(person_id: int) -> void:
	var result := military.recruit_professional(person_id)
	_message = "Recruited." if bool(result.get("ok", false)) else "Recruit refused: %s" % str(result.get("reason", ""))
	refresh()


func _on_mobilize(person_id: int) -> void:
	var result := military.mobilize_militia(person_id)
	_message = "Mobilized." if bool(result.get("ok", false)) else "Militia refused: %s" % str(result.get("reason", ""))
	refresh()


func _on_to_arms() -> void:
	if combat == null:
		_message = "Call to arms is not available."
		refresh()
		return
	var result := combat.call_to_arms()
	_message = "To arms: %d answered, %d defending home, %d sheltered." % [
		int(result.get("called", 0)), (result.get("home_defence", []) as Array).size(),
		(result.get("sheltered", {}) as Dictionary).size()]
	refresh()


func _on_stand_down() -> void:
	if combat == null:
		_message = "Call to arms is not available."
		refresh()
		return
	var result := combat.stand_down_arms()
	_message = "Stood down: %d returned to work (compensation %s)." % [
		int(result.get("stood_down", 0)), SocietyPanel._format_coins(int(result.get("compensation", 0)))]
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
