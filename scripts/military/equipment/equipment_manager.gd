class_name EquipmentManager
extends RefCounted
## Military Equipment System (docs/rules/Medieval_Dominion_Military_Equipment_Production_System.md).
## Owns equipment definitions, physical instances, loadouts/templates, workshop production,
## durability, repair, battlefield recovery, salvage, ownership/custody and the government
## workshop store. All money moves through the shared Treasury ledger; all runtime state is
## plain data saved as dictionaries.

signal state_changed

const EQUIPMENT_DIR := "res://resources/equipment"
const RECIPE_DIR := "res://resources/equipment/recipes"
const TEMPLATE_DIR := "res://resources/equipment/templates"
const SALVAGE_DIR := "res://resources/equipment/salvage"

## Loadout slots (data-driven: definitions list the slots they fit).
const SLOTS: Array[StringName] = [
	&"MAIN_HAND", &"OFF_HAND", &"HEAD", &"BODY", &"HANDS", &"LEGS", &"FEET", &"UNIFORM", &"ACCESSORY",
]
const OWNER_GOVERNMENT := "government"
const OWNER_HOUSEHOLD := "household"
const OWNER_PERSON := "person"
const GOVERNMENT_ARMORY := "government_armory"
const RECOVERY_REGISTRY_LOCATION := "recovery_registry"

## Government material prices in hundredths of a coin (bought from the external trader).
const MATERIAL_PRICES: Dictionary = {"wood": 200, "stone": 300, "iron": 500, "copper": 500, "leather": 250, "cloth": 300}
## Workshop speed bonus per assigned worker.
const WORKER_SPEED_BONUS := 0.15
## Quality of equipment bought directly from the market.
const PURCHASED_QUALITY := 0.9
## Missing durability points covered by one repair material step.
const REPAIR_STEP_POINTS := 25.0
## A repair can never reduce maximum durability below this share of the base value.
const MIN_MAX_DURABILITY_FACTOR := 0.4

## Recovery registry statuses.
const RECOVERY_RECOVERABLE := &"RECOVERABLE"
const RECOVERY_RECOVERED := &"RECOVERED"
const RECOVERY_NEEDS_REPAIR := &"NEEDS_REPAIR"
const RECOVERY_READY_FOR_STORAGE := &"READY_FOR_STORAGE"
const RECOVERY_SALVAGE_ONLY := &"SALVAGE_ONLY"
const RECOVERY_UNRECOVERABLE := &"UNRECOVERABLE"
const RECOVERY_SALVAGED := &"SALVAGED"

var treasury: Treasury = null
var market: Market = null
## Optional society reference, used only to read worker job skills for production quality.
var society = null
var rng := RandomNumberGenerator.new()

# Static data loaded from resources.
var definitions: Dictionary = {}        # StringName -> EquipmentDefinition
var recipes: Dictionary = {}            # StringName -> ProductionRecipe
var salvage_recipes: Dictionary = {}    # StringName -> SalvageRecipe
var loaded_templates: Dictionary = {}   # StringName -> EquipmentTemplate (from resources)

# Runtime state.
var templates: Dictionary = {}          # StringName -> EquipmentTemplate (loaded + custom)
var custom_templates: Dictionary = {}   # StringName -> EquipmentTemplate created at runtime
var instances: Dictionary = {}          # int instance_id -> EquipmentInstance
var loadouts: Dictionary = {}           # int loadout_id -> EquipmentLoadout
var loadout_by_person: Dictionary = {}  # int person_id -> loadout_id
var jobs: Dictionary = {}               # int job_id -> ProductionJob
var repairs: Dictionary = {}            # int repair_id -> RepairOrder
var recovery: Dictionary = {}           # int instance_id -> Dictionary recovery record
var salvage_history: Array[Dictionary] = []
var store: Dictionary = {}              # material good -> units held by government workshops
var workshops: Dictionary = {}          # StringName workshop_id -> {"type": StringName, "quality": float}
var next_instance_id: int = 1
var next_loadout_id: int = 1
var next_job_id: int = 1
var next_repair_id: int = 1
var next_batch_id: int = 1
var next_salvage_id: int = 1


# ------------------------------------------------------------------ setup and data loading

func setup(treasury_ref: Treasury, market_ref: Market, seed_value: int = 1) -> void:
	treasury = treasury_ref
	market = market_ref
	rng.seed = seed_value
	_load_resources()
	_reset_runtime()


func bind_economy(treasury_ref: Treasury, market_ref: Market) -> void:
	## Rebinds the shared economy objects (after society save/load replaces them).
	treasury = treasury_ref
	market = market_ref


func _load_resources() -> void:
	definitions.clear()
	recipes.clear()
	salvage_recipes.clear()
	loaded_templates.clear()
	for path in _tres_paths(EQUIPMENT_DIR):
		var res := load(path)
		if res is EquipmentDefinition:
			definitions[res.definition_id] = res
	for path in _tres_paths(RECIPE_DIR):
		var res := load(path)
		if res is ProductionRecipe:
			recipes[res.recipe_id] = res
	for path in _tres_paths(TEMPLATE_DIR):
		var res := load(path)
		if res is EquipmentTemplate:
			loaded_templates[res.template_id] = res
	for path in _tres_paths(SALVAGE_DIR):
		var res := load(path)
		if res is SalvageRecipe:
			salvage_recipes[res.recipe_id] = res


func _tres_paths(dir_path: String) -> Array[String]:
	var paths: Array[String] = []
	var files := DirAccess.get_files_at(dir_path)
	if files == null:
		return paths
	var sorted_files: Array[String] = []
	for file_name in files:
		if file_name.ends_with(".tres"):
			sorted_files.append(file_name)
	sorted_files.sort()
	for file_name in sorted_files:
		paths.append("%s/%s" % [dir_path, file_name])
	return paths


func _reset_runtime() -> void:
	templates = loaded_templates.duplicate()
	custom_templates.clear()
	instances.clear()
	loadouts.clear()
	loadout_by_person.clear()
	jobs.clear()
	repairs.clear()
	recovery.clear()
	salvage_history.clear()
	store = {"wood": 0.0, "stone": 0.0, "iron": 0.0, "copper": 0.0, "leather": 0.0, "cloth": 0.0}
	workshops.clear()
	_register_default_workshops()
	next_instance_id = 1
	next_loadout_id = 1
	next_job_id = 1
	next_repair_id = 1
	next_batch_id = 1
	next_salvage_id = 1


func _register_default_workshops() -> void:
	register_workshop(&"metalworking", &"metalworking", 0.8)
	register_workshop(&"woodworking", &"woodworking", 0.7)
	register_workshop(&"leatherworking", &"leatherworking", 0.7)
	register_workshop(&"textile", &"textile", 0.7)
	register_workshop(&"general_repair", &"general_repair", 0.8)


func register_workshop(workshop_id: StringName, workshop_type: StringName, quality: float = 0.7) -> void:
	workshops[workshop_id] = {"type": workshop_type, "quality": clampf(quality, 0.0, 1.0)}


func register_recipe(recipe: ProductionRecipe) -> void:
	if recipe != null and recipe.recipe_id != &"":
		recipes[recipe.recipe_id] = recipe


func register_salvage_recipe(recipe: SalvageRecipe) -> void:
	if recipe != null and recipe.recipe_id != &"":
		salvage_recipes[recipe.recipe_id] = recipe


func _season_label() -> String:
	if treasury == null:
		return ""
	return treasury.season_label


func _storage_location(owner_type: String, owner_id: int) -> String:
	match owner_type:
		OWNER_GOVERNMENT:
			return GOVERNMENT_ARMORY
		OWNER_HOUSEHOLD:
			return "household_%d" % owner_id
		OWNER_PERSON:
			return "person_%d" % owner_id
	return ""


func _is_valid_owner(owner_type: String, owner_id: int) -> bool:
	match owner_type:
		OWNER_GOVERNMENT:
			return owner_id == 0
		OWNER_HOUSEHOLD, OWNER_PERSON:
			return owner_id > 0
	return false


# ------------------------------------------------------------------ instances and ownership

func add_instance(definition_id: StringName, owner_type: String = "government", owner_id: int = 0,
		quality: float = 0.9, condition_ratio: float = 1.0, acquired_at: String = "") -> int:
	## Creates one physical equipment instance with a new unique id.
	var definition: EquipmentDefinition = definitions.get(definition_id)
	if definition == null or not _is_valid_owner(owner_type, owner_id):
		return -1
	var inst := EquipmentInstance.new()
	inst.instance_id = next_instance_id
	next_instance_id += 1
	inst.definition_id = definition_id
	inst.quality = clampf(quality, 0.0, 1.0)
	inst.maximum_durability = roundf(definition.base_durability * (0.8 + 0.2 * inst.quality) * 10.0) / 10.0
	inst.current_durability = clampf(inst.maximum_durability * clampf(condition_ratio, 0.0, 1.0),
		0.0, inst.maximum_durability)
	inst.owner_type = owner_type
	inst.owner_id = owner_id
	inst.custodian_person_id = -1
	inst.inventory_id = _storage_location(owner_type, owner_id)
	inst.item_status = EquipmentInstance.IN_STORAGE
	inst.acquired_at = acquired_at if acquired_at != "" else _season_label()
	instances[inst.instance_id] = inst
	state_changed.emit()
	return inst.instance_id


func get_instance(instance_id: int) -> EquipmentInstance:
	return instances.get(instance_id)


func active_instance_count() -> int:
	var count := 0
	for inst in instances.values():
		if inst.is_active():
			count += 1
	return count


func instances_in_storage(owner_type: String, owner_id: int) -> Array[int]:
	var result: Array[int] = []
	for inst in instances.values():
		if inst.item_status == EquipmentInstance.IN_STORAGE and inst.owner_type == owner_type \
				and inst.owner_id == owner_id:
			result.append(inst.instance_id)
	result.sort()
	return result


func find_available_instance(definition_id: StringName, owner_type: String = "government",
		owner_id: int = 0) -> int:
	## Best stored instance of a definition (highest condition, then quality, then lowest id).
	var best: EquipmentInstance = null
	var location := _storage_location(owner_type, owner_id)
	for inst in instances.values():
		if inst.definition_id != definition_id or inst.owner_type != owner_type \
				or inst.owner_id != owner_id:
			continue
		if inst.item_status != EquipmentInstance.IN_STORAGE or inst.inventory_id != location:
			continue
		if inst.custodian_person_id >= 0:
			continue
		if best == null:
			best = inst
			continue
		if inst.condition_ratio() > best.condition_ratio() + 0.0001:
			best = inst
		elif absf(inst.condition_ratio() - best.condition_ratio()) <= 0.0001 \
				and inst.quality > best.quality + 0.0001:
			best = inst
	if best == null:
		return -1
	return best.instance_id


func authorize_service_use(instance_id: int, authorized: bool = true) -> bool:
	## Owner authorization for militia service use of privately owned equipment.
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst == null or inst.owner_type == OWNER_GOVERNMENT:
		return false
	inst.service_use_authorized = authorized
	state_changed.emit()
	return true


func damage_item(instance_id: int, amount: float) -> bool:
	## Abstract combat/encounter damage: reduces durability in place, never duplicates the item.
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst == null or not inst.is_active() or amount <= 0.0:
		return false
	inst.current_durability = clampf(inst.current_durability - amount, 0.0, inst.maximum_durability)
	state_changed.emit()
	return true


func apply_season_wear() -> int:
	## Scheduled wear: assigned items in active service lose wear_per_season durability points.
	var worn := 0
	for inst in instances.values():
		if inst.item_status != EquipmentInstance.ASSIGNED:
			continue
		var definition: EquipmentDefinition = definitions.get(inst.definition_id)
		if definition == null or inst.current_durability <= 0.0:
			continue
		inst.current_durability = maxf(0.0, inst.current_durability - definition.wear_per_season)
		worn += 1
	return worn


# ------------------------------------------------------------------ loadouts

func ensure_loadout(person_id: int) -> EquipmentLoadout:
	if loadout_by_person.has(person_id):
		return loadouts[loadout_by_person[person_id]]
	var loadout := EquipmentLoadout.new()
	loadout.loadout_id = next_loadout_id
	next_loadout_id += 1
	loadout.person_id = person_id
	loadout.last_modified = _season_label()
	loadouts[loadout.loadout_id] = loadout
	loadout_by_person[person_id] = loadout.loadout_id
	return loadout


func get_loadout(person_id: int) -> EquipmentLoadout:
	if not loadout_by_person.has(person_id):
		return null
	return loadouts.get(loadout_by_person[person_id])


func _return_to_owner_storage(inst: EquipmentInstance) -> void:
	inst.custodian_person_id = -1
	inst.equipped_slot = &""
	inst.item_status = EquipmentInstance.IN_STORAGE
	var location := _storage_location(inst.owner_type, inst.owner_id)
	if location == "":
		inst.owner_type = OWNER_GOVERNMENT
		inst.owner_id = 0
		location = GOVERNMENT_ARMORY
	inst.inventory_id = location


func assign_item(person_id: int, instance_id: int, slot: StringName = &"",
		allow_private: bool = false) -> bool:
	## Assigns one stored instance to a person's loadout slot.
	## Never overwrites an occupied slot and never duplicates an instance.
	if person_id <= 0:
		return false
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst == null:
		return false
	var definition: EquipmentDefinition = definitions.get(inst.definition_id)
	if definition == null:
		return false
	var target_slot := slot
	if target_slot == &"":
		if definition.compatible_slots.is_empty():
			return false
		target_slot = definition.compatible_slots[0]
	if not definition.compatible_slots.has(target_slot):
		return false
	if inst.item_status != EquipmentInstance.IN_STORAGE or inst.custodian_person_id >= 0:
		return false
	if inst.owner_type != OWNER_GOVERNMENT:
		if not allow_private or not inst.service_use_authorized:
			return false
		if inst.owner_type == OWNER_PERSON and inst.owner_id != person_id:
			return false
	var loadout := ensure_loadout(person_id)
	if loadout.assigned_instances.has(target_slot):
		return false
	inst.custodian_person_id = person_id
	inst.equipped_slot = target_slot
	inst.item_status = EquipmentInstance.ASSIGNED
	inst.inventory_id = "loadout_%d" % person_id
	loadout.assigned_instances[target_slot] = instance_id
	loadout.last_modified = _season_label()
	_refresh_loadout(loadout)
	state_changed.emit()
	return true


func unassign_item(person_id: int, slot: StringName) -> bool:
	## Removes an item from a loadout slot and returns it to its owner's storage.
	var loadout := get_loadout(person_id)
	if loadout == null or not loadout.assigned_instances.has(slot):
		return false
	var instance_id := int(loadout.assigned_instances[slot])
	loadout.assigned_instances.erase(slot)
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst != null and inst.item_status == EquipmentInstance.ASSIGNED \
			and inst.custodian_person_id == person_id:
		_return_to_owner_storage(inst)
	loadout.last_modified = _season_label()
	_refresh_loadout(loadout)
	state_changed.emit()
	return true


func unassign_all(person_id: int) -> int:
	## Returns every item of a loadout to its owner's storage (service end, death, departure).
	var loadout := get_loadout(person_id)
	if loadout == null:
		return 0
	var count := 0
	for slot in loadout.assigned_instances.keys():
		if unassign_item(person_id, slot):
			count += 1
	return count


func _refresh_loadout(loadout: EquipmentLoadout) -> void:
	var invalid := false
	for slot in loadout.assigned_instances.keys():
		var instance_id := int(loadout.assigned_instances[slot])
		var inst: EquipmentInstance = instances.get(instance_id)
		if inst == null or inst.item_status != EquipmentInstance.ASSIGNED \
				or inst.custodian_person_id != loadout.person_id \
				or inst.equipped_slot != StringName(slot):
			loadout.assigned_instances.erase(slot)
			invalid = true
	var missing: Array[StringName] = []
	var template: EquipmentTemplate = templates.get(loadout.source_template_id)
	if template != null:
		for slot in template.slots:
			var slot_name := StringName(slot)
			if not loadout.assigned_instances.has(slot_name):
				missing.append(slot_name)
	loadout.missing_slots = missing
	if invalid:
		loadout.validation_state = &"INVALID"
	elif not missing.is_empty():
		loadout.validation_state = &"INCOMPLETE"
	else:
		loadout.validation_state = &"VALID"


func loadout_summary(person_id: int) -> Dictionary:
	## Effective equipment attributes for a person's current loadout.
	var loadout := get_loadout(person_id)
	if loadout == null:
		return EquipmentRules.empty_summary()
	return EquipmentRules.summarize_loadout(loadout, instances, definitions)


# ------------------------------------------------------------------ templates

func create_template(template_id: StringName, display_name: String, slots: Dictionary) -> EquipmentTemplate:
	## Creates a runtime template (saved with the equipment state). It never creates equipment.
	if template_id == &"" or templates.has(template_id):
		return null
	var template := EquipmentTemplate.new()
	template.template_id = template_id
	template.display_name = display_name
	template.slots = slots.duplicate()
	templates[template_id] = template
	custom_templates[template_id] = template
	state_changed.emit()
	return template


func update_template_slot(template_id: StringName, slot: StringName, definition_id: StringName) -> bool:
	## Edits a template revision. Existing individual loadouts are never touched.
	var template: EquipmentTemplate = templates.get(template_id)
	if template == null:
		return false
	template.slots[slot] = definition_id
	template.revision += 1
	state_changed.emit()
	return true


func apply_template(person_id: int, template_id: StringName, confirm: bool = false) -> Dictionary:
	## Previews (confirm = false) or applies (confirm = true) a template to one person.
	## Preview never changes state. Confirmed application replaces slots explicitly,
	## assigns only available government instances and leaves unmatched slots missing.
	var result := {
		"ok": true, "applied": false, "requires_confirmation": false, "template_id": template_id,
		"changes": [], "missing": [], "reason": "",
	}
	var template: EquipmentTemplate = templates.get(template_id)
	if template == null:
		result["ok"] = false
		result["reason"] = "unknown_template"
		return result
	var loadout := get_loadout(person_id)
	var assigned: Dictionary = loadout.assigned_instances if loadout != null else {}
	var ordered_slots: Array[StringName] = []
	for slot in SLOTS:
		if template.slots.has(slot):
			ordered_slots.append(slot)
	for slot in template.slots:
		var slot_name := StringName(slot)
		if not ordered_slots.has(slot_name):
			ordered_slots.append(slot_name)
	for slot in ordered_slots:
		var definition_id := StringName(template.slots[slot])
		var definition: EquipmentDefinition = definitions.get(definition_id)
		if definition == null or not definition.compatible_slots.has(slot):
			result["changes"].append({"slot": slot, "action": "invalid", "from_definition": &"",
				"to_definition": definition_id, "instance_id": -1})
			continue
		var current_id := int(assigned.get(slot, -1))
		if current_id >= 0 and instances.has(current_id) \
				and instances[current_id].definition_id == definition_id:
			continue    # slot already holds the requested definition
		var available_id := find_available_instance(definition_id, OWNER_GOVERNMENT, 0)
		var action := "missing"
		if available_id >= 0:
			action = "replace" if current_id >= 0 else "assign"
		if current_id >= 0:
			result["requires_confirmation"] = true
		var from_definition: StringName = &""
		if current_id >= 0 and instances.has(current_id):
			from_definition = instances[current_id].definition_id
		result["changes"].append({"slot": slot, "action": action, "from_definition": from_definition,
			"to_definition": definition_id, "instance_id": available_id})
	if not confirm:
		return result
	loadout = ensure_loadout(person_id)
	var applied_changes: Array = []
	var missing: Array[StringName] = []
	for change in result["changes"]:
		var slot := StringName(change["slot"])
		if str(change["action"]) == "invalid":
			missing.append(slot)
			continue
		if loadout.assigned_instances.has(slot):
			unassign_item(person_id, slot)
		var definition_id := StringName(change["to_definition"])
		var available_id := find_available_instance(definition_id, OWNER_GOVERNMENT, 0)
		if available_id >= 0 and assign_item(person_id, available_id, slot, false):
			change["instance_id"] = available_id
			applied_changes.append(change)
		else:
			change["action"] = "missing"
			change["instance_id"] = -1
			missing.append(slot)
	loadout = get_loadout(person_id)
	loadout.source_template_id = template_id
	loadout.applied_template_revision = template.revision
	loadout.last_modified = _season_label()
	_refresh_loadout(loadout)
	result["changes"] = applied_changes
	result["missing"] = loadout.missing_slots.duplicate()
	result["applied"] = true
	state_changed.emit()
	return result


# ------------------------------------------------------------------ government workshop store

func store_has(good: String, amount: float) -> bool:
	return float(store.get(good, 0.0)) + 0.0001 >= amount


func store_add(good: String, amount: float) -> void:
	if amount <= 0.0:
		return
	store[good] = float(store.get(good, 0.0)) + amount
	_refresh_waiting_jobs()


func store_take(good: String, amount: float) -> bool:
	if amount < 0.0 or not store_has(good, amount):
		return false
	store[good] = maxf(0.0, float(store.get(good, 0.0)) - amount)
	return true


func _store_has_all(inputs: Dictionary) -> bool:
	for good in inputs:
		if not store_has(str(good), float(inputs[good])):
			return false
	return true


func _store_take_all(inputs: Dictionary) -> void:
	for good in inputs:
		store[str(good)] = maxf(0.0, float(store.get(str(good), 0.0)) - float(inputs[good]))


func buy_material(good: String, amount: int) -> bool:
	## Government buys workshop materials from the external trader (recorded ledger transfer).
	if amount <= 0 or not MATERIAL_PRICES.has(good) or treasury == null:
		return false
	var cost := amount * int(MATERIAL_PRICES[good])
	if not treasury.transfer("treasury", "trader", cost, "material_purchase"):
		return false
	store_add(good, float(amount))
	state_changed.emit()
	return true


# ------------------------------------------------------------------ workshop production

func queue_job(recipe_id: StringName, workshop_id: StringName, wait_for_resources: bool = false) -> int:
	## Queues a production job. Inputs are consumed only when the job actually starts.
	## Returns the job id, or -1 when invalid or resources are missing and waiting is off.
	var recipe: ProductionRecipe = recipes.get(recipe_id)
	if recipe == null or not workshops.has(workshop_id):
		return -1
	if not definitions.has(recipe.output_definition_id):
		return -1
	if StringName(workshops[workshop_id]["type"]) != recipe.required_workshop_type:
		return -1
	var job := ProductionJob.new()
	job.job_id = next_job_id
	next_job_id += 1
	job.recipe_id = recipe_id
	job.workshop_id = workshop_id
	job.created_at = _season_label()
	job.status = ProductionJob.QUEUED
	jobs[job.job_id] = job
	if not _try_start_job(job):
		if wait_for_resources and (job.status == ProductionJob.WAITING_FOR_MATERIALS
				or job.status == ProductionJob.WAITING_FOR_WORKERS):
			state_changed.emit()
			return job.job_id
		jobs.erase(job.job_id)
		return -1
	state_changed.emit()
	return job.job_id


func _try_start_job(job: ProductionJob) -> bool:
	if not job.is_active():
		return false
	var recipe: ProductionRecipe = recipes.get(job.recipe_id)
	if recipe == null:
		job.status = ProductionJob.FAILED
		return false
	if recipe.required_worker_role != &"" and job.assigned_workers.is_empty():
		job.status = ProductionJob.WAITING_FOR_WORKERS
		return false
	if not _store_has_all(recipe.inputs):
		job.status = ProductionJob.WAITING_FOR_MATERIALS
		return false
	_store_take_all(recipe.inputs)
	job.input_reservations = recipe.inputs.duplicate()
	job.status = ProductionJob.IN_PROGRESS
	return true


func assign_worker(job_id: int, person_id: int) -> bool:
	## Assigns a civilian worker to a queued or running job (one active job per person).
	if person_id <= 0:
		return false
	var job: ProductionJob = jobs.get(job_id)
	if job == null or not job.is_active() or job.assigned_workers.has(person_id):
		return false
	if _person_in_active_job(person_id, job_id):
		return false
	job.assigned_workers.append(person_id)
	if job.status == ProductionJob.WAITING_FOR_WORKERS or job.status == ProductionJob.WAITING_FOR_MATERIALS:
		_try_start_job(job)
	state_changed.emit()
	return true


func unassign_worker(job_id: int, person_id: int) -> bool:
	var job: ProductionJob = jobs.get(job_id)
	if job == null or not job.assigned_workers.has(person_id):
		return false
	job.assigned_workers.erase(person_id)
	var recipe: ProductionRecipe = recipes.get(job.recipe_id)
	if job.status == ProductionJob.IN_PROGRESS and recipe != null \
			and recipe.required_worker_role != &"" and job.assigned_workers.is_empty():
		job.status = ProductionJob.WAITING_FOR_WORKERS
	state_changed.emit()
	return true


func _person_in_active_job(person_id: int, except_job_id: int = -1) -> bool:
	for job in jobs.values():
		if job.job_id == except_job_id or not job.is_active():
			continue
		if job.assigned_workers.has(person_id):
			return true
	return false


func job_speed(job: ProductionJob) -> float:
	return 1.0 + WORKER_SPEED_BONUS * float(job.assigned_workers.size())


func _worker_skill_factor(person_id: int) -> float:
	if society == null:
		return 0.0
	var person = society.persons.get(person_id)
	if person == null or not person.alive or person.departed:
		return 0.0
	var best := 0.0
	for key in person.skills:
		best = maxf(best, float(person.skills[key]))
	return clampf(best / 100.0, 0.0, 1.0)


func _production_quality(job: ProductionJob, recipe: ProductionRecipe) -> float:
	var worker_factor := 0.0
	if not job.assigned_workers.is_empty():
		var total := 0.0
		for person_id in job.assigned_workers:
			total += _worker_skill_factor(person_id)
		worker_factor = total / float(job.assigned_workers.size())
	var workshop_quality := float(workshops.get(job.workshop_id, {}).get("quality", 0.5))
	return clampf(recipe.quality_base + recipe.worker_quality_bonus * worker_factor
		+ recipe.workshop_quality_bonus * workshop_quality, 0.4, 1.0)


func advance(delta_seconds: float) -> void:
	## Advances production and repair jobs by simulation seconds. Paused time passes 0.
	if delta_seconds <= 0.0:
		return
	var changed := false
	for job in jobs.values():
		if job.status != ProductionJob.IN_PROGRESS:
			continue
		var recipe: ProductionRecipe = recipes.get(job.recipe_id)
		if recipe == null:
			job.status = ProductionJob.FAILED
			changed = true
			continue
		job.progress += delta_seconds * job_speed(job)
		if job.progress >= recipe.base_duration:
			job.progress = recipe.base_duration
			_complete_job(job)
			changed = true
	for order in repairs.values():
		if order.status != RepairOrder.IN_PROGRESS:
			continue
		order.progress += delta_seconds
		if order.progress >= order.repair_duration:
			order.progress = order.repair_duration
			_complete_repair(order)
			changed = true
	if changed:
		state_changed.emit()


func _complete_job(job: ProductionJob) -> int:
	## Creates the output instance exactly once per completed job.
	if job.output_created:
		return job.output_instance_id
	var recipe: ProductionRecipe = recipes.get(job.recipe_id)
	if recipe == null:
		job.status = ProductionJob.FAILED
		return -1
	job.status = ProductionJob.COMPLETED
	job.completed_at = _season_label()
	job.output_batch_id = "batch_%d" % next_batch_id
	next_batch_id += 1
	var quality := _production_quality(job, recipe)
	var instance_id := add_instance(recipe.output_definition_id, OWNER_GOVERNMENT, 0, quality, 1.0,
		job.completed_at)
	if instance_id < 0:
		job.status = ProductionJob.FAILED
		return -1
	job.output_created = true
	job.output_instance_id = instance_id
	var output: EquipmentInstance = instances[instance_id]
	output.production_batch_id = job.output_batch_id
	return instance_id


func cancel_job(job_id: int) -> bool:
	## Cancels an unfinished job. Inputs already consumed are not refunded.
	var job: ProductionJob = jobs.get(job_id)
	if job == null or not job.is_active():
		return false
	job.status = ProductionJob.CANCELLED
	job.completed_at = _season_label()
	state_changed.emit()
	return true


func _refresh_waiting_jobs() -> void:
	for job in jobs.values():
		if job.status == ProductionJob.WAITING_FOR_MATERIALS:
			_try_start_job(job)
	for order in repairs.values():
		if order.status == RepairOrder.WAITING_FOR_MATERIALS:
			_try_start_repair(order)


# ------------------------------------------------------------------ repair and maintenance

func repair_requirements(instance_id: int) -> Dictionary:
	## Material, fee and duration requirements for repairing one item.
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst == null:
		return {"repairable": false, "reason": "unknown_instance", "materials": {}, "cost": 0, "duration": 0.0}
	var definition: EquipmentDefinition = definitions.get(inst.definition_id)
	if definition == null:
		return {"repairable": false, "reason": "unknown_definition", "materials": {}, "cost": 0, "duration": 0.0}
	if not definition.repairable:
		return {"repairable": false, "reason": "not_repairable", "materials": {}, "cost": 0, "duration": 0.0}
	if not inst.is_active() or inst.item_status == EquipmentInstance.SALVAGED:
		return {"repairable": false, "reason": "retired", "materials": {}, "cost": 0, "duration": 0.0}
	var missing := inst.maximum_durability - inst.current_durability
	if missing <= 0.001:
		return {"repairable": false, "reason": "full_durability", "materials": {}, "cost": 0, "duration": 0.0}
	var materials: Dictionary = {}
	if definition.repair_material != &"":
		var steps := maxi(1, ceili(missing / REPAIR_STEP_POINTS))
		materials[String(definition.repair_material)] = float(steps * definition.repair_material_per_step)
	var cost := ceili(missing * float(definition.repair_cost_per_point))
	var duration := maxf(10.0, missing * definition.repair_seconds_per_point)
	return {"repairable": true, "reason": "", "materials": materials, "cost": cost,
		"duration": duration, "missing": missing}


func request_repair(instance_id: int, workshop_id: StringName, wait_for_materials: bool = false) -> Dictionary:
	## Creates a repair order. The item must be in storage (never simultaneously assigned),
	## repair consumes real materials, and citizen-owned items pay a fee to the treasury.
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst == null:
		return {"ok": false, "reason": "unknown_instance", "repair_id": -1}
	if not workshops.has(workshop_id):
		return {"ok": false, "reason": "unknown_workshop", "repair_id": -1}
	if inst.item_status != EquipmentInstance.IN_STORAGE:
		return {"ok": false, "reason": "not_in_storage", "repair_id": -1}
	for order in repairs.values():
		if order.equipment_instance_id == instance_id and order.is_active():
			return {"ok": false, "reason": "repair_in_progress", "repair_id": -1}
	var requirements := repair_requirements(instance_id)
	if not bool(requirements["repairable"]):
		return {"ok": false, "reason": str(requirements["reason"]), "repair_id": -1}
	var materials: Dictionary = requirements["materials"]
	var cost := int(requirements["cost"])
	if not wait_for_materials and not _store_has_all(materials):
		return {"ok": false, "reason": "missing_materials", "repair_id": -1}
	if cost > 0 and treasury != null:
		if inst.owner_type == OWNER_HOUSEHOLD:
			var account := "house_%d" % inst.owner_id
			if treasury.balance(account) < cost:
				return {"ok": false, "reason": "insufficient_funds", "repair_id": -1}
			if not treasury.transfer(account, "treasury", cost, "equipment_repair"):
				return {"ok": false, "reason": "payment_failed", "repair_id": -1}
		elif inst.owner_type == OWNER_PERSON:
			return {"ok": false, "reason": "no_account", "repair_id": -1}
		# Government-owned items are repaired in the state's own workshop: materials are the real cost.
	var order := RepairOrder.new()
	order.repair_id = next_repair_id
	next_repair_id += 1
	order.equipment_instance_id = instance_id
	order.owner_type = inst.owner_type
	order.owner_id = inst.owner_id
	order.repair_location_id = workshop_id
	order.required_materials = materials.duplicate()
	order.repair_cost = cost
	order.repair_duration = float(requirements["duration"])
	order.durability_before = inst.current_durability
	order.durability_after = inst.current_durability
	order.status = RepairOrder.REQUESTED
	order.created_at = _season_label()
	inst.item_status = EquipmentInstance.IN_REPAIR
	inst.inventory_id = "workshop_%s" % workshop_id
	inst.custodian_person_id = -1
	inst.equipped_slot = &""
	repairs[order.repair_id] = order
	if not _try_start_repair(order):
		if wait_for_materials:
			state_changed.emit()
			return {"ok": true, "reason": "", "repair_id": order.repair_id, "status": order.status}
		# Roll back the fee and the item location.
		if cost > 0 and inst.owner_type == OWNER_HOUSEHOLD and treasury != null:
			treasury.transfer("treasury", "house_%d" % inst.owner_id, cost, "repair_refund")
		repairs.erase(order.repair_id)
		_return_to_owner_storage(inst)
		return {"ok": false, "reason": "missing_materials", "repair_id": -1}
	state_changed.emit()
	return {"ok": true, "reason": "", "repair_id": order.repair_id, "status": order.status}


func _try_start_repair(order: RepairOrder) -> bool:
	if order.status == RepairOrder.IN_PROGRESS or order.status == RepairOrder.COMPLETED \
			or order.status == RepairOrder.CANCELLED or order.status == RepairOrder.UNREPAIRABLE:
		return false
	var inst: EquipmentInstance = instances.get(order.equipment_instance_id)
	if inst == null or inst.item_status != EquipmentInstance.IN_REPAIR:
		order.status = RepairOrder.UNREPAIRABLE
		return false
	if not _store_has_all(order.required_materials):
		order.status = RepairOrder.WAITING_FOR_MATERIALS
		return false
	_store_take_all(order.required_materials)
	order.status = RepairOrder.IN_PROGRESS
	return true


func cancel_repair(repair_id: int) -> bool:
	## Cancels a repair that has not started consuming materials and refunds its fee.
	var order: RepairOrder = repairs.get(repair_id)
	if order == null or not order.is_active() or order.status == RepairOrder.IN_PROGRESS:
		return false
	order.status = RepairOrder.CANCELLED
	order.completed_at = _season_label()
	if order.repair_cost > 0 and order.owner_type == OWNER_HOUSEHOLD and treasury != null:
		var refund := mini(order.repair_cost, treasury.balance("treasury"))
		if refund > 0:
			treasury.transfer("treasury", "house_%d" % order.owner_id, refund, "repair_refund")
	var inst: EquipmentInstance = instances.get(order.equipment_instance_id)
	if inst != null and inst.item_status == EquipmentInstance.IN_REPAIR:
		_return_to_owner_storage(inst)
	state_changed.emit()
	return true


func _complete_repair(order: RepairOrder) -> void:
	## Applies one completed repair exactly once: max durability may drop, condition rises.
	if order.applied:
		return
	order.applied = true
	order.status = RepairOrder.COMPLETED
	order.completed_at = _season_label()
	var inst: EquipmentInstance = instances.get(order.equipment_instance_id)
	if inst == null:
		return
	var definition: EquipmentDefinition = definitions.get(inst.definition_id)
	var before := inst.current_durability
	if definition != null:
		var floor_max := definition.base_durability * MIN_MAX_DURABILITY_FACTOR
		inst.maximum_durability = maxf(floor_max, inst.maximum_durability - definition.repair_max_durability_loss)
		inst.current_durability = minf(inst.current_durability, inst.maximum_durability)
		var restored := inst.current_durability + (inst.maximum_durability - inst.current_durability) \
			* clampf(definition.repair_restore_fraction, 0.0, 1.0)
		inst.current_durability = clampf(restored, 0.0, inst.maximum_durability)
	order.durability_before = before
	order.durability_after = inst.current_durability
	inst.repair_history.append({
		"repair_id": order.repair_id,
		"season": order.completed_at,
		"before": before,
		"after": inst.current_durability,
		"max_after": inst.maximum_durability,
		"cost": order.repair_cost,
	})
	_return_to_owner_storage(inst)


# ------------------------------------------------------------------ battlefield recovery

func mark_battlefield_item(instance_id: int, encounter_id: String, recoverable: bool = true) -> bool:
	## Detaches an item from its current location onto a battlefield (lost during an encounter).
	## The instance keeps its unique id; it is never copied.
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst == null or not inst.is_active() or inst.item_status == EquipmentInstance.IN_REPAIR:
		return false
	if inst.item_status == EquipmentInstance.RECOVERABLE or inst.item_status == EquipmentInstance.RECOVERED:
		return false
	if inst.item_status == EquipmentInstance.ASSIGNED:
		var loadout := get_loadout(inst.custodian_person_id)
		if loadout != null and int(loadout.assigned_instances.get(inst.equipped_slot, -1)) == instance_id:
			loadout.assigned_instances.erase(inst.equipped_slot)
			_refresh_loadout(loadout)
	inst.custodian_person_id = -1
	inst.equipped_slot = &""
	var record := {
		"instance_id": instance_id,
		"encounter_id": encounter_id,
		"status": RECOVERY_RECOVERABLE if recoverable else RECOVERY_UNRECOVERABLE,
		"stored": false,
		"inspected": false,
		"ownership_policy": "",
		"original_owner_type": inst.owner_type,
		"original_owner_id": inst.owner_id,
		"recovered_at": "",
	}
	if recoverable:
		inst.item_status = EquipmentInstance.RECOVERABLE
		inst.inventory_id = "battlefield_%s" % encounter_id
	else:
		inst.item_status = EquipmentInstance.LOST
		inst.inventory_id = "lost_%s" % encounter_id
	recovery[instance_id] = record
	state_changed.emit()
	return true


func recover_item(instance_id: int, ownership_policy: String = "retain") -> bool:
	## Moves a recoverable battlefield item into the recovered equipment registry.
	## Preserves the instance id and never leaves it in its former location.
	var record: Dictionary = recovery.get(instance_id, {})
	if record.is_empty() or record.get("status", &"") != RECOVERY_RECOVERABLE:
		return false
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst == null or inst.item_status != EquipmentInstance.RECOVERABLE:
		return false
	if ownership_policy == "government":
		inst.owner_type = OWNER_GOVERNMENT
		inst.owner_id = 0
	inst.item_status = EquipmentInstance.RECOVERED
	inst.inventory_id = RECOVERY_REGISTRY_LOCATION
	inst.custodian_person_id = -1
	inst.equipped_slot = &""
	record["status"] = RECOVERY_RECOVERED
	record["ownership_policy"] = ownership_policy
	record["recovered_at"] = _season_label()
	state_changed.emit()
	return true


func inspect_recovered(instance_id: int) -> StringName:
	## Inspection outcome: ready for storage, needs repair, or salvage only.
	var record: Dictionary = recovery.get(instance_id, {})
	if record.is_empty():
		return &""
	if record.get("status", &"") != RECOVERY_RECOVERED:
		return record.get("status", &"")
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst == null:
		return &""
	var definition: EquipmentDefinition = definitions.get(inst.definition_id)
	var outcome: StringName
	if inst.condition_ratio() >= 0.70:
		outcome = RECOVERY_READY_FOR_STORAGE
	elif definition != null and definition.repairable and inst.maximum_durability > 0.0:
		outcome = RECOVERY_NEEDS_REPAIR
	else:
		outcome = RECOVERY_SALVAGE_ONLY
	record["status"] = outcome
	record["inspected"] = true
	state_changed.emit()
	return outcome


func store_recovered(instance_id: int) -> bool:
	## Stores an inspected recovered item in its owner's storage location.
	var record: Dictionary = recovery.get(instance_id, {})
	if record.is_empty() or bool(record.get("stored", false)):
		return false
	var status: StringName = record.get("status", &"")
	if status != RECOVERY_READY_FOR_STORAGE and status != RECOVERY_NEEDS_REPAIR:
		return false
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst == null or inst.item_status != EquipmentInstance.RECOVERED:
		return false
	_return_to_owner_storage(inst)
	record["stored"] = true
	state_changed.emit()
	return true


# ------------------------------------------------------------------ salvage

func salvage_item(instance_id: int) -> Dictionary:
	## Consumes one equipment instance and returns recipe-defined materials to the store.
	## Salvaged items are retired forever and can never be salvaged twice.
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst == null:
		return {"ok": false, "reason": "unknown_instance", "outputs": {}}
	if inst.item_status == EquipmentInstance.SALVAGED:
		return {"ok": false, "reason": "already_salvaged", "outputs": {}}
	var record: Dictionary = recovery.get(instance_id, {})
	var from_registry: bool = record.get("status", &"") == RECOVERY_SALVAGE_ONLY
	if inst.item_status == EquipmentInstance.ASSIGNED:
		return {"ok": false, "reason": "assigned", "outputs": {}}
	if inst.item_status == EquipmentInstance.IN_REPAIR:
		return {"ok": false, "reason": "in_repair", "outputs": {}}
	if not from_registry:
		if inst.item_status == EquipmentInstance.RECOVERABLE or inst.item_status == EquipmentInstance.RECOVERED:
			return {"ok": false, "reason": "in_recovery", "outputs": {}}
		if inst.item_status != EquipmentInstance.IN_STORAGE:
			return {"ok": false, "reason": "not_in_storage", "outputs": {}}
		if inst.owner_type != OWNER_GOVERNMENT:
			return {"ok": false, "reason": "not_government_owned", "outputs": {}}
	var definition: EquipmentDefinition = definitions.get(inst.definition_id)
	if definition == null or not salvage_recipes.has(definition.salvage_recipe_id):
		return {"ok": false, "reason": "no_recipe", "outputs": {}}
	var recipe: SalvageRecipe = salvage_recipes[definition.salvage_recipe_id]
	var ratio := inst.condition_ratio()
	var factor := 0.5 + 0.5 * ratio
	var outputs: Dictionary = {}
	for good in recipe.outputs:
		var quantity := roundi(float(recipe.outputs[good]) * factor)
		if quantity > 0:
			outputs[str(good)] = quantity
	var owner_before := "%s:%d" % [inst.owner_type, inst.owner_id]
	var ownership_changed := false
	if from_registry and inst.owner_type != OWNER_GOVERNMENT:
		inst.owner_type = OWNER_GOVERNMENT
		inst.owner_id = 0
		ownership_changed = true
	inst.item_status = EquipmentInstance.SALVAGED
	inst.inventory_id = ""
	inst.custodian_person_id = -1
	inst.equipped_slot = &""
	if from_registry:
		record["status"] = RECOVERY_SALVAGED
	salvage_history.append({
		"salvage_id": next_salvage_id,
		"instance_id": instance_id,
		"definition_id": String(inst.definition_id),
		"recipe_id": String(recipe.recipe_id),
		"outputs": outputs.duplicate(),
		"condition": ratio,
		"season": _season_label(),
		"owner_before": owner_before,
		"ownership_changed": ownership_changed,
	})
	next_salvage_id += 1
	for good in outputs:
		store_add(str(good), float(outputs[good]))
	state_changed.emit()
	return {"ok": true, "reason": "", "outputs": outputs}


# ------------------------------------------------------------------ citizen-owned equipment

func purchase_for_household(household_id: int, definition_id: StringName) -> int:
	## Household buys personal equipment from real market stock; money goes to the trader.
	if household_id <= 0 or market == null or treasury == null:
		return -1
	var definition: EquipmentDefinition = definitions.get(definition_id)
	if definition == null or definition.base_market_value <= 0:
		return -1
	var account := "house_%d" % household_id
	if treasury.balance(account) < definition.base_market_value:
		return -1
	if not market.take_item(String(definition_id)):
		return -1
	if not treasury.transfer(account, "trader", definition.base_market_value, "equipment_purchase"):
		market.return_item(String(definition_id))
		return -1
	return add_instance(definition_id, OWNER_HOUSEHOLD, household_id, PURCHASED_QUALITY, 1.0)


func sell_instance_to_household(instance_id: int, household_id: int) -> Dictionary:
	## Government sells a stored workshop item to a household at its market value (Closed
	## Living Economy §23.5 scenario 6: workshop buys inputs, produces tools, sells to a
	## household). Internal transfer: the same instance changes owner, no item is created.
	var inst: EquipmentInstance = instances.get(instance_id)
	if inst == null or not inst.is_active():
		return {"ok": false, "reason": "unknown item", "price": 0}
	if inst.owner_type != OWNER_GOVERNMENT or inst.item_status != EquipmentInstance.IN_STORAGE \
			or inst.custodian_person_id != -1:
		return {"ok": false, "reason": "item is not in the government store", "price": 0}
	var definition: EquipmentDefinition = definitions.get(inst.definition_id)
	if definition == null or definition.base_market_value <= 0:
		return {"ok": false, "reason": "item has no market value", "price": 0}
	if household_id <= 0 or treasury == null:
		return {"ok": false, "reason": "unknown household", "price": 0}
	var account := "house_%d" % household_id
	var price := definition.base_market_value
	if treasury.balance(account) < price:
		return {"ok": false, "reason": "household cannot afford it", "price": price}
	if not treasury.transfer(account, "treasury", price, "equipment_sale"):
		return {"ok": false, "reason": "payment failed", "price": price}
	inst.owner_type = OWNER_HOUSEHOLD
	inst.owner_id = household_id
	inst.inventory_id = _storage_location(OWNER_HOUSEHOLD, household_id)
	state_changed.emit()
	return {"ok": true, "reason": "", "price": price}


# ------------------------------------------------------------------ invariant check

func invariant_violations() -> Array[String]:
	## Returns a list of broken ownership/custody/loadout invariants (empty when healthy).
	var problems: Array[String] = []
	var seen_in_loadouts: Dictionary = {}
	for loadout in loadouts.values():
		for slot in loadout.assigned_instances:
			var instance_id := int(loadout.assigned_instances[slot])
			if seen_in_loadouts.has(instance_id):
				problems.append("instance %d appears in two loadout slots" % instance_id)
			seen_in_loadouts[instance_id] = true
			var inst: EquipmentInstance = instances.get(instance_id)
			if inst == null:
				problems.append("loadout %d slot %s references missing instance %d" % [
					loadout.loadout_id, str(slot), instance_id])
				continue
			if inst.item_status != EquipmentInstance.ASSIGNED \
					or inst.custodian_person_id != loadout.person_id \
					or inst.equipped_slot != StringName(slot):
				problems.append("loadout %d slot %s inconsistent with instance %d" % [
					loadout.loadout_id, str(slot), instance_id])
	for instance_key in instances:
		var inst: EquipmentInstance = instances[instance_key]
		var id: int = inst.instance_id
		match inst.item_status:
			EquipmentInstance.IN_STORAGE:
				if inst.inventory_id != _storage_location(inst.owner_type, inst.owner_id) \
						or inst.custodian_person_id != -1 or inst.equipped_slot != &"":
					problems.append("stored instance %d has a wrong location or custodian" % id)
				if seen_in_loadouts.has(id):
					problems.append("stored instance %d is also in a loadout" % id)
			EquipmentInstance.ASSIGNED:
				if inst.custodian_person_id <= 0 or inst.equipped_slot == &"" \
						or inst.inventory_id != "loadout_%d" % inst.custodian_person_id:
					problems.append("assigned instance %d has an invalid custody location" % id)
				var loadout := get_loadout(inst.custodian_person_id)
				if loadout == null or int(loadout.assigned_instances.get(inst.equipped_slot, -1)) != id:
					problems.append("assigned instance %d is not referenced by its custodian loadout" % id)
			EquipmentInstance.IN_REPAIR:
				if not inst.inventory_id.begins_with("workshop_") or inst.custodian_person_id != -1:
					problems.append("instance %d in repair has a wrong location" % id)
				if seen_in_loadouts.has(id):
					problems.append("instance %d is in repair and in a loadout" % id)
			EquipmentInstance.RECOVERABLE:
				if not inst.inventory_id.begins_with("battlefield_") or inst.custodian_person_id != -1:
					problems.append("recoverable instance %d has a wrong location" % id)
				if seen_in_loadouts.has(id):
					problems.append("recoverable instance %d is still in a loadout" % id)
				if recovery.get(id, {}).get("status", &"") != RECOVERY_RECOVERABLE:
					problems.append("recoverable instance %d has no recovery record" % id)
			EquipmentInstance.RECOVERED:
				if inst.inventory_id != RECOVERY_REGISTRY_LOCATION or seen_in_loadouts.has(id):
					problems.append("recovered instance %d has a wrong location" % id)
			EquipmentInstance.SALVAGED:
				if inst.inventory_id != "" or inst.custodian_person_id != -1 or seen_in_loadouts.has(id):
					problems.append("retired instance %d still occupies a location" % id)
			EquipmentInstance.LOST:
				if not inst.inventory_id.begins_with("lost_") or inst.custodian_person_id != -1 \
						or seen_in_loadouts.has(id):
					problems.append("lost instance %d has an invalid record" % id)
	for record in recovery.values():
		var instance_id := int(record["instance_id"])
		var inst: EquipmentInstance = instances.get(instance_id)
		if inst == null:
			problems.append("recovery record references missing instance %d" % instance_id)
			continue
		var status: StringName = record.get("status", &"")
		if status == RECOVERY_RECOVERABLE and inst.item_status != EquipmentInstance.RECOVERABLE:
			problems.append("recovery record of instance %d disagrees with item status" % instance_id)
		if status == RECOVERY_RECOVERED and inst.item_status != EquipmentInstance.RECOVERED:
			problems.append("recovered record of instance %d disagrees with item status" % instance_id)
	for job in jobs.values():
		if job.status == ProductionJob.COMPLETED and job.output_created:
			if job.output_instance_id < 0 or not instances.has(job.output_instance_id):
				problems.append("completed job %d lost its output instance" % job.job_id)
		var seen_workers: Dictionary = {}
		for worker_id in job.assigned_workers:
			if seen_workers.has(worker_id):
				problems.append("job %d lists worker %d twice" % [job.job_id, worker_id])
			seen_workers[worker_id] = true
	for order in repairs.values():
		if order.status == RepairOrder.IN_PROGRESS or order.status == RepairOrder.WAITING_FOR_MATERIALS:
			var inst: EquipmentInstance = instances.get(order.equipment_instance_id)
			if inst == null or inst.item_status != EquipmentInstance.IN_REPAIR:
				problems.append("active repair order %d item is not in repair" % order.repair_id)
		if order.status == RepairOrder.COMPLETED and not order.applied:
			problems.append("completed repair order %d was never applied" % order.repair_id)
	return problems


# ------------------------------------------------------------------ save / load

func to_dict() -> Dictionary:
	var instance_list: Array = []
	for inst in instances.values():
		instance_list.append({
			"instance_id": inst.instance_id,
			"definition_id": String(inst.definition_id),
			"quality": inst.quality,
			"current_durability": inst.current_durability,
			"maximum_durability": inst.maximum_durability,
			"owner_type": inst.owner_type,
			"owner_id": inst.owner_id,
			"custodian_person_id": inst.custodian_person_id,
			"equipped_slot": String(inst.equipped_slot),
			"inventory_id": inst.inventory_id,
			"production_batch_id": inst.production_batch_id,
			"acquired_at": inst.acquired_at,
			"repair_history": inst.repair_history.duplicate(true),
			"item_status": String(inst.item_status),
			"service_use_authorized": inst.service_use_authorized,
		})
	var loadout_list: Array = []
	for loadout in loadouts.values():
		var assigned: Dictionary = {}
		for slot in loadout.assigned_instances:
			assigned[String(slot)] = int(loadout.assigned_instances[slot])
		var missing: Array = []
		for slot in loadout.missing_slots:
			missing.append(String(slot))
		loadout_list.append({
			"loadout_id": loadout.loadout_id,
			"person_id": loadout.person_id,
			"source_template_id": String(loadout.source_template_id),
			"applied_template_revision": loadout.applied_template_revision,
			"assigned_instances": assigned,
			"missing_slots": missing,
			"validation_state": String(loadout.validation_state),
			"last_modified": loadout.last_modified,
		})
	var job_list: Array = []
	for job in jobs.values():
		job_list.append({
			"job_id": job.job_id,
			"recipe_id": String(job.recipe_id),
			"workshop_id": String(job.workshop_id),
			"assigned_workers": job.assigned_workers.duplicate(),
			"input_reservations": job.input_reservations.duplicate(true),
			"progress": job.progress,
			"status": String(job.status),
			"output_batch_id": job.output_batch_id,
			"output_instance_id": job.output_instance_id,
			"output_created": job.output_created,
			"created_at": job.created_at,
			"completed_at": job.completed_at,
		})
	var repair_list: Array = []
	for order in repairs.values():
		repair_list.append({
			"repair_id": order.repair_id,
			"equipment_instance_id": order.equipment_instance_id,
			"owner_type": order.owner_type,
			"owner_id": order.owner_id,
			"repair_location_id": String(order.repair_location_id),
			"required_materials": order.required_materials.duplicate(true),
			"repair_cost": order.repair_cost,
			"repair_duration": order.repair_duration,
			"progress": order.progress,
			"durability_before": order.durability_before,
			"durability_after": order.durability_after,
			"status": String(order.status),
			"applied": order.applied,
			"created_at": order.created_at,
			"completed_at": order.completed_at,
		})
	var recovery_list: Array = []
	for record in recovery.values():
		recovery_list.append({
			"instance_id": int(record["instance_id"]),
			"encounter_id": str(record.get("encounter_id", "")),
			"status": String(record.get("status", "")),
			"stored": bool(record.get("stored", false)),
			"inspected": bool(record.get("inspected", false)),
			"ownership_policy": str(record.get("ownership_policy", "")),
			"original_owner_type": str(record.get("original_owner_type", "")),
			"original_owner_id": int(record.get("original_owner_id", 0)),
			"recovered_at": str(record.get("recovered_at", "")),
		})
	var template_list: Array = []
	for template in custom_templates.values():
		var slots: Dictionary = {}
		for slot in template.slots:
			slots[String(slot)] = String(template.slots[slot])
		template_list.append({
			"template_id": String(template.template_id),
			"display_name": template.display_name,
			"description": template.description,
			"revision": template.revision,
			"slots": slots,
		})
	var workshop_map: Dictionary = {}
	for workshop_id in workshops:
		workshop_map[String(workshop_id)] = {
			"type": String(workshops[workshop_id]["type"]),
			"quality": float(workshops[workshop_id]["quality"]),
		}
	return {
		"instances": instance_list,
		"loadouts": loadout_list,
		"jobs": job_list,
		"repairs": repair_list,
		"recovery": recovery_list,
		"salvage_history": salvage_history.duplicate(true),
		"store": store.duplicate(true),
		"workshops": workshop_map,
		"custom_templates": template_list,
		"next_instance_id": next_instance_id,
		"next_loadout_id": next_loadout_id,
		"next_job_id": next_job_id,
		"next_repair_id": next_repair_id,
		"next_batch_id": next_batch_id,
		"next_salvage_id": next_salvage_id,
		"rng_state": str(rng.state),
	}


func from_dict(data: Dictionary) -> void:
	if definitions.is_empty():
		_load_resources()
	_reset_runtime()
	for raw in data.get("instances", []):
		var inst := EquipmentInstance.new()
		inst.instance_id = int(raw["instance_id"])
		inst.definition_id = StringName(str(raw.get("definition_id", "")))
		inst.quality = float(raw.get("quality", 0.9))
		inst.current_durability = float(raw.get("current_durability", 0.0))
		inst.maximum_durability = float(raw.get("maximum_durability", 0.0))
		inst.owner_type = str(raw.get("owner_type", OWNER_GOVERNMENT))
		inst.owner_id = int(raw.get("owner_id", 0))
		inst.custodian_person_id = int(raw.get("custodian_person_id", -1))
		inst.equipped_slot = StringName(str(raw.get("equipped_slot", "")))
		inst.inventory_id = str(raw.get("inventory_id", ""))
		inst.production_batch_id = str(raw.get("production_batch_id", ""))
		inst.acquired_at = str(raw.get("acquired_at", ""))
		var history: Array[Dictionary] = []
		for entry in raw.get("repair_history", []):
			var copy: Dictionary = {}
			for key in entry:
				copy[str(key)] = entry[key]
			history.append(copy)
		inst.repair_history = history
		inst.item_status = StringName(str(raw.get("item_status", "IN_STORAGE")))
		inst.service_use_authorized = bool(raw.get("service_use_authorized", false))
		instances[inst.instance_id] = inst
	for raw in data.get("loadouts", []):
		var loadout := EquipmentLoadout.new()
		loadout.loadout_id = int(raw["loadout_id"])
		loadout.person_id = int(raw.get("person_id", 0))
		loadout.source_template_id = StringName(str(raw.get("source_template_id", "")))
		loadout.applied_template_revision = int(raw.get("applied_template_revision", 0))
		var assigned: Dictionary = {}
		for slot in raw.get("assigned_instances", {}):
			assigned[StringName(str(slot))] = int(raw["assigned_instances"][slot])
		loadout.assigned_instances = assigned
		var missing: Array[StringName] = []
		for slot in raw.get("missing_slots", []):
			missing.append(StringName(str(slot)))
		loadout.missing_slots = missing
		loadout.validation_state = StringName(str(raw.get("validation_state", "VALID")))
		loadout.last_modified = str(raw.get("last_modified", ""))
		loadouts[loadout.loadout_id] = loadout
		loadout_by_person[loadout.person_id] = loadout.loadout_id
	for raw in data.get("jobs", []):
		var job := ProductionJob.new()
		job.job_id = int(raw["job_id"])
		job.recipe_id = StringName(str(raw.get("recipe_id", "")))
		job.workshop_id = StringName(str(raw.get("workshop_id", "")))
		var workers: Array[int] = []
		for worker_id in raw.get("assigned_workers", []):
			workers.append(int(worker_id))
		job.assigned_workers = workers
		var reservations: Dictionary = {}
		for good in raw.get("input_reservations", {}):
			reservations[str(good)] = float(raw["input_reservations"][good])
		job.input_reservations = reservations
		job.progress = float(raw.get("progress", 0.0))
		job.status = StringName(str(raw.get("status", "QUEUED")))
		job.output_batch_id = str(raw.get("output_batch_id", ""))
		job.output_instance_id = int(raw.get("output_instance_id", -1))
		job.output_created = bool(raw.get("output_created", false))
		job.created_at = str(raw.get("created_at", ""))
		job.completed_at = str(raw.get("completed_at", ""))
		jobs[job.job_id] = job
	for raw in data.get("repairs", []):
		var order := RepairOrder.new()
		order.repair_id = int(raw["repair_id"])
		order.equipment_instance_id = int(raw.get("equipment_instance_id", 0))
		order.owner_type = str(raw.get("owner_type", OWNER_GOVERNMENT))
		order.owner_id = int(raw.get("owner_id", 0))
		order.repair_location_id = StringName(str(raw.get("repair_location_id", "")))
		var materials: Dictionary = {}
		for good in raw.get("required_materials", {}):
			materials[str(good)] = float(raw["required_materials"][good])
		order.required_materials = materials
		order.repair_cost = int(raw.get("repair_cost", 0))
		order.repair_duration = float(raw.get("repair_duration", 0.0))
		order.progress = float(raw.get("progress", 0.0))
		order.durability_before = float(raw.get("durability_before", 0.0))
		order.durability_after = float(raw.get("durability_after", 0.0))
		order.status = StringName(str(raw.get("status", "REQUESTED")))
		order.applied = bool(raw.get("applied", false))
		order.created_at = str(raw.get("created_at", ""))
		order.completed_at = str(raw.get("completed_at", ""))
		repairs[order.repair_id] = order
	for raw in data.get("recovery", []):
		var instance_id := int(raw.get("instance_id", 0))
		recovery[instance_id] = {
			"instance_id": instance_id,
			"encounter_id": str(raw.get("encounter_id", "")),
			"status": StringName(str(raw.get("status", ""))),
			"stored": bool(raw.get("stored", false)),
			"inspected": bool(raw.get("inspected", false)),
			"ownership_policy": str(raw.get("ownership_policy", "")),
			"original_owner_type": str(raw.get("original_owner_type", "")),
			"original_owner_id": int(raw.get("original_owner_id", 0)),
			"recovered_at": str(raw.get("recovered_at", "")),
		}
	salvage_history.clear()
	for raw in data.get("salvage_history", []):
		var entry: Dictionary = {}
		for key in raw:
			entry[str(key)] = raw[key]
		if entry.has("outputs") and typeof(entry["outputs"]) == TYPE_DICTIONARY:
			var outputs: Dictionary = {}
			for good in entry["outputs"]:
				outputs[str(good)] = int(entry["outputs"][good])
			entry["outputs"] = outputs
		entry["salvage_id"] = int(entry.get("salvage_id", 0))
		entry["instance_id"] = int(entry.get("instance_id", 0))
		entry["condition"] = float(entry.get("condition", 0.0))
		salvage_history.append(entry)
	for good in data.get("store", {}):
		store[str(good)] = float(data["store"][good])
	workshops.clear()
	for workshop_id in data.get("workshops", {}):
		var raw: Dictionary = data["workshops"][workshop_id]
		workshops[StringName(str(workshop_id))] = {
			"type": StringName(str(raw.get("type", ""))),
			"quality": float(raw.get("quality", 0.7)),
		}
	if workshops.is_empty():
		_register_default_workshops()
	for raw in data.get("custom_templates", []):
		var template := EquipmentTemplate.new()
		template.template_id = StringName(str(raw.get("template_id", "")))
		template.display_name = str(raw.get("display_name", ""))
		template.description = str(raw.get("description", ""))
		template.revision = int(raw.get("revision", 1))
		var slots: Dictionary = {}
		for slot in raw.get("slots", {}):
			slots[StringName(str(slot))] = StringName(str(raw["slots"][slot]))
		template.slots = slots
		templates[template.template_id] = template
		custom_templates[template.template_id] = template
	next_instance_id = int(data.get("next_instance_id", 1))
	next_loadout_id = int(data.get("next_loadout_id", 1))
	next_job_id = int(data.get("next_job_id", 1))
	next_repair_id = int(data.get("next_repair_id", 1))
	next_batch_id = int(data.get("next_batch_id", 1))
	next_salvage_id = int(data.get("next_salvage_id", 1))
	var saved_state := int(str(data.get("rng_state", "0")))
	if saved_state != 0:
		rng.state = saved_state
	state_changed.emit()
