class_name ItemIconCatalog
extends RefCounted
## Maps live Godot item, good, equipment, combat-profile and crop IDs to the owner-authored
## 256×256 full-colour icon set in `res://icons/items/` (manifest: `res://icons/manifest.json`).
##
## These are inventory/item art, NOT UI chrome: they must NEVER be modulated/tinted because
## their gradients carry the art. Monochrome 64×64 HUD/panel chrome stays in `UiIcons`.
##
## Rarity backgrounds (`res://icons/items/backgrounds/level_1_green.svg` … `level_4_red.svg`)
## are purely decorative indicators of how rare/valuable an item is. They have NO gameplay,
## economy, stat or probability effect anywhere in the simulation.

const ITEM_DIR := "res://icons/items/"
const BACKGROUND_DIR := "res://icons/items/backgrounds/"
const MANIFEST_PATH := "res://icons/manifest.json"

## Market and workshop goods (`Market.PRICES`, `EquipmentManager.MATERIAL_PRICES`).
const GOOD_SLUGS: Dictionary = {
	"coin": "coin", "wood": "logs", "stone": "stone", "clay": "clay",
	"planks": "planks", "firewood": "firewood", "flour": "wheat_flour",
	"bread": "wheat_bread", "bricks": "brick", "iron": "iron_ore",
	"leather": "leather", "cloth": "wool_cloth",
}

## Durable items (`resources/items/*.tres`) — all 12 covered by the icon set.
const ITEM_SLUGS: Dictionary = {
	&"tool_axe": "axe", &"tool_pickaxe": "pickaxe", &"tool_hoe": "hoe", &"tool_hammer": "hammer",
	&"clothing_tunic": "tunic", &"clothing_cloak": "cloak", &"clothing_cap": "cap",
	&"clothing_shoes": "work_shoes",
	&"furniture_bed": "bed", &"furniture_blanket": "blanket",
	&"furniture_chest": "chest", &"furniture_pot": "cooking_pot",
}

## Military equipment (`resources/equipment/*.tres`).
const EQUIPMENT_SLUGS: Dictionary = {
	&"weapon_sword": "sword", &"weapon_spear": "spear", &"weapon_bow": "bow",
	&"shield_wooden": "round_shield", &"armor_gambeson": "gambeson",
	&"armor_mail": "chainmail", &"helmet_iron": "nasal_helm",
}

## Combat weapon profiles (`resources/military/combat/weapons/*.tres`).
const WEAPON_SLUGS: Dictionary = {
	&"dagger": "dagger", &"sword": "sword", &"axe": "war_axe", &"mace": "mace",
	&"flail": "flail", &"spear": "spear", &"halberd": "halberd",
	&"greatsword": "greatsword", &"javelin": "javelin", &"bow": "bow",
	&"crossbow": "crossbow",
}

## Combat shield profiles (`resources/military/combat/shields/*.tres`).
const SHIELD_SLUGS: Dictionary = {
	&"buckler": "buckler", &"round": "round_shield", &"heater": "heater_shield",
	&"kite": "kite_shield", &"tower": "tower_shield",
}

## Combat armour profiles (`resources/military/combat/armor/*.tres`).
const ARMOR_SLUGS: Dictionary = {
	&"gambeson": "gambeson", &"leather": "leather_armour", &"brigandine": "brigandine",
	&"chainmail": "chainmail", &"scale": "scale_armour", &"plate": "plate_armour",
	&"helmet": "nasal_helm",
}

## Crops implemented in `assets/models/VEG_Crop_*`.
const CROP_SLUGS: Dictionary = {
	&"wheat": "wheat", &"carrot": "carrot", &"cabbage": "cabbage",
	&"lettuce": "lettuce", &"onion": "onion", &"pumpkin": "pumpkin",
	&"tomato": "tomato",
}

## Decorative background frame levels (rarity / value only; no simulation effect).
const BACKGROUNDS: Dictionary = {
	1: "level_1_green", 2: "level_2_blue", 3: "level_3_purple", 4: "level_4_red",
}
## Suggested decorative rarity per good or item id. Never read by gameplay systems.
const RARITY_LEVEL: Dictionary = {
	"food": 1, "wood": 1, "stone": 1, "clay": 1, "firewood": 1,
	"planks": 2, "flour": 2, "bread": 2, "bricks": 2, "cloth": 2, "leather": 2,
	"iron": 2, "coin": 1,
	&"weapon_club": 1, &"weapon_spear": 2, &"weapon_bow": 2,
	&"weapon_sword": 3, &"armor_gambeson": 2, &"armor_mail": 3,
	&"helmet_iron": 3, &"boots_leather": 2, &"shield_wooden": 2,
	&"greatsword": 4, &"crossbow": 4, &"plate": 4, &"full_plate": 4,
	&"gold_ore": 4, &"copper_ore": 2, &"silver_ore": 3,
}

static var _cache: Dictionary = {}


static func slug_for(item_id: StringName, kind: String = "") -> String:
	## Resolves an id to its `icons/items/<slug>.svg` name. `kind` disambiguates ids used
	## in more than one namespace (e.g. "good:leather" vs "armor:leather"):
	## "", "good", "item", "equipment", "weapon", "shield", "armor", "crop".
	var key := StringName(str(item_id))
	match kind:
		"good":
			return str(GOOD_SLUGS.get(str(key), ""))
		"item":
			return str(ITEM_SLUGS.get(key, ""))
		"equipment":
			return str(EQUIPMENT_SLUGS.get(key, ""))
		"weapon":
			return str(WEAPON_SLUGS.get(key, ""))
		"shield":
			return str(SHIELD_SLUGS.get(key, ""))
		"armor":
			return str(ARMOR_SLUGS.get(key, ""))
		"crop":
			return str(CROP_SLUGS.get(key, ""))
	for table in [GOOD_SLUGS, ITEM_SLUGS, EQUIPMENT_SLUGS, WEAPON_SLUGS,
			SHIELD_SLUGS, ARMOR_SLUGS, CROP_SLUGS]:
		if table.has(key) or table.has(str(key)):
			return str(table.get(key, table.get(str(key), "")))
	return ""


static func texture_for(item_id: StringName, kind: String = "") -> Texture2D:
	## Full-colour item icon; returns null when the item has no icon in `icons/items/`.
	var slug := slug_for(item_id, kind)
	if slug == "":
		return null
	var path := "%s%s.svg" % [ITEM_DIR, slug]
	if not ResourceLoader.exists(path):
		return null
	if not _cache.has(path):
		_cache[path] = load(path) as Texture2D
	return _cache[path]


static func item_rect(item_id: StringName, size: float = 24.0,
		kind: String = "") -> TextureRect:
	## Untinted full-colour TextureRect for item/inventory slots (never modulate).
	var tex := texture_for(item_id, kind)
	if tex == null:
		return null
	var rect := TextureRect.new()
	rect.texture = tex
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.name = "ItemIcon_%s" % str(item_id)
	return rect


static func background_texture(level: int) -> Texture2D:
	## Decorative rarity frame (1 common green … 4 epic red); no gameplay effect.
	var slug := str(BACKGROUNDS.get(clampi(level, 1, 4), "level_1_green"))
	var path := "%s%s.svg" % [BACKGROUND_DIR, slug]
	if not ResourceLoader.exists(path):
		return null
	if not _cache.has(path):
		_cache[path] = load(path) as Texture2D
	return _cache[path]


static func background_for(item_id: StringName, kind: String = "") -> Texture2D:
	return background_texture(int(RARITY_LEVEL.get(StringName(str(item_id)),
		RARITY_LEVEL.get(str(item_id), 1))))


static func mapped_ids() -> Array[String]:
	## All live gameplay ids that already have an item icon.
	var result: Array[String] = []
	for table in [GOOD_SLUGS, ITEM_SLUGS, EQUIPMENT_SLUGS, WEAPON_SLUGS,
			SHIELD_SLUGS, ARMOR_SLUGS, CROP_SLUGS]:
		for key in table:
			result.append(str(key))
	result.sort()
	return result
