class_name WorkerVisual
extends Node3D
## One villager or soldier body (M08). The person is data owned by Society/Military;
## this node only shows them: model by sex/job/service, walking and working animations.

const ARRIVAL_RADIUS := 0.28
const TURN_RATE := 10.0
const WALK_ANIM_SPEED := 1.7

var person_id: int = 0
var model_key: String = ""
var walk_speed: float = WALK_ANIM_SPEED
var facing_yaw: float = 0.0
var _model: Node3D = null
var _animation: AnimationPlayer = null
var _current_anim: StringName = &""


func setup(pid: int, scene: PackedScene, key: String) -> void:
	person_id = pid
	set_model(scene, key)


func set_model(scene: PackedScene, key: String) -> void:
	if _model != null:
		_model.queue_free()
		_model = null
		_animation = null
		_current_anim = &""
	model_key = key
	visible = true
	if scene == null:
		return
	_model = scene.instantiate() as Node3D
	if _model == null:
		return
	_model.name = key
	add_child(_model)
	_animation = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	play_animation(&"idle")


func teleport(pos: Vector2, yaw: float = 0.0) -> void:
	position = Vector3(pos.x, 0.0, pos.y)
	facing_yaw = yaw
	rotation.y = yaw


func play_animation(anim: StringName, speed_scale: float = 1.0) -> void:
	if _animation == null:
		return
	var chosen := anim
	if not _animation.has_animation(chosen):
		chosen = &"idle"
		if not _animation.has_animation(chosen):
			return
	if _current_anim != chosen:
		_current_anim = chosen
		_animation.play(chosen)
	_animation.speed_scale = clampf(speed_scale, 0.4, 2.0)


func update_visual(delta: float, target_pos: Vector2, working: bool, work_anim: StringName,
		hide_when_arrived: bool) -> void:
	## Moves toward the target, plays walk/work/idle, and hides at home while asleep.
	var here := Vector2(position.x, position.z)
	var flat := target_pos - here
	var distance := flat.length()
	if distance > ARRIVAL_RADIUS:
		var step := minf(walk_speed * maxf(delta, 0.0), distance)
		if step > 0.0:
			here += flat / distance * step
			position.x = here.x
			position.z = here.y
			var target_yaw := atan2(flat.x, flat.y)
			facing_yaw = lerp_angle(facing_yaw, target_yaw, clampf(delta * TURN_RATE, 0.0, 1.0))
			rotation.y = facing_yaw
		visible = true
		play_animation(&"walk", walk_speed / WALK_ANIM_SPEED)
		return
	if hide_when_arrived:
		visible = false
		play_animation(&"idle")
		return
	visible = true
	play_animation(work_anim if working else &"idle")


func has_animation(anim: StringName) -> bool:
	return _animation != null and _animation.has_animation(anim)


func model_node() -> Node3D:
	return _model
