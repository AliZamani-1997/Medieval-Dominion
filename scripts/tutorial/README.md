# scripts/tutorial

S14 guided tutorial for a new game: the first-steps checklist and its HUD card.

## Contents

- `tutorial_manager.gd` — `TutorialManager` (`RefCounted`): ordered first steps (give the founders jobs, end the first season, run a workshop order, open the challenges panel); `update(state)` advances through every step whose condition is met, `skip()`, `is_active()`, `current_step()`, `progress_text()`, `to_dict()` / `from_dict()` for save/load.

## Conventions

- The tutorial only reads game state (idle/working adults, seasons ended, production runs, challenges panel opened); it never changes simulation state.
- The overlay (`scripts/ui/tutorial_overlay.gd`) renders `current_step()`; the main scene feeds `update()` each frame and saves the tutorial state in the world save.
