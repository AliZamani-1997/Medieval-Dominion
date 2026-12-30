extends SceneTree
## Character Behaviour System tests (docs/rules/Medieval_Dominion_Character_Behaviour_System.md):
## §2 modes and free job choice, §3 priority layers / schedule / work share / energy / spirit /
## free time, §4 job chains (complete, blocked fallbacks, resume), §7 chronicle, bell, ambition,
## earned names, master and apprentice, §9 save/load.
## Run: godot --headless --path . --script res://tests/test_behaviour.gd

const SEASONS: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const CLIPS: Array[String] = [
	"HOE", "SOW", "DIG", "HARVEST", "SCYTHE", "CARRY", "BUILD", "CHOP", "SAW", "MINE",
	"SMITH", "COOK", "SNEAK", "SHOOT_BOW", "SKIN", "GUARD", "TALK", "PRAY", "THRUST",
	"SLASH", "OVERHEAD", "THROW", "SHOOT_CROSSBOW", "WALK", "SIT",
]
const JOB_TOOLS: Dictionary = {
	&"farmer": &"tool_hoe", &"woodcutter": &"tool_axe", &"quarryman": &"tool_pickaxe",
	&"builder": &"tool_hammer",
}
const EXPECTED_STEPS: Dictionary = {
	&"farmer": {
		"SPRING": ["fetch_tool", "hoe", "sow", "return_tool"],
		"SUMMER": ["hoe_weeds", "dig_channel"],
		"AUTUMN": ["harvest", "scythe", "carry_store"],
		"WINTER": ["build_repairs", "tend_animals"],
	},
	&"woodcutter": {
		"SPRING": ["pick_tree", "chop", "saw", "carry"],
		"SUMMER": ["pick_tree", "chop", "saw", "carry"],
		"AUTUMN": ["pick_tree", "chop", "saw", "carry"],
		"WINTER": ["pick_tree", "chop", "saw", "carry"],
	},
	&"quarryman": {
		"SPRING": ["mine", "carry"], "SUMMER": ["mine", "carry"],
		"AUTUMN": ["mine", "carry"], "WINTER": ["mine", "carry"],
	},
	&"builder": {
		"SPRING": ["collect", "build"], "SUMMER": ["collect", "build"],
		"AUTUMN": ["collect", "build"], "WINTER": ["collect", "build"],
	},
	&"guard": {
		"SPRING": ["patrol", "guard"], "SUMMER": ["patrol", "guard"],
		"AUTUMN": ["patrol", "guard"], "WINTER": ["patrol", "guard"],
	},
	&"hunter": {
		"SPRING": ["sneak", "shoot", "skin", "carry"], "SUMMER": ["sneak", "shoot", "skin", "carry"],
		"AUTUMN": ["sneak", "shoot", "skin", "carry"], "WINTER": ["sneak", "shoot", "skin", "carry"],
	},
}

var checks: int = 0
var failures: int = 0


func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("ok   ", label)
	else:
		failures += 1
		print("FAIL ", label)


func make_world(seed_value: int = 1, season: String = "SPRING") -> Dictionary:
	var society := PopulationManager.new()
	society.setup(seed_value, true)
	society.begin_season(season, 1)
	var behaviour := BehaviourManager.new()
	behaviour.setup(society, seed_value)
	society.attach_behaviour(behaviour)
	return {"society": society, "behaviour": behaviour}


func free_world(world: Dictionary) -> void:
	var behaviour: BehaviourManager = world["behaviour"]
	var society: PopulationManager = world["society"]
	if behaviour != null:
		behaviour.free()
	society.free()


func give_tool(society: PopulationManager, household_id: int, person_id: int, tool_id: StringName) -> bool:
	var inst := society.grant_item(household_id, tool_id)
	if inst < 0:
		return false
	return society.assign_tool(person_id, inst)


func set_attrs(person: PersonData, overrides: Dictionary) -> void:
	for key in overrides:
		person.attributes[key] = overrides[key]


func register_hunter_job(society: PopulationManager) -> void:
	var job := JobDefinition.new()
	job.id = &"hunter"
	job.display_name = "Hunter"
	job.base_output = 0.0
	job.product = &""
	job.wage = 0
	society.jobs[&"hunter"] = job


func run_day(world: Dictionary, from_t: float, to_t: float, dt: float = 0.5) -> void:
	var society: PopulationManager = world["society"]
	var behaviour: BehaviourManager = world["behaviour"]
	var t := from_t
	while t < to_t - 0.0001:
		society.set_schedule_time(t)
		behaviour.advance(dt, t)
		t += dt


func run_and_record(world: Dictionary, person_id: int, from_t: float = 0.0, to_t: float = 180.0) -> Dictionary:
	## Runs the representative day and records the ordered chain steps the person really worked.
	var society: PopulationManager = world["society"]
	var behaviour: BehaviourManager = world["behaviour"]
	var person: PersonData = society.persons[person_id]
	var steps: Array[String] = []
	var states: Dictionary = {}
	var t := from_t
	while t < to_t - 0.0001:
		society.set_schedule_time(t)
		behaviour.advance(0.5, t)
		var act := behaviour.decide(person, t)
		states[String(person.current_activity)] = true
		if act.state == &"WORKING" and act.step_id != &"":
			var step_id := String(act.step_id)
			if steps.is_empty() or steps[steps.size() - 1] != step_id:
				steps.append(step_id)
		t += 0.5
	return {"steps": steps, "states": states}


func set_rich(society: PopulationManager) -> void:
	## High stocks so the village need score is 0 in the free job tests.
	for household in society.households.values():
		household.stock["food"] = 200.0
		household.stock["wood"] = 100.0
		household.stock["stone"] = 100.0


# ------------------------------------------------------------------ 1. chain data

func test_chain_data() -> void:
	var world := make_world(1)
	var behaviour: BehaviourManager = world["behaviour"]
	check(behaviour.chains.size() == 6, "six job chains load as data (%d)" % behaviour.chains.size())
	for job_id in [&"farmer", &"woodcutter", &"quarryman", &"builder", &"guard", &"hunter"]:
		check(behaviour.chains.has(job_id), "chain for %s exists" % job_id)
	var totals_ok := true
	var clips_ok := true
	var flags_ok := true
	var fallback_ok := true
	for job_id in behaviour.chains:
		var chain: JobChain = behaviour.chains[job_id]
		check(chain.job_id == job_id, "chain job_id matches its key (%s)" % job_id)
		for season in SEASONS:
			var total := chain.total_seconds(season)
			if absf(total - BehaviourRules.WORK_SECONDS) > 0.001:
				totals_ok = false
				print("  chain %s %s totals %.1f" % [job_id, season, total])
			var steps := chain.steps_for_season(season)
			if steps.is_empty():
				totals_ok = false
			for step in steps:
				if not CLIPS.has(String(step.clip)):
					clips_ok = false
					print("  unknown clip %s in %s/%s" % [step.clip, job_id, step.id])
				if not [&"wait", &"fallback", &"report"].has(step.on_blocked):
					flags_ok = false
		for step in chain.steps:
			if step.seasons == 0:
				if step.id == &"" or chain.find_step(step.id) == null:
					fallback_ok = false
	check(totals_ok, "every chain's seasonal steps sum to the 100 s work day")
	check(clips_ok, "every step clip is a medieval_character.py clip name")
	check(flags_ok, "every step on_blocked is wait, fallback or report")
	check(fallback_ok, "fallback-only steps (seasons 0) are findable but never scheduled")
	var farmer: JobChain = behaviour.chains[&"farmer"]
	var spring_ids: Array[String] = []
	for step in farmer.steps_for_season("SPRING"):
		spring_ids.append(String(step.id))
	check(spring_ids == ["fetch_tool", "hoe", "sow", "return_tool"],
		"farmer spring chain: fetch tool, HOE, SOW, return tool")
	check(farmer.find_step(&"repair_fences") != null and farmer.find_step(&"repair_fences").seasons == 0,
		"farmer repair fences is a fallback-only step")
	var autumn_ids: Array[String] = []
	for step in farmer.steps_for_season("AUTUMN"):
		autumn_ids.append(String(step.id))
	check(autumn_ids == ["harvest", "scythe", "carry_store"], "farmer autumn chain: harvest, scythe, carry to store")
	check(farmer.find_step(&"sow").needs_item == &"seed" and farmer.find_step(&"sow").on_blocked == &"report",
		"sow needs seed and reports when blocked")
	free_world(world)


# ------------------------------------------------------------------ 2. every chain completes

func test_every_chain_completes() -> void:
	for job_id in [&"farmer", &"woodcutter", &"quarryman", &"builder", &"guard", &"hunter"]:
		for season in SEASONS:
			var world := make_world(2, season)
			var society: PopulationManager = world["society"]
			var behaviour: BehaviourManager = world["behaviour"]
			if job_id == &"hunter":
				register_hunter_job(society)
			check(society.assign_job(1, job_id), "%s %s: job assigned" % [job_id, season])
			if JOB_TOOLS.has(job_id):
				give_tool(society, 1, 1, JOB_TOOLS[job_id])
			var result := run_and_record(world, 1)
			var person: PersonData = society.persons[1]
			var steps: Array = result["steps"]
			var expected: Array = EXPECTED_STEPS[job_id][season]
			check(steps == expected, "%s %s: chain runs all steps in order (%s)" % [job_id, season, str(steps)])
			check(absf(person.lost_work_seconds) < 0.001 and behaviour.work_share(person) == 1.0,
				"%s %s: nothing lost, work share 1.0 (lost %.1f)" % [job_id, season, person.lost_work_seconds])
			check(behaviour.reports.is_empty(), "%s %s: no blocked reports" % [job_id, season])
			check(person.current_activity == &"SLEEPING", "%s %s: day ends asleep" % [job_id, season])
			free_world(world)


# ------------------------------------------------------------------ 3. blocked chains recover

func test_blocked_recovery() -> void:
	# Missing tool: woodcutter without an axe reports and sharpens tools instead.
	var world := make_world(3)
	var society: PopulationManager = world["society"]
	var behaviour: BehaviourManager = world["behaviour"]
	society.assign_job(1, &"woodcutter")
	var result := run_and_record(world, 1)
	var person: PersonData = society.persons[1]
	check(result["steps"] == ["pick_tree", "sharpen_axe", "sharpen_axe", "saw", "carry"] or
		str(result["steps"]).contains("sharpen_axe"), "missing axe: chain falls back to sharpening tools")
	check(behaviour.reports.size() == 1 and str(behaviour.reports[0]["step"]) == "chop"
		and str(behaviour.reports[0]["reason"]).contains("missing tool"),
		"missing axe: one report names the blocked chop step")
	check(person.lost_work_seconds == 0.0 and behaviour.work_share(person) == 1.0,
		"missing axe: fallback work covers the time, nothing lost")
	check(person.current_activity == &"SLEEPING", "missing axe: the day still completes")
	# Tool given: next day is clean.
	give_tool(society, 1, 1, &"tool_axe")
	behaviour.reports.clear()
	var second := run_and_record(world, 1)
	check(second["steps"] == ["pick_tree", "chop", "saw", "carry"] and behaviour.reports.is_empty(),
		"tool restored: the chain completes without reports")
	free_world(world)

	# Missing seed: farmer with an empty food store cannot sow and repairs fences.
	world = make_world(4, "SPRING")
	society = world["society"]
	behaviour = world["behaviour"]
	society.assign_job(2, &"farmer")
	give_tool(society, 1, 2, &"tool_hoe")
	society.households[1].stock["food"] = 0.0
	var seed_run := run_and_record(world, 2)
	var farmer: PersonData = society.persons[2]
	check(str(seed_run["steps"]).contains("repair_fences"), "missing seed: fallback repair_fences runs")
	var sow_report := false
	for report in behaviour.reports:
		if str(report["step"]) == "sow" and str(report["reason"]) == "no seed":
			sow_report = true
	check(sow_report, "missing seed: a report names the sow step and the reason")
	check(farmer.lost_work_seconds == 0.0, "missing seed: fallback work covers the time")
	free_world(world)

	# Full storage: autumn harvest cannot be carried to the store and is stacked at the field edge.
	world = make_world(5, "AUTUMN")
	society = world["society"]
	behaviour = world["behaviour"]
	society.assign_job(2, &"farmer")
	give_tool(society, 1, 2, &"tool_hoe")
	society.households[1].stock["food"] = society.food_storage_capacity(society.households[1])
	var full_run := run_and_record(world, 2)
	check(str(full_run["steps"]).contains("stack_at_edge"), "storage full: harvest is stacked at the field edge")
	var storage_report := false
	for report in behaviour.reports:
		if str(report["step"]) == "carry_store" and str(report["reason"]) == "storage full":
			storage_report = true
	check(storage_report, "storage full: a report names the carry_store step")
	check(society.persons[2].lost_work_seconds == 0.0, "storage full: fallback work covers the time")
	free_world(world)

	# Missing materials: builder waits, loses the work day and reports the missing wood.
	world = make_world(6)
	society = world["society"]
	behaviour = world["behaviour"]
	society.assign_job(5, &"builder")
	society.households[society.persons[5].household_id].stock["wood"] = 0.0
	var build_run := run_and_record(world, 5)
	var builder: PersonData = society.persons[5]
	check(build_run["states"].has("WAITING"), "missing materials: builder waits instead of working")
	check(behaviour.reports.size() >= 1 and str(behaviour.reports[0]["reason"]).contains("missing materials"),
		"missing materials: report lists the missing wood")
	check(absf(builder.lost_work_seconds - 100.0) < 0.001, "missing materials: the whole work day is lost (%.1f s)" % builder.lost_work_seconds)
	check(absf(behaviour.work_share(builder)) < 0.001, "work share = 1 - 100/100 = 0.0 when fully blocked")
	check(builder.current_activity == &"SLEEPING", "missing materials: the day still completes")
	free_world(world)


# ------------------------------------------------------------------ 4. interruptions, resume, work share

func test_interrupt_and_work_share() -> void:
	check(absf(BehaviourRules.work_share(0.0) - 1.0) < 0.0001, "work share 0 lost -> 1.0")
	check(absf(BehaviourRules.work_share(25.0) - 0.75) < 0.0001, "work share 25 s lost -> 0.75")
	check(BehaviourRules.work_share(100.0) == 0.0 and BehaviourRules.work_share(180.0) == 0.0,
		"work share clamps at 0 when a whole day is lost")
	var world := make_world(7)
	var society: PopulationManager = world["society"]
	var behaviour: BehaviourManager = world["behaviour"]
	society.assign_job(1, &"woodcutter")
	give_tool(society, 1, 1, &"tool_axe")
	var person: PersonData = society.persons[1]
	run_day(world, 0.0, 50.0)
	check(person.current_activity == &"WORKING" and person.chain_step == 1 and person.chain_clip == &"CHOP",
		"at 50 s the woodcutter is chopping (step 1)")
	check(person.activity_reason.contains("chopping wood") and person.activity_layer == &"SCHEDULE",
		"the activity carries a readable reason")
	# Danger interrupts: shelter, lost time accumulates, chain step is kept for resuming.
	behaviour.set_danger(1, "wolves")
	behaviour.decide(person, 50.0)
	check(person.current_activity == &"SHELTERING" and person.activity_layer == &"DANGER"
		and person.activity_reason.contains("wolves"), "danger wins over the schedule and explains why")
	run_day(world, 50.0, 60.0)
	check(absf(person.lost_work_seconds - 10.0) < 0.001, "10 s of danger is 10 s of lost work (%.1f)" % person.lost_work_seconds)
	check(person.chain_step == 1, "the chain step is saved while interrupted")
	behaviour.clear_danger(1)
	behaviour.decide(person, 60.0)
	check(person.current_activity == &"WORKING" and person.chain_step >= 1 and person.chain_clip == &"CHOP",
		"after the danger the woodcutter resumes the saved chain step")
	run_day(world, 60.0, 180.0)
	check(absf(person.lost_work_seconds - 10.0) < 0.001, "no more time lost after resuming (%.1f)" % person.lost_work_seconds)
	check(absf(behaviour.work_share(person) - 0.90) < 0.001, "output share is 0.90 after 10 s lost")
	# A player order also interrupts and Stand down returns to the previous mode.
	behaviour.issue_command(1, {"type": "hold"})
	check(person.mode == &"COMMAND", "a player order puts the person in COMMAND mode")
	behaviour.decide(person, 100.0)
	check(person.current_activity == &"WAITING" and person.activity_layer == &"COMMAND"
		and person.activity_reason.contains("holding"), "the order overrides the schedule with a reason")
	behaviour.stand_down(1)
	check(person.mode == &"ASSIGNED" and person.command.is_empty(), "Stand down clears the order and restores the mode")
	behaviour.decide(person, 100.0)
	check(person.current_activity == &"WORKING", "after Stand down the person returns to work")
	free_world(world)

	# Output drops by exactly the lost share: two identical villages, one with 25 s lost.
	var a := make_world(8)
	var b := make_world(8)
	for world_ref in [a, b]:
		var s: PopulationManager = world_ref["society"]
		s.assign_job(1, &"woodcutter")
		s.assign_job(2, &"farmer")
		give_tool(s, 1, 1, &"tool_axe")
		give_tool(s, 1, 2, &"tool_hoe")
		s.households[1].stock = {"food": 40.0, "wood": 10.0, "stone": 0.0}
		s.households[2].stock = {"food": 40.0, "wood": 10.0, "stone": 0.0}
	(a["society"].persons[1] as PersonData).lost_work_seconds = 25.0
	var summary_a: Dictionary = a["society"].process_season("SPRING", 1)
	var summary_b: Dictionary = b["society"].process_season("SPRING", 1)
	var wood_a := float(summary_a["production"].get("wood", 0.0))
	var wood_b := float(summary_b["production"].get("wood", 0.0))
	check(wood_b > 0.0 and absf(wood_a - wood_b * 0.75) < 0.0001,
		"production drops by exactly the lost share (%.3f vs %.3f x 0.75)" % [wood_a, wood_b])
	check(absf(float(summary_a["production"].get("food", 0.0)) - float(summary_b["production"].get("food", 0.0))) < 0.0001,
		"a person with nothing lost is unaffected")
	check(absf((a["society"].persons[1] as PersonData).lost_work_seconds) < 0.001,
		"lost work time resets after the season settles")
	free_world(a)
	free_world(b)


# ------------------------------------------------------------------ 5. animations off

func test_animations_off() -> void:
	var on := make_world(9)
	var off := make_world(9)
	(off["behaviour"] as BehaviourManager).animation_enabled = false
	for world_ref in [on, off]:
		var s: PopulationManager = world_ref["society"]
		s.assign_job(1, &"woodcutter")
		s.assign_job(2, &"farmer")
		give_tool(s, 1, 1, &"tool_axe")
		give_tool(s, 1, 2, &"tool_hoe")
	run_day(on, 0.0, 50.0)
	run_day(off, 0.0, 50.0)
	var on_mid: PersonData = on["society"].persons[1]
	var off_mid: PersonData = off["society"].persons[1]
	check(on_mid.chain_clip == &"CHOP" and off_mid.chain_clip == &"",
		"animations off: no clip is played, animations on: the clip is set")
	check(on_mid.current_activity == off_mid.current_activity
		and on_mid.activity_reason == off_mid.activity_reason,
		"animations off: activity state and reason are identical")
	run_day(on, 50.0, 180.0)
	run_day(off, 50.0, 180.0)
	var on_person: PersonData = on["society"].persons[1]
	var off_person: PersonData = off["society"].persons[1]
	check(on_person.lost_work_seconds == off_person.lost_work_seconds,
		"animations off: lost work time is identical")
	var sum_on: Dictionary = on["society"].process_season("SPRING", 1)
	var sum_off: Dictionary = off["society"].process_season("SPRING", 1)
	var same := true
	for key in ["production", "sales", "fees", "tax", "wages", "treasury", "population"]:
		if sum_on[key] != sum_off[key]:
			same = false
			print("  differs at ", key, ": ", sum_on[key], " vs ", sum_off[key])
	check(same, "animations off: economic results are identical")
	free_world(on)
	free_world(off)


# ------------------------------------------------------------------ 6. modes, priorities, bell

func test_modes_and_priorities() -> void:
	var world := make_world(10)
	var society: PopulationManager = world["society"]
	var behaviour: BehaviourManager = world["behaviour"]
	var p1: PersonData = society.persons[1]
	var p2: PersonData = society.persons[2]
	check(p1.mode == &"ASSIGNED", "people start in Assigned mode")
	check(behaviour.set_mode(1, &"FREE") and p1.mode == &"FREE", "mode can be set for one person")
	check(behaviour.set_mode(2, &"COMMAND") and p2.mode == &"COMMAND" and p2.previous_mode == &"ASSIGNED",
		"Command mode remembers the previous mode")
	check(behaviour.stand_down(2) and p2.mode == &"ASSIGNED", "Stand down restores the previous mode")
	behaviour.set_mode(1, &"COMMAND")
	check(behaviour.stand_down(1) and p1.mode == &"FREE", "Stand down from Command returns to Free, not Assigned")
	behaviour.set_mode(1, &"ASSIGNED")
	check(not behaviour.set_mode(1, &"BOGUS"), "an unknown mode is refused")
	# Mode for a job group and the whole village.
	society.assign_job(1, &"farmer")
	society.assign_job(3, &"farmer")
	check(behaviour.set_mode_for_job(&"farmer", &"FREE") == 2, "mode can be set for a job group")
	check((society.persons[3] as PersonData).mode == &"FREE", "job group members change mode")
	check(behaviour.set_mode_for_all(&"ASSIGNED") == society.population(), "mode can be set for the whole village")
	check(behaviour.set_mode_for_group([1, 2], &"FREE") == 2, "mode can be set for a selection")
	behaviour.set_mode_for_all(&"ASSIGNED")

	# Priority order: danger > health > command > schedule.
	society.assign_job(1, &"woodcutter")
	give_tool(society, 1, 1, &"tool_axe")
	run_day(world, 0.0, 50.0)
	check(p1.current_activity == &"WORKING", "schedule layer: working at 50 s")
	behaviour.issue_command(1, {"type": "move", "target": "rally_point"})
	behaviour.decide(p1, 50.0)
	check(p1.current_activity == &"TRAVELLING" and p1.activity_layer == &"COMMAND"
		and p1.activity_reason.contains("rally_point"), "command layer beats the schedule")
	p1.health = 20.0
	behaviour.decide(p1, 50.0)
	check(p1.current_activity == &"SICK" and p1.activity_layer == &"HEALTH"
		and p1.activity_reason.contains("Health low"), "health below 25 beats a player order")
	behaviour.set_danger(1, "fire")
	behaviour.decide(p1, 50.0)
	check(p1.current_activity == &"SHELTERING" and p1.activity_layer == &"DANGER", "danger beats health")
	behaviour.clear_danger(1)
	p1.health = 100.0
	behaviour.decide(p1, 50.0)
	check(p1.activity_layer == &"COMMAND", "with health restored the order applies again")
	behaviour.stand_down(1)
	behaviour.decide(p1, 50.0)
	check(p1.current_activity == &"WORKING" and p1.activity_layer == &"SCHEDULE", "with no order the schedule applies")
	free_world(world)

	# Bell: alarm, fire, gathering; who can answer; auto-expiry.
	world = make_world(11)
	society = world["society"]
	behaviour = world["behaviour"]
	for i in range(1, 9):
		society.assign_job(i, &"farmer")
	var adult: PersonData = society.persons[1]
	var elder: PersonData = society.persons[2]
	elder.age = 60
	var pregnant: PersonData = society.persons[3]
	pregnant.pregnant = true
	var wounded: PersonData = society.persons[4]
	wounded.health = 30.0
	var child: PersonData = society.persons[5]
	child.age = 10
	child.job_id = &""
	run_day(world, 0.0, 45.0)
	check(not behaviour.ring_bell(&"storm", 45.0), "an unknown bell signal is refused")
	check(behaviour.ring_bell(&"alarm", 45.0), "the village bell rings the alarm")
	check(society.village_chronicle[society.village_chronicle.size() - 1]["type"] == "bell",
		"the bell is recorded in the village chronicle")
	check(adult.current_activity == &"PREPARING_FOR_WORK" and adult.activity_layer == &"COMMAND"
		and adult.activity_reason.contains("rally"), "adult answers the alarm immediately")
	check(elder.current_activity == &"SHELTERING", "elder (55+) does not march to the rally point")
	check(pregnant.current_activity == &"SHELTERING", "a pregnant person never fights")
	check(wounded.current_activity == &"SHELTERING", "a person with health under 40 does not fight")
	check(child.current_activity == &"SHELTERING", "a child shelters during an alarm")
	run_day(world, 45.0, 60.0)
	check(absf(adult.lost_work_seconds - 15.0) < 0.001, "answering the bell costs work time (%.1f s)" % adult.lost_work_seconds)
	behaviour.clear_bell()
	behaviour.decide(adult, 60.0)
	check(adult.current_activity == &"WORKING", "clearing the bell returns people to work")
	check(behaviour.ring_bell(&"gathering", 60.0), "gathering signal")
	behaviour.decide(adult, 60.0)
	check(adult.current_activity == &"SOCIALIZING" and adult.activity_reason.contains("gathering"),
		"gathering brings people to the square")
	check(behaviour.ring_bell(&"fire", 61.0), "fire signal")
	behaviour.decide(adult, 61.0)
	check(adult.current_activity == &"HOUSEHOLD_TASK" and adult.activity_reason.contains("fire"),
		"fire signal forms a bucket line")
	check(behaviour.bell_active(61.0 + BehaviourRules.BELL_DURATION - 0.5), "bell is active inside its window")
	check(not behaviour.bell_active(61.0 + BehaviourRules.BELL_DURATION + 0.1), "bell expires after its window")
	behaviour.clear_bell()
	free_world(world)


# ------------------------------------------------------------------ 7. free job choice

func test_free_job_choice() -> void:
	var world := make_world(12)
	var society: PopulationManager = world["society"]
	var behaviour: BehaviourManager = world["behaviour"]
	set_rich(society)
	var person: PersonData = society.persons[1]
	set_attrs(person, {"strength": 100, "speed": 100, "technical": 0, "intellect": 0,
		"resilience": 50, "literacy": 0, "knowledge": 0, "religiousness": 0})
	person.ambition = &""
	person.father_id = -1
	person.mother_id = -1
	# Expected score = 0.40 x fit + 0.30 x need + 0.15 x family + 0.15 x ambition.
	var woodcutter: JobDefinition = society.jobs[&"woodcutter"]
	var farmer: JobDefinition = society.jobs[&"farmer"]
	var expected := 0.40 * 1.0 + 0.30 * BehaviourRules.village_need(society, woodcutter)
	check(absf(BehaviourRules.job_score(society, person, woodcutter) - expected) < 0.0001,
		"job score follows the 0.40 / 0.30 / 0.15 / 0.15 formula (%.3f)" % BehaviourRules.job_score(society, person, woodcutter))
	check(absf(BehaviourRules.aptitude_fit(person, woodcutter) - 1.0) < 0.0001, "aptitude fit maps aptitude 1.5 to 1.0")
	check(absf(BehaviourRules.village_need(society, woodcutter)) < 0.0001, "rich stocks give village need 0")
	# Farmer: 0.5 + (0.3x0 + 0.3x100 + 0.4x100)/100 = 1.2 -> fit 0.7 -> score 0.28.
	society.assign_job(1, &"farmer")
	var farmer_score := BehaviourRules.job_score(society, person, farmer)
	check(absf(farmer_score - 0.28) < 0.0001, "farmer score 0.28 for this person (%.3f)" % farmer_score)
	var best := BehaviourRules.best_free_job(society, person)
	check(absf(float(best["score"]) - 0.40) < 0.0001 and not bool(best["change"]),
		"a 0.12 gain is below the 0.15 margin: the person keeps the job")
	# Family trade adds 0.15: a parent held the woodcutter trade.
	var father := PersonData.new()
	father.id = 900
	father.name = "Old Woodcutter"
	father.age = 70
	father.alive = false
	father.former_jobs = [&"woodcutter"]
	society.persons[900] = father
	person.father_id = 900
	check(absf(BehaviourRules.family_trade(society, person, &"woodcutter") - 1.0) < 0.0001,
		"family trade is 1 when a parent held the job")
	best = BehaviourRules.best_free_job(society, person)
	check(bool(best["change"]) and best["job_id"] == &"woodcutter",
		"family trade lifts woodcutter over the 0.15 margin and the person changes job")
	# Ambition match also adds 0.15.
	person.father_id = -1
	person.ambition = &"master_craft"
	person.ambition_job = &"woodcutter"
	check(absf(BehaviourRules.ambition_match(person, &"woodcutter") - 1.0) < 0.0001,
		"ambition match is 1 for the wished craft")
	best = BehaviourRules.best_free_job(society, person)
	check(bool(best["change"]) and best["job_id"] == &"woodcutter",
		"ambition match alone lifts woodcutter over the margin")
	# Wage jobs are never self-selected.
	person.ambition = &""
	person.attributes["technical"] = 100
	person.attributes["strength"] = 100
	best = BehaviourRules.best_free_job(society, person)
	check(best["job_id"] != &"builder" and best["job_id"] != &"guard",
		"wage jobs (builder, guard) are never self-selected")
	# A wage job given by the player is kept in Free mode.
	society.assign_job(1, &"builder")
	check(not bool(BehaviourRules.best_free_job(society, person)["change"]),
		"a wage job given by the player is not dropped in Free mode")
	# Workplace places: a full workplace cannot be chosen.
	var weaver := JobDefinition.new()
	weaver.id = &"weaver"
	weaver.display_name = "Weaver"
	weaver.weights = {"strength": 1.0}
	weaver.wage = 0
	weaver.workplace_places = 1
	society.jobs[&"weaver"] = weaver
	society.assign_job(2, &"weaver")
	check(not BehaviourRules.has_free_place(society, weaver), "a workplace with 1 place is full with 1 worker")
	society.assign_job(2, &"")
	check(BehaviourRules.has_free_place(society, weaver), "the place is free again when the worker leaves")
	# Free mode job choice happens at season end and is recorded.
	society.assign_job(1, &"farmer")
	society.jobs.erase(&"weaver")
	person.ambition = &""
	person.father_id = 900
	behaviour.set_mode(1, &"FREE")
	var summary: Dictionary = society.process_season("SPRING", 1)
	check(person.job_id == &"woodcutter", "Free mode: the person picked woodcutter at season end")
	check(person.former_jobs.has(&"farmer"), "the former job is remembered")
	var chose := false
	for entry in person.chronicle:
		if str(entry["type"]) == "job_choice":
			chose = true
	check(chose, "the free job choice is written to the person's chronicle")
	# Deterministic: same seed and orders give the same choice.
	var other := make_world(12)
	(set_rich(other["society"]))
	var other_person: PersonData = other["society"].persons[1]
	set_attrs(other_person, {"strength": 100, "speed": 100, "technical": 0, "intellect": 0,
		"resilience": 50, "literacy": 0, "knowledge": 0, "religiousness": 0})
	other_person.ambition = &""
	other_person.father_id = -1
	other_person.mother_id = -1
	other["society"].assign_job(1, &"farmer")
	(other["behaviour"] as BehaviourManager).set_mode(1, &"FREE")
	other["society"].process_season("SPRING", 1)
	check(other_person.job_id == &"woodcutter", "the same seed and inputs give the same free job choice")
	check(summary.get("population", 0) > 0, "season settled")
	free_world(other)
	free_world(world)


# ------------------------------------------------------------------ 8. energy, spirit, free time

func test_energy_spirit_free_time() -> void:
	var world := make_world(13)
	var society: PopulationManager = world["society"]
	var behaviour: BehaviourManager = world["behaviour"]
	society.assign_job(1, &"woodcutter")
	give_tool(society, 1, 1, &"tool_axe")
	var person: PersonData = society.persons[1]
	check(person.energy == 100.0 and person.spirit == PopulationManager.START_SATISFACTION,
		"people start rested (100) with spirit from household satisfaction")
	run_day(world, 0.0, 80.0)
	check(person.energy < 90.0 and person.energy > 60.0, "work drains energy during the day (%.1f at 80 s)" % person.energy)
	run_day(world, 80.0, 180.0)
	check(absf(person.energy - 100.0) < 0.001, "meals, rest and sleep restore energy to 100 (%.1f)" % person.energy)
	# Low energy: free time is rest instead of other activities.
	society.has_church = true
	person.attributes["religiousness"] = 100
	person.energy = 5.0
	run_day(world, 140.0, 150.0)
	check(person.free_choice == &"rest" and person.current_activity == &"RESTING"
		and person.activity_reason.contains("resting"), "below 20 energy the person rests in free time")
	# Free choice is one activity per day (not re-rolled every decision).
	person.energy = 100.0
	person.free_choice = &""
	run_day(world, 150.0, 155.0)
	var chosen: StringName = person.free_choice
	check(chosen == &"church" and person.current_activity == &"WORSHIP" and person.activity_layer == &"FREE",
		"devout person with a church chooses worship in free time (%s)" % String(chosen))
	run_day(world, 155.0, 158.0)
	check(person.free_choice == chosen, "the free-time choice stays the same for the whole day")
	# School open and intellect 100: reading wins.
	society.has_church = false
	society.has_school = true
	person.attributes["religiousness"] = 0
	person.attributes["intellect"] = 100
	person.free_choice = &""
	run_day(world, 140.0, 146.0)
	run_day(world, 146.0, 147.0)
	check(person.free_choice == &"reading" and person.current_activity == &"STUDYING",
		"a bright person with a school reads in free time")
	# Children play, study or help at home.
	var child := PersonData.new()
	child.id = 950
	child.name = "Child"
	child.age = 10
	child.household_id = 1
	set_attrs(child, {"strength": 20, "speed": 0, "technical": 0, "intellect": 100,
		"resilience": 50, "literacy": 0, "knowledge": 0, "religiousness": 0})
	society.persons[child.id] = child
	society.households[1].member_ids.append(child.id)
	var child_choice := BehaviourRules.choose_free_activity(child,
		{"school_open": true, "church_open": false, "has_children": false, "has_family": true, "household_coins": 0})
	check(child_choice["id"] == &"study" and child_choice["state"] == &"STUDYING", "a child with a school studies")
	child_choice = BehaviourRules.choose_free_activity(child,
		{"school_open": false, "church_open": false, "has_children": false, "has_family": true, "household_coins": 0})
	check(child_choice["id"] == &"play" and child_choice["state"] == &"SOCIALIZING", "without a school a child plays")
	society.persons.erase(child.id)
	society.households[1].member_ids.erase(child.id)
	# Spirit drifts toward household satisfaction and never changes production.
	person.spirit = 50.0
	society.households[1].satisfaction = 90.0
	behaviour.on_season_ended("SPRING", {})
	check(absf(person.spirit - 55.0) < 0.001, "spirit drifts 5 toward household satisfaction (%.1f)" % person.spirit)
	var a := make_world(14)
	var b := make_world(14)
	for world_ref in [a, b]:
		var s: PopulationManager = world_ref["society"]
		s.assign_job(1, &"woodcutter")
		give_tool(s, 1, 1, &"tool_axe")
		s.households[1].stock = {"food": 40.0, "wood": 10.0, "stone": 0.0}
		s.households[2].stock = {"food": 40.0, "wood": 10.0, "stone": 0.0}
	(a["society"].persons[1] as PersonData).spirit = 0.0
	(b["society"].persons[1] as PersonData).spirit = 100.0
	var sum_a: Dictionary = a["society"].process_season("SPRING", 1)
	var sum_b: Dictionary = b["society"].process_season("SPRING", 1)
	check(absf(float(sum_a["production"].get("wood", 0.0)) - float(sum_b["production"].get("wood", 0.0))) < 0.0001,
		"spirit does not change production (satisfaction is not counted twice)")
	free_world(a)
	free_world(b)
	free_world(world)


# ------------------------------------------------------------------ 9. chronicle, ambitions, names

func test_chronicle_ambitions_names() -> void:
	var world := make_world(15)
	var society: PopulationManager = world["society"]
	var behaviour: BehaviourManager = world["behaviour"]
	var person: PersonData = society.persons[1]
	society.assign_job(1, &"farmer")
	var last: Dictionary = person.chronicle[person.chronicle.size() - 1]
	check(str(last["type"]) == "job" and str(last["text"]).contains("Farmer"), "job changes enter the chronicle")
	check(society.village_chronicle.size() >= 1 and str(society.village_chronicle[society.village_chronicle.size() - 1]["type"]) == "job",
		"the village chronicle records the same event")
	# Birth and death entries.
	var summary: Dictionary = {}
	var mother: PersonData = society.persons[2]
	society._give_birth(mother, summary)
	var child: PersonData = society.persons[society.next_person_id - 1]
	check(child.chronicle.size() >= 1 and str(child.chronicle[0]["type"]) == "birth", "a birth enters the child's chronicle")
	check(str(society.village_chronicle[society.village_chronicle.size() - 1]["type"]) == "birth", "a birth enters the village chronicle")
	var dying: PersonData = society.persons[7]
	society._kill_person(dying, summary)
	check(str(dying.chronicle[dying.chronicle.size() - 1]["type"]) == "death", "a death enters the person's chronicle")
	# Chronicle caps: 40 per person with a count of older entries, 200 for the village.
	for i in 60:
		society.record_chronicle(1, "test", "entry %d" % i)
	check(person.chronicle.size() == 40, "a person keeps the latest 40 chronicle entries")
	check(person.chronicle_older >= 20, "older entries are counted (%d)" % person.chronicle_older)
	for i in 260:
		society.record_chronicle(-1, "test", "village %d" % i)
	check(society.village_chronicle.size() == 200, "the village keeps the latest 200 chronicle entries")
	# Ambitions: one per adult, none for children.
	behaviour.ensure_ambition(person)
	check(BehaviourRules.AMBITIONS.has(person.ambition), "an adult has one of the three ambitions (%s)" % String(person.ambition))
	var minor := PersonData.new()
	minor.id = 960
	minor.name = "Minor"
	minor.age = 9
	minor.household_id = 1
	society.persons[minor.id] = minor
	behaviour.ensure_ambition(minor)
	check(minor.ambition == &"", "children have no ambition yet")
	society.persons.erase(minor.id)
	# Master a craft: skill 80 grants the ambition, +15 spirit, a title and chronicle entries.
	person.ambition = BehaviourRules.AMBITION_MASTER_CRAFT
	person.ambition_job = &"farmer"
	person.ambition_done = false
	person.spirit = 60.0
	person.skills[&"farmer"] = 80.0
	var grant_summary: Dictionary = {}
	behaviour._grant_ambition(person, grant_summary)
	check(person.ambition_done, "mastering the craft at skill 80 grants the ambition")
	check(absf(person.spirit - 75.0) < 0.001, "granting an ambition gives +15 spirit (%.1f)" % person.spirit)
	check(int(grant_summary.get("ambitions_granted", 0)) == 1, "the season summary counts granted ambitions")
	check(person.titles.has("the Farmer"), "mastering a craft earns the name 'the Farmer'")
	var has_ambition_entry := false
	var has_title_entry := false
	for entry in person.chronicle:
		if str(entry["type"]) == "ambition":
			has_ambition_entry = true
		if str(entry["type"]) == "title":
			has_title_entry = true
	check(has_ambition_entry and has_title_entry, "ambition and earned name are written to the chronicle")
	# The season settlement grants a fulfilled ambition on its own.
	person.ambition = BehaviourRules.AMBITION_MASTER_CRAFT
	person.ambition_job = &"farmer"
	person.ambition_done = false
	var season_summary: Dictionary = society.process_season("SPRING", 1)
	check(person.ambition_done and int(season_summary.get("ambitions_granted", 0)) >= 1,
		"the season settlement grants a fulfilled ambition")
	# Own a house: a founder without parents in the household is the lowest-id adult.
	person.ambition = BehaviourRules.AMBITION_OWN_HOUSE
	person.ambition_done = false
	behaviour.on_season_ended("SPRING", {})
	check(person.ambition_done, "owning a house grants the ambition for a household head")
	# Send a child to school: needs a school and a child aged 6-17.
	person.ambition = BehaviourRules.AMBITION_SEND_CHILD_SCHOOL
	person.ambition_done = false
	society.has_school = false
	behaviour.on_season_ended("SUMMER", {})
	check(not person.ambition_done, "send a child to school needs a school")
	society.has_school = true
	var kid: PersonData = society.children_of(person.id)[0] if society.children_of(person.id).size() > 0 else null
	if kid == null:
		kid = PersonData.new()
		kid.id = 961
		kid.name = "Kid"
		kid.age = 10
		kid.father_id = person.id
		kid.mother_id = society.persons[2].id
		kid.household_id = 1
		society.persons[kid.id] = kid
		society.households[1].member_ids.append(kid.id)
	kid.age = 10
	behaviour.on_season_ended("AUTUMN", {})
	check(person.ambition_done, "send a child to school is granted with a school and a school-age child")
	# Earned names at skill 90 and title de-duplication.
	var smith: PersonData = society.persons[3]
	society.assign_job(3, &"quarryman")
	smith.skills[&"quarryman"] = 89.5
	smith.attributes["intellect"] = 50
	society._update_person_learning(smith)
	check(smith.titles.has("the Quarryman"), "reaching skill 90 earns the name 'the Quarryman'")
	check(not society.award_title(3, "the Quarryman"), "a title is never awarded twice")
	check(society.award_title(3, "Wolfslayer"), "a deed title can be awarded")
	check(smith.titles.size() == 2, "titles accumulate without duplicates")
	# Master and apprentice: a youth with a master in the trade learns twice as fast.
	var youth := PersonData.new()
	youth.id = 962
	youth.name = "Youth"
	youth.age = 16
	youth.household_id = 1
	youth.father_id = 1
	youth.mother_id = 2
	set_attrs(youth, {"strength": 50, "speed": 50, "technical": 50, "intellect": 50,
		"resilience": 50, "literacy": 0, "knowledge": 0, "religiousness": 0})
	society.persons[youth.id] = youth
	society.households[1].member_ids.append(youth.id)
	society.assign_job(youth.id, &"farmer")
	youth.skills[&"farmer"] = 10.0
	var expected_gain := (2.0 + 50.0 / 25.0) * 2.0
	society._update_person_learning(youth)
	check(absf(float(youth.skills[&"farmer"]) - (10.0 + expected_gain)) < 0.001,
		"a youth with a parent in the trade learns twice as fast (%.1f)" % float(youth.skills[&"farmer"]))
	society.persons.erase(youth.id)
	society.households[1].member_ids.erase(youth.id)
	free_world(world)


# ------------------------------------------------------------------ 10. save / load

func test_save_load() -> void:
	var world := make_world(16)
	var society: PopulationManager = world["society"]
	var behaviour: BehaviourManager = world["behaviour"]
	society.assign_job(1, &"woodcutter")
	society.assign_job(2, &"farmer")
	give_tool(society, 1, 1, &"tool_axe")
	give_tool(society, 1, 2, &"tool_hoe")
	run_day(world, 0.0, 55.0)
	behaviour.set_danger(3, "boar")
	behaviour.issue_command(4, {"type": "hold"})
	behaviour.set_mode(5, &"FREE")
	behaviour.decide_all(55.0)
	var p1: PersonData = society.persons[1]
	p1.energy = 42.5
	p1.spirit = 66.0
	p1.lost_work_seconds = 7.5
	p1.ambition = BehaviourRules.AMBITION_MASTER_CRAFT
	p1.ambition_job = &"woodcutter"
	p1.titles.append("the Woodcutter")
	behaviour.reports.append({"season": society.day_label, "person_id": 1, "step": "chop",
		"reason": "missing tool: Axe", "message": "test"})
	var payload := JSON.stringify({"society": society.to_dict(), "behaviour": behaviour.to_dict()})
	var parsed: Dictionary = JSON.parse_string(payload)

	var loaded := PopulationManager.new()
	loaded.setup(16, true)
	loaded.from_dict(parsed["society"])
	var loaded_behaviour := BehaviourManager.new()
	loaded_behaviour.setup(loaded, 16)
	loaded.attach_behaviour(loaded_behaviour)
	loaded_behaviour.from_dict(parsed["behaviour"])
	var lp1: PersonData = loaded.persons[1]
	check(lp1.mode == p1.mode and lp1.previous_mode == p1.previous_mode, "save/load keeps the control mode")
	check(lp1.activity_reason == p1.activity_reason and lp1.activity_layer == p1.activity_layer,
		"save/load keeps the activity reason and layer")
	check(lp1.chain_step == p1.chain_step and lp1.chain_clip == p1.chain_clip and lp1.chain_job == p1.chain_job,
		"save/load keeps the chain step and clip")
	check(absf(lp1.energy - 42.5) < 0.001 and absf(lp1.spirit - 66.0) < 0.001, "save/load keeps energy and spirit")
	check(absf(lp1.lost_work_seconds - 7.5) < 0.001, "save/load keeps lost work time")
	check(lp1.ambition == &"master_craft" and lp1.ambition_job == &"woodcutter" and lp1.titles.has("the Woodcutter"),
		"save/load keeps ambition and titles")
	check(lp1.chronicle.size() == p1.chronicle.size() and lp1.former_jobs.size() == p1.former_jobs.size(),
		"save/load keeps the chronicle and former jobs")
	check((loaded.persons[4] as PersonData).command.get("type", "") == "hold"
		and (loaded.persons[4] as PersonData).mode == &"COMMAND", "save/load keeps an active order")
	check((loaded.persons[5] as PersonData).mode == &"FREE", "save/load keeps Free mode")
	check(loaded_behaviour.danger.has(3) and str(loaded_behaviour.danger[3]) == "boar", "save/load keeps danger")
	check(loaded_behaviour.rng.state == behaviour.rng.state, "save/load keeps the behaviour RNG state")
	check(loaded_behaviour.reports.size() == behaviour.reports.size(), "save/load keeps blocked reports")
	# Continuing both worlds gives the same results.
	run_day(world, 55.0, 180.0)
	var lw := {"society": loaded, "behaviour": loaded_behaviour}
	run_day(lw, 55.0, 180.0)
	var same := true
	for person_id in [1, 2, 3, 4, 5, 6, 7, 8]:
		var a: PersonData = society.persons[person_id]
		var b: PersonData = loaded.persons[person_id]
		if a.current_activity != b.current_activity or a.chain_step != b.chain_step \
				or absf(a.lost_work_seconds - b.lost_work_seconds) > 0.001 or absf(a.energy - b.energy) > 0.001:
			same = false
			print("  differs person ", person_id, ": ", a.current_activity, "/", a.lost_work_seconds, " vs ",
				b.current_activity, "/", b.lost_work_seconds)
	check(same, "continuing after load gives the same activities, chain steps, energy and lost time")
	var sum_a: Dictionary = society.process_season("SPRING", 1)
	var sum_b: Dictionary = loaded.process_season("SPRING", 1)
	check(sum_a["production"] == sum_b["production"] and sum_a["treasury"] == sum_b["treasury"],
		"continuing after load gives the same production and treasury")
	free_world(world)
	free_world(lw)


func _init() -> void:
	test_chain_data()
	test_every_chain_completes()
	test_blocked_recovery()
	test_interrupt_and_work_share()
	test_animations_off()
	test_modes_and_priorities()
	test_free_job_choice()
	test_energy_spirit_free_time()
	test_chronicle_ambitions_names()
	test_save_load()
	print("RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
