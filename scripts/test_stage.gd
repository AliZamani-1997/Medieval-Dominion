extends Node3D
## Visual QA test stage for M00: lays out every exported building level and every
## crop growth stage in a gallery so the whole asset set can be inspected at once.

const CROPS: Array[String] = ["Wheat", "Carrot", "Cabbage", "Pumpkin", "Onion", "Lettuce", "Tomato"]
const STAGES := 5

## building model, ground position (x, z), yaw
const GALLERY: Array[Dictionary] = [
	{"model": "BLD_House_L1", "pos": Vector2(-24, -26), "yaw": 0.0},
	{"model": "BLD_House_L2", "pos": Vector2(0, -26), "yaw": 0.0},
	{"model": "BLD_House_L3", "pos": Vector2(24, -26), "yaw": 0.0},
	{"model": "BLD_Sawmill_L1", "pos": Vector2(-24, -10), "yaw": 0.0},
	{"model": "BLD_Sawmill_L2", "pos": Vector2(0, -10), "yaw": 0.0},
	{"model": "BLD_Sawmill_L3", "pos": Vector2(24, -10), "yaw": 0.0},
	{"model": "BLD_Stonecutter_L1", "pos": Vector2(-24, 6), "yaw": 0.0},
	{"model": "BLD_Stonecutter_L2", "pos": Vector2(0, 6), "yaw": 0.0},
	{"model": "BLD_Stonecutter_L3", "pos": Vector2(24, 6), "yaw": 0.0},
]

@onready var camera: IsometricCamera = $IsometricCamera

var _hud: Label
var _buildings: int = 0
var _plants: int = 0


func _ready() -> void:
	StageBuilder.setup_environment(self)
	StageBuilder.setup_ground(self)
	_spawn_buildings()
	_spawn_plants()
	_setup_hud()


func _spawn_buildings() -> void:
	for entry in GALLERY:
		if StageBuilder.spawn_model(self, str(entry["model"]), entry["pos"], float(entry["yaw"])):
			_buildings += 1


func _spawn_plants() -> void:
	for row in CROPS.size():
		var z := 18.0 + row * 3.0
		for stage in STAGES:
			var x := (stage - (STAGES - 1) * 0.5) * 5.0
			var name := "VEG_Crop_%s_S%d" % [CROPS[row], stage]
			if StageBuilder.spawn_model(self, name, Vector2(x, z), 0.0):
				_plants += 1


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(12.0, 10.0)
	layer.add_child(_hud)
	_hud.text = "\n".join(PackedStringArray([
		"Medieval Dominion - M00 test stage (%d buildings, %d plants)" % [_buildings, _plants],
		"Rows: House L1-L3, Sawmill L1-L3, Stonecutter L1-L3",
		"Plant grid: 7 crops (rows) x 5 growth stages S0-S4 (columns)",
	]))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_HOME:
			camera.target = Vector3(0.0, 0.0, 6.0)
			camera.view_size = 84.0
			camera._apply()
