# tests

Headless GDScript rule checks (run with `--headless --script`).

## Contents

- `test_society.gd` — M01 Society checks: woodcutter formula example, founder setup, job assignment/fit, first-year table (436 coins from trader, treasury +44.4), season-loop invariants (currency, stocks, trader limits, ledger, partner age, single job). 315 checks.
- `test_family.gd` — M02 family checks: aging and skill growth, conception conditions, birth and religiousness formula, partnership rules (age, kin, religiousness gap), equal inheritance and orphan guardians, loans and repayment, 110-season three-generation run with the family invariants, JSON save/load round-trip. 100 checks.
- `test_economy.gd` — M03 closed living economy checks: currency conservation and external trade, market stock requirement, clothing slots and equip rules, tool custody and efficiency, goods transfers, wear and repair, daily schedule and single seasonal consumption, purchase priority, living-standard tiers, satisfaction from conditions, JSON save/load of items. 90 checks.

## Run

```
godot --headless --path . --script res://tests/test_society.gd
godot --headless --path . --script res://tests/test_family.gd
godot --headless --path . --script res://tests/test_economy.gd
```

Exit code 0 when all checks pass; prints `RESULT checks=N failures=0`.
