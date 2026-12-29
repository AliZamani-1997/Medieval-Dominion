---
name: medieval-folder-readmes
description: "Project convention for the Medieval Dominion repository: every project folder contains a concise README.md summarizing its contents. Load this when creating, renaming, moving, or deleting files or folders, when navigating or exploring the repository, or when asked to add folder summaries. Keeps README.md files accurate and AI-scannable so folder contents can be understood without reading every file."
agent_created: true
---

# Medieval Dominion — README per Folder

## Purpose

Every project folder carries a short `README.md` that summarizes what lives inside it. This gives both humans and AI an immediate map of the repository without opening every file.

## Scope

- **Include:** every project folder under the workspace root, including `docs/` and its subfolders, `tools/` and its subfolders, `godot_tools/`, and any newly created content folder.
- **Exclude:** `.git/`, `__pycache__/`, generated export/output folders, and `.workbuddy-ai/` internal files.
- One `README.md` per folder, placed directly inside that folder.

## Required format

Use `references/readme-template.md`. Keep each README short (typically under 30 lines) and AI-scannable:

1. `# <Folder name>` heading.
2. One-line statement of the folder's purpose.
3. `## Contents` list: every direct child file and subfolder with a one-line description; subfolders link to their own `README.md`.
4. Optional `## Conventions` or `## Notes` for rules that apply inside the folder only.

Write in English to match the rest of the project docs. Summarize and link — do not copy full file contents into the README.

## Maintenance rules

- When creating a new folder, create its `README.md` in the same operation.
- When adding, removing, or renaming a file or subfolder, update that folder's `README.md` in the same change.
- When a file's role changes, update its one-line description in the parent README.
- Before exploring a folder, read its `README.md` first; only open individual files when more detail is needed.
- Keep sibling skills consistent: `tools/blender/README.md` must reflect the category layout and generator catalog maintained by the `medieval-blender-assets` skill.

## Bulk generation

When asked to populate READMEs for existing folders, walk the folder tree bottom-up (children before parents) so each parent can accurately describe its subfolders, then verify that every in-scope folder has a `README.md` and that all listed entries exist.
