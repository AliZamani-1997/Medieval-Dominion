# Medieval Dominion — Closed Living Economy, Daily Life, and Quality of Life

**Document type:** Game design specification  
**Project:** Medieval Dominion  
**Engine:** Godot 4.x  
**Status:** Proposed system design, intended to extend the Society System and Resource Economy documents  
**Primary goal:** Simulate the everyday economic and social life of a medieval settlement as a closed, internally consistent system.

---

## 1. Design Philosophy

Medieval Dominion should simulate a settlement in which people do not exist only to produce resources for the player. Every person belongs to a household, has needs, owns or uses goods, works, eats, rests, wears clothing, maintains equipment, forms relationships, and responds to the economic conditions around them.

Every good must come from a defined source. Every consumed, spoiled, transferred, sold, or destroyed good must leave an inventory through a recorded operation. Every coin must belong to an account. Money must move between accounts rather than appear or disappear without a defined economic event.

The economy is **closed by default**:

- Households, private producers, businesses, and the government trade with one another.
- Production transforms existing inputs into outputs.
- Consumption, decay, damage, and construction remove goods from inventories for explicit reasons.
- Currency circulates between accounts; ordinary trade does not create new money.
- There is no unlimited invisible buyer that purchases every surplus.
- External trade is an explicit boundary system. Imports and exports are limited, priced, and recorded. It must not silently rescue an unbalanced settlement.

The simulation should be systemic rather than scripted. A family should become more comfortable because its income, savings, access to goods, and purchasing decisions allow it to do so—not because the game automatically upgrades its house when its balance reaches a threshold.

### 1.1 Core principles

1. **People are individuals.** Each person has personal needs, possessions, condition, skills, and daily activities.
2. **Households are economic units.** A household owns shared property, manages a budget, stores supplies, and supports its members.
3. **Ownership and custody are different.** An item may belong to a household while being carried or used by one person.
4. **All goods have provenance.** Production, trade, transfer, consumption, spoilage, repair, and destruction are explicit operations.
5. **All money has an account.** No shared village wallet is used.
6. **Markets are finite.** A sale requires a buyer with money and a reason to buy.
7. **Needs have priorities.** Survival and work requirements take precedence over comfort and luxury.
8. **Quality of life is multidimensional.** Wealth alone does not equal happiness.
9. **Time has multiple scales.** Individuals live through daily routines while the settlement economy is also evaluated in seasonal periods.
10. **Simulation detail must be scalable.** The design should support detailed simulation nearby and aggregated simulation for distant or inactive entities.

---

## 2. Economic Actors and Accounts

The economy contains several distinct actor types. They must not share balances or inventories implicitly.

### 2.1 Economic actors

| Actor | Responsibilities | Owns |
|---|---|---|
| Person | Works, eats, rests, carries goods, maintains personal condition | Personal money, personal belongings, or assigned custody of household goods |
| Household | Plans consumption, purchases supplies, saves, pays bills, supports members | Household treasury, home, furniture, household stock |
| Private producer / workshop | Converts inputs into goods and sells output | Inputs, work-in-progress, output stock, business funds |
| Government | Sets policy, builds public infrastructure, pays public workers, collects taxes and fees | Treasury, public buildings, public stock, natural-resource rights |
| Market / trading post | Matches buyers and sellers and records exchanges | Only its explicitly purchased stock and operating funds |
| External trade account | Represents transactions with the world outside the playable settlement | Imported/exported goods and the external money balance |

A household may operate a farm, workshop, shop, or extraction activity. In that case, the household owns the business inventory unless a separate business entity is explicitly created.

### 2.2 Separate financial accounts

At minimum, maintain:

- `government_treasury`
- `household_account[household_id]`
- `person_purse[person_id]` (optional, for personal spending)
- `business_account[business_id]`
- `market_account[market_id]`
- `external_trade_account`

A person's purse is not a second copy of household wealth. Money transferred from a household account to a person's purse must be recorded as a transfer. The household's net worth includes the purse only if the household has a legal claim to that money; otherwise it is personal wealth.

### 2.3 Currency conservation

For an ordinary internal transaction:

```text
buyer account decreases by amount
seller account increases by amount
total currency in the settlement remains unchanged
```

Taxes and fees transfer money to the government; they do not destroy it. Wages and public purchases transfer money from the government to recipients.

Currency may enter or leave the settlement only through explicit monetary policy or external trade:

- A recorded import/export settlement.
- A documented initial endowment.
- Explicit government minting or destruction, if the design later includes it.
- A defined event that creates or removes currency, with a ledger entry.

The default design should avoid routine money creation. The player should not be able to solve every shortage by receiving unlimited coins from an invisible trader.

### 2.4 Transaction ledger

All money movement must pass through one transaction service:

```text
transfer(from_account, to_account, amount, reason, reference_id)
```

Every transaction records:

- Transaction ID
- Simulation time
- Source account
- Destination account
- Amount
- Reason / transaction type
- Related good, service, household, person, or building
- Tax and fee breakdown, where applicable

Store currency in integer subunits (for example, 100 subunits per coin) to avoid floating-point drift.

Goods transfers must use a similar inventory operation and must never silently duplicate or delete quantities.

---

## 3. Ownership, Storage, and Custody

Ownership determines who may sell, consume, transfer, or dispose of an item. Custody determines who currently carries or uses it.

### 3.1 Inventory locations

| Inventory | Owner | Typical contents |
|---|---|---|
| Household store | Household | Food reserves, firewood, spare clothes, household goods |
| Home fixtures | Household | Beds, tables, chairs, chests, cooking equipment |
| Personal inventory | Person | Packed food, personal clothing, small belongings |
| Equipment custody | Person or household | Tools and job equipment currently assigned to a worker |
| Workshop stock | Workshop / owning household | Inputs, work in progress, finished goods |
| Shop stock | Shop / owning household | Goods offered for sale |
| Government warehouse | Government | Public construction materials, emergency reserves |
| Building inventory | Building owner | Fuel, inputs, output buffer |
| Animal inventory | Animal owner | Feed allocation and animal products awaiting collection |

### 3.2 Ownership versus assignment

A household may own an axe while a woodcutter carries it. The axe must be represented once, with:

- `owner_id = household_id`
- `custodian_person_id = person_id`
- `condition`
- `durability`
- `equipment_slot`

When the worker changes job, the tool may be returned to the household store, transferred to another worker, or retained if still needed. It must not be duplicated.

### 3.3 Household and personal goods

**Household-owned goods** support shared living:

- Food reserves and cooking ingredients
- Firewood and other domestic fuel
- Furniture and bedding
- Cooking and storage equipment
- Household clothing reserves, if the family buys clothing in bulk
- Repair materials and household tools

**Person-owned goods** support individual life:

- Clothing currently worn
- Shoes
- Personal belongings
- Personal purse
- Food carried for the day
- Items received as gifts or inherited

**Assigned equipment** is tracked separately from ownership:

- Work tools
- Protective equipment
- Future military equipment and weapons

---

## 4. Household Model

A household is more than a group of people sharing a house. It is the main unit for shared consumption, budgeting, purchasing, and long-term planning.

### 4.1 Household responsibilities

Each household:

1. Receives income from members' work, sales, rent, or other sources.
2. Pays taxes, resource fees, debts, and household expenses.
3. Maintains food and fuel reserves.
4. Purchases household supplies and personal necessities for its members.
5. Provides daily food provisions to members.
6. Maintains the house and durable household goods.
7. Saves money for future needs and planned purchases.
8. Decides whether it can afford comfort and luxury goods.

### 4.2 Household budget priorities

Use a strict priority order. Lower-priority purchases must not happen while higher-priority needs are critically unmet.

| Priority | Budget category | Examples |
|---|---|---|
| 0 | Survival | Food, drinking water where tracked, winter fuel |
| 1 | Essential household operation | Cooking fuel, basic utensils, basic repairs |
| 2 | Personal necessities | Basic clothing, shoes, essential work equipment |
| 3 | Housing and maintenance | Roof, walls, bedding, furniture repair |
| 4 | Work continuity | Tool replacement, transport equipment, work supplies |
| 5 | Comfort | Better bedding, furniture, lighting, improved clothing |
| 6 | Social and cultural life | Festivals, gifts, religious or community contributions |
| 7 | Luxury | Fine clothing, decorations, high-quality furniture, rare foods |

A household may save instead of buying a lower-priority item. It should not be forced to spend all available money.

### 4.3 Household financial state

Suggested runtime fields:

```text
household_id
member_ids[]
home_id
money_balance
debt_balance
savings_target
food_reserve_target
fuel_reserve_target
household_inventory
owned_fixture_ids[]
standard_of_living
household_satisfaction
last_budget_update
```

### 4.4 Household reserves

The household should plan reserves rather than purchase only the amount needed for the current meal.

Initial reserve rules:

- Maintain a configurable number of seasons of staple food.
- Maintain enough domestic fuel to cover the expected cold period.
- Keep a small buffer of essential repair materials where available.
- Increase reserve targets before winter or during expected scarcity.
- Reduce discretionary spending if reserves are below target.

The existing Society System proposes two seasons of food and enough wood for winter. This remains the initial reference target, subject to balancing.

### 4.5 Household size and housing

Housing affects:

- Sleeping capacity
- Privacy and crowding
- Storage capacity
- Heating demand
- Household satisfaction
- Family formation and children
- Maintenance costs

A house should have explicit properties such as:

```text
capacity
sleeping_places
storage_capacity
heating_efficiency
condition
room_quality
fixture_slots
```

Crowding should be calculated from actual residents and usable capacity, not just the number of people assigned to a house.

---

## 5. Individual Daily Life

Every person follows a daily routine. The routine is affected by age, job, health, weather, season, household resources, and personal obligations.

### 5.1 Daily activity model

A simplified daily schedule may include:

1. Wake up
2. Morning meal
3. Prepare and collect work equipment
4. Travel to work
5. Work period
6. Midday meal
7. Return to work
8. Return home
9. Evening meal
10. Household, social, religious, or leisure activity
11. Sleep

Exact hours are configurable. The purpose is to create believable behavior and meaningful movement, not to force every person into a rigid identical timetable.

### 5.2 Activity states

Suggested person activity states:

- `SLEEPING`
- `WAKING`
- `EATING`
- `PREPARING_FOR_WORK`
- `TRAVELLING`
- `WORKING`
- `RESTING`
- `SOCIALIZING`
- `HOUSEHOLD_TASK`
- `SHOPPING`
- `WORSHIP`
- `SICK`
- `UNEMPLOYED`
- `IDLE`

A person should have a current activity, a target location, and a reason for the activity.

### 5.3 Personal needs

Each person has needs that change over time:

| Need | Main source of satisfaction | Consequence when unmet |
|---|---|---|
| Food | Meals and carried provisions | Hunger, reduced work output, illness risk |
| Water | Drinking water, if simulated | Thirst and health penalties |
| Rest | Sleep and safe sleeping place | Fatigue and lower productivity |
| Warmth | Clothing, shelter, household fuel | Cold stress and illness risk |
| Clothing | Suitable, maintained garments | Discomfort, cold exposure, social penalties |
| Safety | Safe home, guards, secure roads | Fear, reduced satisfaction, avoidance |
| Health | Food, rest, sanitation, care | Illness and reduced activity |
| Social contact | Family and community interaction | Loneliness and lower satisfaction |
| Belonging / faith | Community and religious life, if enabled | Personal dissatisfaction |
| Leisure | Rest time and suitable activities | Lower long-term wellbeing |

Do not treat all needs as equally urgent. Food, water, warmth, rest, and safety are survival needs. Leisure and luxury are lower-priority needs.

### 5.4 Personal condition values

Suggested individual runtime values:

```text
hunger
thirst
fatigue
warmth
health
illness_state
clothing_condition
personal_satisfaction
social_need
current_activity
```

Values should change gradually. Avoid abrupt satisfaction swings from one missed interaction.

---

## 6. Food, Meals, and Carried Provisions

Food is both a household resource and an individual daily need.

### 6.1 Household food storage

Food stored at home belongs to the household. The household plans meals and allocates provisions to its members.

Food properties should include:

- Quantity
- Food category
- Nutritional value
- Quality
- Freshness / spoilage
- Storage requirement
- Preparation requirement
- Market value

The existing Resource Economy distinguishes food quantity, food diversity, and food quality. These remain separate dimensions.

### 6.2 Meal preparation

Food may be:

- Consumed directly, where appropriate.
- Prepared at home using household ingredients.
- Purchased as a ready-to-eat product.
- Prepared by a public or private food business.

Cooking consumes ingredients and fuel and may require a suitable household fixture or a service provider.

A household with ingredients but no cooking equipment or fuel should not automatically produce cooked meals.

### 6.3 Daily food allocation

At the beginning of a workday, a household allocates packed food to members who will be away from home.

Example flow:

```text
Household Food Store
        |
        v
Household Meal Plan
        |
        +----> Breakfast at home
        |
        +----> Packed food allocation
        |          |
        |          v
        |    Personal Inventory
        |          |
        |          v
        |     Midday Meal
        |
        +----> Evening meal at home
```

The packed food is transferred from household storage to the person's inventory. It is not duplicated.

If a person has no packed food, possible outcomes are:

1. Return home if travel distance and schedule allow.
2. Buy food from a market or food vendor if they have money and stock is available.
3. Use a workplace meal service if the employer provides one.
4. Work without a meal, causing hunger and productivity penalties.

The AI should prefer practical options based on distance, available time, cost, and urgency.

### 6.4 Consumption rules

The Society System's initial seasonal baseline is:

- 10 food units per adult per season.
- 5 food units per child per season.

These are abstract balance units, not literal meals. When daily food simulation is active, distribute the seasonal requirement across daily meal opportunities while preserving the same total baseline unless balancing changes it.

Avoid double consumption. A unit allocated to a person must be removed from household storage once, then consumed from personal inventory once.

### 6.5 Food variety and quality

Food satisfaction should depend on more than raw quantity.

- **Quantity:** Is there enough food to meet the person's requirement?
- **Diversity:** Has the household consumed a reasonable variety over a rolling period?
- **Quality:** Is the food fresh and nutritionally adequate?
- **Preparation:** Is the food prepared appropriately?
- **Reliability:** Is food consistently available, or does the household frequently experience shortages?

A household should not receive a permanent diversity bonus from storing many food types that nobody actually eats. Diversity is based on consumption over time.

### 6.6 Spoilage and storage

Perishable food decays according to:

- Resource type
- Storage building or container
- Temperature / season
- Preservation method
- Storage duration

Preserved foods such as dried fish or dried meat should have longer shelf life than fresh meat or milk. Spoilage removes goods through a recorded loss operation and may create waste or by-products if the design supports them.

---

## 7. Clothing and Personal Appearance as a Simulation System

Clothing is a recurring household expense and a personal condition system, not merely a cosmetic skin.

### 7.1 Clothing slots

Suggested slots:

- `BODY_CLOTHING`
- `OUTER_CLOTHING`
- `FOOTWEAR`
- `HEADWEAR`
- `GLOVES` (optional)
- `ACCESSORY` (optional)

Each garment has:

- Material
- Quality
- Warmth
- Durability
- Condition
- Social formality / status
- Season suitability
- Size or fit compatibility, if required by the simulation

### 7.2 Clothing categories

| Category | Examples | Main purpose |
|---|---|---|
| Basic clothing | Simple linen or wool tunic | Everyday coverage |
| Work clothing | Durable tunic, apron, work shoes | Work protection and durability |
| Warm clothing | Cloak, wool outer garment, gloves | Cold-weather protection |
| Better clothing | Better fabric and tailoring | Comfort and social status |
| Fine clothing | Expensive dyed cloth and quality tailoring | Luxury and prestige |

The exact historical availability of materials and styles should follow the chosen setting and technology level.

### 7.3 Clothing lifecycle

1. Household or person buys or receives clothing.
2. Clothing is assigned to a person and worn.
3. Condition decreases through time and activity.
4. Clothing may be repaired.
5. Clothing eventually becomes unusable.
6. It may be discarded, recycled, repurposed, or sold as second-hand goods if those systems exist.

Clothing quality affects comfort, warmth, durability, and social presentation. Expensive clothing must not directly replace food, rest, or health as the dominant happiness factor.

### 7.4 Household purchasing policy

The household prioritizes:

1. Basic clothing for members who lack usable garments.
2. Suitable clothing for the current season.
3. Replacement of badly damaged clothing.
4. Work-specific clothing where it protects productivity or safety.
5. Better clothing when savings and essential reserves allow.

---

## 8. Work Tools, Equipment, and Future Weapons

People need appropriate equipment to perform some jobs. Equipment is a physical item with ownership, custody, condition, and durability.

### 8.1 Work equipment

Examples:

| Job | Typical equipment |
|---|---|
| Woodcutter | Axe |
| Quarryman | Pickaxe |
| Farmer | Hoe, scythe, shovel, plough access |
| Builder | Hammer, shovel, hand tools |
| Carpenter / sawmill worker | Saw, hammer |
| Blacksmith | Specialized workshop tools |
| Merchant | Carrying equipment, ledger or scales where represented |

A job definition should specify:

- Required equipment
- Optional equipment
- Productivity modifiers
- Durability loss per work period
- Repair requirements
- Whether equipment is carried or supplied by the workplace

### 8.2 Missing equipment

If a worker lacks required equipment:

- The worker may be unable to perform the job.
- The worker may perform a reduced-efficiency version if the job allows it.
- The workplace may issue shared equipment.
- The household may purchase or repair the missing tool.

Do not silently grant tools to workers.

### 8.3 Durability and maintenance

Tools lose condition through use. Durability loss may depend on:

- Tool quality
- Material
- Work intensity
- Worker skill
- Task type

At a condition threshold, the tool becomes less effective. At zero condition, it becomes unusable until repaired or replaced.

Repair consumes materials and labour. A repair restores condition but should not create a new tool.

### 8.4 Future military equipment

The same equipment model should later support guards and soldiers.

Future equipment categories may include:

- Defensive clothing and armour
- Shields
- Weapons
- Helmets
- Saddles and riding equipment

Military equipment must be stored, issued, maintained, and returned through the same ownership/custody rules. Recruiting a worker into military service should remove their labour from their former job and require the settlement to supply their equipment and upkeep.

---

## 9. Household Goods, Furniture, and Home Quality

A house contains durable goods that improve living conditions. These goods are owned by the household and occupy storage or fixture capacity.

### 9.1 Household item categories

| Category | Examples | Simulation role |
|---|---|---|
| Sleeping | Bed, mattress, blanket | Rest quality and comfort |
| Cooking | Hearth, pot, pan, oven | Enables meal preparation |
| Storage | Chest, shelf, pantry | Storage capacity and preservation |
| Furniture | Table, chair, bench | Comfort and household activities |
| Heating | Hearth, brazier, chimney | Warmth and fuel efficiency |
| Lighting | Candle, oil lamp, rushlight | Enables evening activities |
| Sanitation | Wash basin, latrine access | Cleanliness and health, if simulated |
| Decoration | Tapestry, rug, wall decoration | Comfort and status |

### 9.2 Durable goods are not consumables

Beds, tables, chairs, chests, and cooking equipment are not consumed every season. They:

- Occupy a fixture slot or storage capacity.
- Have a condition value.
- May require maintenance or repair.
- May be upgraded or replaced.
- Contribute to home quality while usable.

Consumables such as candles, oil, fuel, soap, and food are depleted when used.

### 9.3 House condition

House quality should be separate from household wealth.

Suggested factors:

- Structural condition
- Weather protection
- Heating efficiency
- Sleeping capacity
- Furniture and fixtures
- Storage
- Cleanliness / sanitation
- Crowding

A wealthy family living in a damaged, overcrowded house should not automatically have a high housing score.

---

## 10. Market and Purchasing System

The market connects producers and consumers. It must not be an unlimited resource generator or an unlimited sink.

### 10.1 Market participants

- Households buy food, fuel, clothing, tools, furniture, and services.
- Producers buy inputs and sell outputs.
- Workshops buy raw materials and sell processed goods.
- Shops hold stock and sell to households.
- Government buys materials and services for public projects.
- External traders may import or export goods through explicit, limited contracts.

### 10.2 A purchase requires real stock

A transaction may complete only if:

- The buyer has enough available money or approved credit.
- The seller owns the goods.
- The seller has enough available stock.
- The goods are accessible through the market or delivery system.
- The transaction is permitted by market rules.

A market listing is not itself new stock. It is a reference to goods in an owner's inventory.

### 10.3 Household purchase decision

Each household periodically evaluates its needs.

Suggested decision process:

1. Calculate current and projected needs.
2. Check household inventory and personal inventories.
3. Calculate reserve deficits.
4. Rank unmet needs by urgency.
5. Determine the affordable quantity.
6. Search available sellers.
7. Compare price, quality, distance, and availability.
8. Purchase only if the transaction is affordable and useful.
9. Update the budget and inventory.
10. Re-evaluate satisfaction after actual consumption or use, not merely after purchase.

### 10.4 Purchase quantity

Households should buy enough to meet a target reserve, subject to:

- Available money
- Seller stock
- Storage capacity
- Spoilage risk
- Expected consumption
- Expected seasonal demand

Do not let households buy unlimited quantities simply because money is available.

### 10.5 Price formation

Use a configurable market price model. A starting direction is:

```text
market_price =
    base_price
    × scarcity_factor
    × quality_factor
    × local_market_factor
```

The scarcity factor should respond to available stock and recent demand, with upper and lower bounds to prevent unstable prices.

Prices should be updated at defined intervals or after meaningful market events, not randomly on every frame.

### 10.6 Market access and travel

A household cannot buy goods from a market it cannot reach or access. Market access may depend on:

- Road connectivity
- Travel time
- Market operating hours
- Available transport
- Safety of the route
- Delivery service, if available

A distant market may have a higher effective cost because of travel or delivery expenses.

### 10.7 No automatic buyer

If nobody wants or can afford a good, it remains in stock. The producer may:

- Store it.
- Reduce its price.
- Stop or change production.
- Find another buyer.
- Export it through a defined external trade contract.

This is essential to prevent infinite production and artificial prosperity.

---

## 11. Closed Production and Resource Accounting

Every production process transforms inputs into outputs. Recipes should be explicit and data-driven.

### 11.1 Production accounting

Each production operation records:

- Input inventory and quantities
- Output inventory and quantities
- Labour time
- Fuel
- Tool wear
- Waste or by-products
- Production location
- Owning entity
- Simulation timestamp

A recipe must not create output without consuming its required inputs.

### 11.2 Production chain examples

**Bread:**

```text
Wheat Farm
    |
    v
Wheat
    |
    v
Mill + Labour
    |
    v
Wheat Flour
    |
    v
Bakery + Water + Fuel + Labour
    |
    v
Bread
    |
    +----> Household consumption
    +----> Market sale
    +----> Packed work meals
```

**Clothing:**

```text
Sheep / Flax Farm
       |
       +----> Raw Wool
       |         |
       |         v
       |       Weaver
       |         |
       |         v
       |     Wool Cloth
       |
       +----> Flax
                 |
                 v
          Flax Processing
                 |
                 v
               Linen
                 |
                 v
              Tailor
                 |
                 v
              Clothing
                 |
                 +----> Household purchase
                 +----> Personal use
```

**Tools:**

```text
Forest ----> Logs ----> Sawmill ----> Planks
                                      |
Iron Mine -> Iron Ore -> Smelting -> Iron Ingots
                                      |
                                      v
                                  Blacksmith
                                      |
                                      v
                                    Tools
                                      |
                                      v
                               Worker equipment
```

### 11.3 Conservation rules

For each resource ID, the simulation should be able to explain changes:

```text
closing_stock =
    opening_stock
    + produced
    + imported
    + received_transfers
    - consumed
    - spoiled
    - destroyed
    - exported
    - sent_transfers
```

Transfers between inventories do not change total settlement stock. They only change location and ownership.

Processing changes the quantities of different resource IDs according to the recipe. Any waste or by-product should be explicitly represented if it matters to the economy.

### 11.4 Resource extraction

Natural resources such as land, forests, and mineral deposits remain government-owned under the existing Society System.

Private producers may use them under the rules set by the government:

- Extraction permissions
- Resource fees
- Sustainable extraction limits, where relevant
- Site capacity and regeneration
- Transport and access costs

The extracted output becomes household or business property after applicable fees, consistent with the existing ownership model.

---

## 12. Living Standards

Living standard describes the material conditions a household can reliably maintain over time. It is not simply its current bank balance.

### 12.1 Proposed living-standard tiers

| Tier | Name | Description |
|---|---|---|
| 1 | Subsistence | Barely maintains food, basic shelter, and essential fuel |
| 2 | Basic | Reliably meets essential needs and owns basic household goods |
| 3 | Comfortable | Has stable reserves, suitable clothing, adequate furniture, and some variety |
| 4 | Prosperous | Has strong reserves, quality goods, better housing, and discretionary spending |
| 5 | Wealthy | Can consistently afford luxury goods, high-quality services, and substantial savings |

### 12.2 Tier calculation

A household's tier is based on a rolling period, not a single purchase or a temporary increase in cash.

Evaluate:

- Food security
- Fuel security
- Housing quality
- Clothing adequacy
- Access to tools and work
- Household goods
- Savings and debt burden
- Health and service access
- Consumption diversity
- Stability across recent seasons

The tier should fall if the household can no longer maintain the conditions associated with it.

### 12.3 Wealth versus living standard

Keep these concepts separate:

- **Wealth:** money, property, inventory value, and claims.
- **Income:** money received during a period.
- **Consumption:** goods and services actually used.
- **Living standard:** sustained material conditions.
- **Satisfaction:** subjective response to needs, expectations, relationships, and conditions.

A rich household may have poor living conditions if it does not buy or maintain necessary goods. A household with modest income may have a stable basic living standard if it produces much of what it consumes.

---

## 13. Satisfaction and Quality of Life

Satisfaction should be calculated at both individual and household levels. The village may also expose aggregate indicators.

### 13.1 Individual satisfaction

Personal satisfaction is influenced by:

- Food security and meal quality
- Rest and fatigue
- Warmth and clothing
- Health
- Personal safety
- Work conditions and job fit
- Social contact and family relationships
- Personal autonomy and leisure
- Religious or cultural life, if enabled
- Recent positive and negative events

### 13.2 Household satisfaction

Household satisfaction is influenced by:

- Reliable food and fuel reserves
- House condition and crowding
- Furniture and household equipment
- Clothing adequacy of members
- Household debt and financial stability
- Income reliability
- Ability to buy desired goods
- Family health and relationships
- Access to public services
- Tax and fee burden
- Safety and local conditions

### 13.3 Satisfaction is not a shopping score

Buying more goods should not automatically produce happiness. Goods matter when they meet a need or improve a real living condition.

Examples:

- A bed improves rest only if it is usable and assigned to someone.
- A winter cloak improves warmth when worn.
- A cooking pot improves meal preparation when the household has ingredients and fuel.
- A decoration may improve comfort or status slightly, but cannot compensate for hunger.
- A tool improves work only when it is assigned to a worker and suitable for the job.

### 13.4 Diminishing returns

The first adequate bed matters more than a second decorative bed. The first usable winter garment matters more than a fifth cloak.

Use diminishing returns for non-essential goods. Luxury goods may improve prestige or comfort, but their effect should be capped and should never outweigh survival needs.

### 13.5 Satisfaction update

The existing Society System proposes:

- Household satisfaction starts at 70.
- Each season, it moves one quarter of the way toward a target calculated from a base of 70 plus modifiers.
- Below 50, work output falls through the mood factor.
- Below 40, new children are not conceived.
- Below 20 for two seasons, the family leaves.

Retain these as the initial household-level rules. Extend them with personal satisfaction and daily need states, but do not let daily fluctuations overwrite the seasonal baseline abruptly.

Suggested smoothing:

```text
new_satisfaction =
    current_satisfaction
    + (target_satisfaction - current_satisfaction) * adjustment_rate
```

The adjustment rate should be configurable. The existing starting value is 0.25 per season.

### 13.6 Village-level indicators

The government may monitor:

- Average household satisfaction
- Average personal satisfaction
- Percentage of households below subsistence
- Percentage of households with food insecurity
- Percentage of people without adequate clothing
- Percentage of workers without required tools
- Unemployment and idle adult rate
- Average housing condition
- Debt burden
- Market shortages
- Price changes
- Public service coverage

Aggregate indicators are diagnostic. They should not replace individual simulation.

---

## 14. Health, Illness, and Care

Health links food, housing, work, rest, clothing, and public services.

### 14.1 Health influences

- Food quantity and quality
- Water and sanitation, if tracked
- Cold and exposure
- Fatigue and overwork
- Injury at work
- Illness and disease events
- Housing conditions
- Access to a healer
- Age

### 14.2 Household and public responsibility

Households may pay for care, medicine, and rest. A government-funded healer may improve access and reduce mortality according to the existing Society System proposal.

Medical goods should be produced or imported through defined chains. They must not appear automatically when a person becomes ill.

---

## 15. Work, Wages, and Household Income

The existing job model remains the foundation.

### 15.1 Income types

- **Private production income:** household or business sells its output.
- **Public wages:** government pays workers such as builders, guards, teachers, healers, or priests.
- **Service income:** a household or business sells a service.
- **Other income:** inheritance, rent, gifts, or explicitly defined events.

### 15.2 Labour and daily schedule

A person cannot work continuously without rest or food. Work output should be affected by:

- Job aptitude
- Job skill
- Age
- Satisfaction
- Fatigue
- Health
- Pregnancy, where applicable
- Tool availability and condition
- Travel time
- Weather and season

The existing seasonal output formula remains a baseline. Daily simulation may distribute work across the season, but total output must remain consistent with the chosen labour and productivity rules.

### 15.3 Household pooling of income

The default rule is that household members contribute their earnings to the household economy. A configurable portion may be retained as personal spending money.

This preserves the existing principle that each family has its own income and pays its own living costs, while still allowing individuals to hold personal purses.

### 15.4 Unemployment

An adult without a job has no wage or production income unless another source is defined. Unemployment affects household budget, personal satisfaction, and village productivity.

The player may assign work, but job suitability, equipment, workplace capacity, and available inputs determine whether the assignment is productive.

---

## 16. Taxes, Fees, Debt, and Government Finance

The government is an economic actor, not an unlimited source of money.

### 16.1 Government revenue

- Sales tax
- Resource extraction fees
- Service fees
- Rent or property charges, if introduced
- Fines, if introduced
- External trade duties, if introduced

### 16.2 Government spending

- Public wages
- Construction materials
- Maintenance of public buildings and roads
- Public services
- Loans
- Emergency support
- Public purchases from households and businesses

### 16.3 Loans

Retain the existing Society System rules as the initial basis:

- Government may lend any amount.
- Interest is optional and defaults to zero.
- Government may recall all or part of a loan.
- If a household cannot repay, the unpaid amount remains debt.
- Half of the household's income is directed to repayment under the existing proposal.
- Unpaid recalled debt reduces satisfaction until cleared.

Loan principal is a transfer, not income or production. Repayment returns money to the lender; interest is a transfer from borrower to lender.

### 16.4 Government budget constraint

Government spending must be limited by treasury balance, approved credit, or explicitly recorded monetary policy. Public wages should not be paid from an invisible unlimited balance.

A government that raises wages or builds services without revenue must eventually face a funding constraint.

---

## 17. Seasonal and Daily Simulation

The game needs both daily routines and the existing seasonal economy.

### 17.1 Time scales

- **Frame / tick:** movement, animation, and local real-time behavior.
- **Daily:** meals, sleep, work schedule, shopping, household activities, fatigue.
- **Seasonal:** household budgeting, reserve checks, taxes, wages, debt, satisfaction, skills, literacy, aging, births, and deaths.
- **Annual:** long-term statistics, major price trends, population and infrastructure review.

The exact relationship between game minutes, days, seasons, and years must be configurable. The existing Society System's age-per-season rule is a prototype assumption and should be revisited when the calendar is finalized.

### 17.2 Daily cycle

1. Wake and update personal condition.
2. Household prepares breakfast and packed food.
3. People collect assigned equipment and travel to work.
4. Work progresses and consumes inputs.
5. People eat from carried provisions or accessible food services.
6. Work resumes or ends according to the schedule.
7. People return home.
8. Household prepares and consumes the evening meal.
9. People perform household, social, cultural, or leisure activities.
10. People sleep and recover fatigue.

### 17.3 Seasonal settlement cycle

Retain the existing seasonal order as the accounting checkpoint:

1. Finalize production and inventory changes for the period.
2. Consume household food and domestic fuel requirements.
3. Resolve sales, purchases, taxes, and resource fees.
4. Pay public wages and process loan repayments.
5. Evaluate reserves, debt, living standards, and satisfaction.
6. Update skills, literacy, and other progression.
7. Process aging, births, deaths, arrivals, and household changes.
8. Update market prices and seasonal production expectations.
9. Record the settlement-wide economic report.

Daily consumption must not be charged again during the seasonal settlement step. The seasonal checkpoint aggregates and reconciles daily transactions.

---

## 18. Seasons, Weather, and Demand

Seasonality should affect both production and everyday life.

### 18.1 Seasonal effects

- Crop output varies by season.
- Food reserves become more important before winter.
- Firewood demand rises in cold periods.
- Clothing needs change with temperature.
- Travel and work may be affected by weather.
- Some goods become scarce or more expensive during certain periods.
- Animal feed requirements and pasture availability vary.
- Construction and outdoor work may slow under severe weather.

The existing Society System's initial firewood baseline is one unit per household per season and five in winter. Treat these as initial balance values, not final historical constants.

### 18.2 Seasonal household planning

Before a season changes, households should:

- Review food reserves.
- Review fuel reserves.
- Buy or prepare suitable clothing.
- Repair essential tools and household fixtures.
- Adjust discretionary spending.
- Store or preserve surplus perishable food where possible.

---

## 19. Social and Community Life

People are members of households and a wider settlement.

### 19.1 Social interactions

Potential activities:

- Family meals
- Conversation with household members
- Visiting neighbours
- Community events
- Festivals
- Religious services
- Market visits
- Shared work
- Helping relatives

Social interactions should be scheduled when people have free time and the destination is accessible.

### 19.2 Public services

The existing Society System identifies future public services:

- Guard: safety
- School: learning and literacy
- Healer: fewer deaths and improved care
- Church: religious satisfaction and community life

Services should have operating costs, workers, capacity, access requirements, and measurable effects.

### 19.3 Social status

Status may emerge from:

- Occupation
- Wealth and property
- Clothing quality
- Housing quality
- Community role
- Education
- Religious or cultural position

Status should influence selected social interactions and expectations, not provide a universal bonus to every system.

---

## 20. Household AI and Decision-Making

Household AI should make understandable, consistent decisions.

### 20.1 Household planning loop

At a defined interval, each household:

1. Reads its member list and their needs.
2. Reads household and personal inventories.
3. Forecasts consumption and upcoming seasonal risks.
4. Calculates income, bills, debt, and savings.
5. Builds a ranked list of unmet needs.
6. Chooses purchases within budget.
7. Selects a seller based on price, quality, stock, and travel.
8. Executes transactions.
9. Allocates goods to household or personal use.
10. Updates its plan after significant changes.

### 20.2 Decision priorities

Use priority classes rather than a single opaque score:

- Critical: food, water, severe cold, essential medicine.
- Essential: basic clothing, sleep, required work tools, home safety.
- Maintenance: repairs, replacement goods, reserve restoration.
- Comfort: furniture upgrades, better meals, better clothing.
- Social: gifts, events, contributions.
- Luxury: decorative and prestigious goods.

Within a priority class, rank by urgency, expected benefit, affordability, and availability.

### 20.3 Avoid irrational purchases

Household AI must avoid:

- Buying goods it already has in sufficient quantity.
- Buying more perishables than it can store or consume.
- Buying luxury goods while survival needs are unmet.
- Buying tools incompatible with household jobs.
- Buying equipment when no member can use it.
- Spending reserved money needed for imminent taxes or debt.
- Purchasing from inaccessible or out-of-stock sellers.

---

## 21. Data Model for Godot 4

Use static `Resource` definitions for content and runtime `RefCounted` state objects for simulation entities. This follows the existing Society System approach.

### 21.1 Suggested definitions

```text
ItemDefinition
ConsumableDefinition
FoodDefinition
ClothingDefinition
EquipmentDefinition
FurnitureDefinition
ProductionRecipe
JobDefinition
NeedDefinition
HouseDefinition
MarketGoodDefinition
```

Definitions should describe stable properties, not an individual item's changing condition.

### 21.2 Suggested runtime objects

```text
PersonData
HouseholdData
InventoryData
ItemInstanceData
BusinessData
BuildingData
MarketListingData
TransactionData
LoanData
DailyScheduleData
PersonalNeedsData
HouseholdNeedsData
SatisfactionData
```

### 21.3 Item definition fields

```gdscript
class_name ItemDefinition
extends Resource

@export var item_id: StringName
@export var display_name: String
@export var category: StringName
@export var base_price: int
@export var stackable: bool = true
@export var max_stack: int = 100
@export var weight: float = 1.0
@export var storage_size: float = 1.0
@export var is_tradeable: bool = true
@export var is_perishable: bool = false
@export var shelf_life: float = 0.0
```

### 21.4 Item instance fields

Durable items require instance state:

```text
instance_id
item_definition_id
owner_type
owner_id
custodian_person_id
condition
durability
quality
created_at
expires_at
```

Stackable consumables may be stored as quantity batches with quality and expiry metadata.

### 21.5 Person data additions

```text
personal_inventory_id
personal_purse
current_activity
daily_schedule_id
personal_needs
personal_satisfaction
clothing_slots
equipment_slots
home_household_id
workplace_id
```

### 21.6 Household data additions

```text
household_inventory_id
money_balance
debt_balance
savings_target
food_reserve_target
fuel_reserve_target
house_fixture_ids[]
household_needs
living_standard
household_satisfaction
purchase_policy
```

### 21.7 Suggested system layout

```text
scripts/
├── society/
│   ├── person_data.gd
│   ├── household_data.gd
│   ├── population_manager.gd
│   ├── person_needs.gd
│   ├── household_needs.gd
│   ├── daily_schedule_manager.gd
│   ├── household_ai.gd
│   └── satisfaction_manager.gd
│
├── economy/
│   ├── economy_manager.gd
│   ├── account_manager.gd
│   ├── transaction_ledger.gd
│   ├── inventory_manager.gd
│   ├── ownership_manager.gd
│   ├── production_manager.gd
│   ├── consumption_manager.gd
│   ├── market_manager.gd
│   ├── pricing_manager.gd
│   ├── household_budget_manager.gd
│   ├── tax_manager.gd
│   └── loan_manager.gd
│
├── items/
│   ├── item_instance_data.gd
│   ├── item_definition.gd
│   ├── clothing_manager.gd
│   ├── equipment_manager.gd
│   └── durability_manager.gd
│
└── simulation/
    ├── calendar_manager.gd
    ├── daily_simulation.gd
    ├── seasonal_simulation.gd
    └── simulation_scheduler.gd

resources/
├── items/
├── foods/
├── clothing/
├── equipment/
├── furniture/
├── recipes/
├── needs/
└── jobs/
```

The exact folder structure may be adjusted to match the project's existing architecture. Avoid creating one manager per trivial operation; systems should have clear ownership and narrow responsibilities.

---

## 22. Simulation Performance

A full daily-life simulation can become expensive as population grows.

### 22.1 Simulation levels

Use multiple levels of detail:

- **Near / visible people:** detailed movement, animations, interactions, and local pathfinding.
- **Distant people:** schedule and activity state updates without continuous animation.
- **Off-screen households:** aggregate needs, consumption, purchases, and work using deterministic time steps.
- **Inactive or sleeping buildings:** process only relevant inventory, production, and condition changes.

The simulation outcome should remain consistent when a person moves between detailed and aggregated simulation.

### 22.2 Event-driven updates

Do not recalculate every system every frame.

Examples:

- Needs update at fixed intervals.
- Household budgets update at defined planning intervals.
- Market prices update after transactions or at scheduled intervals.
- Durability updates after work units.
- Spoilage updates at fixed simulation intervals.
- Satisfaction updates daily in small increments and is reconciled seasonally.

### 22.3 Determinism and save/load

Use stable IDs and explicit simulation timestamps. Random events should use controlled random number generators so bugs can be reproduced.

Save runtime state, not loaded script resources as mutable save data. Inventory, accounts, item instances, household decisions, and schedules must survive save/load without duplication or loss.

---

## 23. Essential Invariants and Automated Tests

These rules should be tested early and continuously.

### 23.1 Currency invariants

- Internal purchases transfer money; they do not create it.
- Total currency changes only through explicitly recorded external or monetary-policy events.
- A transaction cannot make an account negative unless credit is explicitly allowed.
- Taxes and fees must appear as transfers to the government.
- Loan principal is not income or production.

### 23.2 Inventory invariants

- An item exists in exactly one inventory or custody location at a time.
- Transferring an item decreases the source and increases the destination by the same amount.
- A purchase requires seller ownership and available stock.
- Consumption removes the exact quantity consumed.
- Spoilage removes stock through a recorded operation.
- Durable item repair changes condition; it does not create a second item.
- Equipment assignment never duplicates a tool.

### 23.3 Production invariants

- A recipe cannot run without required inputs, labour, and operating conditions.
- Output quantities match the recipe.
- By-products and waste are recorded when represented.
- A worker cannot use the same tool in two simultaneous jobs.
- A business cannot sell goods that it does not own.

### 23.4 Simulation invariants

- A person's daily food is not consumed twice.
- Packed food is transferred from household stock before being consumed.
- Seasonal accounting does not repeat daily consumption.
- A person cannot work, sleep, and travel simultaneously.
- An item cannot be equipped by multiple people simultaneously.
- Household satisfaction is derived from actual conditions, not just cash balance.

### 23.5 Required test scenarios

1. A household produces food, stores it, allocates daily meals, and consumes it without duplication.
2. A worker leaves home with packed food and eats it at work.
3. A household buys clothing from a shop; money moves to the seller and clothing moves to the household.
4. The household assigns clothing to a person; the garment remains one owned item.
5. A worker uses a household-owned axe; durability decreases and the axe remains owned by the household.
6. A workshop buys inputs, produces tools, and sells them to a household.
7. A household cannot buy goods when it lacks money or the seller lacks stock.
8. A market surplus remains unsold when no buyer exists.
9. Spoiled food is removed from stock and recorded.
10. A winter fuel shortage affects warmth and satisfaction.
11. A household with adequate money but poor housing does not receive a high housing score.
12. Total currency remains constant during purely internal trade.
13. A save/load cycle preserves all account balances, inventory quantities, item ownership, and custody.
14. The seasonal reconciliation does not double-charge daily food or fuel consumption.

---

## 24. Implementation Roadmap

The complete system is large. Build it in dependency order so each layer can be tested before the next one is introduced.

### Phase A — Economic correctness

- Separate government and household accounts.
- Add transaction ledger.
- Add inventory ownership and transfer operations.
- Enforce currency and inventory invariants.
- Implement finite market stock and finite buyers.

**Acceptance:** Internal trade cannot create money or goods.

### Phase B — Household economy

- Add household inventory.
- Add household budget and reserve targets.
- Add food and firewood consumption.
- Add household purchase decisions.
- Add taxes, fees, wages, and debt integration.

**Acceptance:** A household can earn, store, buy, consume, save, and become financially constrained.

### Phase C — Individual inventory and daily food

- Add personal inventory.
- Add food allocation from household storage.
- Add daily meal schedule.
- Add packed food and workplace eating.
- Add personal purse transfers.

**Acceptance:** A person can leave home with food, eat it, and return without inventory duplication.

### Phase D — Clothing and equipment

- Add clothing slots and condition.
- Add work equipment requirements.
- Add ownership and custody.
- Add durability and repair.
- Add household purchase priorities for clothing and tools.

**Acceptance:** People wear and use actual items; missing equipment has a real consequence.

### Phase E — Home goods and living standards

- Add furniture and household fixtures.
- Add house condition, capacity, heating, and storage.
- Add maintenance and repair.
- Add living-standard tiers based on sustained conditions.

**Acceptance:** Household comfort improves only when the relevant goods are purchased, installed, maintained, and used.

### Phase F — Needs and satisfaction

- Add personal needs.
- Add household satisfaction.
- Integrate health, rest, warmth, safety, and social contact.
- Preserve the existing seasonal satisfaction model as a stable baseline.
- Add village-level quality-of-life indicators.

**Acceptance:** Satisfaction responds to actual living conditions and has a measurable relationship with work output and household decisions.

### Phase G — Full daily routines

- Add daily schedules.
- Add shopping and travel.
- Add household tasks and social activities.
- Add off-screen simulation.
- Reconcile daily and seasonal accounting.

**Acceptance:** Visible and off-screen people follow consistent routines and produce equivalent economic results.

### Phase H — Advanced society and military integration

- Add services, medicine, education, and social institutions.
- Add advanced production and clothing chains.
- Add military equipment using the same inventory and durability systems.
- Add external trade contracts and regional economic relationships.

**Acceptance:** New systems reuse the same account, inventory, market, ownership, and needs infrastructure.

---

## 25. Recommended Initial Content Set

The first implementation should prove the system with a small but complete group of goods.

### 25.1 Household essentials

- Food
- Firewood
- Basic cooking pot
- Basic eating utensils
- Bed or sleeping place
- Blanket
- Storage chest

### 25.2 Personal essentials

- Basic body clothing
- Footwear
- Seasonal outer clothing
- Packed food
- Job-specific tool

### 25.3 First market goods

- Bread
- Raw or basic food
- Firewood
- Basic clothing
- Axe
- Pickaxe
- Simple furniture

### 25.4 First production chains

- Wheat → Flour → Bread
- Logs / branches → Firewood
- Raw wool → Wool cloth → Basic clothing
- Iron ore + fuel → Iron ingot; logs → planks; ingots + planks → tools
- Logs / planks → simple furniture

Exact recipe quantities, prices, durability, consumption rates, and market limits are balancing data. They must be tested together rather than chosen independently.

---

## 26. Final Design Decisions

The following decisions are the default rules for this system.

1. **Closed economy:** internal transactions do not create money or goods. External trade is explicit, limited, and recorded.
2. **Household as economic unit:** household income is pooled by default, with optional personal spending money.
3. **Individual inventory:** every person has a personal inventory for carried food, worn clothing, and personal belongings.
4. **Household inventory:** food reserves, fuel, furniture, household equipment, and spare goods belong to the household.
5. **Ownership versus custody:** a household may own tools or clothing assigned to a person; assignment does not transfer ownership.
6. **Daily food:** households provide meals at home and allocate packed food to members who work away from home.
7. **Clothing:** clothing is worn, has condition and durability, and must be replaced or repaired.
8. **Work tools:** jobs define required and optional equipment. Missing tools reduce or prevent work.
9. **Future weapons:** military equipment will reuse the same item, ownership, custody, and durability model.
10. **Household goods:** furniture and fixtures are durable goods that must be bought, installed, and maintained.
11. **Purchasing:** households buy according to need priority, budget, stock, quality, distance, and reserve targets.
12. **Finite markets:** unsold goods remain in inventory. No invisible unlimited buyer exists.
13. **Living standard:** based on sustained access to essentials, housing, clothing, equipment, and comfort—not cash alone.
14. **Satisfaction:** calculated for people and households from actual needs, conditions, relationships, and expectations.
15. **Two simulation scales:** daily routines and seasonal accounting coexist without double-counting.
16. **Data-driven content:** item definitions, needs, recipes, jobs, and house fixtures are Godot Resources; mutable runtime state is stored separately.
17. **Auditable simulation:** all money and goods changes are traceable and covered by automated invariants.

---

## 27. Relationship to Existing Design Documents

This document extends, rather than replaces, the existing project references:

- `Medieval_Dominion_Roadmap.md` — project scope, milestones, architecture, and development phases.
- `Medieval_Dominion_Society_System.md` — population, households, jobs, family economy, taxes, wages, loans, seasonal satisfaction, and population changes.
- `Medieval_Dominion_Resource_Economy.md` — resource categories, production chains, food, animal feed, tools, and ownership.

Where this document adds daily routines, personal inventory, clothing, household fixtures, market constraints, and closed-economy accounting, those are proposed extensions. Existing starting values remain prototype values and must be balanced through simulation tests.
