class_name ChallengePanel
extends PanelContainer
## Challenges dashboard (M05): active challenges sorted by severity with duration,
## description and the strategic responses of each definition. Data comes from the
## ChallengeManager instances; responses call ChallengeManager.respond().

signal close_requested

const SCROLL_HEIGHT := 300.0

var challenges: ChallengeManager = null
var _active_chip: PanelContainer
var _list_box: VBoxContainer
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
	scroll.custom_minimum_size = Vector2(0.0, SCROLL_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 8)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list_box)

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
	return "|".join(parts)


func refresh() -> void:
	if challenges == null:
		return
	var active := challenges.active_instances()
	UiIcons.set_chip(_active_chip, "%d" % active.size())
	var signature := _signature_now()
	if signature != _signature:
		_signature = signature
		for child in _list_box.get_children():
			_list_box.remove_child(child)
			child.queue_free()
		if active.is_empty():
			var calm := Label.new()
			calm.theme_type_variation = &"MutedLabel"
			calm.text = "All is calm in the village."
			_list_box.add_child(calm)
		for instance in active:
			_list_box.add_child(_build_row(instance))
	_message_label.text = _message


func _build_row(instance: ChallengeInstance) -> PanelContainer:
	var def := challenges.definition_of(instance)
	var card := PanelContainer.new()
	card.theme_type_variation = &"SlotPanel"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	box.add_child(header)
	var severity_icon := UiIcons.icon_rect("alert", _severity_color(instance.severity), 18.0)
	header.add_child(severity_icon)
	var title := Label.new()
	title.text = def.title if def != null else String(instance.definition_id)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var severity_label := Label.new()
	severity_label.theme_type_variation = &"ChipLabel"
	severity_label.add_theme_color_override("font_color", _severity_color(instance.severity))
	severity_label.text = instance.severity_name()
	header.add_child(severity_label)
	var duration := Label.new()
	duration.theme_type_variation = &"MutedLabel"
	duration.text = "since %s" % instance.created_season
	header.add_child(duration)
	if def != null:
		var description := Label.new()
		description.theme_type_variation = &"MutedLabel"
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.text = def.description
		box.add_child(description)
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
