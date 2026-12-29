---
name: medieval-docs-and-reports
description: "Authoritative rule for the Medieval Dominion repository: docs/ is a read-only reference source, and completed-work reports live in report/ with one subfolder per task. Load this before any work that might change documentation, when answering questions from the docs, or when the user asks for a work report. Requires explicitly asking the user before creating, editing, renaming, moving, or deleting anything in docs/, and defines the per-task report subfolder layout."
agent_created: true
---

# Medieval Dominion — Docs as Reference and Work Reports

## Docs are read-only reference

- `docs/` is the authoritative reference for architecture, quality targets, gameplay rules, and tool guidance. Read from it freely and cite it when answering or deciding.
- **Never create, edit, rename, move, or delete any file inside `docs/` on your own.** This is an absolute rule, not a default.
- When any change to `docs/` appears necessary — including adding a new document, correcting a typo, updating a table, syncing a rule, or removing a file — **ask the user explicitly and unambiguously first**:
  1. State the exact file path (or intended path).
  2. State the exact change proposed and why it is needed.
  3. State the impact on other documents or conventions.
  4. Wait for an explicit affirmative answer before touching the file.
- Do not treat a general "go ahead", another task's approval, or an inferred preference as permission to modify `docs/`.
- If the docs conflict with each other or appear outdated relative to a request, stop and ask the user rather than silently overriding or patching them. Document precedence is defined in `docs/rules/Medieval_Dominion_Design_Decisions.md`.

## Report folder

- Root path: `report/`.
- Create **one dedicated subfolder per completed task**: `report/<task-name>/` (descriptive kebab-case name; optionally prefixed with `YYYY-MM-DD-`).
- Each task subfolder holds that task's report and any supporting artifacts. Use `references/task-report-template.md` for the report file, named `README.md` so it also satisfies the `medieval-folder-readmes` skill.
- Update `report/README.md` to list each task subfolder with a one-line description whenever a new report is added.
- Create a task report subfolder only when the user asks for a report of completed work. Do not place reports inside `docs/`.

## Interaction with sibling skills

- `medieval-folder-readmes`: keeps `report/README.md` and each task folder's `README.md` accurate.
- `medieval-naming-conventions`: governs report file and folder names.
- `medieval-blender-assets`: `tools/blender/wanted/` request files are not reports and must stay inside `tools/blender/`.
