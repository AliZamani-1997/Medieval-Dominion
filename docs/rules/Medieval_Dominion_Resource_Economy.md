# Medieval Dominion — Resource Economy

**Document type:** Game design reference  
**Project:** Medieval Dominion  
**Purpose:** Define the resource taxonomy, production chains, livestock feed, food system, and resource ownership model for the game.

> **Design status:** This document combines resources and systems already identified in the project roadmap and society-system design with additional proposed content. Items beyond the initial MVP are suggestions for future development, not implemented features.

---

## 1. Resource Categories

The resource system is divided into the following categories:

1. Raw Resources
2. Processed Resources
3. Tools and Equipment
4. Animal Feed
5. Raw Human Food
6. Basic Food Products
7. Cooked Meals

Resources should have stable IDs so they can be referenced by buildings, recipes, inventories, markets, and simulation systems.

## 2. Raw Resources

Raw resources are gathered, harvested, mined, or obtained from animals. They are the inputs for production chains.

### 2.1 Agricultural and Plant Resources

| Resource ID | Display Name | Source |
|---|---|---|
| `WHEAT` | Wheat | Wheat farm |
| `BARLEY` | Barley | Barley farm |
| `RYE` | Rye | Rye farm |
| `CORN` | Corn | Corn farm |
| `POTATO` | Potato | Vegetable farm |
| `CARROT` | Carrot | Vegetable farm |
| `CABBAGE` | Cabbage | Vegetable farm |
| `ONION` | Onion | Vegetable farm |
| `BEET` | Beetroot | Vegetable farm |
| `GRAPES` | Grapes | Vineyard |
| `APPLE` | Apple | Orchard |
| `BERRIES` | Berries | Gathering / berry bushes |
| `FLAX` | Flax | Flax farm |
| `COTTON` | Cotton | Cotton farm |

### 2.2 Forest Resources

| Resource ID | Display Name | Source |
|---|---|---|
| `LOG` | Timber / Logs | Forest / Woodcutter |
| `BRANCH` | Branches / Raw Firewood | Forest gathering |
| `RESIN` | Resin | Forest gathering |
| `HERBS` | Medicinal Herbs | Forest gathering |
| `MUSHROOM` | Mushrooms | Forest gathering |
| `WILD_HONEY` | Wild Honey | Wild beehives |

### 2.3 Mineral Resources

| Resource ID | Display Name | Source |
|---|---|---|
| `STONE` | Stone | Stone quarry |
| `LIMESTONE` | Limestone | Limestone quarry |
| `IRON_ORE` | Iron Ore | Iron mine |
| `COPPER_ORE` | Copper Ore | Copper mine |
| `COAL` | Coal | Coal mine |
| `CLAY` | Clay | Clay pit |
| `SAND` | Sand | Sand deposit |
| `RAW_SALT` | Raw Salt | Salt deposit / salt works |
| `GOLD_ORE` | Gold Ore | Gold mine |

### 2.4 Animal Products and By-products

| Resource ID | Display Name | Source |
|---|---|---|
| `MILK` | Milk | Cows / sheep |
| `EGG` | Eggs | Chickens |
| `RAW_WOOL` | Raw Wool | Sheep |
| `RAW_HIDE` | Raw Hide | Livestock |
| `RAW_MEAT` | Raw Meat | Livestock / hunting |
| `ANIMAL_FAT` | Animal Fat | Livestock processing |
| `FEATHER` | Feathers | Chickens / birds |
| `MANURE` | Animal Manure | Livestock |

---

## 3. Processed Resources

Processed resources are created by converting raw resources in production buildings.

| Resource ID | Display Name | Inputs | Production Building |
|---|---|---|---|
| `PLANK` | Planks | `LOG` | Sawmill |
| `FIREWOOD` | Firewood | `LOG`, `BRANCH` | Woodcutter / Firewood Splitter |
| `WHEAT_FLOUR` | Wheat Flour | `WHEAT` | Windmill / Watermill |
| `BARLEY_FLOUR` | Barley Flour | `BARLEY` | Windmill / Watermill |
| `RYE_FLOUR` | Rye Flour | `RYE` | Windmill / Watermill |
| `BRICK` | Bricks | `CLAY`, fuel | Brick Kiln |
| `LIME` | Lime | `LIMESTONE`, fuel | Lime Kiln |
| `IRON_INGOT` | Iron Ingots | `IRON_ORE`, fuel | Smelting Furnace |
| `COPPER_INGOT` | Copper Ingots | `COPPER_ORE`, fuel | Smelting Furnace |
| `GLASS` | Glass | `SAND`, fuel | Glassworks |
| `WOOL_CLOTH` | Wool Cloth | `RAW_WOOL` | Weaver |
| `LINEN` | Linen | `FLAX` | Flax Processing / Weaver |
| `LEATHER` | Leather | `RAW_HIDE` | Tannery |
| `CHEESE` | Cheese | `MILK` | Dairy |
| `BUTTER` | Butter | `MILK` | Dairy |
| `HONEY` | Honey | `WILD_HONEY` | Apiary / Honey Processing |
| `FERTILIZER` | Fertilizer | `MANURE` | Compost Yard |

Some recipes may require additional inputs such as water, fuel, or labour. Exact quantities and production times should be defined during balancing.

---

## 4. Tools and Equipment

Tools are production-support items. They may improve worker productivity and can have durability, requiring repair or replacement.

| Resource ID | Display Name | Main Materials | Primary Use |
|---|---|---|---|
| `AXE` | Axe | Iron + Wood | Improves woodcutting |
| `PICKAXE` | Pickaxe | Iron + Wood | Improves mining |
| `SHOVEL` | Shovel | Iron + Wood | Farming and construction support |
| `SCYTHE` | Scythe | Iron + Wood | Improves harvesting |
| `HAMMER` | Hammer | Iron + Wood | Construction |
| `SAW` | Saw | Iron + Wood | Wood processing |
| `PLOUGH` | Plough | Iron + Wood | Improves field preparation |
| `HANDCART` | Handcart | Wood + Iron | Transport capacity |
| `BUCKET` | Bucket | Wood or Iron | Carrying liquids and materials |
| `WATER_BUCKET` | Water Bucket | Wood + Iron | Water transport |

### 4.1 Tool Quality

A future tool-quality system may include:

- **Basic:** Lower durability and productivity bonus.
- **Standard:** Normal durability and productivity bonus.
- **Advanced:** Higher durability and productivity bonus.

Tool quality, durability, repair costs, and productivity bonuses require balancing.

---

## 5. Animal Feed

Animal feed is consumed by livestock. Feed quantity and quality may affect animal health, growth, and the production of milk, eggs, wool, and meat.

| Resource ID | Display Name | Typical Inputs / Source |
|---|---|---|
| `FRESH_FODDER` | Fresh Fodder | Fresh grass and pasture |
| `HAY` | Hay | Dried grass |
| `STRAW` | Straw | Cereal crop by-product |
| `GRAIN_FEED` | Grain Feed | Wheat, barley, or corn |
| `ROOT_FEED` | Root Crop Feed | Potatoes, beets, and other root crops |
| `ANIMAL_FEED` | Mixed Animal Feed | Combined feed ingredients |

### 5.1 Livestock Feed and Outputs

| Animal | Typical Feed | Main Outputs |
|---|---|---|
| Cow | Fresh fodder, hay, straw, grain | Milk, meat, hide, manure |
| Sheep | Fresh fodder, hay, straw | Wool, meat, hide, milk, manure |
| Chicken | Grains, mixed feed | Eggs, meat, feathers, manure |
| Pig | Grains, root crops, food scraps | Meat, hide, fat, manure |
| Horse | Fresh fodder, hay, grain | Transport and work capacity |

The exact feed requirements and output rates should be defined per animal type and season.

---

## 6. Raw Human Food

These resources can be consumed directly or used as ingredients in food production.

| Resource ID | Display Name |
|---|---|
| `WHEAT` | Wheat |
| `BARLEY` | Barley |
| `CORN` | Corn |
| `POTATO` | Potato |
| `CARROT` | Carrot |
| `CABBAGE` | Cabbage |
| `ONION` | Onion |
| `APPLE` | Apple |
| `GRAPES` | Grapes |
| `MUSHROOM` | Mushrooms |
| `RAW_MEAT` | Raw Meat |
| `RAW_FISH` | Raw Fish |
| `MILK` | Milk |
| `EGG` | Eggs |
| `HONEY` | Honey |
| `SALT` | Salt |

Some entries, such as raw fish and salt as a separate refined resource, are proposed additions to the initial resource list.

---

## 7. Basic Food Products

Basic food products are relatively simple foods intended to provide affordable, regular sustenance.

| Resource ID | Display Name | Inputs | Production Building |
|---|---|---|---|
| `BREAD` | Wheat Bread | Wheat flour, water, fuel | Bakery |
| `BARLEY_BREAD` | Barley Bread | Barley flour, water, fuel | Bakery |
| `RYE_BREAD` | Rye Bread | Rye flour, water, fuel | Bakery |
| `PORRIDGE` | Porridge | Barley, water or milk | Kitchen |
| `BOILED_POTATO` | Boiled Potato | Potato, water, fuel | Kitchen |
| `COOKED_VEGETABLES` | Cooked Vegetables | Vegetables, water, fuel | Kitchen |
| `DRIED_FISH` | Dried Fish | Fish, salt | Smokehouse / Drying Rack |
| `DRIED_MEAT` | Dried Meat | Meat, salt | Smokehouse / Drying Rack |

Basic foods should be affordable and available in sufficient quantities to support everyday household consumption.

---

## 8. Cooked Meals

Cooked meals use multiple ingredients and may contribute to food variety and household satisfaction.

| Resource ID | Display Name | Inputs | Production Building |
|---|---|---|---|
| `VEGETABLE_SOUP` | Vegetable Soup | Carrot, cabbage, onion, water | Kitchen |
| `MEAT_SOUP` | Meat Soup | Meat, vegetables, water | Kitchen |
| `MEAT_STEW` | Meat Stew | Meat, onion, vegetables | Kitchen |
| `ROAST_CHICKEN` | Roast Chicken | Raw chicken, salt, fuel | Kitchen |
| `COOKED_FISH` | Cooked Fish | Raw fish, salt, fuel | Kitchen |
| `ROAST_MEAT` | Roast Meat | Raw meat, salt, fuel | Kitchen |
| `OMELET` | Omelet | Eggs, onion | Kitchen |
| `BREAD_CHEESE` | Bread and Cheese | Bread, cheese | Kitchen / Household |
| `BEAN_STEW` | Bean Stew | Beans, onion, water | Kitchen |
| `MEAT_PIE` | Meat Pie | Flour, meat, eggs, fuel | Bakery |

Beans and water as explicit resource entries are proposed additions and should be included in the resource definitions if these recipes are adopted.

### 8.1 Food Attributes

Food can be evaluated through three separate attributes:

- **Food Quantity:** The amount of food available to a household.
- **Food Diversity:** The variety of food types available.
- **Food Quality:** The nutritional or quality value assigned to food.

A possible design direction is for basic foods such as bread to satisfy basic consumption needs, while food diversity and quality influence household satisfaction and health. Exact rules remain to be designed and balanced.

---

## 9. Main Production Chains

### 9.1 Agriculture and Bread Production

```text
Farmland + Seeds + Labour
          |
          v
        Wheat
          |
          v
        Mill
          |
          v
      Wheat Flour
          |
          v
       Bakery <--- Water + Fuel
          |
          v
         Bread
```

### 9.2 Wood and Tool Production

```text
Forest
  |
  v
Logs ---------------------> Firewood Splitter
  |                               |
  v                               v
Sawmill                         Firewood
  |
  v
Planks

Iron Mine                    Firewood / Fuel
    |                              |
    v                              v
Iron Ore -----------------> Smelting Furnace
                                  |
                                  v
                              Iron Ingots
                                  |
                                  v
                              Blacksmith
                                  |
                    Planks + Iron Ingots
                                  |
                                  v
                                Tools
```

### 9.3 Livestock Production

```text
Pasture / Farmland
       |
       v
Grass, Hay, Straw, Grain, Root Crops
       |
       v
    Animal Feed
       |
       v
    Livestock
       |
       +----> Milk ------> Dairy ------> Cheese / Butter
       |
       +----> Eggs
       |
       +----> Meat ------> Kitchen / Smokehouse
       |
       +----> Wool ------> Weaver ------> Wool Cloth
       |
       +----> Hide ------> Tannery ------> Leather
       |
       +----> Manure ----> Compost Yard -> Fertilizer
```

### 9.4 Construction Materials

```text
Logs --------------------> Sawmill ------------> Planks
Stone Deposit -----------> Quarry -------------> Stone
Iron Ore + Fuel ---------> Smelting Furnace ---> Iron Ingots
Clay + Fuel -------------> Brick Kiln ----------> Bricks
Limestone + Fuel --------> Lime Kiln -----------> Lime
Sand + Fuel -------------> Glassworks ----------> Glass
```

---

## 10. Production Buildings

The following buildings are proposed to support the resource economy.

### 10.1 Extraction and Gathering

- Stone Quarry
- Iron Mine
- Coal Mine
- Clay Pit
- Sand Gathering Site
- Farms
- Orchard
- Vineyard
- Pasture
- Forest Gathering Site

### 10.2 Wood Processing

- Sawmill
- Firewood Splitter

### 10.3 Food Processing

- Windmill / Watermill
- Bakery
- Kitchen
- Smokehouse / Drying Rack

### 10.4 Livestock and Animal Products

- Cattle Farm
- Chicken Coop
- Sheep Farm
- Pig Farm
- Dairy
- Tannery
- Weaver
- Compost Yard

### 10.5 Metalworking and Materials

- Smelting Furnace
- Blacksmith
- Brick Kiln
- Lime Kiln
- Glassworks

The building list is a development proposal. It does not imply that all buildings are part of the initial MVP.

---

## 11. Resource Ownership and the Economy

The resource ownership model must remain consistent with the Society System.

### 11.1 Natural Resources — Government-Owned

Natural resources and extraction sites belong to the government, including:

- Land
- Forests
- Mines and mineral deposits

Households or workers may use these resources under the rules defined by the government economy, including applicable resource fees.

### 11.2 Household Products — Household-Owned

Products created by a household or private producer belong to that household after applicable resource fees have been paid. Examples include:

- Wheat
- Wood
- Milk
- Meat

The household may consume, store, or sell its products according to the market and society rules.

### 11.3 Public Resources — Government-Owned

Resources held in government storage or purchased by the government belong to the government. Examples include:

- Government warehouse stock
- Construction materials purchased for public projects
- Goods acquired through government spending or taxation

### 11.4 Separate Financial Accounts

The economy must maintain separate balances for:

- The government treasury
- Each household's money balance

Household money must not be merged into a single shared village balance. Household income, expenses, savings, and debts should be tracked independently.

---

## 12. Resource Data Model for Godot

The resource economy should be data-driven. Resource definitions and production recipes should be stored as Godot `Resource` assets, allowing content to be expanded without hard-coding every resource into gameplay logic.

### 12.1 ResourceDefinition

Suggested initial structure:

```gdscript
class_name ResourceDefinition
extends Resource

enum ResourceCategory {
    RAW,
    PROCESSED,
    TOOL,
    ANIMAL_FEED,
    HUMAN_FOOD
}

@export var resource_id: StringName
@export var display_name: String
@export var category: ResourceCategory

@export var is_tradeable: bool = true
@export var is_perishable: bool = false

@export var base_price: int = 100   # hundredths of a coin
@export var storage_size: float = 1.0
```

Potential future fields include:

- Resource description
- Icon or inventory texture
- Storage requirements
- Shelf life / spoilage rate
- Base market price
- Resource weight or volume
- Whether the resource can be consumed by humans or animals
- Whether the resource is renewable

These fields should be added when required by implemented systems.

### 12.2 ProductionRecipe

Suggested initial structure:

```gdscript
class_name ProductionRecipe
extends Resource

@export var recipe_id: StringName
@export var building_id: StringName

@export var inputs: Dictionary
@export var outputs: Dictionary

@export var production_time: float = 1.0
@export var required_workers: int = 1
```

### 12.3 Example Recipe: Bread

Example recipe data:

```text
Recipe ID: MAKE_BREAD
Building: BAKERY
Inputs:
  WHEAT_FLOUR: 2
  FIREWOOD: 1
Outputs:
  BREAD: 4
```

The quantities above are illustrative placeholders, not final balance values. Recipe quantities, production time, worker requirements, and fuel consumption must be tested and balanced.

---

## 13. Suggested Implementation Priorities

To avoid making the first playable version unnecessarily complex, introduce the resource economy in stages.

### Stage 1 — Initial MVP

Keep the first playable economy focused on the resources already identified in the project roadmap:

- Wood
- Stone
- Food
- Gold

Initial worker roles:

- Farmer → Food
- Woodcutter → Wood
- Quarryman → Stone
- Builder → Construction work
- Guard → Security

The initial roadmap also identifies the following production chain for a later or expanded MVP step:

```text
Wheat -> Mill -> Flour -> Bakery -> Bread
```

### Stage 2 — Basic Processing

Add a small number of production chains:

- Logs → Planks
- Logs / Branches → Firewood
- Wheat → Flour → Bread
- Clay → Bricks

### Stage 3 — Livestock and Food Variety

Add:

- Livestock
- Animal feed
- Milk, eggs, meat, wool, and manure
- Dairy and basic cooked meals
- Food diversity and quality rules

### Stage 4 — Advanced Industry

Add:

- Iron and copper production
- Tools and tool durability
- Leather and textiles
- Glass, lime, and advanced construction materials
- Expanded market and trade systems

---

## 14. Design Rules and Open Balancing Tasks

The following rules should guide implementation:

1. Every resource must have a unique, stable ID.
2. Production recipes must define their inputs and outputs explicitly.
3. Buildings should reference recipes through data, not duplicated hard-coded logic.
4. Resource ownership must be tracked separately for households and the government.
5. Household inventories and government storage must remain separate.
6. Perishable resources should only spoil if the relevant storage and time systems are implemented.
7. Tools may have durability and productivity effects, but these should be introduced after the basic production loop works.
8. Animal feed requirements and animal outputs must be configurable by species.
9. Recipe quantities and market prices are balance data, not fixed assumptions.
10. The initial MVP should remain small; proposed resources should be added incrementally.

### Open Tasks

- Finalize the resource list for the MVP.
- Decide which raw foods can be consumed without processing.
- Define whether water is a tracked resource or an abstract production requirement.
- Define resource spoilage and storage rules.
- Set production quantities, times, and worker requirements.
- Define tool durability and repair mechanics.
- Define animal feed consumption and output rates.
- Define how food quantity, diversity, and quality affect household needs and satisfaction.
- Define prices, resource fees, taxes, and market rules in coordination with the Society System.

---

## 15. Relationship to Other Design Documents

This document should be maintained alongside:

- `Medieval_Dominion_Roadmap.md` — project scope, MVP, architecture, and development phases.
- `Medieval_Dominion_Society_System.md` — population, households, jobs, ownership, household economy, taxation, wages, and seasonal simulation.

If a resource or mechanic is not included in those documents, treat it as a proposal until it is explicitly accepted into the project design.
