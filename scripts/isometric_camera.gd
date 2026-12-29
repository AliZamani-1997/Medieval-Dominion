class_name IsometricCamera
extends Camera3D
## Fixed-angle isometric gameplay camera (M00).
## Keeps the established isometric perspective: fixed yaw and pitch, stepped zoom,
## ground-plane panning, and clamping so it never leaves the playable area.
## No motion blur, no camera roll.

const PITCH_DEGREES := -35.264
const YAW_DEGREES := 45.0
const MIN_SIZE := 12.0
const MAX_SIZE := 100.0
const ZOOM_STEP := 4.0
const PAN_SPEED := 26.0
const BOUNDS := 140.0
const CAMERA_DISTANCE := 60.0

@export var target: Vector3 = Vector3.ZERO
@export var view_size: float = 34.0

var _dragging: bool = false


func _ready() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	rotation_degrees = Vector3(PITCH_DEGREES, YAW_DEGREES, 0.0)
	near = 0.1
	far = 800.0
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			view_size = clampf(view_size - ZOOM_STEP, MIN_SIZE, MAX_SIZE)
			_apply()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			view_size = clampf(view_size + ZOOM_STEP, MIN_SIZE, MAX_SIZE)
			_apply()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var right := global_transform.basis.x
		var forward := Vector3(-right.z, 0.0, right.x)
		var scale_factor := view_size / 34.0
		target += (-right * mm.relative.x + forward * mm.relative.y) * 0.05 * scale_factor
		_apply()


func _process(delta: float) -> void:
	var move := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		move.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		move.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		move.y += 1.0
	if move != Vector2.ZERO:
		var right := Vector3(global_transform.basis.x.x, 0.0, global_transform.basis.x.z).normalized()
		var forward := Vector3(-right.z, 0.0, right.x)
		var scale_factor := view_size / 34.0
		target += (right * move.x + forward * -move.y) * PAN_SPEED * scale_factor * delta
		_apply()


func _apply() -> void:
	target.x = clampf(target.x, -BOUNDS, BOUNDS)
	target.z = clampf(target.z, -BOUNDS, BOUNDS)
	target.y = 0.0
	global_position = target + global_transform.basis.z * CAMERA_DISTANCE
	size = view_size
