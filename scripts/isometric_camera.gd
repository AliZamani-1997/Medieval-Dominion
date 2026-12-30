class_name IsometricCamera
extends Camera3D
## Fixed-angle isometric gameplay camera (M00) with graphics upgrade G12
## (docs/quality/Graphics.md §12): fixed yaw and pitch, stepped zoom, ground-plane panning,
## smoothed target and zoom, terrain-aware target height and a zoom-dependent camera
## distance so large views never clip the ground at the near plane.
## No motion blur, no camera roll.

const PITCH_DEGREES := -35.264
const YAW_DEGREES := 45.0
const MIN_SIZE := 12.0
const MAX_SIZE := 100.0
const ZOOM_STEP := 4.0
const PAN_SPEED := 26.0
const BOUNDS := 140.0
const CAMERA_DISTANCE := 60.0
## G12: extra distance per unit of view size keeps the whole view in front of the near plane.
const DISTANCE_PER_VIEW := 1.15
const DISTANCE_MARGIN := 24.0
## Exponential smoothing rate (1/s) for target and zoom.
const SMOOTH_RATE := 12.0

@export var target: Vector3 = Vector3.ZERO
@export var view_size: float = 34.0

var _dragging: bool = false
var _smooth_target: Vector3 = Vector3.ZERO
var _smooth_size: float = 34.0
var _terrain: TerrainRegion = null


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
	# G12: ease the camera toward the logical target and zoom (no snapping while panning).
	var blend := 1.0 - exp(-SMOOTH_RATE * maxf(delta, 0.0))
	_smooth_target = _smooth_target.lerp(_clamped_target(), blend)
	_smooth_size = lerpf(_smooth_size, view_size, blend)
	_update_transform()


func _apply() -> void:
	## Snaps the camera to the logical target and zoom immediately (used on start, load and
	## the Home key; the smoothed follow resumes from here).
	target = _clamped_target()
	_smooth_target = target
	_smooth_size = view_size
	_update_transform()


func _clamped_target() -> Vector3:
	var result := Vector3(clampf(target.x, -BOUNDS, BOUNDS), 0.0, clampf(target.z, -BOUNDS, BOUNDS))
	result.y = _ground_height(result.x, result.z)
	return result


func _update_transform() -> void:
	var position_target := Vector3(_smooth_target.x, _ground_height(_smooth_target.x, _smooth_target.z), _smooth_target.z)
	global_position = position_target + global_transform.basis.z * camera_distance_for(_smooth_size)
	size = _smooth_size


func camera_distance_for(view: float) -> float:
	## G12: orthographic camera distance grows with the view so the ground plane stays in
	## front of the near plane at every zoom level (fixes clipping beyond view ~85).
	return maxf(CAMERA_DISTANCE, view * DISTANCE_PER_VIEW + DISTANCE_MARGIN)


func _ground_height(x: float, z: float) -> float:
	## The terrain region is created by the scene's _ready after the camera's own _ready, so
	## it is looked up lazily until found.
	if _terrain == null:
		var parent := get_parent()
		if parent != null:
			_terrain = parent.get_node_or_null("TerrainRegion") as TerrainRegion
	if _terrain == null:
		return 0.0
	return maxf(_terrain.height_at(x, z), 0.0)


func smoothed_target() -> Vector3:
	return _smooth_target


func smoothed_size() -> float:
	return _smooth_size
