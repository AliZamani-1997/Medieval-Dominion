---
name: medieval-rule-character-behavior-system
description: "Character Behaviour System rules for Medieval Dominion. Load when implementing or changing how people choose and carry out actions: control modes, priority decision loop, daily schedule and reasons, job behaviour chains, work share, energy and spirit, free time, call to arms and militia, weapons/armour/combat, morale and wounds, military training, age curves and growth through work, chronicle, village bell, ambitions, earned names, or the character card/interface."
agent_created: true
---

# Rule: Character Behaviour System

**Source of truth:** `docs/rules/Medieval_Dominion_Character_Behaviour_System.md`. Read it for tables and exact numbers. Never edit `docs/` without asking the user explicitly.

**Precedence:** `Medieval_Dominion_Design_Decisions.md` wins. This document **extends** the Society, Soldier, Equipment and Closed Economy documents and does not replace their ownership of data. All numbers are starting values and belong in `Resource` files.

## Principles (never break)

1. The player sets intentions; people carry them out (no need to click every step).
2. One person, one identity: farmer, father and soldier are the same `PersonData`.
3. Behaviour never creates goods: animations show work; the Society formula produces output.
4. Every action has a readable reason ("Going home: exhausted").
5. Deterministic: same seed and same orders give the same results.

## Control modes

| Mode | Job picked by | Daily actions picked by |
| --- | --- | --- |
| `ASSIGNED` (default) | Player | Person |
| `FREE` | Person | Person |
| `COMMAND` (temporary) | — | Player |

- Mode can be set for one person, a selection, a job group or the whole village.
- `COMMAND` ends with **Stand down**; the previous mode returns.
- A player order never overrides danger or serious injury.

**Free job choice (once per season):**
`score = 0.40 × aptitude_fit (0..1) + 0.30 × village_need (0..1) + 0.15 × family_trade (0/1) + 0.15 × ambition_match (0/1)`
Change only if the new score is ≥ 0.15 higher **and** the workplace has a free place. Wage jobs (professional soldier) are never self-selected.

## Priority layers (highest wins)

| Priority | Layer | Examples |
| --- | --- | --- |
| 1 | Danger | Attack, fire: fight, flee or shelter |
| 2 | Health | Health below 25, serious illness: go home or to the healer |
| 3 | Player command | Move, hold, attack, stand down; village bell |
| 4 | Daily schedule | Meal, job chain, home, sleep |
| 5 | Free choice | Inside the free block only |

**One day = one season = 180 s at 1×:** 0–20 wake/breakfast, 20–80 travel+work, 80–100 midday meal, 100–140 work, 140–160 home/free time, 160–180 sleep.

**Interruptions:** finish the current short step unless in danger; put carried goods down at the nearest storage; save the chain step and resume it later.

**Work share:** scheduled work is 100 s per day. `work_share = 1 − lost_seconds / 100`; `output = Society formula × work_share`. Walking to work and normal breaks do not count as lost. Fighting, drill, sickness, refusal and blocked waiting do.

**Personal states:** Energy 0–100 (falls with work/drill/combat, sleep restores; below 20 rests instead of free activities). Spirit 0–100 (starts from household satisfaction plus memories; used for combat morale and free choices only — **never changes production**).

**Free time:** one activity per day chosen by score: family, friend, church (religiousness), market, reading at school (intellect), self-practice, rest (low energy). Children play, study or help at home.

## Job chains (data, not scripts)

- `JobStep` resource: `id`, `target` (workplace/tool_store/storage/home/…), `clip`, `seconds`, `needs_item`, `seasons` flags (Spring 1, Summer 2, Autumn 4, Winter 8), `on_blocked` (`wait`, `fallback`, `report`), optional `fallback_step`.
- `JobChain` resource: `job_id` + ordered `steps`. Adding a job means adding data.
- Clip names match `medieval_character.py` (`HOE`, `SOW`, `DIG`, `HARVEST`, `SCYTHE`, `CARRY`, `BUILD`, `CHOP`, `SAW`, `MINE`, `SMITH`, `COOK`, `SNEAK`, `SHOOT_BOW`, `SKIN`, `GUARD`, `TALK`, `PRAY`, `THRUST`, `SLASH`, `OVERHEAD`, `THROW`, `SHOOT_CROSSBOW`).
- Sleeping people stay inside the house; eating uses `SIT` until an eating clip exists.
- Decision loop: each person decides every 0.5 s, spread across frames; alarms force an immediate decision.

## Call to arms, combat, training (S11)

- Bell / **To arms**: adults 18–54 with health ≥ 40 fight; 55+ defend only near home; children/youth, pregnant, seriously ill or wounded never fight (shelter). Optional policy: keep one parent of young children home.
- Flow: Bell → stop work → fight with what is in hand, or fetch gear from home/armoury → rally point → Stand down → return government gear → treat wounded → resume job. Private gear stays private; government gear is lent and returned. Militia lose work share and get the configured compensation. Professional soldiers are a permanent waged job, always ready.
- Role is decided by carried items (bow/crossbow → Archer; javelin → Skirmisher; spear/halberd → Spearman; one-handed weapon with shield → Shield fighter; greatsword or one-handed without shield → Assault fighter; tool/nothing → Militia). Not a permanent class.
- Weapons, shields, body armour and helmet: use the tables in the doc (damage, reach, seconds per attack, clip, special; block and speed penalty; protection and penalty; helmet +8% protection / +1% penalty; total protection capped at 65%).
- `hit = clamp(0.65 + (att_skill − def_skill)/200, 0.15, 0.95)`; `block = shield_block × (0.5 + defence/200)` front only; `damage = weapon × (0.7 + strength/167) × quality × condition × (1 − protection) × (1 − resilience/500)`; `move speed = base × (0.8 + speed/250) × (1 − gear penalties)`; damage lowers the person's normal health (no second health bar); archers use Archery, others Melee.
- Morale starts `40 + 0.3 × spirit + 0.2 × discipline`; events −10 ally falls, −10 own health < 40, −15 outnumbered 2:1, +10 leader within 10 m, +15 defending home/family; below 25 flees to shelter; rally after 10 s near a leader.
- Health 0 = **down**, not dead. After the fight death chance 35% (−20 healer in village, −10 body armour, never below 5%); survivors return with 10 health and recover over 1–2 seasons; 20% keep a scar (−5 one physical attribute, +5 discipline); death is recorded by Society and family/inheritance/gear follow their systems.
- Orders: move, attack, hold, follow, guard a place, retreat, stand down. Stances: aggressive, defensive, hold ground, avoid. Squads 4–12 with the best leader. Formations: line; shield wall (+15% block, −40% speed); loose (−25% missile hits).
- Training at guard buildings: L1 2 places / cap 30 / 10 coins, L2 4 / 60 / 20, L3 8 / 90 / 30. Courses: Melee, Archery, Defence, Conditioning, Discipline, Leadership, Field care. `gain = 20 × (0.5 + intellect/100) × (1 − skill/cap)`; one season per course; militia trainee keeps half work share; above skill 30 needs an instructor with a higher skill; unused skill drops 2/season after 4 idle seasons, never below half its peak; optional drill day: +3 skill, −0.2 work share; no military training for children/youth.

## Creative systems (build the first five early)

Life chronicle (per person and village, latest 40 per person), village bell (alarm, fire, gathering), master and apprentice (youth with parent or master learns twice as fast), personal ambition (own a house, master a craft, send a child to school; granting gives +15 spirit and a chronicle entry), earned names ("Wolfslayer", "the Builder"). Later: friendships/rivalries, heirlooms, veterans' tales, memorial, harvest festival, weather habits.

## Age curve and growth (§11, §12)

- `effective = (born + earned) × age_curve(age)`; `age_curve = 0.40 + 0.60 × exp(−(age − 35)² / (2σ²))`; σ: strength 18, speed 16, resilience 22; under 18: `age_curve(18) × (0.4 + 0.6 × age/18)`; mental attributes never age. Reference code is in §12.1 of the doc.
- `born` and `earned` are stored, `effective` is calculated on read; job aptitude, walk speed, combat damage and wound resistance use `effective`; inheritance uses **born** only.
- **This replaces the old "elder works at 70%" factor** (youth apprentice 0.5 stays); current health is separate.
- Growth at season end only, from what the person really did: `gain = table value × work_share × (1 − earned/20)`; physical after 35 × age_curve; mental × (0.5 + intellect/100); `earned` capped 20 per attribute, `born + earned` ≤ 100; literacy/knowledge/job skill keep the Society rules.

## Interface, performance, saving

- Character card: portrait, mode, job, current action and reason, energy, spirit, health, gear, skills, ambition, chronicle. Village panel filters/assigns in bulk. Alerts: idle worker, blocked chain, danger, wounded, ambition ready. Armoury panel.
- Near people animate; distant people update state and work share only. Turning animations off must not change economic results.
- Save: born and earned attributes, idle seasons, last growth season, mode, activity, chain step, command, lost work time, skills, bonds, ambition, titles; military skills live in the soldier service profile.

## Build order (roadmap mapping) and tests

| Roadmap stage | Build |
| --- | --- |
| S3 | Modes, priorities, schedule, job chains |
| S5 | Apprenticeship, ambitions |
| S6 | Bell, chronicle, earned names |
| S9 | Hunter chain, animal threats |
| S11 | Call to arms, items, combat, training, squads |

Tests the rule requires: every job chain completes and recovers from a missing tool/input/storage; animations off does not change economic results; interrupted workers resume and output drops only by the lost share; no child/youth/pregnant person can be mobilised; call to arms + stand down ten times duplicates nothing; changing carried items changes role and combat values; training never passes the building cap; save/load during a fight restores orders, health and morale. Plus §12 tests: curve peaks at 35 and matches the table; a season's gain applies once including after save/load; earned never passes 20 and never affects inheritance.

## Repository status (keep current)

- Implemented (behaviour core): `scripts/behaviour/` — `Activity`, `JobStep`, `JobChain`, `BehaviourRules`, `BehaviourManager`; `resources/behaviour/chains/*.tres` for the five jobs and the hunter; modes, priority layers, decision loop (0.5 s), job chain stepping with blocked fallbacks, work share in production, energy/spirit, free-time choice, free job choice, village bell, chronicle, ambitions, earned names, master-and-apprentice; `tests/test_behaviour.gd`.
- Implemented (S11, §5-§6): `scripts/military/combat/` — `CombatRules`, `CombatManager` (call to arms, carried items → role, encounters, morale/flee/rally, down/wounds/death/scar, squads/orders/stances/formations, wound recovery, save/load mid-fight), `TrainingManager` (guard building L1-L3, courses, cap, instructor rule, idle decay, drill day, trainee half work share); `resources/military/combat/` data (policy, 13 weapons, 5 shields, 7 armour, 7 courses, 3 guard buildings); `tests/test_s11_combat_training.gd`; `docs/PROGRESS.md` + `report/s11-combat-training/README.md`.
- Not yet implemented: §11 age curve / born–earned split, §12 growth table (owner decision; Conditioning gives only +1 to the better of strength/speed), full training attribute gains, character card / village / armoury UI, friendships/rivalries, heirlooms, veterans' tales, memorial, harvest festival, weather habits, attachable weapon/shield/armour visuals on the character rigs, enemy tactics beyond nearest-target advance.
