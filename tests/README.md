# tests

Headless GDScript rule checks (run with `--headless --script`).

## Contents

- `test_society.gd` — M01 Society checks: woodcutter formula example, founder setup, job assignment/fit, first-year table (436 coins from trader, treasury +44.4), season-loop invariants (currency, stocks, trader limits, ledger, partner age, single job).

## Run

```
godot --headless --path . --script res://tests/test_society.gd
```

Exit code 0 when all checks pass; prints `RESULT checks=N failures=0`.
