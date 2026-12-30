class_name JobStep
extends Resource
## One step of a job behaviour chain (Character Behaviour System §4.1). Data only:
## adding a job means adding chain data, never a new script.

## Step identifier, unique inside its chain (also used as fallback target).
@export var id: StringName = &""
## Where the step happens: workplace, field, forest, quarry, tool_store, storage, sawmill, ...
@export var target: StringName = &"workplace"
## Animation clip name (matches medieval_character.py: HOE, SOW, CHOP, BUILD, ...).
@export var clip: StringName = &""
## Seconds this step takes inside the 100 s work day.
@export var seconds: float = 0.0
## Item or input the step needs (tool_axe, seed, materials, storage, ...); empty = nothing.
@export var needs_item: StringName = &""
## Bit flags: Spring 1, Summer 2, Autumn 4, Winter 8 (0 = fallback-only step).
@export_flags("Spring", "Summer", "Autumn", "Winter") var seasons: int = 15
## What to do when blocked: wait, fallback, report.
@export var on_blocked: StringName = &"wait"
## Step id to run instead when blocked (fallback / report with fallback).
@export var fallback_step: StringName = &""
## Short player-readable description of the step ("chopping wood").
@export var description: String = ""
