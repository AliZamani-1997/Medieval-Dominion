class_name EventBus
extends RefCounted
## Central event bus (S2). Systems emit here after their own state changes so listeners
## can react without importing each other; the managers keep their own local signals too.
## One shared instance lives on the class, so no autoload is needed and headless tests
## work without the scene tree.

signal season_processed(season_name: String, year: int, summary: Dictionary)
signal money_transferred(from_id: String, to_id: String, amount: int, reason: String)
signal challenge_started(definition_id: StringName, instance_id: int)
signal challenge_resolved(definition_id: StringName, instance_id: int, outcome: String)
signal game_over(category: StringName)

static var _shared: EventBus = null


static func shared() -> EventBus:
	if _shared == null:
		_shared = EventBus.new()
	return _shared


static func reset() -> void:
	## Drops every listener (tests and new games).
	_shared = null
