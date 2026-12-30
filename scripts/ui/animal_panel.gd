class_name AnimalPanel
extends PanelContainer
## Animal inspection and management panel (S9, Animal System §23 Phase 5): species count chips
## (active + distant) and one row per living active animal with Hunt / Tame / Domesticate /
## Work / Caretaker actions. Actions only call AnimalManager commands.

signal close_requested

const SCROLL_HEIGHT := 300.0
const CATEGORY_ICONS: Dictionary = {
	&"herbivore": "pack", &"omnivore": "pack", &"carnivore": "alert", &"domestic": "house",
}
const STATE_NAMES: Dictionary = {
	&"IDLE": "idle", &"WANDERING": "wandering", &"SEARCHING_FOOD": "searching food",
	&"EATING": "eating", &"DRINKING": "drinking", &"RESTING": "resting",
	&"SLEEPING": "sleeping", &"SOCIALIZING": "socialising", &"SEEKING_MATE": "seeking mate",
	&"FLEEING": "fleeing", &"DEFENDING": "defending", &"ATTACKING": "attacking",
	&"INJURED": "injured", &"DEAD": "dead",
}

var animals: AnimalManager = null
var _count_box: HFlowContainer
var _list_box: VBoxContainer
var _message_label: Label
var _updating: bool = false


func setup(animals_ref: AnimalManager) -> void:
	animals = animals_ref
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = 66.0
	offset_right = 666.0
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
	title_row.add_child(UiIcons.icon_rect("pack", UiTheme.COLOR_ACCENT, 22.0))
	var title := Label.new()
	title.theme_type_variation = &"HeadingLabel"
	title.text = "Animals"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var close_button := UiIcons.icon_button("close", "Close animal panel (A)")
	close_button.pressed.connect(func() -> void: close_requested.emit())
	title_row.add_child(close_button)

	_count_box = HFlowContainer.new()
	_count_box.add_theme_constant_override("h_separation", 4)
	_count_box.add_theme_constant_override("v_separation", 4)
	root.add_child(_count_box)
	root.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0.0, SCROLL_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)

	_message_label = Label.new()
	_message_label.theme_type_variation = &"MutedLabel"
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_message_label)

	var hint := Label.new()
	hint.theme_type_variation = &"MutedLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Hunt wild animals for meat, tame and domesticate them into a household pen, then assign working animals (a plow cow raises the household's farm output)."
	root.add_child(hint)

	animals.animals_changed.connect(refresh)
	refresh()


func _clear_list() -> void:
	for child in _list_box.get_children():
		_list_box.remove_child(child)
		child.queue_free()
	for child in _count_box.get_children():
		_count_box.remove_child(child)
		child.queue_free()


func refresh() -> void:
	if animals == null or _updating:
		return
	_updating = true
	_clear_list()
	_build_counts()
	for animal in animals.active_animals():
		_list_box.add_child(_build_animal_row(animal))
	_updating = false


func _build_counts() -> void:
	var species_ids: Array = animals.species.keys()
	species_ids.sort()
	for species_id in species_ids:
		var definition: AnimalSpeciesDefinition = animals.species[species_id]
		var active := animals.active_count(species_id)
		var distant := animals.background_total(species_id)
		var icon_name := str(CATEGORY_ICONS.get(definition.category, "pack"))
		var color := UiTheme.COLOR_INFO
		if definition.category == &"carnivore":
			color = UiTheme.COLOR_WARN
		elif definition.category == &"domestic":
			color = UiTheme.COLOR_ACCENT
		var count_text := "%s %d+%d" % [definition.display_name, active, distant]
		var count_tip := "%s: %d active, %d distant (habitat capacity %d)" % [
			definition.display_name, active, distant, definition.habitat_capacity]
		# Owner full-colour species icon (cow, sheep, chicken, deer, rabbit, boar, wolf).
		var species_tex := ItemIconCatalog.texture_for(definition.species_id, "animal")
		var chip: PanelContainer = null
		if species_tex != null:
			chip = UiIcons.chip_texture(species_tex, count_text, count_tip)
		else:
			chip = UiIcons.chip(icon_name, count_text, color, count_tip)
		chip.name = "Count_%s" % str(species_id)
		_count_box.add_child(chip)


func _build_animal_row(animal: AnimalData) -> PanelContainer:
	var definition: AnimalSpeciesDefinition = animals.species.get(animal.species_id)
	var card := PanelContainer.new()
	card.theme_type_variation = &"SlotPanel"
	card.set_meta("animal_id", animal.animal_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	var icon_name := str(CATEGORY_ICONS.get(definition.category, "pack")) if definition != null else "pack"
	var species_tex: Texture2D = null
	if definition != null:
		species_tex = ItemIconCatalog.texture_for(definition.species_id, "animal")
	if species_tex != null:
		row.add_child(ItemIconCatalog.item_rect(definition.species_id, 18.0, "animal"))
	else:
		row.add_child(UiIcons.icon_rect(icon_name, UiTheme.COLOR_ACCENT, 18.0))
	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 0)
	row.add_child(text_box)
	var title := Label.new()
	title.name = "AnimalTitle"
	title.text = _title_text(animal, definition)
	text_box.add_child(title)
	var info := Label.new()
	info.name = "AnimalInfo"
	info.theme_type_variation = &"MutedLabel"
	info.text = _info_text(animal, definition)
	text_box.add_child(info)

	if animal.is_wild():
		var hunt_button := UiIcons.small_icon_button("target", "Hunt this animal for meat and hide", &"SmallButton",
			UiTheme.COLOR_WARN)
		hunt_button.name = "HuntButton"
		hunt_button.pressed.connect(_on_hunt.bind(animal.animal_id))
		row.add_child(hunt_button)
		if definition != null and definition.domesticatable:
			var tame_button := UiIcons.small_icon_button("star", "Tame: one habituation step", &"SmallButton",
				UiTheme.COLOR_ACCENT)
			tame_button.name = "TameButton"
			tame_button.pressed.connect(_on_tame.bind(animal.animal_id))
			row.add_child(tame_button)
			if animal.domestication_state == AnimalData.DOMESTICATION_TAMED \
					or animal.domestication_state == AnimalData.DOMESTICATION_HABITUATED:
				var owner_id := _default_owner()
				var domesticate_button := UiIcons.small_icon_button("house",
					"Domesticate into the household pen (owner %d)" % owner_id, &"SmallButton",
					UiTheme.COLOR_ACCENT)
				domesticate_button.name = "DomesticateButton"
				domesticate_button.pressed.connect(_on_domesticate.bind(animal.animal_id, owner_id))
				row.add_child(domesticate_button)
	else:
		if definition != null and definition.work_role != &"":
			if animal.work_role == &"":
				var work_button := UiIcons.small_icon_button("job_farmer",
					"Assign as working animal (%s): +%d%% farmer output" % [str(definition.work_role),
					roundi(definition.work_bonus * 100.0)], &"SmallButton", UiTheme.COLOR_ACCENT)
				work_button.name = "WorkButton"
				work_button.pressed.connect(_on_work.bind(animal.animal_id, definition.work_role))
				row.add_child(work_button)
			else:
				var unwork_button := UiIcons.small_icon_button("close", "Release from work", &"SmallButton",
					UiTheme.COLOR_TEXT)
				unwork_button.name = "UnworkButton"
				unwork_button.pressed.connect(_on_unwork.bind(animal.animal_id))
				row.add_child(unwork_button)
		var caretaker_button := UiIcons.small_icon_button("person", "Assign or clear a caretaker (custody only)",
			&"SmallButton", UiTheme.COLOR_INFO)
		caretaker_button.name = "CaretakerButton"
		caretaker_button.pressed.connect(_on_caretaker.bind(animal.animal_id))
		row.add_child(caretaker_button)
	return card


func _title_text(animal: AnimalData, definition: AnimalSpeciesDefinition) -> String:
	var species_name := definition.display_name if definition != null else str(animal.species_id)
	var sex := "M" if animal.sex == AnimalData.MALE else "F"
	var stage := str(animal.life_stage(definition)).capitalize() if definition != null else "Adult"
	return "%s #%d  %s %s" % [species_name, animal.animal_id, sex, stage]


func _info_text(animal: AnimalData, definition: AnimalSpeciesDefinition) -> String:
	var state_name := str(STATE_NAMES.get(animal.behavior_state, str(animal.behavior_state)))
	var parts: Array[String] = [
		"health %.0f" % animal.health,
		"condition %.2f" % animal.condition,
		"hunger %.0f" % animal.hunger,
		state_name,
	]
	if animal.is_wild():
		parts.append("wild")
		if animal.domestication_state != AnimalData.DOMESTICATION_WILD:
			parts.append("%s %d/%d" % [str(animal.domestication_state).to_lower(), animal.habituation,
				definition.domestication_threshold if definition != null else 0])
		if animal.group_id >= 0:
			parts.append("group %d" % animal.group_id)
	else:
		parts.append("household %d" % animal.owner_id)
		if animal.work_role != &"":
			parts.append("work: %s" % str(animal.work_role))
		if animal.custodian_person_id >= 0 and animals.society != null:
			var caretaker: PersonData = animals.society.persons.get(animal.custodian_person_id)
			if caretaker != null:
				parts.append("cared by %s" % caretaker.name)
	return " · ".join(parts)


func _default_owner() -> int:
	if animals.society == null or animals.society.households.is_empty():
		return 1
	var ids: Array = animals.society.households.keys()
	ids.sort()
	return int(ids[0])


func _say(text: String) -> void:
	_message_label.text = text


func _on_hunt(animal_id: int) -> void:
	var result := animals.hunt(animal_id, _default_owner())
	if bool(result["ok"]):
		_say("Hunted: %d meat, %d hide." % [int(result["meat"]), int(result["hide"])])
	else:
		_say("Cannot hunt (%s)." % str(result["reason"]))


func _on_tame(animal_id: int) -> void:
	var result := animals.attempt_tame(animal_id)
	if bool(result["ok"]):
		_say("Taming: %s (%d/%d)." % [str(result["state"]).to_lower(), int(result["habituation"]),
			int(animals.get_animal(animal_id).habituation)])
	else:
		_say("Cannot tame (%s)." % str(result["reason"]))


func _on_domesticate(animal_id: int, owner_id: int) -> void:
	if animals.domesticate(animal_id, owner_id):
		_say("Domesticated into household %d." % owner_id)
	else:
		_say("Cannot domesticate (%s)." % animals.domestication_refusal_reason(animal_id, owner_id))


func _on_work(animal_id: int, role: StringName) -> void:
	var result := animals.assign_work(animal_id, role)
	if bool(result["ok"]):
		_say("Assigned as working animal (%s)." % str(role))
	else:
		_say("Cannot assign work (%s)." % str(result["reason"]))


func _on_unwork(animal_id: int) -> void:
	animals.clear_work(animal_id)
	_say("Released from work.")


func _on_caretaker(animal_id: int) -> void:
	var animal: AnimalData = animals.get_animal(animal_id)
	if animal == null:
		return
	if animal.custodian_person_id >= 0:
		animals.assign_caretaker(animal_id, -1)
		_say("Caretaker cleared.")
		return
	if animals.society == null or not animals.society.households.has(animal.owner_id):
		_say("No household available.")
		return
	var household: HouseholdData = animals.society.households[animal.owner_id]
	for member_id in household.member_ids:
		var person: PersonData = animals.society.persons.get(member_id)
		if person != null and person.alive and person.is_adult():
			if animals.assign_caretaker(animal_id, person.id):
				_say("%s now cares for animal #%d." % [person.name, animal_id])
			return
	_say("No adult in the owner household can care for it.")
