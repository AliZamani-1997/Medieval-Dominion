# Medieval Dominion — Character Behaviour System

Rules for how people live, work, obey, fight and train. All numbers are starting values and belong in `Resource` files.

This document extends the Society, Soldier, Equipment and Closed Economy documents. It does not replace their ownership of data. `Medieval_Dominion_Design_Decisions.md` still wins.

---

## 1. Principles

1. **The player sets intentions; people carry them out.** No need to click every step.
2. **One person, one identity.** Farmer, father and soldier are the same `PersonData`.
3. **Behaviour never creates goods.** Animations show work; the Society formula produces the output.
4. **Every action has a reason** that the player can read ("Going home: exhausted").
5. **Deterministic.** Same seed and same orders give the same results.

---

## 2. Control modes

| Mode | Who picks the job | Who picks daily actions | Use |
|---|---|---|---|
| **Assigned** (default) | Player | The person | Normal management |
| **Free** | The person | The person | Let the village run itself |
| **Command** (temporary) | — | Player | Moving, defending, fighting |

- The mode can be set for one person, a selection, a job group or the whole village.
- Command mode ends with **Stand down**, and the previous mode returns.
- A player order never overrides danger or serious injury.

### 2.1 Choosing a job in Free mode

Once per season:

```text
score = 0.40 × aptitude_fit      (0..1, job attributes)
      + 0.30 × village_need      (0..1, how far stock is below reserve)
      + 0.15 × family_trade      (1 if a parent holds or held this job)
      + 0.15 × ambition_match    (1 if it serves the personal ambition)
```

Change job only if the new score is at least 0.15 higher and a workplace has a free place. Professional soldier is never self-selected, because it costs a wage.

---

## 3. What a person does at any moment

The highest rule that applies wins.

| Priority | Layer | Examples |
|---|---|---|
| 1 | Danger | Attack, fire: fight, flee or shelter |
| 2 | Health | Health below 25, serious illness: go home or to the healer |
| 3 | Player command | Move, hold, attack, stand down |
| 4 | Daily schedule | Meal, job chain, home, sleep |
| 5 | Free choice | Inside the free block only |

**One day = one season = 180 s at 1×**

| Time (s) | Block |
|---|---|
| 0–20 | Wake and breakfast |
| 20–80 | Travel and work |
| 80–100 | Midday meal |
| 100–140 | Work |
| 140–160 | Home and free time |
| 160–180 | Sleep |

**Interruptions:** finish the current short step unless in danger. Put carried goods down at the nearest storage. Save the chain step and resume it later.

### 3.1 Work share

Scheduled work is 100 s per day. Time lost to fighting, drill, sickness or refusal reduces output:

```text
work_share = 1 − lost_seconds / 100
output     = Society formula × work_share
```

Walking to work and normal breaks do not count as lost.

### 3.2 Personal states

| State | Range | Changes | Effect |
|---|---|---|---|
| Energy | 0–100 | Falls with work, drill, combat; sleep restores it | Below 20: rests instead of free activities |
| Spirit | 0–100 | Starts from household satisfaction, plus memories | Combat morale and free choices only |

Spirit does not change production, so satisfaction is not counted twice.

### 3.3 Free time

One activity per day, chosen by score: family, a friend, church (religiousness), market, reading at school (intellect), self-practice, or rest (low energy). Children play, study or help at home.

---

## 4. Job behaviour chains

Clip names match `medieval_character.py`.

| Job | Chain (animation) | If blocked |
|---|---|---|
| Farmer, spring | Fetch tool → `HOE` → `SOW` → return tool | No seed or tool: report, repair fences |
| Farmer, summer | `HOE` weeds → `DIG` water channel | Help a neighbour field |
| Farmer, autumn | `HARVEST` / `SCYTHE` → `CARRY` to store | Store full: stack at field edge, warn player |
| Farmer, winter | `BUILD` repairs → tend animals | Stay near home |
| Woodcutter | Pick tree → `CHOP` → `SAW` at sawmill → `CARRY` | No tree in range: warn player |
| Quarryman, miner | `MINE` → `CARRY` → stonecutter or store | Site depleted: ask for a new job |
| Builder | Collect materials → `CARRY` → `BUILD` | Missing materials: list them on the site |
| Miller | Fetch grain → work mill (`CARRY`) → store flour | No grain: maintain the mill |
| Baker | Fetch flour and wood → `COOK` → `CARRY` to market | Missing input: show which one |
| Blacksmith | Fetch ore and fuel → `SMITH` → store item | No order: repair worn tools |
| Hunter | `SNEAK` → `SHOOT_BOW` → `SKIN` → `CARRY` | Low arrows or danger: return |
| Guard | Patrol points → `GUARD` | Sees danger: ring the bell |
| Teacher | Go to school → `TALK` with pupils | No pupils: study |
| Healer | Gather herbs → visit sick (`TALK`) → `COOK` remedy | No patients: tend herb beds |
| Priest | `PRAY` → visit households → funerals, weddings | Church closed: pray at home |
| Merchant | Stock stall → `TALK` (sell) → record coins | Nothing to sell: travel to collect goods |

Sleeping people stay inside the house; eating uses `SIT` until an eating clip exists.

### 4.1 Data

```gdscript
class_name JobStep extends Resource
@export var id: StringName
@export var target: StringName          # workplace, tool_store, storage, home
@export var clip: StringName
@export var seconds: float
@export var needs_item: StringName
@export_flags("Spring", "Summer", "Autumn", "Winter") var seasons := 15
@export var on_blocked: StringName = &"wait"   # wait, fallback, report
```

A `JobChain` resource holds `job_id` and an ordered array of steps. Adding a job means adding data, not a new script.

### 4.2 Decision loop

```gdscript
func choose_activity(p: PersonData) -> Activity:
    if threats.near(p): return combat.fight_flee_or_shelter(p)
    if p.health < 25 or p.is_seriously_ill(): return care.rest(p)
    if p.command != null: return p.command
    if clock.block() == DayBlock.FREE: return leisure.best_for(p)
    return schedule.activity_for(p, clock.block())   # meals, job chain, sleep
```

Each person decides every 0.5 s, spread across frames. Alarms force an immediate decision.

---

## 5. Call to arms: any adult can become a soldier

The player rings the **village bell** or selects people and presses **To arms**.

### 5.1 Who can answer

| Person | Result |
|---|---|
| Adult 18–54, health 40 or more | Fights |
| Adult 55 or older | Defends only near home |
| Child or youth under 18, pregnant, seriously ill or wounded | Never fights; goes to shelter |

Optional policy: keep one parent of young children at home.

### 5.2 Flow

```text
Bell → stop work → (choose) fight now with what is in hand
                 → or fetch gear from home or armoury → rally point
Fight → Stand down → return government gear → treat wounded → resume job
```

- The status change is instant. Fetching and putting on gear takes travel time plus 2–8 s.
- This is militia mobilisation from the Soldier System, approved automatically by a standing emergency policy.
- Private gear stays private. Government gear is lent and returned.
- Militia lose work share, and are compensated by the configured policy.
- Professional soldiers are a permanent job with wages and are always ready.

### 5.3 Items decide the fighting role

| Carried | Role |
|---|---|
| Bow or crossbow | Archer |
| Javelin | Skirmisher |
| Spear or halberd | Spearman |
| Sword, axe, mace or flail with shield | Shield fighter |
| Greatsword, or one-handed weapon without shield | Assault fighter |
| Work tool or nothing | Militia |

A role is not a permanent class. Change the items and the role changes.

### 5.4 Weapons

| Weapon | Damage | Reach / range (m) | Seconds per attack | Clip | Special |
|---|---|---|---|---|---|
| Fists | 5 | 0.7 | 1.2 | `SLASH` | |
| Work tool | 10 | 1.3 | 1.6 | `OVERHEAD` | |
| Dagger | 10 | 0.8 | 0.9 | `SLASH` | |
| Sword | 18 | 1.2 | 1.2 | `SLASH` | |
| Axe | 20 | 1.1 | 1.4 | `OVERHEAD` | |
| Mace | 17 | 1.1 | 1.4 | `OVERHEAD` | Ignores 30% of armour |
| Flail | 19 | 1.3 | 1.7 | `OVERHEAD` | Halves shield block |
| Spear | 16 | 2.2 | 1.4 | `THRUST` | ×1.5 against charging animals |
| Halberd | 24 | 2.2 | 1.9 | `OVERHEAD` | Two hands |
| Greatsword | 28 | 1.6 | 2.0 | `SLASH` | Two hands |
| Javelin | 20 | 18 | 2.5 | `THROW` | 3 carried |
| Bow | 14 | 30 | 2.5 | `SHOOT_BOW` | 20 arrows |
| Crossbow | 24 | 28 | 4.5 | `SHOOT_CROSSBOW` | Ignores 30% of armour; 16 bolts |

| Shield | Block | Speed penalty |
|---|---|---|
| Buckler | 15% | 0% |
| Round | 25% | 3% |
| Heater | 28% | 3% |
| Kite | 35% | 6% |
| Tower | 45% (65% against missiles) | 12% |

| Body armour | Protection | Speed penalty |
|---|---|---|
| None | 0% | 0% |
| Gambeson | 15% | 2% |
| Leather | 20% | 3% |
| Brigandine | 35% | 7% |
| Chainmail | 40% | 10% |
| Scale | 45% | 12% |
| Plate | 55% | 16% |

A helmet adds 8% protection and 1% penalty. Total protection is capped at 65%.

### 5.5 Combat formulas

```text
hit chance = clamp(0.65 + (attacker_skill − defender_skill) / 200, 0.15, 0.95)
block      = shield_block × (0.5 + defence_skill / 200)          (front only)
damage     = weapon × (0.7 + strength / 167) × quality × condition
             × (1 − protection) × (1 − resilience / 500)
move speed = base × (0.8 + speed / 250) × (1 − gear penalties)
```

Damage lowers the person's normal health (0–100). There is no second health bar. Archers use Archery skill; others use Melee.

### 5.6 Morale

Start: `40 + 0.3 × spirit + 0.2 × discipline`.

| Event | Change |
|---|---|
| Ally falls nearby | −10 |
| Own health below 40 | −10 |
| Outnumbered two to one | −15 |
| Leader within 10 m | +10 |
| Defending own home or family | +15 |

Below 25 the person flees to shelter. They can rally after 10 s near a leader.

### 5.7 Falling, wounds, death

- At health 0 a person is **down**, not dead.
- After the fight: death chance 35%, −20 with a healer in the village, −10 with body armour, never below 5%.
- Survivors return with 10 health and recover over 1–2 seasons.
- 20% of them keep a scar: −5 to one physical attribute, +5 discipline.
- Death is recorded by Society; family, inheritance and gear follow their own systems.

### 5.8 Orders

- **Orders:** move, attack, hold, follow, guard a place, retreat, stand down.
- **Stances:** aggressive, defensive, hold ground, avoid.
- **Squads:** 4–12 people; the best leader commands.
- **Formations:** line; shield wall (+15% block, −40% speed); loose (−25% missile hits).

This is small-scale defence against wolves, boar and bandits. Sieges and large campaigns are not designed here.

---

## 6. Military training

The guard buildings are the training grounds.

| Guard building | Places | Skill cap | Cost per trainee (coins per season) |
|---|---|---|---|
| L1 watch platform | 2 | 30 | 10 |
| L2 watchtower | 4 | 60 | 20 |
| L3 keep | 8 | 90 | 30 |

| Course | Improves |
|---|---|
| Melee | Hit chance with hand weapons |
| Archery | Hit chance with bow and crossbow |
| Defence | Blocking and avoiding hits |
| Conditioning | Strength or speed (limits in section 12) |
| Discipline | Morale and obedience |
| Leadership | Squad command |
| Field care | Lowers death chance of nearby wounded |

```text
gain = 20 × (0.5 + intellect / 100) × (1 − skill / cap)
```

- A course lasts one season. A militia trainee keeps half their work share.
- To train above skill 30, an instructor whose skill is higher than the trainee’s is needed.
- Unused skill drops 2 per season after 4 idle seasons, but never below half its peak.
- **Drill day** (optional policy): all militia gain 3 skill and lose 0.2 work share that season.
- Children and youths receive no military training.

---

## 7. Creative systems

Build the first five early; they are cheap and give the village a memory.

| Feature | Rule | Reward |
|---|---|---|
| **Life chronicle** | Births, marriages, jobs, battles and deaths are logged per person and for the village | The village writes its own history |
| **Village bell** | One button, three signals: alarm, fire, gathering | Readable, dramatic control |
| **Master and apprentice** | A youth paired with a parent or master learns twice as fast | Family trades appear over generations |
| **Personal ambition** | Each adult has one wish: own a house, master a craft, send a child to school | Granting it: +15 spirit and a chronicle entry |
| **Earned names** | "Wolfslayer", "the Builder" after notable deeds | Players remember individuals |
| Friendships and rivalries | Shared work builds bonds, at most 5 per person | Friend nearby +5 morale, rival −5 |
| Heirlooms | A weapon that survives a battle gets a name and can be inherited | +10 morale for a descendant |
| Veterans' tales | Old soldiers tell stories in the evening | Listening adults +2 discipline |
| Memorial and mourning | The dead get a grave by the church; family mourns one season | Funerals bring the village together |
| Harvest festival | Autumn, if food is above reserve; food is really consumed | Household satisfaction bonus |
| Weather habits | Rain sends people indoors; winter gathers families at the hearth | A living world |

---

## 8. Player interface

- **Character card:** portrait, mode, job, current action and reason, energy, spirit, health, gear, skills, ambition, chronicle.
- **Village panel:** filter by job, mode or health; assign in bulk.
- **Alerts:** idle worker, blocked chain, danger, wounded, ambition ready.
- **Armoury panel:** equipment templates and who is missing what.

## 9. Performance and saving

- Near people animate; distant people update state and work share only.
- Keep the latest 40 chronicle entries per person and summarise older ones.
- Save born and earned attributes, idle seasons, last growth season, mode, activity, chain step, command, lost work time, skills, bonds, ambition and titles.
- Military skills live in the soldier service profile and stay there after stand down.

---

## 10. Build order and tests

| Roadmap stage | Build |
|---|---|
| S3 | Modes, priorities, schedule, job chains |
| S5 | Apprenticeship, ambitions |
| S6 | Bell, chronicle, earned names |
| S9 | Hunter chain, animal threats |
| S11 | Call to arms, items, combat, training, squads |

Tests:

- [ ] Every job chain completes, and recovers from a missing tool, input or storage.
- [ ] Turning animations off does not change economic results.
- [ ] Interrupted workers resume, and output drops only by the lost share.
- [ ] No child, youth or pregnant person can be mobilised.
- [ ] Call to arms and stand down ten times: no duplicated person or item.
- [ ] Changing carried items changes role and combat values.
- [ ] Training never passes the building cap.
- [ ] Save and load during a fight restores orders, health and morale.

**Asset need:** so that a villager can visibly arm, weapons, shields, armour and tools must be separate parts attachable in Godot. Check whether `medieval_character.py` already exports them that way. Sleep and eating clips can be added later.

---

## 11. Age and physical power

Strength, speed and resilience follow a normal (bell) curve that peaks at 35. Technical aptitude, intellect, literacy and knowledge do not decline.

```text
effective = (born + earned) × age_curve(age)
age_curve = 0.40 + 0.60 × exp(−(age − 35)² / (2σ²))
σ: strength 18, speed 16, resilience 22
under 18: age_curve(18) × (0.4 + 0.6 × age / 18)
```

| Age | 18 | 25 | 30 | 35 | 40 | 45 | 55 | 65 | 70 |
|---|---|---|---|---|---|---|---|---|---|
| Strength | 78% | 91% | 98% | 100% | 98% | 91% | 72% | 55% | 49% |
| Speed | 74% | 89% | 97% | 100% | 97% | 89% | 67% | 50% | 45% |
| Resilience | 85% | 94% | 98% | 100% | 98% | 94% | 80% | 64% | 57% |

- `born` and `earned` are stored; `effective` is calculated when read.
- Job aptitude, walking speed, combat damage and wound resistance use `effective`.
- Children inherit from their parents' **born** values only, never from training or age.
- This replaces the old "elder works at 70%" factor, so age is not counted twice. The youth apprentice factor of 0.5 stays.
- Current health is separate and does not follow this curve.

**Balance note:** founders aged 18–25 now have 74–94% of their peak physical power, so early output is lower than before. Run the first-year fixture with all factors forced to 1.0, then tune base output by simulation.

## 12. Growth through work and combat

Gains are applied once, at season end, from what the person really did.

| Activity | Strength | Speed | Resilience | Technical | Intellect |
|---|---|---|---|---|---|
| Farmer | 1.0 | 0.6 | 0.8 | | |
| Woodcutter | 1.4 | 0.6 | 0.6 | | |
| Quarryman | 1.6 | | 0.8 | 0.3 | |
| Miner | 1.4 | | 1.0 | | |
| Builder | 1.0 | | | 1.0 | |
| Blacksmith | 1.0 | | | 1.2 | |
| Miller, baker | | 0.6 | | 1.2 | |
| Hunter | | 1.2 | 0.8 | 0.3 | |
| Guard | 0.8 | 1.0 | 0.6 | | |
| Teacher | | | | | 0.8 |
| Healer | | | | 0.6 | 0.6 |
| Priest | | | | | 0.6 |
| Merchant | | 0.3 | | | 0.8 |
| Melee fight | 1.5 | 1.0 | 1.0 | | |
| Missile fight | 0.8 | 0.5 | | 1.0 | |

```text
gain = table value × work_share × (1 − earned / 20)
physical, after age 35: × age_curve(age)
mental:                 × (0.5 + intellect / 100)
```

- `earned` is capped at 20 per attribute, shared by work, combat and training; `born + earned` never passes 100.
- Literacy, knowledge and job skill keep their Society System rules. Teacher and merchant also gain +1 and +0.6 literacy; healer gains +1 knowledge.
- **Combat:** awarded at most once per season, only if damage was exchanged. Melee fighters also gain Melee +4 and Defence +3; missile fighters gain Archery +4; everyone gains discipline +2.
- **Training:** Melee gives strength 1 and speed 0.5; Archery gives technical 1 and strength 0.5; Conditioning gives resilience 1 plus 2 to strength or speed; Defence gives resilience 1.
- **Use it or lose it (optional):** after 4 idle seasons an earned physical bonus drops 0.5 per season, never below half its peak.

**Example:** strength born 60, never trained, compared with a woodcutter from age 18.

| Age | 18 | 25 | 35 | 45 | 55 | 65 |
|---|---|---|---|---|---|---|
| Untrained | 47 | 55 | 60 | 55 | 43 | 33 |
| Woodcutter | 47 | 62 | 74 | 71 | 57 | 43 |

### 12.1 Reference code

Tested headless in Godot 4.5.

```gdscript
class_name AttributeCalculator
extends RefCounted

const PEAK := 35.0
const FLOOR := 0.40
const SPREAD := {"strength": 18.0, "speed": 16.0, "resilience": 22.0}
const EARNED_CAP := 20.0

static func age_curve(attribute: String, age: int) -> float:
    if not SPREAD.has(attribute):
        return 1.0                      # mental attributes do not age
    var at := maxf(age, 18.0)
    var bell := exp(-pow(at - PEAK, 2) / (2.0 * pow(SPREAD[attribute], 2)))
    var value := FLOOR + (1.0 - FLOOR) * bell
    if age < 18:                        # children are still growing
        value *= 0.4 + 0.6 * age / 18.0
    return value

static func effective(attribute: String, born: float, earned: float, age: int) -> int:
    return clampi(roundi(minf(born + earned, 100.0) * age_curve(attribute, age)), 0, 100)

static func gain(attribute: String, base: float, earned: float, age: int,
        work_share: float, intellect: float) -> float:
    var rate := base * work_share * maxf(0.0, 1.0 - earned / EARNED_CAP)
    if SPREAD.has(attribute):
        if age > PEAK:                  # the body adapts more slowly after the peak
            rate *= age_curve(attribute, age)
    else:
        rate *= 0.5 + intellect / 100.0
    return rate
```

Tests:

- [ ] The curve peaks at 35 and matches the table above.
- [ ] A season's gain is applied once, including after save and load.
- [ ] Earned values never pass 20 and do not affect inheritance.
