class_name ProductionPanel
extends PanelContainer
## Workshop panel (S8): store chips for raw and processed goods and one row per recipe with
## Buy inputs / Start / Sell buttons. Actions only call ProductionManager commands.

signal close_requested

const STORE_GOODS: Array[String] = ["wood", "stone", "food", "clay", "planks", "firewood", "flour", "bread", "bricks"]
const GOOD_ICONS: Dictionary = {
	"wood": "wood", "stone": "stone", "food": "food", "clay": "stone",
	"planks": "wood", "firewood": "flame", "flour": "pack", "bread": "food", "bricks": "stone",
}
const GOOD_NAMES: Dictionary = {
	"wood": "Wood", "stone": "Stone", "food": "Food", "clay": "Clay",
	"planks": "Planks", "firewood": "Firewood", "flour": "Flour", "bread": "Bread", "bricks": "Bricks",
}
const RECIPE_ICONS: Dictionary = {
	&"recipe_planks": "wood", &"recipe_firewood": "flame", &"recipe_flour": "pack",
	&"recipe_bread": "food", &"recipe_bricks": "stone",
}

var production: ProductionManager = null
var _store_chips: Dictionary = {}
var _recipe_rows: Dictionary = {}


func setup(production_ref: ProductionManager) -> void:
	production = production_ref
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
	title_row.add_child(UiIcons.icon_rect("workshop", UiTheme.COLOR_ACCENT, 22.0))
	var title := Label.new()
	title.theme_type_variation = &"HeadingLabel"
	title.text = "Workshops"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var close_button := UiIcons.icon_button("close", "Close workshop panel (P)")
	close_button.pressed.connect(func() -> void: close_requested.emit())
	title_row.add_child(close_button)

	var store_flow := HFlowContainer.new()
	store_flow.add_theme_constant_override("h_separation", 4)
	store_flow.add_theme_constant_override("v_separation", 4)
	root.add_child(store_flow)
	for good in STORE_GOODS:
		var icon_name := str(GOOD_ICONS.get(good, "workshop"))
		var chip := UiIcons.chip(icon_name, "0", UiIcons.resource_color(icon_name),
			"%s in the government workshop store" % str(GOOD_NAMES.get(good, good)))
		store_flow.add_child(chip)
		_store_chips[good] = chip
	root.add_child(HSeparator.new())

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	root.add_child(rows)
	for recipe_id in production.recipe_ids():
		rows.add_child(_build_recipe_row(recipe_id))

	var hint := Label.new()
	hint.theme_type_variation = &"MutedLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Buy raw inputs from the trader, run a recipe in its workshop, then sell the goods within the yearly trader limit."
	root.add_child(hint)

	production.state_changed.connect(refresh)
	refresh()


func _build_recipe_row(recipe_id: StringName) -> PanelContainer:
	var recipe: WorkshopRecipe = production.recipes[recipe_id]
	var card := PanelContainer.new()
	card.theme_type_variation = &"SlotPanel"
	card.set_meta("recipe_id", String(recipe_id))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)
	var output_good: StringName = &""
	for good in recipe.outputs:
		output_good = StringName(str(good))
		break
	var item_icon: TextureRect = ItemIconCatalog.item_rect(output_good, 22.0, "good")
	if item_icon != null:
		row.add_child(item_icon)
	else:
		row.add_child(UiIcons.icon_rect(str(RECIPE_ICONS.get(recipe_id, "workshop")), UiTheme.COLOR_ACCENT, 18.0))
	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 0)
	row.add_child(text_box)
	var name_label := Label.new()
	name_label.text = recipe.display_name
	text_box.add_child(name_label)
	var io_label := Label.new()
	io_label.name = "RecipeIO"
	io_label.theme_type_variation = &"MutedLabel"
	io_label.text = "%s -> %s  (%d s, %s)" % [
		_format_goods(recipe.inputs), _format_goods(recipe.outputs),
		int(recipe.base_duration), str(recipe.workshop_type)]
	text_box.add_child(io_label)
	var status := Label.new()
	status.name = "RecipeStatus"
	status.theme_type_variation = &"ChipLabel"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(status)
	var buy_button := Button.new()
	buy_button.name = "BuyButton"
	buy_button.theme_type_variation = &"SmallButton"
	buy_button.text = "Buy"
	buy_button.pressed.connect(_on_buy.bind(recipe_id))
	row.add_child(buy_button)
	var start_button := Button.new()
	start_button.name = "StartButton"
	start_button.theme_type_variation = &"SmallButton"
	start_button.text = "Start"
	start_button.pressed.connect(_on_start.bind(recipe_id))
	row.add_child(start_button)
	var sell_button := Button.new()
	sell_button.name = "SellButton"
	sell_button.theme_type_variation = &"SmallButton"
	sell_button.text = "Sell"
	sell_button.pressed.connect(_on_sell.bind(recipe_id))
	row.add_child(sell_button)
	_recipe_rows[recipe_id] = {"buy": buy_button, "start": start_button, "sell": sell_button, "status": status}
	return card


func _format_goods(goods: Dictionary) -> String:
	var parts: Array[String] = []
	var keys: Array = goods.keys()
	keys.sort()
	for good in keys:
		parts.append("%d %s" % [int(round(float(goods[good]))), str(GOOD_NAMES.get(str(good), str(good))).to_lower()])
	return " + ".join(parts)


func _primary_output(recipe: WorkshopRecipe) -> String:
	var keys: Array = recipe.outputs.keys()
	keys.sort()
	return str(keys[0]) if not keys.is_empty() else ""


func _on_buy(recipe_id: StringName) -> void:
	production.buy_inputs_for(recipe_id)
	refresh()


func _on_start(recipe_id: StringName) -> void:
	production.queue_order(recipe_id)
	refresh()


func _on_sell(recipe_id: StringName) -> void:
	if production.recipes.has(recipe_id):
		var recipe: WorkshopRecipe = production.recipes[recipe_id]
		var good := _primary_output(recipe)
		production.sell_output(good, float(production.store.get(good, 0.0)))
	refresh()


func refresh() -> void:
	if production == null:
		return
	for good in STORE_GOODS:
		UiIcons.set_chip(_store_chips[good], "%.0f" % float(production.store.get(good, 0.0)))
	var society := production.society
	var treasury := society.treasury.balance("treasury") if society != null else 0
	for recipe_id in _recipe_rows:
		if not production.recipes.has(recipe_id):
			continue
		var recipe: WorkshopRecipe = production.recipes[recipe_id]
		var widgets: Dictionary = _recipe_rows[recipe_id]
		var status: Label = widgets["status"]
		var order := production.running_order(recipe.workshop_type)
		if order.is_empty():
			status.text = "idle"
			status.remove_theme_color_override("font_color")
		else:
			var progress := clampf(float(order["progress"]) / maxf(float(order["duration"]), 0.001), 0.0, 1.0)
			status.text = "%d%%" % roundi(progress * 100.0)
			status.add_theme_color_override("font_color", UiTheme.COLOR_INFO)
		var buy_button: Button = widgets["buy"]
		var cost := production.input_cost(recipe_id)
		buy_button.text = "Buy %.2f" % (cost / 100.0)
		buy_button.tooltip_text = "Buy the missing inputs for one run from the trader"
		var has_inputs := true
		for good in recipe.inputs:
			if not production.store_has(str(good), float(recipe.inputs[good])):
				has_inputs = false
		buy_button.disabled = treasury < cost or has_inputs
		var start_button: Button = widgets["start"]
		start_button.tooltip_text = "Start one order in the %s (consumes its inputs)" % str(recipe.workshop_type)
		start_button.disabled = not production.can_queue(recipe_id)
		var good := _primary_output(recipe)
		var sell_button: Button = widgets["sell"]
		var stock := float(production.store.get(good, 0.0))
		var remaining := society.market.trader_remaining(good) if society != null else 0.0
		sell_button.text = "Sell %.0f" % stock
		sell_button.tooltip_text = "Sell %s to the trader (%d left of this year's limit)" % [
			str(GOOD_NAMES.get(good, good)).to_lower(), int(remaining)]
		sell_button.disabled = stock <= 0.0001 or remaining <= 0.0001
