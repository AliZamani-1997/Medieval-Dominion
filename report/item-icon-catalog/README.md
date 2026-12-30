# Medieval Dominion — Complete Item, Resource & Icon Catalog (SVG Pack)

**Date:** 2026-12-30 · **Purpose:** a single-file art brief and ready-to-use SVG pack for every item, resource, animal, crop and 3D model that needs an icon or a model in Medieval Dominion.

Everything below is extracted from the running Godot project (`resources/`, `assets/ui/icons/`, `assets/models/`, `scripts/`) and the authoritative rule docs (`docs/rules/`). `docs/` was not modified.

> **Update (2026-12-30):** the owner supplied a full-colour 256×256 item icon set in `icons/items/` (now 229 SVGs + `icons/manifest.json` + four decorative rarity backgrounds, including all 31 previously requested icons). Those production-quality icons supersede the drafts in section 12 for all mapped IDs: see `scripts/ui/item_icon_catalog.gd` for the live ID → `icons/items/<slug>.svg` mapping. `icons/WANTED.md` is the single place for future requests and currently has none pending. Backgrounds (`level_1_green` … `level_4_red`) indicate rarity/value visually only and have no gameplay effect.

## 1. How to use this file

- **Existing icons (65)** are embedded verbatim from `assets/ui/icons/*.svg` — use them as the style reference or drop them straight back in.
- **New SVG drafts (76)** follow the exact same 64×64 monochrome style and are ready to paste into `assets/ui/icons/<name>.svg` or redraw with your own art.
- To activate a new icon in Godot: save `assets/ui/icons/<name>.svg`, add `<name>` to `UiIcons.CATALOG` in `scripts/ui/ui_icons.gd`, and add it to `RESOURCE_ICONS`, `JOB_ICONS`, `ACTIVITY_ICONS`, `ROLE_ICONS` or the relevant panel mapping. Run `godot --headless --path . --import` afterwards.
- **Important:** icons are **white line art** tinted at runtime via `modulate` / `icon_*_color`; do not bake colors into the SVG (see `scripts/ui/ui_theme.gd` for the palette).
- Naming: icon files use `snake_case`; 3D GLB files use `<PREFIX>_<Type>_<Variant>_<Level_or_Stage>` (see `medieval-naming-conventions` skill).

## 2. Icon design standard

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <!-- simple bold silhouette; solid details use fill="#ffffff" stroke="none" -->
</svg>
```

- Canvas: `viewBox="0 0 64 64"`, no width/height attributes (Godot scales to 16–36 px in UI).
- Stroke: `#ffffff`, `stroke-width="5"`, round caps and joins; solid accents: `fill="#ffffff" stroke="none"`.
- Aim for a readable silhouette at 18 px; avoid thin hatching or fine text.
- Palette applied in Godot: gold `#f0c868` (coin), warm `#e6c26a` (food), wood `#b98a5a`, stone `#b9b3a6`, iron `#a9bccf`, leather `#c98f5c`, cloth `#c9a6c4`.

## 3. Status summary

| Group | Count | Icon status | 3D model status |
|---|---:|---|---|
| Existing UI / system / resource SVGs | 65 | Ready in `assets/ui/icons/` | — |
| Implemented market & workshop goods | 9 market goods + iron/leather/cloth | 7 existing + 6 new drafts (`clay`, `planks`, `firewood`, `flour`, `bread`, `bricks`) | Abstract stock; props missing |
| Durable items (`resources/items/`) | 12 | 12 new drafts | Separate prop GLBs missing |
| Military equipment (`resources/equipment/`) | 9 | 9 new drafts | Attachable GLBs missing |
| Extra combat profiles (`resources/military/combat/`) | 13 weapons + 5 shields + 7 armour | 16 new drafts + 9 mapped | Attachable GLBs missing |
| Training courses (`resources/military/combat/courses/`) | 7 | 7 new drafts | — |
| Animals | 7 species | 7 new drafts | 7 GLBs ready (`CHR_Animal_*_A.glb`) |
| Crops | 7 crops × 5 stages | 7 new drafts | 35 GLBs ready (`VEG_Crop_*_S*.glb`) |
| Buildings / characters / trees | 18 curated buildings, 10 characters, 3 trees | Reuse `house`, `workshop`, `church`, `school`, `healer`, `job_*`, `sword`, `shield` | 91 GLBs ready (incl. `_LOD1`) |
| Planned resources from rule docs (S10+) | ~50 | 12 core drafts + naming wishlist | Mine / pit props missing |

---

## 4. Goods and resources (implemented in Godot)

Market prices are in hundredths of a coin (`scripts/economy/market.gd`); equipment workshop material prices in `scripts/military/equipment/equipment_manager.gd`.

| ID | Display name | Where / recipe | Price (coins) | Icon now | Required / proposed SVG | 3D model |
|---|---|---|---:|---|---|---|
| coin | Coins | Treasury / wages / tax | 1 | `coin.svg` (existing) | — | — |
| food | Food | Farmer, rations, 2 food → 1 flour | 1.00 | `food.svg` (existing) | — | crop GLBs |
| wood | Wood | Woodcutter, sawmill, firewood, fuel | 2.00 | `wood.svg` (existing) | — | tree GLBs |
| stone | Stone | Quarryman, building | 3.00 | `stone.svg` (existing) | — | quarry prop missing |
| clay | Clay | Trader, 2 clay + 1 wood → 2 bricks | 1.00 | none | `clay.svg` (new draft) | clay pit missing |
| planks | Planks | 2 wood → 1 planks (Saw Planks) | 6.00 | none | `planks.svg` (new draft) | none |
| firewood | Firewood | 1 wood → 2 firewood (Split Firewood) | 2.00 | none | `firewood.svg` (new draft) | none |
| flour | Flour | 2 food → 1 flour (Mill Flour); bread input | 4.00 | none | `flour.svg` (new draft) | none |
| bread | Bread | 1 flour + 1 wood → 2 bread (Bake Bread) | 4.00 | none | `bread.svg` (new draft) | none |
| bricks | Bricks | 2 clay + 1 wood → 2 bricks (Fire Bricks) | 4.00 | none | `bricks.svg` (new draft) | none |
| iron | Iron | Equipment recipes (mail, helmet, spear, sword) | 5.00 | `iron.svg` (existing) | — | iron mine missing |
| leather | Leather | Equipment recipes (gambeson, boots, bow) | 2.50 | `leather.svg` (existing) | — | tannery missing |
| cloth | Cloth | Equipment recipes (gambeson) | 3.00 | `cloth.svg` (existing) | — | weaver missing |

### Workshop recipe inputs / outputs (art brief)

| Recipe (`resources/production/recipes/`) | Inputs | Output |
|---|---|---|
| `recipe_planks` — Saw Planks | 2 wood | 1 planks |
| `recipe_firewood` — Split Firewood | 1 wood | 2 firewood |
| `recipe_flour` — Mill Flour | 2 food | 1 flour |
| `recipe_bread` — Bake Bread | 1 flour + 1 wood | 2 bread |
| `recipe_bricks` — Fire Bricks | 2 clay + 1 wood | 2 bricks |

---

## 5. Durable items (`resources/items/*.tres`)

| ID | Display name | Category / slot | Icon now | Proposed SVG | 3D model |
|---|---|---|---|---|---|
| `tool_hoe` | Hoe | tool / TOOL | none (generic `job_farmer`) | `tool_hoe.svg` (new) | separate 3D prop missing |
| `tool_axe` | Axe | tool / TOOL | none (generic `job_woodcutter`) | `tool_axe.svg` (new) | separate 3D prop missing |
| `tool_pickaxe` | Pickaxe | tool / TOOL | none (generic `job_quarryman`) | `tool_pickaxe.svg` (new) | separate 3D prop missing |
| `tool_hammer` | Hammer | tool / TOOL | none (generic `job_builder`) | `tool_hammer.svg` (new) | separate 3D prop missing |
| `clothing_tunic` | Linen Tunic | clothing / BODY_CLOTHING | none | `clothing_tunic.svg` (new) | separate 3D prop missing |
| `clothing_cloak` | Wool Cloak | clothing / OUTER_CLOTHING | none | `clothing_cloak.svg` (new) | separate 3D prop missing |
| `clothing_cap` | Wool Cap | clothing / HEADWEAR | none | `clothing_cap.svg` (new) | separate 3D prop missing |
| `clothing_shoes` | Leather Shoes | clothing / FOOTWEAR | none | `clothing_shoes.svg` (new) | separate 3D prop missing |
| `furniture_bed` | Bed | furniture / comfort | none | `furniture_bed.svg` (new) | separate 3D prop missing |
| `furniture_blanket` | Blanket | furniture / comfort | none | `furniture_blanket.svg` (new) | separate 3D prop missing |
| `furniture_chest` | Storage Chest | furniture / storage +20 food | none | `furniture_chest.svg` (new) | separate 3D prop missing |
| `furniture_pot` | Cooking Pot | furniture / comfort | none | `furniture_pot.svg` (new) | separate 3D prop missing |

---

## 6. Military equipment (`resources/equipment/*.tres`)

| ID | Display name | Category / value | Recipe inputs | Icon now | Proposed SVG | 3D model |
|---|---|---|---|---|---|---|
| `weapon_club` | Wooden Club | weapon / 2.00 coins | 2 wood | generic `sword` | `weapon_club.svg` (new) | `WPN_*`/`ARM_*` attachment GLB missing |
| `weapon_spear` | Spear | weapon / 5.00 coins | 2 wood + 1 iron | generic `sword` | `weapon_spear.svg` (new) | `WPN_*`/`ARM_*` attachment GLB missing |
| `weapon_sword` | Sword | weapon / 12.00 coins | 3 iron | `sword.svg` (generic) | `weapon_sword.svg` (new) | `WPN_*`/`ARM_*` attachment GLB missing |
| `weapon_bow` | Hunting Bow | weapon / 6.00 coins | 2 wood + 1 leather | generic `sword` | `weapon_bow.svg` (new) | `WPN_*`/`ARM_*` attachment GLB missing |
| `shield_wooden` | Wooden Shield | shield / 4.00 coins | 3 wood | `shield.svg` (generic) | `shield_wooden.svg` (new) | `WPN_*`/`ARM_*` attachment GLB missing |
| `armor_gambeson` | Padded Gambeson | body_armor / 8.00 coins | 2 cloth + 1 leather | `armor.svg` (generic) | `armor_gambeson.svg` (new) | `WPN_*`/`ARM_*` attachment GLB missing |
| `armor_mail` | Mail Shirt | body_armor / 25.00 coins | 5 iron | `armor.svg` (generic) | `armor_mail.svg` (new) | `WPN_*`/`ARM_*` attachment GLB missing |
| `helmet_iron` | Iron Helmet | head_armor / 6.00 coins | 2 iron | `armor.svg` (generic) | `helmet_iron.svg` (new) | `WPN_*`/`ARM_*` attachment GLB missing |
| `boots_leather` | Leather Boots | footwear / 3.00 coins | 2 leather | none | `boots_leather.svg` (new) | `WPN_*`/`ARM_*` attachment GLB missing |

---

## 7. Combat profiles, courses and guard buildings (S11)

### Weapons (`resources/military/combat/weapons/`, rule §5.4)

| Profile ID | Display name | Damage / reach / sec | Mapped equipment or tool | Icon |
|---|---|---|---|---|
| `fists` | Fists | 5 / 0.7 m / 1.2 s | empty hands | `person.svg` (reuse) |
| `work_tool` | Work tool | 10 / 1.3 m / 1.6 s | `tool_axe`, `tool_hoe`, `tool_hammer`, `tool_pickaxe` | `tool_axe.svg` (new) |
| `dagger` | Dagger | 10 / 0.8 m / 0.9 s | future equipment | `dagger.svg` (new) |
| `sword` | Sword | 18 / 1.2 m / 1.2 s | `weapon_sword` | `weapon_sword.svg` (new) |
| `axe` | Axe | 20 / 1.1 m / 1.4 s | `weapon_club` | `axe.svg` (new) |
| `mace` | Mace | 17 / 1.1 m / 1.4 s (30% armour pierce) | future equipment | `mace.svg` (new) |
| `flail` | Flail | 19 / 1.3 m / 1.7 s (½ shield block) | future equipment | `flail.svg` (new) |
| `spear` | Spear | 16 / 2.2 m / 1.4 s (×1.5 vs charge) | `weapon_spear` | `weapon_spear.svg` (new) |
| `halberd` | Halberd | 24 / 2.2 m / 1.9 s (two hands) | future equipment | `halberd.svg` (new) |
| `greatsword` | Greatsword | 28 / 1.6 m / 2.0 s (two hands) | future equipment | `greatsword.svg` (new) |
| `javelin` | Javelin | 20 / 18 m / 2.5 s (×3) | future equipment | `javelin.svg` (new) |
| `bow` | Bow | 14 / 30 m / 2.5 s (×20 arrows) | `weapon_bow` | `weapon_bow.svg` (new) |
| `crossbow` | Crossbow | 24 / 28 m / 4.5 s (30% pierce, ×16 bolts) | future equipment | `crossbow.svg` (new) |

### Shields (rule §5.4)

| Profile ID | Display name | Block / missile / speed penalty | Mapped equipment | Icon |
|---|---|---|---|---|
| `buckler` | Buckler | 15% / 15% / 0% | future | `buckler.svg` (new) |
| `round` | Round shield | 25% / 25% / 3% | `shield_wooden` | `shield_wooden.svg` (new) |
| `heater` | Heater shield | 28% / 28% / 3% | future | `heater.svg` (new) |
| `kite` | Kite shield | 35% / 35% / 6% | future | `kite.svg` (new) |
| `tower` | Tower shield | 45% / 65% / 12% | future | `tower.svg` (new) |

### Body armour and helmet (rule §5.4, total protection cap 65%)

| Profile ID | Display name | Protection / speed penalty | Mapped equipment | Icon |
|---|---|---|---|---|
| `gambeson` | Gambeson | 15% / 2% | `armor_gambeson` | `armor_gambeson.svg` (new) |
| `leather` | Leather armour | 20% / 3% | future | `armor_leather.svg` (new) |
| `brigandine` | Brigandine | 35% / 7% | future | `brigandine.svg` (new) |
| `chainmail` | Chainmail | 40% / 10% | `armor_mail` | `armor_mail.svg` (new) |
| `scale` | Scale armour | 45% / 12% | future | `scale.svg` (new) |
| `plate` | Plate armour | 55% / 16% | future | `plate.svg` (new) |
| `helmet` | Helmet | +8% / +1% (HEAD) | `helmet_iron` | `helmet_iron.svg` (new) |

### Guard training courses (`resources/military/combat/courses/`)

| Course ID | Display name | Improves | Icon |
|---|---|---|---|
| `melee` | Melee | Hit chance with hand weapons | `course_melee.svg` (new) |
| `archery` | Archery | Hit chance with bow and crossbow | `course_archery.svg` (new) |
| `defence` | Defence | Blocking and avoiding hits | `course_defence.svg` (new) |
| `conditioning` | Conditioning | Strength or speed (+1 to better) | `course_conditioning.svg` (new) |
| `discipline` | Discipline | Morale and obedience | `course_discipline.svg` (new) |
| `leadership` | Leadership | Squad command | `course_leadership.svg` (new) |
| `field_care` | Field care | Lowers death chance of nearby wounded | `course_field_care.svg` (new) |

### Guard buildings (`resources/military/combat/guard_buildings/`)

| Level | Display name | Places / cap / cost | Existing icon to reuse | 3D model |
|---|---|---|---|---|
| L1 | Watch platform | 2 / 30 / 10 coins | `shield.svg` or `house.svg` | `BLD_Guard_L1.glb` missing |
| L2 | Watchtower | 4 / 60 / 20 coins | `shield.svg` or `house.svg` | `BLD_Guard_L2.glb` ready |
| L3 | Keep | 8 / 90 / 30 coins | `crest.svg` or `house.svg` | `BLD_Guard_L3.glb` missing |

---

## 8. Animals, crops, buildings and world models

### Animals (`resources/animals/*.tres`, `docs/rules/Medieval_Dominion_Animal_System.md`)

| Species ID | Display name | Category | Icon | 3D model (ready) |
|---|---|---|---|---|
| `deer` | Deer | herbivore | `animal_deer.svg` (new) | `CHR_Animal_Deer_A.glb` |
| `boar` | Wild Boar | omnivore | `animal_boar.svg` (new) | `CHR_Animal_Boar_A.glb` |
| `rabbit` | Rabbit | herbivore | `animal_rabbit.svg` (new) | `CHR_Animal_Rabbit_A.glb` |
| `wolf` | Wolf | carnivore | `animal_wolf.svg` (new) | `CHR_Animal_Wolf_A.glb` |
| `cow` | Cow | domestic | `animal_cow.svg` (new) | `CHR_Animal_Cow_A.glb` |
| `sheep` | Sheep | domestic | `animal_sheep.svg` (new) | `CHR_Animal_Sheep_A.glb` |
| `chicken` | Chicken | domestic | `animal_chicken.svg` (new) | `CHR_Animal_Chicken_A.glb` |

### Crops (35 GLBs ready: 7 crops × 5 growth stages `S0`–`S4`)

| Crop | Icon | 3D models |
|---|---|---|
| Wheat | `crop_wheat.svg` (new) | `VEG_Crop_Wheat_S0.glb` … `VEG_Crop_Wheat_S4.glb` |
| Carrot | `crop_carrot.svg` (new) | `VEG_Crop_Carrot_S0.glb` … `VEG_Crop_Carrot_S4.glb` |
| Cabbage | `crop_cabbage.svg` (new) | `VEG_Crop_Cabbage_S0.glb` … `VEG_Crop_Cabbage_S4.glb` |
| Lettuce | `crop_lettuce.svg` (new) | `VEG_Crop_Lettuce_S0.glb` … `VEG_Crop_Lettuce_S4.glb` |
| Onion | `crop_onion.svg` (new) | `VEG_Crop_Onion_S0.glb` … `VEG_Crop_Onion_S4.glb` |
| Pumpkin | `crop_pumpkin.svg` (new) | `VEG_Crop_Pumpkin_S0.glb` … `VEG_Crop_Pumpkin_S4.glb` |
| Tomato | `crop_tomato.svg` (new) | `VEG_Crop_Tomato_S0.glb` … `VEG_Crop_Tomato_S4.glb` |

### Curated buildings (`assets/models/BLD_*`) and UI icon reuse

| Building | Levels in `assets/models/` (+ `_LOD1`) | Reuse icon | Dedicated icon (optional) |
|---|---|---|---|
| House | L1, L2, L3 | `house.svg` | ``bld_house_l1..l3`` |
| Sawmill | L1, L2, L3 | `wood.svg` / `workshop.svg` | ``bld_sawmill`` |
| Stonecutter | L1, L2, L3 | `stone.svg` / `workshop.svg` | ``bld_stonecutter`` |
| Bakery | L1 | `bread.svg` (new) | ``bld_bakery`` |
| Builder | L1 | `job_builder.svg` | ``bld_builder`` |
| Mill | L2 | `flour.svg` (new) | ``bld_mill`` |
| Smithy | L1 | `iron.svg` / `workshop.svg` | ``bld_smithy`` |
| Church | L2 | `church.svg` | ``bld_church`` |
| School | L1 | `school.svg` | ``bld_school`` |
| Healer | L1 | `healer.svg` | ``bld_healer`` |
| Market | L2 | `coin.svg` | ``bld_market`` |
| Guard | L2 | `shield.svg` / `job_guard.svg` | ``bld_guard_l1..l3`` |

### Characters and trees (GLBs ready)

- Characters (10): `CHR_Civilian_{Child,Female,Male,Farmer,Woodcutter,Quarryman,Builder,Guard}_A.glb`, `CHR_Militia_Spear_Base.glb`, `CHR_Soldier_Infantry_Base.glb`.
- Trees (3): `VEG_Tree_{Birch,Oak,Pine}_A.glb`.

---

## 9. Planned resources from the rule docs (S10 / future industry chains)

These come from `docs/rules/Medieval_Dominion_Resource_Economy.md` §2–§8. They are **not yet implemented in Godot**, but their icons are included so you can design ahead. Priority core drafts (12) are in section 12; the rest are a naming wishlist with reuse suggestions.

| Rule ID | Display name | Source / chain | Proposed icon / reuse |
|---|---|---|---|
| LOG | Timber / Logs | Forest / Woodcutter | reuse `wood.svg` |
| BRANCH | Branches / Raw Firewood | Forest gathering | reuse `firewood.svg` |
| RESIN | Resin | Forest gathering | new `resin.svg` |
| HERBS | Medicinal Herbs | Forest gathering | `herbs.svg` (new draft) |
| MUSHROOM | Mushrooms | Forest gathering | new `mushroom.svg` |
| WILD_HONEY | Wild Honey | Wild beehives | reuse future `honey.svg` |
| WHEAT / BARLEY / RYE / OAT | Grains | Farms | reuse `crop_wheat.svg` / `food.svg` |
| CARROT / CABBAGE / ONION / BEET | Vegetables | Vegetable farm | reuse `crop_*` drafts |
| GRAPES / APPLE / BERRIES | Fruit | Vineyard / orchard / gathering | new `grapes.svg`, `apple.svg`, `berries.svg` |
| FLAX / COTTON | Fibre crops | Farms | new `flax.svg`, `cotton.svg` |
| LIMESTONE | Limestone | Limestone quarry | new `limestone.svg` |
| IRON_ORE | Iron Ore | Iron mine | `iron_ore.svg` (new draft) |
| COPPER_ORE | Copper Ore | Copper mine | `copper_ore.svg` (new draft) |
| COAL | Coal | Coal mine | `coal.svg` (new draft) |
| SAND | Sand | Sand deposit | new `sand.svg` |
| RAW_SALT | Raw Salt | Salt works | new `salt.svg` |
| GOLD_ORE | Gold Ore | Gold mine (resource, not money) | `gold_ore.svg` (new draft) |
| MILK | Milk | Cows / sheep | `milk.svg` (new draft) |
| EGG | Eggs | Chickens | `eggs.svg` (new draft) |
| RAW_WOOL | Raw Wool | Sheep | `wool.svg` (new draft) |
| RAW_HIDE | Raw Hide | Livestock / hunting | `hide.svg` (new draft) |
| RAW_MEAT | Raw Meat | Livestock / hunting | `meat.svg` (new draft) |
| ANIMAL_FAT | Animal Fat | Livestock processing | new `animal_fat.svg` |
| FEATHER | Feathers | Chickens / birds | new `feather.svg` |
| MANURE | Animal Manure | Livestock | new `manure.svg` |
| IRON_INGOT / COPPER_INGOT | Iron / Copper Ingots | Smelting Furnace | new `iron_ingot.svg`, `copper_ingot.svg` |
| GLASS | Glass | Glassworks | new `glass.svg` |
| WOOL_CLOTH / LINEN | Wool Cloth / Linen | Weaver | new `wool_cloth.svg`, `linen.svg` |
| LEATHER | Leather | Tannery | reuse `leather.svg` |
| CHEESE / BUTTER | Cheese / Butter | Dairy | `cheese.svg` (new draft), new `butter.svg` |
| HONEY | Honey | Apiary | new `honey.svg` |
| LIME | Lime | Lime Kiln | new `lime.svg` |
| FERTILIZER | Fertilizer | Compost Yard | new `fertilizer.svg` |
| ARROWS | Arrows | Fletcher / hunter | `arrows.svg` (new draft) |
| BREAD variants / PORRIDGE / OMELET / MEAT_PIE | Prepared foods | Bakery / Kitchen | reuse `bread.svg`, new `porridge.svg`, `omelet.svg`, `meat_pie.svg` |

---

## 10. 3D model checklist (Blender-owned, `medieval-blender-assets` skill)

**Existing curated GLBs (91):** 18 buildings × 2 (full + `_LOD1`, 36 files), 7 animals (`CHR_Animal_*_A`), 10 characters (`CHR_Civilian_*`, `CHR_Militia_Spear_Base`, `CHR_Soldier_Infantry_Base`), 35 crop plants (7 × 5 stages), 3 trees (`VEG_Tree_{Birch,Oak,Pine}_A`).

**Missing Blender-owned 3D items** (request each via `tools/blender/wanted/<item>.md` when starting art production; generators already exist for most of them):

| Needed 3D item | Proposed GLB name(s) | Existing generator / note |
|---|---|---|
| Detachable weapons & shields (character hand attachment, rule §10 asset need) | `WPN_Sword_Infantry_A`, `WPN_Spear_Infantry_A`, `WPN_Bow_A`, `WPN_Club_A`, `WPN_Dagger_A`, `WPN_Axe_A`, `WPN_Mace_A`, `WPN_Flail_A`, `WPN_Halberd_A`, `WPN_Greatsword_A`, `WPN_Javelin_A`, `WPN_Crossbow_A`, `WPN_Shield_Round_A`, `WPN_Shield_Buckler_A`, `WPN_Shield_Heater_A`, `WPN_Shield_Kite_A`, `WPN_Shield_Tower_A` | `tools/blender/characters/medieval_character.py` builds weapons in posed characters; separate hand-attachable GLBs are missing |
| Detachable armour & helmet pieces | `ARM_Helmet_Iron_A`, `ARM_Gambeson_A`, `ARM_Mail_A`, `ARM_Leather_A`, `ARM_Brigandine_A`, `ARM_Scale_A`, `ARM_Plate_A`, `ARM_Boots_Leather_A` | same generator; separate attachment pieces missing |
| Tools and household props | `ENV_Tool_Hoe_A`, `ENV_Tool_Axe_A`, `ENV_Tool_Pickaxe_A`, `ENV_Tool_Hammer_A`, `ENV_Furniture_Bed_A`, `ENV_Furniture_Chest_A`, `ENV_Furniture_Pot_A`, `ENV_Furniture_Blanket_A`, clothing props | no dedicated curated prop GLBs |
| Resource node props | `ENV_ClayPit_A`, `ENV_CoalMine_A`, `ENV_IronMine_A`, `ENV_GoldMine_A`, `ENV_StoneQuarry_A`, `ENV_ReedBed_A`, `ENV_SandDeposit_A`, `ENV_SaltWorks_A` | generators in `tools/blender/natural_resources/` (`medieval_raw_materials.py`, `medieval_*_mine.py`, `medieval_resource.py`); curated GLBs missing |
| Missing building level variants | `BLD_Bakery_L2/L3`, `BLD_Builder_L2/L3`, `BLD_Church_L1/L3`, `BLD_Guard_L1/L3`, `BLD_Healer_L2/L3`, `BLD_Market_L1/L3`, `BLD_Mill_L1/L3`, `BLD_School_L2/L3`, `BLD_Smithy_L2/L3` (each + `_LOD1`) | `tools/blender/buildings/medieval_town.py` + `medieval_town_export.py` can export them |
| World / settlement props | terrain, roads, water, grass, rocks, bushes, fences / animal pens, grave & memorial, harvest festival stall, hearth, fire bucket line | Blender owns preview terrain (`medieval_terrain.py`); Godot owns runtime placement and VFX |
| Effects (Godot-owned, no Blender needed) | combat hit, shield block, fire, weather particles, bell, toasts | `scripts/world/`, `scripts/simulation/` |

---

## 11. Existing SVG icon library (65 ready icons, verbatim)

Source: `assets/ui/icons/<name>.svg`. All are 64×64 white line art, tinted in Godot.

### Resources & economy

#### `coin.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="24"/>
  <polygon points="32,17 38,32 32,47 26,32" fill="#ffffff" stroke="none"/>
</svg>
```

#### `food.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="32" y1="58" x2="32" y2="14"/>
  <ellipse cx="22" cy="20" rx="5" ry="9" transform="rotate(-38 22 20)" fill="#ffffff" stroke="none"/>
  <ellipse cx="42" cy="20" rx="5" ry="9" transform="rotate(38 42 20)" fill="#ffffff" stroke="none"/>
  <ellipse cx="22" cy="34" rx="5" ry="9" transform="rotate(-38 22 34)" fill="#ffffff" stroke="none"/>
  <ellipse cx="42" cy="34" rx="5" ry="9" transform="rotate(38 42 34)" fill="#ffffff" stroke="none"/>
  <ellipse cx="32" cy="8" rx="5" ry="8" fill="#ffffff" stroke="none"/>
</svg>
```

#### `wood.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M10 22 H40 V42 H10 Z"/>
  <circle cx="44" cy="32" r="13"/>
  <circle cx="44" cy="32" r="5"/>
</svg>
```

#### `stone.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="14,46 20,26 34,18 48,26 52,44 38,52 22,52"/>
  <line x1="26" y1="30" x2="34" y2="36"/>
</svg>
```

#### `iron.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="10,46 20,22 44,22 54,46"/>
  <line x1="17" y1="35" x2="47" y2="35"/>
</svg>
```

#### `leather.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M16 18 L26 12 L32 19 L38 12 L48 18 L44 31 L49 46 L38 52 L32 45 L26 52 L15 46 L20 31 Z"/>
</svg>
```

#### `cloth.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="15" y="10" width="34" height="9" rx="2"/>
  <rect x="15" y="45" width="34" height="9" rx="2"/>
  <rect x="22" y="19" width="20" height="26"/>
  <line x1="22" y1="27" x2="42" y2="27"/>
  <line x1="22" y1="36" x2="42" y2="36"/>
</svg>
```

#### `pack.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="14" y="22" width="36" height="34" rx="6"/>
  <path d="M24 22 C24 10 40 10 40 22"/>
  <line x1="14" y1="36" x2="50" y2="36"/>
  <line x1="32" y1="42" x2="32" y2="50"/>
</svg>
```

#### `workshop.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M6 20 H46 V27 H40 C40 33 34 37 30 39 V45 H42 V53 H18 V45 H28 V39 C20 37 14 31 11 27 H6 Z" fill="#ffffff" stroke="none"/>
</svg>
```

#### `house.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="32,10 56,30 48,30 48,52 16,52 16,30 8,30"/>
  <rect x="27" y="38" width="10" height="14"/>
</svg>
```

#### `star.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="32,8 39.5,24 57,26 44,38.5 47.5,56 32,47 16.5,56 20,38.5 7,26 24.5,24" fill="#ffffff" stroke="none"/>
</svg>
```

#### `mood.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="24"/>
  <circle cx="23" cy="26" r="3" fill="#ffffff" stroke="none"/>
  <circle cx="41" cy="26" r="3" fill="#ffffff" stroke="none"/>
  <path d="M20 39 Q32 51 44 39"/>
</svg>
```

### People & jobs

#### `people.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="23" cy="22" r="8" fill="#ffffff" stroke="none"/>
  <path d="M7 52 C7 40 13 34 23 34 C33 34 39 40 39 52 Z" fill="#ffffff" stroke="none"/>
  <circle cx="45" cy="25" r="6" fill="#ffffff" stroke="none"/>
  <path d="M37 52 C37 43 42 38 46 38 C53 38 57 44 57 52 Z" fill="#ffffff" stroke="none"/>
</svg>
```

#### `person.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="20" r="10" fill="#ffffff" stroke="none"/>
  <path d="M12 54 C12 40 20 34 32 34 C44 34 52 40 52 54 Z" fill="#ffffff" stroke="none"/>
</svg>
```

#### `job_farmer.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="16" y1="54" x2="44" y2="16"/>
  <path d="M44 16 C54 16 58 24 56 34"/>
</svg>
```

#### `job_woodcutter.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="14" y1="54" x2="46" y2="16"/>
  <path d="M32 12 C44 12 54 20 54 34 C46 30 38 26 30 20 Z" fill="#ffffff" stroke="none"/>
</svg>
```

#### `job_quarryman.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="32" y1="56" x2="32" y2="14"/>
  <path d="M10 24 C20 12 44 12 54 24"/>
</svg>
```

#### `job_builder.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="14" y1="54" x2="42" y2="22"/>
  <polygon points="34,10 56,22 50,32 28,20" fill="#ffffff" stroke="none"/>
</svg>
```

#### `job_guard.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M32 8 L52 16 V32 C52 44 44 52 32 58 C20 52 12 44 12 32 V16 Z"/>
  <line x1="32" y1="18" x2="32" y2="48"/>
</svg>
```

#### `job_idle.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M18 10 H46"/>
  <path d="M18 54 H46"/>
  <path d="M20 10 C20 24 30 28 30 32 C30 36 20 40 20 54"/>
  <path d="M44 10 C44 24 34 28 34 32 C34 36 44 40 44 54"/>
</svg>
```

#### `soldier.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M12 36 C12 20 22 10 32 10 C42 10 52 20 52 36 Z" fill="#ffffff" stroke="none"/>
  <line x1="7" y1="41" x2="57" y2="41"/>
  <line x1="32" y1="38" x2="32" y2="54"/>
</svg>
```

#### `militia.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="32" y1="56" x2="32" y2="26"/>
  <line x1="20" y1="10" x2="20" y2="28"/>
  <line x1="32" y1="8" x2="32" y2="26"/>
  <line x1="44" y1="10" x2="44" y2="28"/>
  <line x1="18" y1="28" x2="46" y2="28"/>
</svg>
```

#### `crest.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="4" stroke-linecap="round" stroke-linejoin="round">
  <line x1="32" y1="4" x2="32" y2="22"/>
  <path d="M32 6 L48 10 L32 14 Z" fill="#ffffff" stroke="none"/>
  <path d="M16 58 V26 H22 V20 H28 V26 H36 V20 H42 V26 H48 V58 Z"/>
  <path d="M27 58 V46 C27 39 37 39 37 46 V58"/>
</svg>
```

#### `role_infantry.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="14" y1="54" x2="44" y2="18"/>
  <polygon points="42,6 56,8 52,22 40,16" fill="#ffffff" stroke="none"/>
  <line x1="12" y1="42" x2="26" y2="54"/>
</svg>
```

#### `role_archer.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M22 10 C44 20 44 44 22 54"/>
  <line x1="22" y1="10" x2="22" y2="54" stroke-width="3"/>
  <line x1="8" y1="32" x2="50" y2="32"/>
  <polygon points="56,32 44,25 44,39" fill="#ffffff" stroke="none"/>
</svg>
```

#### `role_scout.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M6 32 C16 18 48 18 58 32 C48 46 16 46 6 32 Z"/>
  <circle cx="32" cy="32" r="8" fill="#ffffff" stroke="none"/>
</svg>
```

#### `role_quartermaster.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="10" y="18" width="44" height="34"/>
  <line x1="10" y1="28" x2="54" y2="28"/>
  <line x1="22" y1="28" x2="22" y2="52"/>
  <line x1="42" y1="28" x2="42" y2="52"/>
</svg>
```

#### `role_leader.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="16" y1="8" x2="16" y2="56"/>
  <path d="M18 12 H52 L44 22 L52 32 H18 Z" fill="#ffffff" stroke="none"/>
</svg>
```

### Combat & services

#### `sword.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="48,4 60,14 28,46 18,36" fill="#ffffff" stroke="none"/>
  <line x1="12" y1="34" x2="30" y2="52"/>
  <line x1="20" y1="46" x2="10" y2="56"/>
  <circle cx="8" cy="57" r="4" fill="#ffffff" stroke="none"/>
</svg>
```

#### `shield.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M32 8 L52 16 V32 C52 44 44 52 32 58 C20 52 12 44 12 32 V16 Z"/>
  <line x1="32" y1="18" x2="32" y2="48"/>
  <line x1="20" y1="28" x2="44" y2="28"/>
</svg>
```

#### `armor.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 10 L26 15 C30 19 34 19 38 15 L44 10 L53 18 L47 28 V50 C40 55 24 55 17 50 V28 L11 18 Z"/>
  <line x1="32" y1="20" x2="32" y2="50"/>
</svg>
```

#### `church.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M32 7v11"/>
  <path d="M26 12h12"/>
  <path d="M14 56V33l18-12 18 12v23"/>
  <path d="M26 56V43h12v13"/>
  <path d="M12 56h40"/>
</svg>
```

#### `school.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M32 19c-6-4-14-4-20-2v30c6-2 14-2 20 2 6-4 14-4 20-2V17c-6-2-14-2-20 2z"/>
  <path d="M32 19v30"/>
  <path d="M18 27c3-1 6-1 9 0"/>
  <path d="M18 35c3-1 6-1 9 0"/>
  <path d="M37 27c3-1 6-1 9 0"/>
  <path d="M37 35c3-1 6-1 9 0"/>
</svg>
```

#### `healer.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="22"/>
  <path d="M32 20v24"/>
  <path d="M20 32h24"/>
</svg>
```

### Time & weather

#### `season_spring.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="32" y1="56" x2="32" y2="30"/>
  <path d="M32 36 C20 36 13 26 13 16 C24 16 32 22 32 36 Z" fill="#ffffff" stroke="none"/>
  <path d="M32 42 C44 42 51 32 51 22 C40 22 32 28 32 42 Z" fill="#ffffff" stroke="none"/>
</svg>
```

#### `season_summer.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="11" fill="#ffffff" stroke="none"/>
  <line x1="32" y1="6" x2="32" y2="13"/>
  <line x1="32" y1="51" x2="32" y2="58"/>
  <line x1="6" y1="32" x2="13" y2="32"/>
  <line x1="51" y1="32" x2="58" y2="32"/>
  <line x1="14" y1="14" x2="19" y2="19"/>
  <line x1="45" y1="45" x2="50" y2="50"/>
  <line x1="50" y1="14" x2="45" y2="19"/>
  <line x1="19" y1="45" x2="14" y2="50"/>
</svg>
```

#### `season_autumn.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M14 50 C14 26 30 12 52 12 C52 34 38 50 14 50 Z" fill="#ffffff" stroke="none"/>
  <line x1="12" y1="54" x2="28" y2="38"/>
</svg>
```

#### `season_winter.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="32" y1="8" x2="32" y2="56"/>
  <line x1="11" y1="20" x2="53" y2="44"/>
  <line x1="53" y1="20" x2="11" y2="44"/>
  <circle cx="32" cy="8" r="4" fill="#ffffff" stroke="none"/>
  <circle cx="32" cy="56" r="4" fill="#ffffff" stroke="none"/>
  <circle cx="11" cy="20" r="4" fill="#ffffff" stroke="none"/>
  <circle cx="53" cy="44" r="4" fill="#ffffff" stroke="none"/>
  <circle cx="53" cy="20" r="4" fill="#ffffff" stroke="none"/>
  <circle cx="11" cy="44" r="4" fill="#ffffff" stroke="none"/>
</svg>
```

#### `weather_cloud.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M18 46 C8 46 6 36 14 32 C14 22 26 18 32 24 C38 16 52 20 50 32 C58 34 58 46 48 46 Z" fill="#ffffff" stroke="none"/>
</svg>
```

#### `weather_rain.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 36 C10 36 8 26 16 23 C16 14 27 10 32 16 C38 8 51 12 49 23 C57 25 57 36 47 36 Z" fill="#ffffff" stroke="none"/>
  <line x1="22" y1="44" x2="17" y2="56"/>
  <line x1="34" y1="44" x2="29" y2="56"/>
  <line x1="46" y1="44" x2="41" y2="56"/>
</svg>
```

#### `weather_fog.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="10" y1="18" x2="54" y2="18"/>
  <line x1="16" y1="30" x2="48" y2="30"/>
  <line x1="8" y1="42" x2="56" y2="42"/>
  <line x1="18" y1="54" x2="46" y2="54"/>
</svg>
```

#### `weather_storm.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 34 C10 34 8 24 16 21 C16 12 27 8 32 14 C38 6 51 10 49 21 C57 23 57 34 47 34 Z" fill="#ffffff" stroke="none"/>
  <polygon points="34,34 24,48 32,48 28,60 42,44 33,44" fill="#ffffff" stroke="none"/>
</svg>
```

#### `moon.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M42 8 C24 12 12 24 12 36 C12 48 24 56 38 56 C28 48 24 40 24 32 C24 22 30 14 42 8 Z" fill="#ffffff" stroke="none"/>
</svg>
```

#### `clock.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="24"/>
  <polyline points="32,16 32,32 43,39"/>
</svg>
```

#### `flame.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M32 6 C40 18 50 24 46 40 C44 50 38 56 32 58 C26 56 18 50 18 38 C18 30 24 26 26 18 C28 24 30 26 32 26 C34 20 34 12 32 6 Z" fill="#ffffff" stroke="none"/>
</svg>
```

#### `bolt.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="36,4 13,36 28,36 24,60 51,26 35,26" fill="#ffffff" stroke="none"/>
</svg>
```

### UI & controls

#### `pause.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="18" y="12" width="10" height="40" rx="3" fill="#ffffff" stroke="none"/>
  <rect x="36" y="12" width="10" height="40" rx="3" fill="#ffffff" stroke="none"/>
</svg>
```

#### `play.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="18,12 54,32 18,52" fill="#ffffff" stroke="none"/>
</svg>
```

#### `speed.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polyline points="10,14 28,32 10,50"/>
  <polyline points="32,14 50,32 32,50"/>
</svg>
```

#### `target.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="24"/>
  <circle cx="32" cy="32" r="13"/>
  <circle cx="32" cy="32" r="4" fill="#ffffff" stroke="none"/>
</svg>
```

#### `check.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="24"/>
  <polyline points="20,33 29,42 45,24"/>
</svg>
```

#### `alert.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="32,8 58,54 6,54"/>
  <line x1="32" y1="24" x2="32" y2="38"/>
  <circle cx="32" cy="46" r="3" fill="#ffffff" stroke="none"/>
</svg>
```

#### `cross.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="24"/>
  <line x1="22" y1="22" x2="42" y2="42"/>
  <line x1="42" y1="22" x2="22" y2="42"/>
</svg>
```

#### `info.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="24"/>
  <line x1="32" y1="29" x2="32" y2="45"/>
  <circle cx="32" cy="19" r="3" fill="#ffffff" stroke="none"/>
</svg>
```

#### `new_game.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M16 12 H48 V52 H16"/>
  <line x1="16" y1="20" x2="48" y2="20"/>
  <line x1="16" y1="44" x2="48" y2="44"/>
  <line x1="32" y1="26" x2="32" y2="38"/>
  <line x1="26" y1="32" x2="38" y2="32"/>
</svg>
```

#### `continue.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="24"/>
  <line x1="20" y1="32" x2="44" y2="32"/>
  <polyline points="35,23 44,32 35,41"/>
</svg>
```

#### `save.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polyline points="10,40 10,54 54,54 54,40"/>
  <line x1="32" y1="8" x2="32" y2="40"/>
  <polyline points="21,29 32,41 43,29"/>
</svg>
```

#### `load.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polyline points="10,40 10,54 54,54 54,40"/>
  <line x1="32" y1="42" x2="32" y2="10"/>
  <polyline points="21,21 32,9 43,21"/>
</svg>
```

#### `settings.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="13"/>
  <line x1="32" y1="4" x2="32" y2="12"/>
  <line x1="32" y1="52" x2="32" y2="60"/>
  <line x1="4" y1="32" x2="12" y2="32"/>
  <line x1="52" y1="32" x2="60" y2="32"/>
  <line x1="12" y1="12" x2="18" y2="18"/>
  <line x1="46" y1="46" x2="52" y2="52"/>
  <line x1="52" y1="12" x2="46" y2="18"/>
  <line x1="18" y1="46" x2="12" y2="52"/>
</svg>
```

#### `quit.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M30 10 H52 V54 H30"/>
  <line x1="8" y1="32" x2="34" y2="32"/>
  <polyline points="24,22 34,32 24,42"/>
</svg>
```

#### `back.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="54" y1="32" x2="14" y2="32"/>
  <polyline points="26,20 14,32 26,44"/>
</svg>
```

#### `close.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="16" y1="16" x2="48" y2="48" stroke-width="6"/>
  <line x1="48" y1="16" x2="16" y2="48" stroke-width="6"/>
</svg>
```

#### `menu.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="12" y1="18" x2="52" y2="18"/>
  <line x1="12" y1="32" x2="52" y2="32"/>
  <line x1="12" y1="46" x2="52" y2="46"/>
</svg>
```

#### `fullscreen.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polyline points="10,24 10,10 24,10"/>
  <polyline points="40,10 54,10 54,24"/>
  <polyline points="54,40 54,54 40,54"/>
  <polyline points="24,54 10,54 10,40"/>
</svg>
```

#### `gauge.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M8 44 C8 26 20 14 32 14 C44 14 56 26 56 44"/>
  <line x1="32" y1="44" x2="44" y2="26"/>
  <circle cx="32" cy="44" r="5" fill="#ffffff" stroke="none"/>
</svg>
```

---

## 12. New SVG drafts (76 ready-to-use icons)

All drafts are valid 64×64 monochrome SVGs in the exact project style. They are **proposals**, not yet copied into `assets/ui/icons/`.

### Market & workshop goods (6)

#### `clay.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M10 44c0-11 9-22 22-22s22 11 22 22c0 6-9 8-22 8s-22-2-22-8z"/>
  <path d="M22 28l7 8 8-6 6 8"/>
</svg>
```

#### `planks.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="8" y="13" width="48" height="10" rx="2"/>
  <rect x="8" y="27" width="48" height="10" rx="2"/>
  <rect x="8" y="41" width="48" height="10" rx="2"/>
  <line x1="20" y1="13" x2="20" y2="23"/><line x1="44" y1="27" x2="44" y2="37"/><line x1="28" y1="41" x2="28" y2="51"/>
</svg>
```

#### `firewood.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="8" y="12" width="42" height="12" rx="4"/>
  <circle cx="15" cy="18" r="4" fill="#ffffff" stroke="none"/>
  <rect x="14" y="28" width="42" height="12" rx="4"/>
  <circle cx="21" cy="34" r="4" fill="#ffffff" stroke="none"/>
  <rect x="8" y="44" width="42" height="12" rx="4"/>
  <circle cx="15" cy="50" r="4" fill="#ffffff" stroke="none"/>
</svg>
```

#### `flour.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 24l-4 28h32l-4-28z"/>
  <path d="M21 24c1-9 21-9 22 0"/><path d="M22 16h20"/><path d="M26 38h12"/>
</svg>
```

#### `bread.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M10 40c0-12 10-20 22-20s22 8 22 20v8H10z"/>
  <path d="M20 30l6 7M32 26l6 7M44 30l4 5"/>
</svg>
```

#### `bricks.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="8" y="14" width="22" height="11" rx="1"/><rect x="34" y="14" width="22" height="11" rx="1"/>
  <rect x="8" y="29" width="34" height="11" rx="1"/><rect x="46" y="29" width="10" height="11" rx="1"/>
  <rect x="8" y="44" width="22" height="11" rx="1"/><rect x="34" y="44" width="22" height="11" rx="1"/>
</svg>
```

### Tools (4)

#### `tool_hoe.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="14" y1="56" x2="40" y2="16"/><path d="M40 16l14-4 2 10-12 2"/>
</svg>
```

#### `tool_axe.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="14" y1="56" x2="46" y2="10"/><path d="M38 14l16-4 2 16-12-2z"/>
</svg>
```

#### `tool_pickaxe.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="32" y1="56" x2="32" y2="22"/><path d="M10 18c8-8 20-8 22 2 2-10 14-10 22-2"/>
</svg>
```

#### `tool_hammer.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="18" y1="56" x2="40" y2="24"/><rect x="30" y="10" width="26" height="14" rx="2"/>
</svg>
```

### Clothing (4)

#### `clothing_tunic.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M22 12l-12 8 4 12 8-4v28h20V28l8 4 4-12-12-8-10 6z"/>
</svg>
```

#### `clothing_cloak.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M32 8c-10 0-16 8-16 16l-6 32h44l-6-32c0-8-6-16-16-16z"/><path d="M24 24c2 6 14 6 16 0"/>
</svg>
```

#### `clothing_cap.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M12 40c0-14 9-24 20-24s20 10 20 24z"/><path d="M8 40h44v6H12z"/>
</svg>
```

#### `clothing_shoes.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M8 46h14l6-10 8 4v10h20v6H8z"/><path d="M18 36v10"/>
</svg>
```

### Furniture (4)

#### `furniture_bed.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M8 40v14h48V30H24v10z"/><rect x="12" y="32" width="12" height="8" rx="2"/>
  <line x1="8" y1="50" x2="8" y2="56"/><line x1="56" y1="50" x2="56" y2="56"/>
</svg>
```

#### `furniture_blanket.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="10" y="16" width="44" height="32" rx="3"/><path d="M10 28h44M24 16v12M40 28v20"/>
</svg>
```

#### `furniture_chest.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <rect x="8" y="24" width="48" height="28" rx="3"/><path d="M8 34h48"/><rect x="28" y="30" width="8" height="10" rx="1"/>
  <path d="M16 24v28M48 24v28"/>
</svg>
```

#### `furniture_pot.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M14 26h36l-4 24H18z"/><path d="M10 26h44"/>
  <path d="M24 20c2-6 14-6 16 0"/><path d="M10 32c-6 0-6 10 0 10M54 32c6 0 6 10 0 10"/>
</svg>
```

### Military equipment (9)

#### `weapon_club.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M14 54l24-30c4-6 10-8 14-6s4 10-2 14L26 58z"/>
  <circle cx="46" cy="14" r="3" fill="#ffffff" stroke="none"/>
</svg>
```

#### `weapon_spear.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="10" y1="54" x2="48" y2="16"/><polygon points="54,6 58,18 46,22 48,14" fill="#ffffff" stroke="none"/>
</svg>
```

#### `weapon_sword.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="32,4 38,42 32,48 26,42" fill="#ffffff" stroke="none"/>
  <line x1="18" y1="46" x2="46" y2="46"/><line x1="32" y1="48" x2="32" y2="58"/><circle cx="32" cy="59" r="3" fill="#ffffff" stroke="none"/>
</svg>
```

#### `weapon_bow.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 8c20 8 20 40 0 48"/><line x1="20" y1="8" x2="20" y2="56"/>
  <line x1="12" y1="32" x2="52" y2="32"/><polygon points="52,26 60,32 52,38" fill="#ffffff" stroke="none"/>
</svg>
```

#### `shield_wooden.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="24"/><circle cx="32" cy="32" r="8" fill="#ffffff" stroke="none"/>
  <line x1="12" y1="24" x2="52" y2="24"/><line x1="12" y1="40" x2="52" y2="40"/>
</svg>
```

#### `armor_gambeson.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 12l-10 8 5 12 7-3v27h20V29l7 3 5-12-10-8-12 6z"/><path d="M22 34h20M22 46h20"/>
</svg>
```

#### `armor_mail.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 12l-10 8 5 12 7-3v27h20V29l7 3 5-12-10-8-12 6z"/>
  <circle cx="24" cy="34" r="2" fill="#ffffff" stroke="none"/><circle cx="32" cy="34" r="2" fill="#ffffff" stroke="none"/>
  <circle cx="40" cy="34" r="2" fill="#ffffff" stroke="none"/><circle cx="24" cy="46" r="2" fill="#ffffff" stroke="none"/>
  <circle cx="32" cy="46" r="2" fill="#ffffff" stroke="none"/><circle cx="40" cy="46" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

#### `helmet_iron.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M12 38c0-14 9-24 20-24s20 10 20 24v8H12z"/><line x1="32" y1="22" x2="32" y2="46"/>
  <line x1="8" y1="46" x2="56" y2="46"/>
</svg>
```

#### `boots_leather.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M14 10h14v26l6 6h16v12H14z"/><path d="M36 10h14v30l-8 4"/>
</svg>
```

### Extra combat weapons (8)

#### `dagger.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="32,8 37,34 32,40 27,34" fill="#ffffff" stroke="none"/>
  <line x1="20" y1="42" x2="44" y2="42"/><line x1="32" y1="42" x2="32" y2="54"/>
</svg>
```

#### `axe.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="18" y1="56" x2="42" y2="12"/><path d="M36 14c10-6 18 0 18 12l-12 4z"/><path d="M36 14c-8-4-14 0-14 8l10 4z"/>
</svg>
```

#### `mace.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="18" y1="56" x2="38" y2="26"/><polygon points="46,6 56,16 46,30 34,20"/>
  <circle cx="45" cy="18" r="3" fill="#ffffff" stroke="none"/>
</svg>
```

#### `flail.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="12" y1="54" x2="30" y2="20"/><line x1="30" y1="20" x2="40" y2="24"/>
  <circle cx="48" cy="28" r="10"/><path d="M48 14v4M48 38v4M34 28h4M58 28h4"/>
</svg>
```

#### `halberd.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="20" y1="58" x2="44" y2="10"/><polygon points="44,4 50,16 40,20" fill="#ffffff" stroke="none"/>
  <path d="M40 18c10-4 18 2 16 14l-12-4"/>
</svg>
```

#### `greatsword.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="32,2 39,42 32,48 25,42" fill="#ffffff" stroke="none"/>
  <line x1="16" y1="46" x2="48" y2="46"/><line x1="32" y1="48" x2="32" y2="62"/>
</svg>
```

#### `javelin.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="8" y1="56" x2="46" y2="18"/><polygon points="52,8 56,22 42,24" fill="#ffffff" stroke="none"/>
  <path d="M18 46l6 6M26 38l6 6"/>
</svg>
```

#### `crossbow.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M10 14c14 10 14 26 0 36"/><line x1="10" y1="14" x2="10" y2="50"/>
  <line x1="10" y1="32" x2="56" y2="32"/><polygon points="54,26 62,32 54,38" fill="#ffffff" stroke="none"/><line x1="32" y1="24" x2="32" y2="40"/>
</svg>
```

### Extra shields (4)

#### `buckler.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="18"/><circle cx="32" cy="32" r="6" fill="#ffffff" stroke="none"/>
</svg>
```

#### `heater.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M14 12h36v22c0 12-18 20-18 20S14 46 14 34z"/><line x1="32" y1="12" x2="32" y2="54"/>
</svg>
```

#### `kite.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M18 8h28v28c0 12-14 20-14 20S18 48 18 36z"/>
  <line x1="18" y1="24" x2="46" y2="24"/><line x1="32" y1="8" x2="32" y2="56"/>
</svg>
```

#### `tower.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M16 6h32c4 16 4 36 0 52H16c-4-16-4-36 0-52z"/>
  <line x1="16" y1="24" x2="48" y2="24"/><line x1="16" y1="42" x2="48" y2="42"/><line x1="32" y1="6" x2="32" y2="58"/>
</svg>
```

### Extra armour (4)

#### `armor_leather.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 12l-10 8 5 12 7-3v27h20V29l7 3 5-12-10-8-12 6z"/><path d="M22 26l20 20M42 26L22 46"/>
</svg>
```

#### `brigandine.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 12l-10 8 5 12 7-3v27h20V29l7 3 5-12-10-8-12 6z"/>
  <circle cx="22" cy="28" r="2" fill="#ffffff" stroke="none"/><circle cx="32" cy="28" r="2" fill="#ffffff" stroke="none"/>
  <circle cx="42" cy="28" r="2" fill="#ffffff" stroke="none"/><circle cx="22" cy="40" r="2" fill="#ffffff" stroke="none"/>
  <circle cx="32" cy="40" r="2" fill="#ffffff" stroke="none"/><circle cx="42" cy="40" r="2" fill="#ffffff" stroke="none"/>
  <circle cx="22" cy="52" r="2" fill="#ffffff" stroke="none"/><circle cx="42" cy="52" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

#### `scale.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 12l-10 8 5 12 7-3v27h20V29l7 3 5-12-10-8-12 6z"/>
  <path d="M22 30c4 6 16 6 20 0M22 40c4 6 16 6 20 0M22 50c4 6 16 6 20 0"/>
</svg>
```

#### `plate.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 10l-12 10 4 14 8-4v28h24V30l8 4 4-14-12-10-12 6z"/><path d="M32 16v42M20 34h24"/>
</svg>
```

### Animals (7)

#### `animal_deer.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 50c0-14 6-22 12-22s12 8 12 22z"/><circle cx="32" cy="22" r="9"/>
  <path d="M26 14l-6-8M22 10l-6 2M38 14l6-8M42 10l6 2"/>
  <circle cx="29" cy="21" r="2" fill="#ffffff" stroke="none"/><circle cx="35" cy="21" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

#### `animal_boar.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M14 44c0-14 10-24 20-24s18 10 18 24c0 8-8 12-20 12s-18-4-18-12z"/>
  <polygon points="18,40 10,34 20,32" fill="#ffffff" stroke="none"/>
  <polygon points="48,40 56,34 46,32" fill="#ffffff" stroke="none"/>
  <circle cx="26" cy="36" r="2" fill="#ffffff" stroke="none"/><circle cx="40" cy="36" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

#### `animal_rabbit.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <ellipse cx="32" cy="44" rx="16" ry="12"/><circle cx="26" cy="24" r="5"/><circle cx="38" cy="24" r="5"/>
  <circle cx="32" cy="32" r="10"/><circle cx="29" cy="30" r="2" fill="#ffffff" stroke="none"/><circle cx="35" cy="30" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

#### `animal_wolf.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M14 20l8 8h20l8-8v20c0 10-8 18-18 18s-18-8-18-18z"/><polygon points="32,46 26,40 38,40" fill="#ffffff" stroke="none"/>
  <circle cx="25" cy="34" r="2" fill="#ffffff" stroke="none"/><circle cx="39" cy="34" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

#### `animal_cow.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M16 26c-6-4-8-10-4-12s8 2 8 6"/><path d="M48 26c6-4 8-10 4-12s-8 2-8 6"/>
  <path d="M16 24h32v18c0 10-8 16-16 16s-16-6-16-16z"/><ellipse cx="32" cy="44" rx="10" ry="7"/>
  <circle cx="25" cy="32" r="2" fill="#ffffff" stroke="none"/><circle cx="39" cy="32" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

#### `animal_sheep.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M16 34c-4-8 2-16 10-16 4-6 16-6 20 0 8 0 12 8 8 16"/>
  <path d="M18 34c-4 8 2 16 14 16s18-8 14-16"/><ellipse cx="32" cy="40" rx="10" ry="10"/>
  <circle cx="28" cy="38" r="2" fill="#ffffff" stroke="none"/><circle cx="36" cy="38" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

#### `animal_chicken.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M20 52c0-14 8-24 20-24 8 0 12 6 12 14 0 8-8 10-16 10z"/>
  <circle cx="44" cy="22" r="8"/><polygon points="52,22 60,25 52,28" fill="#ffffff" stroke="none"/>
  <path d="M40 14v-4M46 14v-4"/><circle cx="46" cy="20" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

### Crops (7)

#### `crop_wheat.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="32" y1="58" x2="32" y2="12"/>
  <ellipse cx="24" cy="20" rx="4" ry="8" transform="rotate(-35 24 20)" fill="#ffffff" stroke="none"/>
  <ellipse cx="40" cy="20" rx="4" ry="8" transform="rotate(35 40 20)" fill="#ffffff" stroke="none"/>
  <ellipse cx="24" cy="34" rx="4" ry="8" transform="rotate(-35 24 34)" fill="#ffffff" stroke="none"/>
  <ellipse cx="40" cy="34" rx="4" ry="8" transform="rotate(35 40 34)" fill="#ffffff" stroke="none"/>
</svg>
```

#### `crop_carrot.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <polygon points="24,24 40,24 32,58" fill="#ffffff" stroke="none"/><path d="M24 24l-8-12M32 22V8M40 24l8-12"/>
</svg>
```

#### `crop_cabbage.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="36" r="18"/><path d="M32 18c-8 8-8 28 0 36M32 18c8 8 8 28 0 36M14 36c10-6 26-6 36 0"/>
</svg>
```

#### `crop_lettuce.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M12 44c-4-12 4-24 14-22 2-8 14-10 18-2 10 0 14 12 8 24-6 10-34 10-40 0z"/>
  <path d="M32 20v30M20 32l12 10M44 32L32 42"/>
</svg>
```

#### `crop_onion.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M32 24c-12 0-18 10-18 20s8 14 18 14 18-4 18-14-6-20-18-20z"/>
  <path d="M32 24V8M32 20l-8-10M32 20l8-10"/>
</svg>
```

#### `crop_pumpkin.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <ellipse cx="32" cy="38" rx="22" ry="18"/>
  <path d="M32 20c-6 10-6 26 0 36M32 20c6 10 6 26 0 36M18 24c-2 8-2 20 0 28M46 24c2 8 2 20 0 28"/>
  <path d="M32 20v-8c4-2 8 0 8 4"/>
</svg>
```

#### `crop_tomato.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="38" r="18"/><path d="M32 20l-8-8M32 20l8-8M32 20V8"/><path d="M22 24c6 4 14 4 20 0"/>
</svg>
```

### Training courses (7)

#### `course_melee.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="12" y1="12" x2="52" y2="52"/><line x1="52" y1="12" x2="12" y2="52"/>
  <line x1="10" y1="52" x2="18" y2="44"/><line x1="54" y1="52" x2="46" y2="44"/>
</svg>
```

#### `course_archery.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <circle cx="32" cy="32" r="22"/><circle cx="32" cy="32" r="10"/>
  <circle cx="32" cy="32" r="3" fill="#ffffff" stroke="none"/><line x1="44" y1="20" x2="58" y2="6"/>
</svg>
```

#### `course_defence.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M16 10h32v24c0 12-16 20-16 20S16 46 16 34z"/><path d="M24 30l6 6 12-12"/>
</svg>
```

#### `course_conditioning.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M14 40h36"/><rect x="10" y="28" width="8" height="24" rx="2"/><rect x="46" y="28" width="8" height="24" rx="2"/>
  <path d="M22 32c4 6 16 6 20 0M24 24h16"/>
</svg>
```

#### `course_discipline.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="18" y1="8" x2="18" y2="58"/><path d="M18 12h34l-6 10 6 10H18z"/><circle cx="32" cy="22" r="3" fill="#ffffff" stroke="none"/>
</svg>
```

#### `course_leadership.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M10 46l4-28 12 10 6-16 6 16 12-10 4 28z"/><line x1="10" y1="54" x2="54" y2="54"/>
</svg>
```

#### `course_field_care.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M26 10h12v16h16v12H38v16H26V38H10V26h16z"/><path d="M18 50c4-6 12-8 18-8"/>
</svg>
```

### Priority planned resources (12)

#### `copper_ore.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M12 44l8-22 16-8 16 10 4 20-14 8z"/><path d="M22 26l10 8 12-6M32 34v14"/>
  <circle cx="26" cy="44" r="3" fill="#ffffff" stroke="none"/><circle cx="42" cy="42" r="3" fill="#ffffff" stroke="none"/>
</svg>
```

#### `iron_ore.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M10 46l10-24 18-10 16 12 2 22-16 8z"/><path d="M22 28l10 10 12-8M32 38v14"/>
  <circle cx="24" cy="44" r="2" fill="#ffffff" stroke="none"/><circle cx="44" cy="44" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

#### `coal.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M14 42l6-18 14-10 16 8 4 20-12 8-18-2z"/><path d="M24 30l10 6 10-4"/>
</svg>
```

#### `gold_ore.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M14 44l8-20 14-10 14 10 4 20-14 8z"/><path d="M28 30l8 8M36 30l-8 8"/><path d="M48 12v8M44 16h8"/>
</svg>
```

#### `wool.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M18 32c-6-8 0-18 10-16 4-6 14-6 18 0 10-2 14 8 8 16 4 8-2 16-10 14-4 6-14 6-18 0-8 2-14-6-8-14z"/>
  <circle cx="24" cy="30" r="2" fill="#ffffff" stroke="none"/><circle cx="40" cy="30" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

#### `milk.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M22 18h20l-3 36H25z"/><path d="M24 18c2-8 14-8 16 0"/><path d="M26 30h12"/>
</svg>
```

#### `eggs.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <ellipse cx="24" cy="40" rx="9" ry="12"/><ellipse cx="42" cy="42" rx="9" ry="12"/><path d="M12 52h40"/>
</svg>
```

#### `arrows.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="12" y1="52" x2="50" y2="14"/><line x1="20" y1="56" x2="56" y2="20"/>
  <polygon points="52,8 58,16 46,16" fill="#ffffff" stroke="none"/><path d="M12 52h8M20 56h8"/>
</svg>
```

#### `meat.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M16 30c0-10 10-16 20-16 12 0 18 8 14 18-4 10-16 18-26 14-6-2-8-8-8-16z"/>
  <ellipse cx="38" cy="32" rx="6" ry="5"/><line x1="16" y1="30" x2="8" y2="38"/>
</svg>
```

#### `cheese.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M10 44l42-20v20z"/><circle cx="26" cy="38" r="3"/><circle cx="40" cy="38" r="3"/>
  <circle cx="34" cy="44" r="2" fill="#ffffff" stroke="none"/>
</svg>
```

#### `hide.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <path d="M16 12h32l4 16-8 8 4 16-14-4-14 4 4-16-8-8z"/><path d="M24 26h16"/>
</svg>
```

#### `herbs.svg`

```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round">
  <line x1="32" y1="56" x2="32" y2="16"/>
  <ellipse cx="22" cy="30" rx="6" ry="10" transform="rotate(-40 22 30)"/>
  <ellipse cx="42" cy="30" rx="6" ry="10" transform="rotate(40 42 30)"/>
  <ellipse cx="22" cy="44" rx="6" ry="9" transform="rotate(-40 22 44)"/>
  <ellipse cx="42" cy="44" rx="6" ry="9" transform="rotate(40 42 44)"/>
</svg>
```

---

## 13. Notes for the artist

- **Color is applied in Godot**, not in the SVG: keep `#ffffff` strokes/fills so the same icon can be tinted by `UiTheme` (mood, readiness, resource color).
- **Leather icon vs leather armour:** the material icon `leather.svg` already exists in the project, so the armour draft in section 12 is named `armor_leather.svg` to avoid a collision.
- **Icon ↔ 3D parity:** every weapon/shield/armour icon in section 12 has a matching `WPN_*` / `ARM_*` 3D entry in section 10; design them as a set so silhouettes match.
- **Test invariant:** `tests/test_ui.gd` checks that every name in `UiIcons.CATALOG` has an `.svg` file and vice versa — add the icon file and the catalog entry in the same change.
- **Blender rule:** all 3D items are authored in Blender 5.3; reuse `tools/blender/` generators first and file a `tools/blender/wanted/<item>.md` request for missing Blender-owned models rather than generating GLBs outside Blender.

