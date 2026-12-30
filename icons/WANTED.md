# فهرست آیکون‌های مورد نیاز (WANTED) — پوشه `icons/`

**تاریخ:** 2026-12-30 · **منبع بررسی:** `icons/manifest.json` (۱۹۸ آیکون)، `resources/`، `scripts/economy/market.gd`، `scripts/military/equipment/equipment_manager.gd`، `resources/military/combat/`، `docs/rules/Medieval_Dominion_Resource_Economy.md`

## خلاصه بررسی

- **۱۹۸ آیکون** در `icons/items/` ساخته‌اید و هر ۱۹۸ مورد در `manifest.json` ثبت است (هیچ فایل گم‌شده یا اضافه‌ای وجود ندارد).
- **هر ۹۰ شناسه ریسورس بزرگ در قوانین (`Resource_Economy.md`) پوشش داده شده است** — یعنی تمام غلات، میوه‌ها، قارچ‌ها، گیاهان دارویی، جنگل، معادن، محصولات حیوانی، فرآورده‌ها، غذاها، وعده‌ها، خوراک دام، ابزار، سلاح، سپر، زره، کلاهخود، لباس و لوازم خانه آماده است.
- از شناسه‌های **زنده درون بازی (Godot)** تقریباً همه با آیکون‌های شما قابل نگاشت هستند؛ فقط **۵ آیتم فعال** و چند گروه آیکون رابط کاربری (حیوانات، دوره‌ها، دشمنان) هنوز وجود ندارند که در ادامه فهرست شده‌اند.
- نگاشت کامل شناسه‌های زنده → فایل‌های شما در `scripts/ui/item_icon_catalog.gd` قرار داده شد و آیکون کالاها در پنل کارگاه (`ProductionPanel`) فعال شد.

## درباره بک گراندها (فقط نمایشی)

۴ بک گراند موجود در `icons/items/backgrounds/` **فقط بیانگر کمیابی و ارزش ظاهری آیتم است و هیچ تاثیری در بازی، اقتصاد، احتمالات یا آمار ندارد** (در `scripts/ui/item_icon_catalog.gd` تنها به‌صورت نمایشی ثبت شده است).

| فایل | رنگ | سطح پیشنهادی | نمونه آیتم‌ها |
|---|---|---|---|
| `level_1_green.svg` | سبز | معمولی (Common) | مواد خام، غذای ساده، ابزار و لباس پایه، چوب، سنگ، رس، هیزم، حیوانات اهلی |
| `level_2_blue.svg` | آبی | غیرمعمول (Uncommon) | فرآورده‌ها (تخته، آرد، نان، آجر، چرم)، سنگ آهن و مس، تجهیزات معمولی شبه‌نظامی، حیوانات وحشی |
| `level_3_purple.svg` | بنفش | کمیاب (Rare) | شمشیر، زره زنجیری، بریگاندین، کلاهخود آهنی، گرگ و راهزن، سنگ‌های کمیاب |
| `level_4_red.svg` | قرمز | افسانه‌ای / ارزشمند (Epic) | سنگ طلا، زره کامل صفحه‌ای، شمشیر دودستی، کمان زنبورکی، تاج و اشیای میراثی |

---

## الف) لازم برای آیتم‌های فعال بازی (۵ مورد — اولویت بالا)

| فایل مورد نیاز | نام نمایشی | شناسه Godot | دسته | بک گراند | توضیح طراحی (همان سبک ۲۵۶×۲۵۶ گرادینتی) |
|---|---|---|---|---|---|
| `items/food.svg` | Food / جیره غذایی | `food` (Market) | Crop / Basic food | `level_1_green` | کاسه یا بسته غذای عمومی (دانه/نان ساده) برای «غذا»ی عمومی خانه‌ها؛ چون فعلاً در بازی غذا یک کالای تجمیعی است و هنوز به گندم/جو جدا نشده |
| `items/club.svg` | Wooden Club / چماق چوبی | `weapon_club` (`resources/equipment/`) | Weapon | `level_1_green` | چماق ساده یک‌دستی از تنه چوب، ارزان‌ترین سلاح بازار و تجهیزات «Light Equipment» (فعلاً فقط `axe`/`war_axe` دارید که جایگزین دقیق نیست) |
| `items/leather_boots.svg` | Leather Boots / چکمه چرمی | `boots_leather` (`resources/equipment/`) | Clothing / Footwear | `level_1_green` | چکمه بلند چرمی نظامی (موجود `work_shoes` کفش کار است و برای «Standard Issue» مناسب نیست) |
| `items/fists.svg` | Fists / مشت (بدون سلاح) | `fists` (Combat profile) | Weapon / Unarmed | `level_1_green` (یا بدون بک گراند) | نماد مشت یا دست خالی برای نقش «Militia» زمانی که آیتمی حمل نمی‌شود |
| `items/work_tool.svg` | Work tool / ابزار کار | `work_tool` (Combat profile) | Work tool | `level_1_green` | ابزار عمومی ساده در دست روستایی (بیل، کلنگ یا تبر)، برای نقش Militia وقتی ابزار کار حمل می‌کند |

## ب) جایگزین‌های اختیاری (اگر خواستید جدا از موجودها بسازید)

این موارد فعلاً با نگاشت زیر کار می‌کنند و ساختشان الزامی نیست؛ فقط اگر می‌خواهید آیکون دقیق‌تر باشد:

| شناسه Godot | فعلاً نگاشت شده به | پیشنهاد اختیاری | بک گراند |
|---|---|---|---|
| `wood` | `logs.svg` | `wood.svg` (چوب تجمیعی) | `level_1_green` |
| `iron` | `iron_ore.svg` | `iron.svg` (آهن تجمیعی پیش از جدا شدن به سنگ آهن و شمش در S10) | `level_2_blue` |
| `cloth` | `wool_cloth.svg` | `cloth.svg` (پارچه تجمیعی) | `level_2_blue` |
| `flour` | `wheat_flour.svg` | `flour.svg` (آرد تجمیعی) | `level_2_blue` |
| `bread` | `wheat_bread.svg` | `bread.svg` (نان تجمیعی) | `level_2_blue` |
| `bricks` | `brick.svg` | `bricks.svg` (دسته آجر، جمع) | `level_2_blue` |
| `shield_wooden` | `round_shield.svg` | `wooden_shield.svg` (سپر چوبی تخته‌ای مخصوص بازی) | `level_2_blue` |

## ج) آیکون حیوانات و دشمنان (برای پنل حیوانات / کارت موجودیت / درگیری)

هیچ‌کدام در مجموعه فعلی نیستند (دسته «Animal» در manifest وجود ندارد). مدل سه‌بعدی هر ۷ حیوان آماده است (`CHR_Animal_*_A.glb`)، ولی برای ردیف‌ها و چیپ‌های رابط کاربری آیکون می‌خواهیم:

| فایل مورد نیاز | نام | شناسه | بک گراند | توضیح |
|---|---|---|---|---|
| `items/animal_cow.svg` | Cow | `cow` | `level_1_green` | گاو اهلی، نمای نیمرخ یا سر |
| `items/animal_sheep.svg` | Sheep | `sheep` | `level_1_green` | گوسفند پشمالو |
| `items/animal_chicken.svg` | Chicken | `chicken` | `level_1_green` | مرغ |
| `items/animal_deer.svg` | Deer | `deer` | `level_1_green` | گوزن با شاخ |
| `items/animal_rabbit.svg` | Rabbit | `rabbit` | `level_1_green` | خرگوش |
| `items/animal_boar.svg` | Wild Boar | `boar` | `level_2_blue` | گراز وحشی با دندان‌های بیرونی |
| `items/animal_wolf.svg` | Wolf | `wolf` | `level_3_purple` | گرگ، تهدیدکننده و شکارچی |
| `items/bandit.svg` | Bandit | hostile `bandit` | `level_2_blue` | راهزن نقاب‌دار با شمشیر یا چاقو |
| `items/bandit_archer.svg` | Bandit archer | hostile `bandit_archer` | `level_3_purple` | راهزن کمان‌دار |

## د) بج‌های دوره‌های آموزش گارد (۷ مورد — اختیاری رابط کاربری)

این‌ها آیتم نیستند، ولی برای نمایش دوره‌ها در پنل آموزش گارد (S11) می‌توانند جدا طراحی شوند؛ در غیر این صورت از آیکون سلاح/سپر مربوطه استفاده می‌شود:

| فایل | دوره | بک گراند |
|---|---|---|
| `items/course_melee.svg` | Melee | `level_2_blue` |
| `items/course_archery.svg` | Archery | `level_2_blue` |
| `items/course_defence.svg` | Defence | `level_2_blue` |
| `items/course_conditioning.svg` | Conditioning | `level_2_blue` |
| `items/course_discipline.svg` | Discipline | `level_2_blue` |
| `items/course_leadership.svg` | Leadership | `level_3_purple` |
| `items/course_field_care.svg` | Field care | `level_2_blue` |

## هـ) بج‌های ساختمان گارد (۳ مورد — اختیاری)

| فایل | ساختمان | بک گراند |
|---|---|---|
| `items/guard_watch_platform.svg` | L1 Watch platform | `level_1_green` |
| `items/guard_watchtower.svg` | L2 Watchtower | `level_2_blue` |
| `items/guard_keep.svg` | L3 Keep | `level_3_purple` |

---

## و) مرجع نگاشت شناسه‌های زنده به آیکون‌های موجود شما

این جدول همان چیزی است که در `scripts/ui/item_icon_catalog.gd` پیاده‌سازی شده است:

| شناسه Godot | فایل از `icons/items/` | شناسه Godot | فایل از `icons/items/` |
|---|---|---|---|
| `coin` | `coin.svg` | `clothing_cap` | `cap.svg` |
| `wood` | `logs.svg` | `clothing_cloak` | `cloak.svg` |
| `stone` | `stone.svg` | `clothing_shoes` | `work_shoes.svg` |
| `clay` | `clay.svg` | `clothing_tunic` | `tunic.svg` |
| `planks` | `planks.svg` | `furniture_bed` | `bed.svg` |
| `firewood` | `firewood.svg` | `furniture_blanket` | `blanket.svg` |
| `flour` | `wheat_flour.svg` | `furniture_chest` | `chest.svg` |
| `bread` | `wheat_bread.svg` | `furniture_pot` | `cooking_pot.svg` |
| `bricks` | `brick.svg` | `tool_axe` | `axe.svg` |
| `iron` | `iron_ore.svg` | `tool_pickaxe` | `pickaxe.svg` |
| `leather` | `leather.svg` | `tool_hoe` | `hoe.svg` |
| `cloth` | `wool_cloth.svg` | `tool_hammer` | `hammer.svg` |
| `weapon_spear` | `spear.svg` | `weapon_sword` | `sword.svg` |
| `weapon_bow` | `bow.svg` | `shield_wooden` | `round_shield.svg` |
| `armor_gambeson` | `gambeson.svg` | `armor_mail` | `chainmail.svg` |
| `helmet_iron` | `nasal_helm.svg` | `axe` (combat) | `war_axe.svg` |
| `dagger`, `mace`, `flail` | همنام `.svg` | `spear`, `halberd` | همنام `.svg` |
| `greatsword`, `javelin` | همنام `.svg` | `bow`, `crossbow` | همنام `.svg` |
| `buckler` | `buckler.svg` | `round` / `heater` / `kite` / `tower` | `round_shield` / `heater_shield` / `kite_shield` / `tower_shield.svg` |
| `gambeson`, `leather`, `brigandine` | `gambeson` / `leather_armour` / `brigandine.svg` | `chainmail`, `scale`, `plate`, `helmet` | `chainmail` / `scale_armour` / `plate_armour` / `nasal_helm.svg` |
| `wheat`, `carrot`, `cabbage` | همنام `.svg` | `lettuce`, `onion`, `pumpkin`, `tomato` | همنام `.svg` |

## نکات فنی برای ساخت آیکون‌های جدید

1. همان سبک فعلی را حفظ کنید: `viewBox="0 0 256 256" width="256" height="256"`, گرادینت و سایه نرم، بدون متن ریز.
2. فایل را در `icons/items/<slug>.svg` بگذارید و ردیف مربوطه را به `icons/manifest.json` اضافه کنید (`name`, `category`, `id`, `slug`, `file`).
3. نام فایل و slug را `snake_case` انگلیسی بگذارید و با فهرست بالا یکسان نگه دارید تا `ItemIconCatalog` به‌طور خودکار آن را بارگذاری کند.
4. بک گراندها را جدا از آیکون ترکیب کنید، نه درون SVG آیتم؛ پس‌زمینه فقط نشان‌دهنده کمیابی است و نباید وارد منطق بازی شود.
5. آیکون‌های تک‌رنگ ۶۴×۶۴ رابط کاربری (`assets/ui/icons/`) جدا از این مجموعه‌اند و نباید جایگزین شوند (تست `test_ui` تعداد دقیق ۶۵ را بررسی می‌کند).
