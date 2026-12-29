extends CanvasLayer

signal mode_requested(mode_id: String)
signal prev_step_requested
signal next_step_requested
signal finish_mode_requested
signal exploded_requested
signal load_rocket_requested
signal fire_shot_requested
signal reset_camera_requested

@onready var btn_specs_dd: Button = %BtnSpecsDropdown
@onready var btn_actions_dd: Button = %BtnActionsDropdown
@onready var btn_exit: Button = %BtnExit
@onready var specs_panel: PanelContainer = %SpecsPanel
@onready var specs_grid: GridContainer = %SpecsGrid
@onready var actions_panel: PanelContainer = %ActionsPanel

@onready var btn_partial_dis: Button = %BtnPartialDisassembly
@onready var btn_full_dis: Button = %BtnFullDisassembly
@onready var btn_partial_asm: Button = %BtnPartialAssembly
@onready var btn_full_asm: Button = %BtnFullAssembly

@onready var step_progress: Label = %StepProgress
@onready var step_title: Label = %StepTitle
@onready var step_desc: Label = %StepDesc
@onready var btn_prev: Button = %BtnPrevStep
@onready var btn_next: Button = %BtnNextStep
@onready var btn_finish: Button = %BtnFinishStep
@onready var btn_exploded: Button = %BtnExplodedView
@onready var btn_load_rocket: Button = %BtnLoadRocket
@onready var btn_fire_shot: Button = %BtnFireShot
@onready var btn_reset_cam: Button = %BtnResetCamera

const SPECS_ROWS: Array = [
	["Год принятия на вооружение", "1961 г."],
	["Калибр ствола", "40 мм"],
	["Калибр гранаты", "70–105 мм (ПГ-7В — 85 мм)"],
	["Длина гранатомёта", "950 мм"],
	["Длина гранаты / выстрела ПГ-7В", "640 мм / 925 мм"],
	["Масса гранатомёта (с ПГО-7)", "6,3 кг"],
	["Масса выстрела ПГ-7В", "2,2 кг"],
	["Начальная скорость гранаты", "120 м/с"],
	["Максимальная скорость", "300 м/с"],
	["Прицельная дальность", "до 500 м"],
	["Максимальная дальность", "до 700 м"],
	["Практическая / прямого выстрела", "~250 м / 330 м"],
	["Бронепробиваемость", "260–750 мм (от типа БП)"],
	["Боевая скорострельность", "4–6 выстр./мин"],
	["Прицел", "Механический / ПГО-7"],
	["Боекомплект", "5 выстрелов"],
]

var mode_buttons: Dictionary = {}

func _ready() -> void:
	_populate_specs()
	_set_open_menu("")
	btn_specs_dd.pressed.connect(func() -> void: _toggle_menu("specs"))
	btn_actions_dd.pressed.connect(func() -> void: _toggle_menu("actions"))
	btn_exit.pressed.connect(func() -> void: get_tree().quit())

	mode_buttons = {
		"partial_disassembly": btn_partial_dis,
		"full_disassembly": btn_full_dis,
		"partial_assembly": btn_partial_asm,
		"full_assembly": btn_full_asm,
	}
	for mode_id in mode_buttons.keys():
		var b: Button = mode_buttons[mode_id]
		b.pressed.connect(func() -> void: mode_requested.emit(mode_id))

	btn_prev.pressed.connect(func() -> void: prev_step_requested.emit())
	btn_next.pressed.connect(func() -> void: next_step_requested.emit())
	btn_finish.pressed.connect(func() -> void: finish_mode_requested.emit())
	btn_exploded.pressed.connect(func() -> void: exploded_requested.emit())
	btn_load_rocket.pressed.connect(func() -> void: load_rocket_requested.emit())
	btn_fire_shot.pressed.connect(func() -> void: fire_shot_requested.emit())
	btn_reset_cam.pressed.connect(func() -> void: reset_camera_requested.emit())

func _toggle_menu(which: String) -> void:
	if (which == "specs" and specs_panel.visible) or (which == "actions" and actions_panel.visible):
		_set_open_menu("")
	else:
		_set_open_menu(which)

func _set_open_menu(which: String) -> void:
	specs_panel.visible = (which == "specs")
	actions_panel.visible = (which == "actions")
	btn_specs_dd.button_pressed = specs_panel.visible
	btn_actions_dd.button_pressed = actions_panel.visible
	btn_specs_dd.text = "Характеристики (40 мм)  %s" % ("▴" if specs_panel.visible else "▾")
	btn_actions_dd.text = "Сборка / разборка  %s" % ("▴" if actions_panel.visible else "▾")

func _populate_specs() -> void:
	for child in specs_grid.get_children():
		child.queue_free()
	for i in range(SPECS_ROWS.size()):
		var row: Array = SPECS_ROWS[i]
		var lbl_key := Label.new()
		lbl_key.text = row[0]
		lbl_key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl_key.add_theme_font_size_override("font_size", 18)
		lbl_key.add_theme_color_override("font_color", Color(0.66, 0.74, 0.67, 1.0))

		var lbl_val := Label.new()
		lbl_val.text = row[1]
		lbl_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl_val.add_theme_font_size_override("font_size", 18)
		lbl_val.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0, 1.0))

		specs_grid.add_child(lbl_key)
		specs_grid.add_child(lbl_val)

func update_scenario(mode_id: String, step_idx: int, step_count: int, title: String, desc: String, exploded: bool, loaded: bool, firing: bool) -> void:
	for mid in mode_buttons.keys():
		var b: Button = mode_buttons[mid]
		b.button_pressed = (mid == mode_id and not exploded and not loaded and not firing)
	btn_exploded.button_pressed = exploded
	btn_exploded.text = "Взрыв-схема  ·  %s" % ("Вкл" if exploded else "Выкл")
	btn_load_rocket.button_pressed = loaded
	btn_load_rocket.text = "Разрядить выстрел" if loaded else "Зарядить выстрел"
	btn_fire_shot.button_pressed = firing
	btn_fire_shot.text = "Завершить полёт" if firing else "Выстрел в полёте"
	if firing:
		step_progress.text = "Фаза %d из %d" % [step_idx + 1, max(step_count, 1)]
		btn_prev.disabled = true
		btn_next.disabled = true
		btn_finish.disabled = true
	elif step_count > 0 and not exploded and not loaded:
		step_progress.text = "Шаг %d из %d" % [step_idx + 1, step_count]
		btn_prev.disabled = (step_idx <= 0)
		btn_next.disabled = (step_idx >= step_count - 1)
		btn_finish.disabled = (step_idx >= step_count - 1)
	else:
		step_progress.text = "Боевое положение" if loaded else ("Режим обзора" if exploded else "Походное положение")
		btn_prev.disabled = true
		btn_next.disabled = true
		btn_finish.disabled = true
	step_title.text = title
	step_desc.text = desc
