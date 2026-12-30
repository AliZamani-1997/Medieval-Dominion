class_name TutorialOverlay
extends PanelContainer
## S14 tutorial card (bottom-left of the HUD): shows the current first step of
## `TutorialManager` with a title, text, the hotkey hint and a Skip button. Read-only:
## it only displays the manager state and emits `skip_requested`.

signal skip_requested

var tutorial: TutorialManager = null
var _title_label: Label
var _text_label: Label
var _hint_label: Label
var _progress_label: Label


func setup(tutorial_ref: TutorialManager) -> void:
	tutorial = tutorial_ref
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 66.0
	offset_right = 446.0
	offset_top = -160.0
	offset_bottom = -16.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme_type_variation = &"CardPanel"

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root.add_child(header)
	header.add_child(UiIcons.icon_rect("info", UiTheme.COLOR_ACCENT, 18.0))
	var title := Label.new()
	title.name = "TutorialTitle"
	title.theme_type_variation = &"HeadingLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	header.add_child(title)
	_title_label = title
	var progress := Label.new()
	progress.name = "TutorialProgress"
	progress.theme_type_variation = &"ChipLabel"
	progress.add_theme_color_override("font_color", UiTheme.COLOR_ACCENT)
	header.add_child(progress)
	_progress_label = progress
	var skip := Button.new()
	skip.name = "TutorialSkip"
	skip.theme_type_variation = &"SmallButton"
	skip.text = "Skip"
	skip.tooltip_text = "Skip the tutorial"
	skip.pressed.connect(func() -> void: skip_requested.emit())
	header.add_child(skip)

	var text := Label.new()
	text.name = "TutorialText"
	text.theme_type_variation = &"MutedLabel"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(360.0, 0.0)
	root.add_child(text)
	_text_label = text
	var hint := Label.new()
	hint.name = "TutorialHint"
	hint.text = ""
	hint.add_theme_color_override("font_color", UiTheme.COLOR_INFO)
	root.add_child(hint)
	_hint_label = hint

	refresh()


func refresh() -> void:
	if tutorial == null:
		return
	var step := tutorial.current_step()
	visible = tutorial.is_active() and not step.is_empty()
	if step.is_empty():
		return
	_title_label.text = str(step.get("title", ""))
	_title_label.tooltip_text = _title_label.text
	_text_label.text = str(step.get("text", ""))
	_hint_label.text = "→ %s" % str(step.get("hint", "")) if str(step.get("hint", "")) != "" else ""
	_progress_label.text = tutorial.progress_text()
