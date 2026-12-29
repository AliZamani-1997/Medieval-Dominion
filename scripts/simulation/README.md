# scripts/simulation

Time-scale helpers for the simulation (Closed Living Economy §17).

## Contents

- `daily_schedule.gd` — `DailySchedule`: visual daily routine inside a 180 s season (breakfast 20 s, travel + morning work 60 s, meal 20 s, work 40 s, home 20 s, sleep 20 s) and the §5.2 activity states (`EATING`, `TRAVELLING`, `WORKING`, `RESTING`, `SLEEPING`, `IDLE`, ...).

## Conventions

- Daily routines are visual only (Design Decisions §1): they update each person's `current_activity` and never change stocks or money; consumption settles once at season end.
