# resources/jobs

One `JobDefinition` resource per job (Society System §5, §10).

## Contents

- `farmer.tres` — weights strength 0.4 / speed 0.3 / knowledge 0.3; 30 food per season; land; sales income.
- `woodcutter.tres` — strength 0.7 / speed 0.3; 20 wood per season; forest; sales income.
- `quarryman.tres` — strength 0.8 / technical 0.2; 15 stone per season; quarry; sales income.
- `builder.tres` — strength 0.5 / technical 0.5; wage 25 coins per season.
- `guard.tres` — strength 0.5 / speed 0.5; wage 25 coins per season.

## Conventions

- `id` is UPPER/lower-case snake StringName matching the file name; wage is stored in hundredths of a coin (2500 = 25 coins).
