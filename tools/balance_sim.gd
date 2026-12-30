extends SceneTree
## S14 balance pass: headless long simulation with the simple auto-player (assign jobs, pair
## adults, build houses) over the full season loop (society, weather, animals, challenges).
## Prints per-seed summary and trend lines so balance can be reviewed without a GUI.
## Usage:
##   godot --headless --path . --script res://tools/balance_sim.gd -- [seasons 200] [seeds 11,12,13] [challenges on|off]
## The auto-player never answers challenges, so `challenges off` isolates the society economy
## (the same run the S5 gate uses) while `on` shows how a passive village fares with crises.

const SEASONS: Array[String] = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]

var society: PopulationManager
var weather: WeatherController
var animals: AnimalManager
var challenges: ChallengeManager
var use_challenges: bool = true


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var seasons_count := int(args[0]) if args.size() >= 1 else 200
	var seeds: Array[int] = []
	var seed_text := args[1] if args.size() >= 2 else "11,12,13"
	for part in seed_text.split(",", false):
		seeds.append(int(part))
	use_challenges = not (args.size() >= 3 and args[2] == "off")
	for seed_value in seeds:
		run_seed(seed_value, seasons_count)
	quit(0)


func run_seed(seed_value: int, seasons_count: int) -> void:
	society = PopulationManager.new()
	society.setup(seed_value, true)
	weather = WeatherController.new()
	root.add_child(weather)
	weather.setup(seed_value)
	animals = AnimalManager.new()
	root.add_child(animals)
	animals.setup(society, seed_value, true)
	society.attach_animals(animals)
	if use_challenges:
		challenges = ChallengeManager.new()
		root.add_child(challenges)
		challenges.setup(society, null, weather, animals, seed_value)
	assign_table_jobs()
	var started := Time.get_ticks_msec()
	var peak_population := 0
	var peak_households := 0
	var min_treasury := 100000000
	var births := 0
	var deaths := 0
	var arrivals := 0
	var closed := 0
	var inheritances := 0
	var spoilage := 0.0
	var food_eaten := 0.0
	var wood_burned := 0.0
	var satisfaction_sum := 0.0
	var hunger_sum := 0.0
	var health_sum := 0.0
	var seasons_run := 0
	var game_over_at := ""
	for step in seasons_count:
		var season: String = SEASONS[step % 4]
		var year := 1 + step / 4
		weather.roll_for_season(season, year)
		var summary := society.process_season(season, year)
		animals.process_season(season, year, summary)
		if challenges != null:
			challenges.process_season(season, year, summary)
		seasons_run += 1
		auto_assign_jobs()
		auto_partner()
		peak_population = maxi(peak_population, society.population())
		peak_households = maxi(peak_households, society.households.size())
		min_treasury = mini(min_treasury, society.treasury.balance("treasury"))
		births += int(summary.get("births", 0))
		deaths += int(summary.get("deaths", 0))
		arrivals += int(summary.get("arrivals", 0))
		closed += int(summary.get("closed_households", 0))
		inheritances += int(summary.get("inheritances", 0))
		spoilage += float(summary.get("food_spoiled", 0.0))
		food_eaten += float(summary.get("food_eaten", 0.0))
		wood_burned += float(summary.get("wood_burned", 0.0))
		var qol: Dictionary = society.village_quality_of_life()
		satisfaction_sum += float(qol.get("household_satisfaction", 0.0))
		hunger_sum += float(qol.get("hunger", 0.0))
		health_sum += float(qol.get("health", 0.0))
		if challenges != null and challenges.is_game_over():
			game_over_at = "%d %s (%s)" % [year, season, str(challenges.game_over_category)]
			break
		if (step + 1) % 50 == 0:
			print("TREND seed=%d season=%d pop=%d households=%d treasury=%.2f trader_net=%.2f sat=%.1f hunger=%.1f health=%.1f" % [
				seed_value, step + 1, society.population(), society.households.size(),
				society.treasury.balance("treasury") / 100.0, -society.treasury.balance("trader") / 100.0,
				float(qol.get("household_satisfaction", 0.0)), float(qol.get("hunger", 0.0)),
				float(qol.get("health", 0.0))])
	var elapsed := Time.get_ticks_msec() - started
	var village_coins := society.treasury.total_village_coins()
	print("BALANCE seed=%d challenges=%s seasons=%d ms=%d end_pop=%d peak_pop=%d peak_households=%d end_households=%d births=%d deaths=%d arrivals=%d closed=%d inheritances=%.2f treasury_min=%.2f treasury_end=%.2f trader_net=%.2f village_coins=%.2f avg_sat=%.1f avg_hunger=%.1f avg_health=%.1f spoilage=%.1f food_eaten=%.1f wood_burned=%.1f game_over=%s" % [
		seed_value, "on" if challenges != null else "off", seasons_run, elapsed, society.population(), peak_population, peak_households,
		society.households.size(), births, deaths, arrivals, closed, inheritances / 100.0,
		min_treasury / 100.0, society.treasury.balance("treasury") / 100.0,
		-society.treasury.balance("trader") / 100.0, village_coins / 100.0,
		satisfaction_sum / float(maxi(seasons_run, 1)), hunger_sum / float(maxi(seasons_run, 1)),
		health_sum / float(maxi(seasons_run, 1)), spoilage, food_eaten, wood_burned,
		game_over_at if game_over_at != "" else "none"])
	if challenges != null:
		challenges.queue_free()
	animals.queue_free()
	weather.queue_free()
	society.free()


# ------------------------------------------------------------------ simple auto-player (S5 gate)

func assign_table_jobs() -> void:
	var plan: Array[StringName] = [
		&"woodcutter", &"farmer", &"quarryman", &"farmer",
		&"builder", &"farmer", &"guard", &"farmer",
	]
	for index in plan.size():
		society.assign_job(index + 1, plan[index])


func auto_assign_jobs() -> void:
	var adults: Array[PersonData] = []
	for person in society.persons.values():
		if person.alive and not person.departed and person.age >= PopulationManager.ADULT_AGE:
			adults.append(person)
		elif person.alive and person.job_id != &"":
			society.assign_job(person.id, &"")
	for role in [&"builder", &"guard"]:
		if not society.has_worker(role):
			var best: PersonData = null
			var best_score := -1.0
			for adult in adults:
				if adult.job_id == &"" or adult.job_id == &"farmer":
					var score := SocietyRules.aptitude(adult, society.jobs[role])
					if adult.job_id == &"":
						score += 0.3
					if score > best_score:
						best_score = score
						best = adult
			if best != null:
				society.assign_job(best.id, role)
	for household in society.households.values():
		var members := society.living_members(household)
		var has_farmer := false
		for member in members:
			if member.job_id == &"farmer":
				has_farmer = true
		if has_farmer:
			continue
		var best: PersonData = null
		var best_apt := -1.0
		for member in members:
			if not member.is_adult():
				continue
			if member.job_id == &"" or member.job_id == &"woodcutter" or member.job_id == &"quarryman":
				var apt := SocietyRules.aptitude(member, society.jobs[&"farmer"])
				if apt > best_apt:
					best_apt = apt
					best = member
		if best != null:
			society.assign_job(best.id, &"farmer")
	for role in [&"woodcutter", &"quarryman"]:
		if not society.has_worker(role):
			var best: PersonData = null
			var best_apt := -1.0
			for adult in adults:
				if adult.job_id == &"":
					var apt := SocietyRules.aptitude(adult, society.jobs[role])
					if apt > best_apt:
						best_apt = apt
						best = adult
			if best != null:
				society.assign_job(best.id, role)
	for adult in adults:
		if adult.job_id == &"":
			society.assign_job(adult.id, &"farmer")


func auto_partner() -> void:
	var singles: Array[PersonData] = []
	for person in society.persons.values():
		if person.alive and not person.departed and person.age >= PopulationManager.ADULT_AGE and person.partner_id < 0:
			singles.append(person)
	singles.sort_custom(func(a: PersonData, b: PersonData) -> bool: return a.id < b.id)
	for a in singles:
		if a.partner_id >= 0:
			continue
		for b in singles:
			if b.id == a.id or b.partner_id >= 0 or a.sex == b.sex:
				continue
			var result := society.propose_partnership(a.id, b.id)
			if not bool(result["accepted"]):
				continue
			var house_id := society.build_new_house()
			if house_id >= 0:
				society.leave_parent_home(a.id, house_id)
				society.leave_parent_home(b.id, house_id)
			else:
				var moved := false
				for household in society.households.values():
					if household.id == a.household_id or household.id == b.household_id:
						continue
					if household.member_ids.size() + 2 <= household.capacity():
						society.leave_parent_home(a.id, household.id)
						society.leave_parent_home(b.id, household.id)
						moved = true
						break
				if not moved and society.households.has(a.household_id):
					var target: HouseholdData = society.households[a.household_id]
					if target.member_ids.size() + 1 <= target.capacity():
						society.leave_parent_home(b.id, target.id)
			break
