class_name ChallengePanel
extends PanelContainer
## Challenges dashboard (M05, Challenge System §11): active challenges sorted by severity
## with trend (worsening / improving / stable), duration, affected systems, description,
## management advice and the strategic responses of each definition, plus the recent event
## history. Data comes from the ChallengeManager instances; responses call respond().

signal close_requested

const SCROLL_HEIGHT := 252.0
const HISTORY_HEIGHT := 98.0
const HISTORY_ROWS := 5
const SYSTEM_NAMES: Dictionary = {
	&"society": "Society", &"market": "Market", &"treasury": "Treasury", &"weather": "Weather",
	&"equipment": "Equipment", &"animals": "Animals", &"military": "Military",
	&"production": "Production", &"housing": "Housing", &"challenges": "Challenges",
}

var challenges: ChallengeManager = null
var _active_chip: PanelContainer
var _list_box: VBoxContainer
var _history_box: VBoxContainer
var _message_label: Label
var _message: String = ""
var _signature: String = ""


func setup(challenges_ref: ChallengeManager) -> void:
	challenges = challenges_ref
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
	title_row.add_child(UiIcons.icon_rect("alert", UiTheme.COLOR_ACCENT, 22.0))
	var title := Label.new()
	title.theme_type_variation = &"HeadingLabel"
	title.text = "Challenges"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var close_button := UiIcons.icon_button("close", "Close challenges panel (K)")
	close_button.pressed.connect(func() -> void: close_requested.emit())
	title_row.add_child(close_button)

	var summary_row := HBoxContainer.new()
	summary_row.add_theme_constant_override("separation", 6)
	root.add_child(summary_row)
	_active_chip = UiIcons.chip("alert", "0", UiTheme.COLOR_ACCENT, "Active challenges")
	summary_row.add_child(_active_chip)
	var hint := Label.new()
	hint.theme_type_variation = &"MutedLabel"
	hint.text = "Sandbox: no mandatory objectives"
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	summary_row.add_child(hint)
	root.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.name = "ActiveScroll"
	scroll.custom_minimum_size = Vector2(0.0, SCROLL_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 8)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list_box)

	root.add_child(HSeparator.new())
	var history_title := HBoxContainer.new()
	history_title.add_theme_constant_override("separation", 6)
	root.add_child(history_title)
	history_title.add_child(UiIcons.icon_rect("clock", UiTheme.COLOR_MUTED, 16.0))
	var history_label := Label.new()
	history_label.theme_type_variation = &"HeadingLabel"
	history_label.text = "Recent events"
	history_title.add_child(history_label)
	var history_scroll := ScrollContainer.new()
	history_scroll.name = "HistoryScroll"
	history_scroll.custom_minimum_size = Vector2(0.0, HISTORY_HEIGHT)
	history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(history_scroll)
	_history_box = VBoxContainer.new()
	_history_box.name = "HistoryList"
	_history_box.add_theme_constant_override("separation", 2)
	_history_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history_scroll.add_child(_history_box)

	_message_label = Label.new()
	_message_label.theme_type_variation = &"MutedLabel"
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_message_label)

	challenges.challenges_changed.connect(refresh)
	refresh()


func _signature_now() -> String:
	var parts: Array[String] = []
	for instance in challenges.active_instances():
		parts.append("%d:%d:%s:%d" % [instance.instance_id, instance.severity,
			str(instance.status), instance.applied_responses.size()])
	var last_event := 0
	if not challenges.event_history.is_empty():
		last_event = int(challenges.event_history[challenges.event_history.size() - 1].get("event_id", 0))
	return "%s|%d|%d" % ["|".join(parts), challenges.event_history.size(), last_event]


func refresh() -> void:
	if challenges == null:
		return
	var active := challenges.active_instances()
	UiIcons.set_chip(_active_chip, "%d" % active.size())
	var signature := _signature_now()
	if signature != _signature:
		_signature = signature
		_clear_box(_list_box)
		_clear_box(_history_box)
		if active.is_empty():
			var calm := Label.new()
			calm.theme_type_variation = &"MutedLabel"
			calm.text = "All is calm in the village."
			_list_box.add_child(calm)
		for instance in active:
			_list_box.add_child(_build_row(instance))
		_build_history()
	_message_label.text = _message


func _clear_box(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _build_row(instance: ChallengeInstance) -> PanelContainer:
	var def := challenges.definition_of(instance)
	var card := PanelContainer.new()
	card.theme_type_variation = &"SlotPanel"
	card.set_meta("instance_id", instance.instance_id)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	card.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	box.add_child(header)
	header.add_child(UiIcons.icon_rect("alert", _severity_color(instance.severity), 18.0))
	var title := Label.new()
	title.text = def.title if def != null else String(instance.definition_id)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	header.add_child(title)
	var trend := Label.new()
	trend.name = "Trend"
	trend.theme_type_variation = &"ChipLabel"
	trend.text = _trend_text(challenges.direction_of(instance))
	trend.add_theme_color_override("font_color", _trend_color(challenges.direction_of(instance)))
	header.add_child(trend)
	var severity_label := Label.new()
	severity_label.theme_type_variation = &"ChipLabel"
	severity_label.add_theme_color_override("font_color", _severity_color(instance.severity))
	severity_label.text = instance.severity_name()
	header.add_child(severity_label)
	var duration := Label.new()
	duration.name = "Duration"
	duration.theme_type_variation = &"MutedLabel"
	duration.text = _duration_text(instance)
	header.add_child(duration)
	if def != null:
		var meta := HBoxContainer.new()
		meta.add_theme_constant_override("separation", 6)
		box.add_child(meta)
		var systems := Label.new()
		systems.name = "Systems"
		systems.theme_type_variation = &"MutedLabel"
		systems.text = "Affects: %s" % _systems_text(instance.affected_systems)
		meta.add_child(systems)
		var origin := Label.new()
		origin.theme_type_variation = &"MutedLabel"
		origin.text = "· %s" % _source_text(instance)
		meta.add_child(origin)
		var description := Label.new()
		description.theme_type_variation = &"MutedLabel"
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.text = def.description
		box.add_child(description)
		if def.suggestion != "":
			var advice := Label.new()
			advice.name = "Advice"
			advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			advice.text = "Advice: %s" % def.suggestion
			advice.add_theme_color_override("font_color", UiTheme.COLOR_INFO)
			box.add_child(advice)
		var responses := challenges.available_responses(instance.instance_id)
		if not responses.is_empty():
			var response_row := HBoxContainer.new()
			response_row.add_theme_constant_override("separation", 6)
			box.add_child(response_row)
			for response in responses:
				var button := Button.new()
				button.theme_type_variation = &"SmallButton"
				var cost := int(response.get("cost", 0))
				var label := str(response.get("label", response.get("id", "")))
				if cost > 0:
					label += " (%s)" % SocietyPanel._format_coins(cost)
				button.text = label
				button.tooltip_text = "Respond to %s" % def.title
				button.pressed.connect(_on_response.bind(instance.instance_id, StringName(response.get("id", ""))))
				response_row.add_child(button)
	return card


func _build_history() -> void:
	var entries := challenges.recent_history(HISTORY_ROWS)
	if entries.is_empty():
		var none := Label.new()
		none.theme_type_variation = &"MutedLabel"
		none.text = "No events recorded yet."
		_history_box.add_child(none)
		return
	for entry in entries:
		var row := Label.new()
		row.theme_type_variation = &"MutedLabel"
		row.clip_text = true
		row.text = _history_text(entry)
		row.tooltip_text = row.text
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		_history_box.add_child(row)


func _history_text(entry: Dictionary) -> String:
	var season := str(entry.get("season", ""))
	if season == "":
		season = "start"
	var title := _definition_title(StringName(str(entry.get("definition_id", ""))))
	var payload: Dictionary = entry.get("payload", {})
	match str(entry.get("kind", "")):
		"challenge_started":
			return "%s — %s started (%s, %s)" % [season, title, _severity_name(int(payload.get("severity", 1))),
				str(payload.get("source", ""))]
		"challenge_resolved":
			return "%s — %s resolved (%s)" % [season, title, str(payload.get("outcome", ""))]
		"challenge_response":
			return "%s — response to %s: %s" % [season, title, str(payload.get("response_id", ""))]
		"game_over":
			return "%s — game over: %s" % [season, title]
	return "%s — %s" % [season, str(entry.get("kind", ""))]


func _definition_title(definition_id: StringName) -> String:
	var def: ChallengeDefinition = challenges.definitions.get(definition_id)
	if def != null:
		return def.title
	if definition_id == &"":
		return "Village"
	return String(definition_id).capitalize()


func _severity_name(severity: int) -> String:
	return ChallengeInstance.SEVERITY_NAMES[clampi(severity - 1, 0, ChallengeInstance.SEVERITY_NAMES.size() - 1)]


func _duration_text(instance: ChallengeInstance) -> String:
	var seasons := maxi(1, challenges.season_index - instance.created_index + 1)
	return "since %s · %d season%s" % [instance.created_season, seasons, "" if seasons == 1 else "s"]


func _systems_text(systems: Array[StringName]) -> String:
	if systems.is_empty():
		return "village"
	var names: Array[String] = []
	for system_id in systems:
		names.append(str(SYSTEM_NAMES.get(system_id, String(system_id).capitalize())))
	return ", ".join(names)


func _source_text(instance: ChallengeInstance) -> String:
	match instance.source:
		"chain":
			return "chain (depth %d)" % instance.depth
		"random":
			return "random event"
	return "simulation"


func _trend_text(direction: StringName) -> String:
	match direction:
		&"WORSENING":
			return "Worsening"
		&"IMPROVING":
			return "Improving"
	return "Stable"


func _trend_color(direction: StringName) -> Color:
	match direction:
		&"WORSENING":
			return UiTheme.COLOR_BAD
		&"IMPROVING":
			return UiTheme.COLOR_GOOD
	return UiTheme.COLOR_MUTED


func _severity_color(severity: int) -> Color:
	match severity:
		1:
			return UiTheme.COLOR_GOOD
		2:
			return UiTheme.COLOR_INFO
		3:
			return UiTheme.COLOR_WARN
	return UiTheme.COLOR_BAD


func _on_response(instance_id: int, response_id: StringName) -> void:
	var result := challenges.respond(instance_id, response_id)
	if bool(result.get("ok", false)):
		_message = "Response applied." if not bool(result.get("resolved", false)) else "Challenge resolved."
	else:
		_message = "Response refused: %s" % str(result.get("reason", ""))
	refresh()
