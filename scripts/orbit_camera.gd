extends Camera3D

@export var default_target: Vector3 = Vector3(0.11, 0.12, 0.06)
@export var default_distance: float = 1.62
@export var default_yaw_deg: float = -30.0
@export var default_pitch_deg: float = -21.0
@export var min_distance: float = 0.24
@export var max_distance: float = 4.2
@export var min_pitch_deg: float = -75.0
@export var max_pitch_deg: float = 75.0
@export var rotate_speed: float = 0.006
@export var pan_speed: float = 0.0012
@export var zoom_step: float = 0.12
@export var smooth_speed: float = 10.0
@export var pan_limit: Vector3 = Vector3(1.2, 0.8, 4.2)

var target: Vector3
var desired_target: Vector3
var distance: float
var desired_distance: float
var yaw: float
var desired_yaw: float
var pitch: float
var desired_pitch: float
var rotating: bool = false
var panning: bool = false

func _ready() -> void:
	reset_view(true)

func reset_view(instant: bool = false) -> void:
	focus_on(default_target, default_distance, default_yaw_deg, default_pitch_deg, instant)

func focus_on(new_target: Vector3, new_distance: float, new_yaw_deg: float, new_pitch_deg: float, instant: bool = false) -> void:
	desired_target = new_target
	desired_distance = clamp(new_distance, min_distance, max_distance)
	desired_yaw = deg_to_rad(new_yaw_deg)
	desired_pitch = clamp(deg_to_rad(new_pitch_deg), deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	if instant:
		target = desired_target
		distance = desired_distance
		yaw = desired_yaw
		pitch = desired_pitch
		_apply_transform()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			rotating = event.pressed
		elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			panning = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			desired_distance = clamp(desired_distance * (1.0 - zoom_step), min_distance, max_distance)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			desired_distance = clamp(desired_distance * (1.0 + zoom_step), min_distance, max_distance)
	elif event is InputEventMouseMotion:
		if rotating:
			desired_yaw -= event.relative.x * rotate_speed
			desired_pitch = clamp(
				desired_pitch - event.relative.y * rotate_speed,
				deg_to_rad(min_pitch_deg),
				deg_to_rad(max_pitch_deg)
			)
		elif panning:
			var factor: float = pan_speed * distance
			var right_vec: Vector3 = global_transform.basis.x
			var up_vec: Vector3 = global_transform.basis.y
			desired_target -= right_vec * event.relative.x * factor
			desired_target += up_vec * event.relative.y * factor
			desired_target.x = clamp(desired_target.x, default_target.x - pan_limit.x, default_target.x + pan_limit.x)
			desired_target.y = clamp(desired_target.y, default_target.y - pan_limit.y, default_target.y + pan_limit.y)
			desired_target.z = clamp(desired_target.z, default_target.z - pan_limit.z, default_target.z + pan_limit.z)

func _process(delta: float) -> void:
	var weight: float = 1.0 - exp(-smooth_speed * delta)
	target = target.lerp(desired_target, weight)
	distance = lerpf(distance, desired_distance, weight)
	yaw = lerpf(yaw, desired_yaw, weight)
	pitch = lerpf(pitch, desired_pitch, weight)
	_apply_transform()

func _apply_transform() -> void:
	var rot_basis := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var offset: Vector3 = rot_basis * Vector3(0.0, 0.0, distance)
	global_position = target + offset
	look_at(target, Vector3.UP)
