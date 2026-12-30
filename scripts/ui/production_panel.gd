class_name ProductionPanel
extends PanelContainer
## Workshop panel (S8/S10): store chips for raw and processed goods and one scrollable row per
## recipe with Buy inputs / Start / Sell buttons; industry materials (iron, leather, cloth)
## also get a Deliver button that hands the stored units to the military equipment store.
## Actions only call ProductionManager commands.

signal close_requested

const STORE_GOODS: Array[String] = [
	"wood", "stone", "food", "clay", "planks", "firewood", "flour", "bread", "bricks",
	"iron_ore", "copper_ore", "coal", "raw_hide", "raw_wool", "flax",
	"iron", "copper", "leather", "cloth", "linen",
	"tool_axe", "tool_pickaxe", "tool_hoe", "tool_hammer",
]
## Monochrome UiIcons names for the store chips (the 65-icon HUD chrome catalog).
const GOOD_ICONS: Dictionary = {
	"wood": "wood", "stone": "stone", "food": "food", "clay": "stone",
	"planks": "wood", "firewood": "flame", "flour": "pack", "bread": "food", "bricks": "stone",
	"iron_ore": "stone", "copper_ore": "stone", "coal": "flame",
	"raw_hide": "leather", "raw_wool": "cloth", "flax": "cloth",
	"iron": "iron", "copper": "iron", "leather": "leather", "cloth": "cloth", "linen": "cloth",
	"tool_axe": "workshop", "tool_pickaxe": "workshop", "tool_hoe": "workshop", "tool_hammer": "workshop",
}
const GOOD_NAMES: Dictionary = {
	"wood": "Wood", "stone": "Stone", "food": "Food", "clay": "Clay",
	"planks": "Planks", "firewood": "Firewood", "flour": "Flour", "bread": "Bread", "bricks": "Bricks",
	"iron_ore": "Iron Ore", "copper_ore": "Copper Ore", "coal": "Coal",
	"raw_hide": "Raw Hide", "raw_wool": "Raw Wool", "flax": "Flax",
	"iron": "Iron", "copper": "Copper", "leather": "Leather", "cloth": "Cloth", "linen": "Linen",
	"tool_axe": "Axe", "tool_pickaxe": "Pickaxe", "tool_hoe": "Hoe", "tool_hammer": "Hammer",
}
## Fallback monochrome icons for recipes whose output has no full-colour item icon.
const RECIPE_ICONS: Dictionary = {
	&"recipe_planks": "wood", &"recipe_firewood": "flame", &"recipe_flour": "pack",
	&"recipe_bread": "food", &"recipe_bricks": "stone",
}
## Height of the scrollable recipe list so the panel fits a 720p viewport.
const RECIPE_SCROLL_HEIGHT := 332.0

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
	offset_right = 706.0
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
		var tip := "%s in the government workshop store" % str(GOOD_NAMES.get(good, good))
		# Owner full-colour item icon for the good (tools use their item icon).
		var tex := ItemIconCatalog.texture_for(StringName(good), "good")
		if tex == null and production.is_tool_good(good):
			tex = ItemIconCatalog.texture_for(StringName(good), "item")
		var chip: PanelContainer = null
		if tex != null:
			chip = UiIcons.chip_texture(tex, "0", tip)
		else:
			var icon_name := str(GOOD_ICONS.get(good, "workshop"))
			chip = UiIcons.chip(icon_name, "0", UiIcons.resource_color(icon_name), tip)
		store_flow.add_child(chip)
		_store_chips[good] = chip
	root.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.name = "RecipeScroll"
	scroll.custom_minimum_size = Vector2(0.0, RECIPE_SCROLL_HEIGHT)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	scroll.add_child(rows)
	for recipe_id in production.recipe_ids():
		rows.add_child(_build_recipe_row(recipe_id))

	var hint := Label.new()
	hint.theme_type_variation = &"MutedLabel"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Buy raw inputs from the trader, run a recipe in its workshop, then sell the goods within the yearly trader limit. Iron, leather and cloth can also be delivered to the armoury."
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
	var output_good := _primary_output(recipe)
	var item_icon: TextureRect = _output_icon(output_good)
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
	name_label.clip_text = true
	name_label.tooltip_text = "%s (%s)" % [recipe.display_name, str(recipe.workshop_type)]
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	text_box.add_child(name_label)
	var io_label := Label.new()
	io_label.name = "RecipeIO"
	io_label.theme_type_variation = &"MutedLabel"
	io_label.text = "%s -> %s (%d s)" % [
		_format_goods(recipe.inputs), _format_goods(recipe.outputs), int(recipe.base_duration)]
	io_label.clip_text = true
	io_label.tooltip_text = "%s -> %s (%d s, %s)" % [
		_format_goods(recipe.inputs), _format_goods(recipe.outputs),
		int(recipe.base_duration), str(recipe.workshop_type)]
	io_label.mouse_filter = Control.MOUSE_FILTER_PASS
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
	var deliver_button := Button.new()
	deliver_button.name = "DeliverButton"
	deliver_button.theme_type_variation = &"SmallButton"
	deliver_button.text = "Deliver"
	deliver_button.visible = production.can_supply_military(output_good)
	deliver_button.pressed.connect(_on_deliver.bind(output_good))
	row.add_child(deliver_button)
	_recipe_rows[recipe_id] = {
		"buy": buy_button, "start": start_button, "sell": sell_button,
		"deliver": deliver_button, "status": status, "output": output_good,
	}
	return card


func _output_icon(good: String) -> TextureRect:
	## Full-colour item icon for a recipe output: goods table first, tool items second.
	var icon := ItemIconCatalog.item_rect(StringName(good), 22.0, "good")
	if icon == null and production.is_tool_good(good):
		icon = ItemIconCatalog.item_rect(StringName(good), 22.0, "item")
	return icon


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


func _on_deliver(good: String) -> void:
	production.supply_military(good, float(production.store.get(good, 0.0)))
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
		elif StringName(order["recipe_id"]) == recipe_id:
			var progress := clampf(float(order["progress"]) / maxf(float(order["duration"]), 0.001), 0.0, 1.0)
			status.text = "%d%%" % roundi(progress * 100.0)
			status.add_theme_color_override("font_color", UiTheme.COLOR_INFO)
		else:
			# Another recipe of the same workshop is running (e.g. copper while the smelter smelts iron).
			status.text = "busy"
			status.add_theme_color_override("font_color", UiTheme.COLOR_MUTED)
		var buy_button: Button = widgets["buy"]
		var cost := production.raw_input_cost(recipe_id)
		buy_button.text = "Buy %.2f" % (cost / 100.0)
		buy_button.tooltip_text = "Buy the missing raw inputs for one run from the trader"
		buy_button.disabled = treasury < cost or not production.needs_raw_inputs(recipe_id)
		var start_button: Button = widgets["start"]
		start_button.tooltip_text = "Start one order in the %s (consumes its inputs)" % str(recipe.workshop_type)
		start_button.disabled = not production.can_queue(recipe_id)
		var good: String = str(widgets["output"])
		var sell_button: Button = widgets["sell"]
		var stock := float(production.store.get(good, 0.0))
		var remaining := society.market.trader_remaining(good) if society != null else 0.0
		sell_button.text = "Sell %.0f" % stock
		var good_name := str(GOOD_NAMES.get(good, good)).to_lower()
		if production.is_tool_good(good):
			sell_button.tooltip_text = "Sell %s to the trader (%d left of this year's limit); tools restock the market shelf" % [
				good_name, int(remaining)]
		else:
			sell_button.tooltip_text = "Sell %s to the trader (%d left of this year's limit)" % [
				good_name, int(remaining)]
		sell_button.disabled = stock <= 0.0001 or remaining <= 0.0001
		var deliver_button: Button = widgets["deliver"]
		var can_deliver := production.can_supply_military(good)
		deliver_button.visible = can_deliver
		if can_deliver:
			deliver_button.text = "Deliver %.0f" % stock
			deliver_button.tooltip_text = "Move the stored %s to the military armoury store (no coins move)" % good_name
			deliver_button.disabled = stock <= 0.0001
