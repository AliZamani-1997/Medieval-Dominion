# Medieval Dominion: Society System

**Design expansion for Roadmap v0.1**

Section 1 is your design. Everything after it is a proposal that fills in the gaps, and every number is a starting value to tune in playtesting.

---

## 1. Core rules

- The village starts with **four couples** with random attributes.
- People are **men, women and children**. Each has unique attributes that affect their work and pass to later generations.
- Every family needs a **house**. The player moves a man and a woman into one so they can have children.
- The player decides **who is suited to which job**.
- Each family keeps **its own income** and pays its own living costs. Income is either a **government wage** or **profit from selling** what it produces.
- The player is the **government**: taxes sales, owns the natural resources and charges for their use, and can **lend** money and take it back at any time.

The core tension to balance around: what is good for the treasury is not always good for the families.

## 2. People

### Life stages

Characters age **one year per season**. With a 3-minute season, a newborn becomes an adult after 54 minutes at 1× speed. Aging with the calendar (one year per four seasons) would take over 3 hours.

| Stage | Age | What they do |
|---|---|---|
| Child | 0–13 | Eats, lives with family, attends school from age 6 (once built) |
| Youth | 14–17 | School, or an apprenticeship (half output, learns the skill) |
| Adult | 18–54 | Works, can join a partner and have children |
| Elder | 55+ | Works at 70%, rising chance of death |

**Hard rule:** only adults (18+) can be partnered or have children.

### Attributes (0–100)

| Attribute | How you get it | Mainly affects |
|---|---|---|
| Strength | Born with it | Woodcutting, quarrying, building, guarding |
| Speed | Born with it | Walking, farming, woodcutting, guarding |
| Technical aptitude | Born with it | Building, milling, smithing |
| Intellect | Born with it | How fast they learn |
| Resilience | Born with it | Health, stamina, resisting illness |
| Literacy | School and home | Teaching, healing, trade, priesthood |
| Knowledge | School and work | Farming, healing, teaching |
| Religiousness | Upbringing and church | Priesthood, satisfaction, patience with taxes |
| Job skill (one per job) | Practice | Output in that job |

Religiousness is a **trade-off**, not a "higher is better" stat. A devout person (70+) makes a good priest and minds taxes half as much, but loses 5% output to holy days and is unhappy without a church.

Each person also has a name, sex, age, parents, partner, household and job. Sex does not restrict jobs; it only shifts two averages (males +5 strength, females +5 religiousness). Pregnancy lasts one season and halves that woman's output for it.

## 3. Inheritance

Traits pass down in different ways, as they do in real families.

### Nature: rolled at birth

Strength, Speed, Technical aptitude, Intellect and Resilience (then the sex offset for Strength):

```text
mix   = a random blend of the father's and mother's values
child = 50 + 0.9 × (mix − 50) + noise      (noise: mean 0, sd 10; clamp 1–100)
```

- Two parents with Strength 80 have children averaging 77, and about 70% of those children fall between 67 and 87.
- The village stays varied over generations (in a simulation with random matching, the standard deviation settled near 15), while good matches still pay off.

### Nurture: learned

- **Literacy** starts at 0. School adds `5 + Intellect/20` per season, and a literate parent (50+) adds 2 at home.
- **Knowledge** grows by 3 per season at school and 1 per season at work.
- **Job skill** grows by `2 + Intellect/25` per season worked. A youth apprenticed to a parent's trade learns twice as fast.

### Upbringing: beliefs

A child's Religiousness starts at 0.6 × the same-sex parent + 0.4 × the other, ±10, plus 5 for girls, then drifts with church attendance and events.

### Wealth

A surviving partner keeps the family's money. When both are gone, debts are paid from the estate and all children split the rest equally; minors' shares are held for their support. Heirs never inherit more debt than money. With no heirs, the money goes to the treasury.

## 4. Families

- **Forming a household:** two adults who are not close relatives, plus a free house (capacity 5, 6 or 8 by house level). The player proposes; a couple refuses only for close kin, age under 18, or a Religiousness gap over 70. At most 6 births per couple.
- **Births:** each season there is a 15% chance of pregnancy if the woman is 18–40, the house has room, a season of food is stored and satisfaction is at least 40. That is about three children for a couple who start young.
- **Grown children** stay at home, adding their income to the family, until you give them a house. They leave with 20% of the family savings. Crowding lowers satisfaction, so housing pressure arrives naturally.
- **Compatibility:** you choose the match, but a Religiousness gap over 50 costs the home satisfaction.
- **Death:** from age 55 the chance per season is (age − 54)%. Hunger, cold and illness raise it; a healer lowers it. Orphans stay in the family home with a relative as guardian, else the government; the treasury covers only what their assets cannot.

### Relatives and newcomers

With only four founding couples, by about the fourth generation nearly everyone is related. So:

- Parent–child and sibling matches are never allowed, and first cousins are blocked by default.
- When a house stands empty and average satisfaction is 60 or more, newcomers with random attributes may arrive.

Without newcomers, legal matches become scarce and the village stops gaining new traits. Treat them as a core system, not a bonus event.

## 5. Work

| Job | Income | State resource | Aptitude weights (%) | Gives | When |
|---|---|---|---|---|---|
| Farmer | Sales | Land | Strength 40, Speed 30, Knowledge 30 | Food | MVP |
| Woodcutter | Sales | Forest | Strength 70, Speed 30 | Wood | MVP |
| Quarryman | Sales | Quarry | Strength 80, Technical 20 | Stone | MVP |
| Builder | Wage | – | Strength 50, Technical 50 | Buildings | MVP |
| Guard | Wage | – | Strength 50, Speed 50 | Safety | MVP |
| Miller / baker | Sales | – | Technical 60, Speed 40 | Flour, bread | Later |
| Blacksmith | Sales | – | Technical 60, Strength 40 | Tools | Later |
| Teacher | Wage | – | Literacy 60, Knowledge 40 | Faster learning | Later |
| Healer | Wage | – | Knowledge 70, Literacy 30 | Fewer deaths | Later |
| Priest | Wage | – | Religiousness 60, Literacy 40 | Satisfaction | Later |
| Merchant | Wage | – | Literacy 70, Knowledge 30 | Better trader prices | Later |

No job is locked. Anyone can be assigned to anything, and aptitude decides how well they do it.

### Output

```text
output per season = base × aptitude × skill × age × mood × modifiers

aptitude  = 0.5 + score / 100        0.5 to 1.5   (score = weighted attributes)
skill     = 1 + job skill / 200      1.0 to 1.5
age       = youth 0.5, adult 1.0, elder 0.7
mood      = min(1, 0.5 + satisfaction / 100)
modifiers = devout ×0.95, pregnant ×0.5
```

Base output per season: farmer 30 food, woodcutter 20 wood, quarryman 15 stone.

**Example:** a new, content adult woodcutter with Strength 80 and Speed 50 scores 0.7×80 + 0.3×50 = 71. Aptitude is 1.21, so they cut about 24 wood per season instead of 20.

In the assignment panel, show each person's fit for every job (★★★★☆) so choosing is quick.

## 6. Economy

### Who owns what

- **Government:** the treasury, land, forests, quarries and public buildings.
- **Families:** their money, their stored food and wood, and whatever they produce, once the resource fee is paid.

The roadmap's "Gold" becomes **coins**, held in separate accounts (the treasury plus one per family) instead of one shared stock.

### Money flow

```text
TREASURY ── wages, loans, buying materials ──────▶ FAMILIES
TREASURY ◀── resource fees, sales tax, repayments ── FAMILIES
FAMILIES ⇄ FAMILIES      food, firewood, goods
TRADER   ── pays for surplus ──▶ FAMILIES          (new coins enter here)
```

### What a family does each season

1. Produces goods or earns its wage.
2. Uses its own food and firewood first, and buys what is missing.
3. Keeps a reserve: two seasons of food and enough wood for winter.
4. Sells the rest and pays sales tax.
5. Pays the resource fee on everything it extracted.
6. If money runs short: savings, then a government loan, and failing that, hunger or cold.

Buyers come in this order: other families, the government (building materials), then the trader. The trader has a yearly limit per good, so putting everyone on one job does not print endless money.

### Starting values

| Item | Value |
|---|---|
| Treasury | 1,000 coins |
| Each founding family | A free house, 30 food, 8 wood, 0 coins |
| Founders | Age 18–25; born-with attributes 20–80, literacy 0–40, knowledge 10–40, religiousness 0–100 |
| Food eaten per season | 10 per adult, 5 per child |
| Firewood per house | 1 per season, 5 in winter |
| Price: food / wood / stone | 1 / 2 / 3 |
| Resource fee per unit: food / wood / stone | 0.2 / 0.5 / 1 |
| Sales tax | 10% |
| Public wage | 25 per season |
| New house | 40 wood + 20 stone + builder work |
| Trader limit per year: food / wood / stone | 200 / 100 / 80 |
| Farm output: spring / summer / autumn / winter | 0.5 / 1.0 / 2.25 / 0.25 |

### Check: the first year

Four families, average workers (aptitude 1.0), no children, and the trader buys whatever neighbours don't. All money is in coins per year.

| Family | Jobs | Income | Resource fees | Tax | Firewood bought | Saved |
|---|---|---|---|---|---|---|
| A | Woodcutter + farmer | 184 | 64 | 18.4 | 0 | 101.6 |
| B | Quarryman + farmer | 220 | 84 | 22 | 16 | 98 |
| C | Builder + farmer | 140 | 24 | 4 | 16 | 96 |
| D | Guard + farmer | 140 | 24 | 4 | 16 | 96 |

Treasury for the year: 196 in fees + 48.4 in tax − 200 in wages = **+44.4**.

What this shows:

- Producers and wage earners end up roughly equal.
- The treasury surplus is thin. A new house costs 140 coins in materials, about three years of surplus, so the player has real choices to make.
- **New coins only come from outside.** The village gained 436 coins in total, exactly what the trader paid. Remove the trader and the producer families (A and B) go into debt.

## 7. What the player controls

| Action | What you gain | What it costs |
|---|---|---|
| Assign a job | Aptitude matched to work | Skill is per job, so a veteran starts at 0 in a new one |
| Form a household | Children and inherited traits | A house |
| Raise sales tax | Treasury income | Satisfaction, once above 15% |
| Raise resource fees | Income and control over extraction | Poorer producers |
| Raise public wages | Happier public-sector families | Treasury drain |
| Build a school, church or healer's hut | Learning, satisfaction, fewer deaths | Materials and wages |
| Lend | Keeps a family afloat | Money is tied up until repaid |
| Call in a loan | Cash when you need it | Family hardship and unrest |

### Loan rules

- Lend any amount, with optional interest (default none).
- Call in all or part at any time.
- If the family cannot pay, the rest stays as debt, half of their income goes to repayment, and their satisfaction suffers until it is cleared.

A recall needs a defined result when the money is already spent, and a real cost, or it is never a real decision.

## 8. Satisfaction (per household, 0–100)

It starts at 70. Each season it moves a quarter of the way toward a target of 70 plus these modifiers:

| Condition | Modifier |
|---|---|
| Not enough food | −30 |
| No firewood in winter | −15 |
| Crowded house | −10 |
| Each tax point above 15% (half for the devout) | −1 |
| A recalled loan they could not pay | −15 |
| Devout member and no church | −10 |
| Each idle adult | −5 |
| Religiousness gap over 50 between partners | −10 |
| Village has a guard | +5 |
| Village has a school | +5 |
| Village has a healer | +5 |

- Below 50: output falls (the mood factor).
- Below 40: no new children.
- Below 20 for two seasons: the family leaves. Riots can come later.

## 9. The season cycle

Work happens continuously on the map. At the end of each season:

1. Consumption
2. Sales, tax and resource fees
3. Wages and loan repayments
4. Satisfaction, skill and literacy updates
5. Aging, births, deaths and arrivals

The player can pause and act at any time.

**Events** (once the basics work): good or bad harvest, illness, house fire, bandit raid (where guards matter), festival, a trader offering a special price.

**Optional goals:** reach 20 people, then 50. Failure conditions, including an empty village, are configurable. When the military arrives (Milestone 04), soldiers come from this same population, so recruiting your best woodcutter costs you their wood.

## 10. Implementation in Godot 4

The key decision: **a person is data, and a `Worker` node is only their body**. Children and people indoors need no `CharacterBody3D`.

- Static definitions such as jobs are `Resource` files.
- Runtime state (people, households) lives in `RefCounted` objects saved as plain dictionaries. This keeps save/load simple and avoids loading resource files as saves, which can run embedded scripts.

```text
scripts/society/
├── person_data.gd
├── household_data.gd
├── job_definition.gd
├── population_manager.gd    # aging, births, deaths, newcomers
└── society_rules.gd         # inheritance and output formulas
scripts/economy/
├── treasury.gd              # money, tax, fees, loans
└── market.gd                # sales and trader limits
resources/jobs/              # one .tres per job
```

`scripts/society/person_data.gd`

```gdscript
class_name PersonData
extends RefCounted

enum Sex { MALE, FEMALE }

var id: int
var sex: Sex
var age: int
var attributes := {}   # "strength", "speed", "technical", "intellect", "resilience",
                       # "literacy", "knowledge", "religiousness"
var skills := {}       # job id -> 0..100
var job_id: StringName
var pregnant := false
var household_id := -1
var father_id := -1
var mother_id := -1
var partner_id := -1
```

`scripts/society/job_definition.gd`

```gdscript
class_name JobDefinition
extends Resource

@export var id: StringName
@export var weights: Dictionary          # e.g. {"strength": 0.7, "speed": 0.3}
@export var base_output: float           # per season at aptitude 1.0
@export var product: StringName          # empty for wage jobs
@export var state_resource: StringName   # "land", "forest", "quarry" or empty
@export var wage: int                    # per season, wage jobs only
```

`scripts/society/society_rules.gd`

```gdscript
class_name SocietyRules
extends RefCounted

const BORN_WITH := ["strength", "speed", "technical", "intellect", "resilience"]

static func inherit(father: PersonData, mother: PersonData,
        rng: RandomNumberGenerator) -> Dictionary:
    var result := {}
    for key in BORN_WITH:
        var mix := lerpf(father.attributes[key], mother.attributes[key], rng.randf())
        var value := 50.0 + 0.9 * (mix - 50.0) + rng.randfn(0.0, 10.0)
        result[key] = clampi(roundi(value), 1, 100)
    return result

static func age_factor(age: int) -> float:
    if age < 14:
        return 0.0
    if age < 18:
        return 0.5
    if age < 55:
        return 1.0
    return 0.7

static func job_output(p: PersonData, job: JobDefinition, satisfaction: float) -> float:
    var score := 0.0
    for key in job.weights:
        score += p.attributes[key] * job.weights[key]
    var aptitude := 0.5 + score / 100.0
    var skill: float = 1.0 + p.skills.get(job.id, 0.0) / 200.0
    var mood := minf(1.0, 0.5 + satisfaction / 100.0)
    var result := job.base_output * aptitude * skill * age_factor(p.age) * mood
    if p.attributes["religiousness"] >= 70:
        result *= 0.95    # holy days
    if p.pregnant:
        result *= 0.5
    return result
```

Engineering rules:

- Move all money through one function, `transfer(from, to, amount, reason)`, and log each call. Store amounts as integers (hundredths of a coin).
- Write these tests early: total coins change only when the trader is involved; no close relatives share a household; nobody under 18 has a partner; the first-year table reproduces.
- A `Worker` node holds a `person_id`. Walking speed = base × (0.8 + Speed / 250).

## 11. Fitting this into your roadmap

| Step | What to add |
|---|---|
| M01, Phase D | Coins as separate accounts instead of one "Gold" value |
| M01, Phase E | Eight founders as `PersonData`, each `Worker` linked to one, a job assignment panel |
| M02a | Households, houses, food, job output, fees, tax, wages, loans, trader |
| M02b | Aging, births, inheritance, death, kinship rule, newcomers |
| M02c | Satisfaction, school, church, healer, events |

Two things move earlier than your roadmap has them: a simple season multiplier for farming (full weather stays in M05) and a fixed-price trader (the supply-and-demand market can still wait).

## 12. Decisions for you

1. Are new houses free for families, bought with a loan, or rented?
2. Should loans carry interest?
3. Can a couple refuse your match, or only be less happy?
4. Does the player see a child's inherited potential at birth, or discover it as the child grows?
