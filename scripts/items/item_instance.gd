class_name ItemInstance
extends RefCounted
## Runtime state of one physical durable item (Closed Living Economy §21.4).
## An item exists in exactly one place: owned by a household and optionally in one person's custody.

var instance_id: int = 0
var definition_id: StringName = &""
var owner_type: String = "household"
var owner_id: int = -1
## Person carrying or wearing the item; -1 when in the household store.
var custodian_person_id: int = -1
## 0.0 (broken) .. 1.0 (new).
var condition: float = 1.0
var durability: float = 1.0
var quality: float = 1.0
## Clothing slot or &"TOOL" while in use; &"" in storage.
var equipped_slot: StringName = &""
