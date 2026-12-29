extends Node3D

@onready var controller: Node3D = $RPG7Controller
@onready var camera: Camera3D = $OrbitCamera
@onready var hud: CanvasLayer = $HUD

func _ready() -> void:
	for child in get_children():
		if child is DirectionalLight3D:
			child.shadow_enabled = false
	if camera:
		camera.near = 0.12
		camera.far = 12.0
	hud.mode_requested.connect(controller.start_mode)
	hud.prev_step_requested.connect(controller.prev_step)
	hud.next_step_requested.connect(controller.next_step)
	hud.finish_mode_requested.connect(controller.finish_current_mode)
	hud.exploded_requested.connect(controller.toggle_exploded_view)
	hud.load_rocket_requested.connect(controller.toggle_load_rocket)
	hud.fire_shot_requested.connect(controller.toggle_fire_shot)
	hud.reset_camera_requested.connect(func() -> void: camera.reset_view(false))
	controller.scenario_updated.connect(hud.update_scenario)
	controller.camera_focus_requested.connect(func(t: Vector3, d: float, y: float, p: float) -> void: camera.focus_on(t, d, y, p, false))
	controller._emit_idle()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var mode := DisplayServer.window_get_mode()
		if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
