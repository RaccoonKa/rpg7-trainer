extends Node3D

signal scenario_updated(mode_id: String, step_idx: int, step_count: int, title: String, desc: String, exploded: bool, loaded: bool, firing: bool)
signal camera_focus_requested(target: Vector3, distance: float, yaw_deg: float, pitch_deg: float)

@export var model_root_path: NodePath = NodePath("RPG7Model")
@export var mat_rpg7: Material = preload("res://assets/materials/mat_rpg7.tres")
@export var mat_rpg7_rocket: Material = preload("res://assets/materials/mat_rpg7_rocket.tres")
@export var mat_canvas: Material = preload("res://assets/materials/mat_canvas.tres")
@export var mat_leather: Material = preload("res://assets/materials/mat_leather.tres")
@export var mat_usm_cover: Material = preload("res://assets/materials/mat_usm_cover.tres")
@export var anim_duration: float = 0.55

var nodes_by_name: Dictionary = {}
var init_transforms: Dictionary = {}
var active_tween: Tween
var vfx_tween: Tween
var muzzle_tween: Tween
var motor_tween: Tween
var highlight_mat: StandardMaterial3D
var interior_mat: StandardMaterial3D
var highlighted_nodes: Array[MeshInstance3D] = []

var backblast_root: Node3D
var backblast_light: OmniLight3D
var muzzle_flash_root: Node3D
var motor_vfx_root: Node3D
var motor_jets_holder: Node3D
var motor_light: OmniLight3D

var current_mode: String = ""
var current_step: int = 0
var exploded_view: bool = false
var rocket_loaded: bool = false
var firing_active: bool = false
var flight_spin_active: bool = false
var vfx_time: float = 0.0

var current_flags: Dictionary = {
	"covers_state": "on",
	"rocket_state": "beside",
	"usm_detached": false,
	"firing_pin_out": false,
	"usm_cover_off": false,
	"usm_parts_out": false,
	"hammer_cocked": false,
	"clamp_out": false,
	"sights_out": false,
}

const CAM_FULL: Array = [Vector3(0.06, 0.12, 0.08), 1.48, -32.0, -18.0]
const CAM_COVERS: Array = [Vector3(0.0, 0.15, 0.02), 1.56, -40.0, -15.0]
const CAM_ROCKET: Array = [Vector3(0.22, 0.08, 0.12), 1.15, -28.0, -22.0]
const CAM_LOADED: Array = [Vector3(0.02, 0.15, 0.36), 1.62, -44.0, -14.0]
const CAM_FIRE_START: Array = [Vector3(0.0, 0.16, 0.12), 1.68, -48.0, -14.0]
const CAM_FIRE_LAUNCH: Array = [Vector3(0.0, 0.16, 0.68), 2.05, -46.0, -14.0]
const CAM_FIRE_FLIGHT: Array = [Vector3(0.0, 0.16, 3.02), 1.12, -38.0, -14.0]
const CAM_USM: Array = [Vector3(-0.03, -0.02, 0.285), 0.46, -72.0, -8.0]
const CAM_FIRING_PIN: Array = [Vector3(0.0, 0.04, 0.25), 0.44, -48.0, -8.0]
const CAM_TOP: Array = [Vector3(0.0, 0.22, 0.22), 0.85, -52.0, -24.0]

const SCENARIOS: Dictionary = {
	"partial_disassembly": [
		{
			"title": "1. Снять чехлы (казённый и дульный)",
			"desc": "Снять брезентовые защитные чехлы сначала с казённой (раструба), а затем с дульной части гранатомёта. У РПГ-7Д при необходимости разъединить ствол.",
			"flags": {"covers_state": "off", "rocket_state": "beside"},
			"highlight": ["cover_breech", "cover_breech_strap", "cover_muzzle", "cover_muzzle_strap"],
			"cam": CAM_COVERS,
		},
		{
			"title": "2. Отделить ударно-спусковой механизм",
			"desc": "Положить гранатомёт планкой для кронштейна оптического прицела вниз. Ключом-отвёрткой утопить разрезную часть чеки, вытолкнуть её выколоткой и, взявшись за рукоятку, отделить УСМ от ствола.",
			"flags": {"covers_state": "aside", "rocket_state": "beside", "usm_detached": true},
			"highlight": ["usm_housing", "usm_cover", "usm_screws", "hammer", "trigger", "rpg7_part_03", "rpg7_part_04"],
			"cam": CAM_USM,
		},
		{
			"title": "3. Отделить бойковый механизм",
			"desc": "Повернуть гранатомёт бойковым механизмом вверх. Ключом-отвёрткой вывинтить ниппель и вынуть из основания боёк, пружину бойка и опорную втулку.",
			"flags": {"covers_state": "aside", "rocket_state": "beside", "usm_detached": true, "firing_pin_out": true},
			"highlight": ["firing_pin", "firing_pin_spring", "firing_pin_plug"],
			"cam": CAM_FIRING_PIN,
		},
		{
			"title": "4. Отделить крышку корпуса УСМ",
			"desc": "Ключом-отвёрткой вывинтить четыре винта и снять крышку корпуса УСМ — открывается доступ к курку, боевой пружине со стержнем и спусковому крючку для чистки и смазки.",
			"flags": {"covers_state": "aside", "rocket_state": "beside", "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true},
			"highlight": ["usm_cover", "usm_screws", "usm_mainspring"],
			"cam": CAM_USM,
		},
		{
			"title": "5. Неполная разборка завершена",
			"desc": "Основные узлы отделены для чистки, смазки и осмотра. Не применяйте излишних усилий и резких ударов. Для обратной сборки выберите режим «Сборка (после неполной)».",
			"flags": {"covers_state": "aside", "rocket_state": "beside", "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true},
			"highlight": [],
			"cam": CAM_FULL,
		},
	],
	"full_disassembly": [
		{
			"title": "1. Снять чехлы (казённый и дульный)",
			"desc": "Полная разборка проводится при сильном загрязнении, после дождя/снега, при смене смазки или ремонте. Снять брезентовые чехлы сначала с казённой, затем с дульной части гранатомёта.",
			"flags": {"covers_state": "off", "rocket_state": "beside"},
			"highlight": ["cover_breech", "cover_breech_strap", "cover_muzzle", "cover_muzzle_strap"],
			"cam": CAM_COVERS,
		},
		{
			"title": "2. Разделить выстрел ПГ-7В",
			"desc": "Отделить пороховой заряд от реактивного двигателя и осмотреть боевую часть гранаты.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split"},
			"highlight": ["rocket_warhead", "rocket_motor", "rocket_charge"],
			"cam": CAM_ROCKET,
		},
		{
			"title": "3. Отделить ударно-спусковой механизм",
			"desc": "Утопить ключом-отвёрткой разрезную часть чеки, вытолкнуть её выколоткой и отделить ударно-спусковой механизм с рукояткой от ствола.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "usm_detached": true},
			"highlight": ["usm_housing", "usm_cover", "usm_screws", "hammer", "trigger", "rpg7_part_03", "rpg7_part_04"],
			"cam": CAM_USM,
		},
		{
			"title": "4. Разобрать бойковый механизм",
			"desc": "Вывинтить ниппель ключом-отвёрткой, извлечь пружину и боёк из основания.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "usm_detached": true, "firing_pin_out": true},
			"highlight": ["firing_pin", "firing_pin_spring", "firing_pin_plug"],
			"cam": CAM_FIRING_PIN,
		},
		{
			"title": "5. Разобрать УСМ",
			"desc": "Вывинтить 4 винта и снять крышку корпуса УСМ; извлечь стержень с боевой пружиной, курок и спусковой крючок. Важно по НСД: отделять шептало при войсковой разборке запрещается!",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true},
			"highlight": ["usm_cover", "usm_screws", "usm_mainspring", "hammer", "trigger"],
			"cam": CAM_USM,
		},
		{
			"title": "6. Ослабить хомуты и осмотреть накладки",
			"desc": "Вывинтить винты стяжных хомутов, сдвинуть хомуты и отделить деревянные теплозащитные накладки от трубы ствола.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true, "clamp_out": true},
			"highlight": ["barrel_clamp", "clamp_bolt", "clamp_nut"],
			"cam": CAM_TOP,
		},
		{
			"title": "7. Демонтировать прицельные приспособления",
			"desc": "При ремонте или глубокой чистке демонтируются узлы механического прицела: прицельная планка с хомутиком, мушка и основания прицела.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true, "clamp_out": true, "sights_out": true},
			"highlight": ["sight", "sight_adjust", "rear_sight_base", "front_sight", "front_sight_base", "front_sight_post"],
			"cam": CAM_TOP,
		},
		{
			"title": "8. Полная разборка завершена",
			"desc": "Все узлы гранатомёта и выстрела разобраны для глубокой чистки, смены смазки или ремонта. Для обратной сборки выберите режим «Сборка (после полной)».",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true, "clamp_out": true, "sights_out": true},
			"highlight": [],
			"cam": CAM_FULL,
		},
	],
	"partial_assembly": [
		{
			"title": "1. Присоединить крышку корпуса УСМ",
			"desc": "Поставить на место крышку корпуса УСМ и ввинтить четыре винта (у гранатомёта с ночным прицелом сначала ввинтить два нижних винта, затем верхними закрепить основание светоблокировки).",
			"flags": {"covers_state": "aside", "rocket_state": "beside", "usm_detached": true, "firing_pin_out": true},
			"highlight": ["usm_cover", "usm_screws", "usm_housing"],
			"cam": CAM_USM,
		},
		{
			"title": "2. Присоединить бойковый механизм",
			"desc": "Надеть на боёк пружину, вставить боёк с пружиной в основание бойкового механизма, ввинтить ниппель ключом-отвёрткой до упора.",
			"flags": {"covers_state": "aside", "rocket_state": "beside", "usm_detached": true},
			"highlight": ["firing_pin", "firing_pin_spring", "firing_pin_plug"],
			"cam": CAM_FIRING_PIN,
		},
		{
			"title": "3. Присоединить УСМ к стволу",
			"desc": "Ввести выступ основания бойкового механизма в вырез на корпусе УСМ, прижать УСМ к стволу и вставить чеку в отверстие.",
			"flags": {"covers_state": "aside", "rocket_state": "beside"},
			"highlight": ["usm_housing", "rpg7_part_03", "rpg7_part_04"],
			"cam": CAM_USM,
		},
		{
			"title": "4. Проверить правильность сборки",
			"desc": "Поставить курок на боевой взвод и нажать на спусковой крючок — убедиться в чёткой работе УСМ и энергичном ударе курка по бойку.",
			"flags": {"covers_state": "aside", "rocket_state": "beside", "hammer_cocked": true},
			"highlight": ["hammer", "trigger"],
			"cam": CAM_USM,
		},
		{
			"title": "5. Спуск курка и надевание чехлов",
			"desc": "Спустить курок, сложить мушку и надеть защитные брезентовые чехлы сначала на дульную, а затем на казённую часть гранатомёта.",
			"flags": {"covers_state": "on", "rocket_state": "beside"},
			"highlight": ["cover_breech", "cover_breech_strap", "cover_muzzle", "cover_muzzle_strap"],
			"cam": CAM_COVERS,
		},
		{
			"title": "6. Сборка после неполной разборки завершена",
			"desc": "Гранатомёт полностью собран, проверен и зачехлён после неполной разборки. Выстрел ПГ-7В размещён рядом.",
			"flags": {"covers_state": "on", "rocket_state": "beside"},
			"highlight": [],
			"cam": CAM_FULL,
		},
	],
	"full_assembly": [
		{
			"title": "1. Установить прицельные приспособления",
			"desc": "Установить на ствол основания и узлы механического прицела: прицельную планку с хомутиком и мушку.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true, "clamp_out": true},
			"highlight": ["sight", "sight_adjust", "rear_sight_base", "front_sight", "front_sight_base", "front_sight_post"],
			"cam": CAM_TOP,
		},
		{
			"title": "2. Установить накладки и затянуть хомут",
			"desc": "Надеть деревянные теплозащитные накладки на ствол, надвинуть стяжные хомуты и надёжно затянуть их винты с гайками.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true},
			"highlight": ["barrel_clamp", "clamp_bolt", "clamp_nut"],
			"cam": CAM_TOP,
		},
		{
			"title": "3. Собрать УСМ и крышку корпуса",
			"desc": "Установить в корпус УСМ курок, боевую пружину со стержнем и спусковой крючок, затем закрыть крышку и ввинтить четыре винта.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "usm_detached": true, "firing_pin_out": true},
			"highlight": ["usm_housing", "usm_cover", "usm_screws", "usm_mainspring", "hammer", "trigger"],
			"cam": CAM_USM,
		},
		{
			"title": "4. Присоединить бойковый механизм",
			"desc": "Собрать боёк с пружиной, вставить в основание и закрутить ниппель ключом-отвёрткой до упора.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "usm_detached": true},
			"highlight": ["firing_pin", "firing_pin_spring", "firing_pin_plug"],
			"cam": CAM_FIRING_PIN,
		},
		{
			"title": "5. Присоединить УСМ и вставить чеку",
			"desc": "Совместить выступ основания бойкового механизма с вырезом на корпусе УСМ, прижать УСМ к стволу и зафиксировать чекой.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split"},
			"highlight": ["usm_housing", "rpg7_part_03", "rpg7_part_04"],
			"cam": CAM_USM,
		},
		{
			"title": "6. Проверить УСМ и собрать выстрел",
			"desc": "Поставить курок на боевой взвод и проверить спуск; соединить пороховой заряд с двигателем и боевой частью выстрела ПГ-7В.",
			"flags": {"covers_state": "aside", "rocket_state": "beside", "hammer_cocked": true},
			"highlight": ["hammer", "rocket_warhead", "rocket_motor", "rocket_charge"],
			"cam": CAM_ROCKET,
		},
		{
			"title": "7. Спуск курка и надевание чехлов",
			"desc": "Спустить курок, сложить мушку и надеть защитные брезентовые чехлы сначала на дульную, затем на казённую часть гранатомёта.",
			"flags": {"covers_state": "on", "rocket_state": "beside"},
			"highlight": ["cover_breech", "cover_breech_strap", "cover_muzzle", "cover_muzzle_strap"],
			"cam": CAM_COVERS,
		},
		{
			"title": "8. Полная сборка завершена",
			"desc": "Гранатомёт полностью собран после полной разборки, работа механизмов проверена, защитные чехлы надеты.",
			"flags": {"covers_state": "on", "rocket_state": "beside"},
			"highlight": [],
			"cam": CAM_FULL,
		},
	],
}

func _ready() -> void:
	highlight_mat = StandardMaterial3D.new()
	highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	highlight_mat.albedo_color = Color(0.32, 0.88, 0.4, 0.28)
	highlight_mat.grow = true
	highlight_mat.grow_amount = 0.0005
	highlight_mat.no_depth_test = false
	interior_mat = StandardMaterial3D.new()
	interior_mat.albedo_color = Color(0.025, 0.027, 0.028, 1.0)
	interior_mat.roughness = 0.94
	interior_mat.metallic = 0.1
	interior_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var root_node: Node = get_node_or_null(model_root_path)
	if root_node:
		_collect_and_setup(root_node)
	_build_fire_vfx()
	_apply_instant_state()
	_emit_idle()

func _process(delta: float) -> void:
	vfx_time += delta
	if motor_vfx_root and motor_vfx_root.visible and nodes_by_name.has("rocket_motor"):
		var dz: float = nodes_by_name["rocket_motor"].transform.origin.z - init_transforms["rocket_motor"].origin.z
		motor_vfx_root.position = Vector3(0.0, 0.1621, 0.455 + dz)
		if motor_jets_holder:
			var pulse: float = 0.92 + 0.12 * sin(vfx_time * 42.0) + 0.05 * cos(vfx_time * 73.0)
			motor_jets_holder.scale = Vector3(1.0, 1.0, pulse)
		if motor_light:
			motor_light.light_energy = 2.6 + 0.7 * sin(vfx_time * 38.0)
	if flight_spin_active:
		var axis_pt := Vector3(0.0, 0.1621, 0.0)
		var step_rot := Transform3D(Basis(Vector3.BACK, deg_to_rad(210.0 * delta)), Vector3.ZERO)
		var around_axis := Transform3D(Basis.IDENTITY, axis_pt) * step_rot * Transform3D(Basis.IDENTITY, -axis_pt)
		for rn in ["rocket_warhead", "rocket_motor", "rocket_charge"]:
			if nodes_by_name.has(rn):
				var mi: MeshInstance3D = nodes_by_name[rn]
				mi.transform = around_axis * mi.transform

func _make_vfx_mat(col: Color, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

func _build_fire_vfx() -> void:
	var flame_outer_mat := _make_vfx_mat(Color(1.0, 0.46, 0.08, 0.78), true)
	var flame_core_mat := _make_vfx_mat(Color(1.0, 0.95, 0.72, 0.92), true)
	var smoke_mat := _make_vfx_mat(Color(0.72, 0.74, 0.72, 0.34), false)

	backblast_root = Node3D.new()
	backblast_root.position = Vector3(0.0, 0.1621, -0.49)
	backblast_root.visible = false
	add_child(backblast_root)

	var bb_outer := MeshInstance3D.new()
	var bb_outer_mesh := CylinderMesh.new()
	bb_outer_mesh.top_radius = 0.036
	bb_outer_mesh.bottom_radius = 0.16
	bb_outer_mesh.height = 0.68
	bb_outer_mesh.radial_segments = 24
	bb_outer.mesh = bb_outer_mesh
	bb_outer.material_override = flame_outer_mat
	bb_outer.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	bb_outer.position = Vector3(0.0, 0.0, -0.34)
	bb_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backblast_root.add_child(bb_outer)

	var bb_core := MeshInstance3D.new()
	var bb_core_mesh := CylinderMesh.new()
	bb_core_mesh.top_radius = 0.024
	bb_core_mesh.bottom_radius = 0.075
	bb_core_mesh.height = 0.38
	bb_core_mesh.radial_segments = 20
	bb_core.mesh = bb_core_mesh
	bb_core.material_override = flame_core_mat
	bb_core.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	bb_core.position = Vector3(0.0, 0.0, -0.19)
	bb_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backblast_root.add_child(bb_core)

	for i in range(3):
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.095 + i * 0.048
		sm.height = sm.radius * 2.0
		puff.mesh = sm
		puff.material_override = smoke_mat
		puff.position = Vector3(0.0, 0.0, -0.24 - i * 0.24)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		backblast_root.add_child(puff)

	backblast_light = OmniLight3D.new()
	backblast_light.light_color = Color(1.0, 0.62, 0.22)
	backblast_light.light_energy = 4.5
	backblast_light.omni_range = 2.6
	backblast_light.position = Vector3(0.0, 0.0, -0.20)
	backblast_root.add_child(backblast_light)

	muzzle_flash_root = Node3D.new()
	muzzle_flash_root.position = Vector3(0.0, 0.1621, 0.495)
	muzzle_flash_root.visible = false
	add_child(muzzle_flash_root)

	var mf_core := MeshInstance3D.new()
	var mf_mesh := SphereMesh.new()
	mf_mesh.radius = 0.068
	mf_mesh.height = 0.136
	mf_core.mesh = mf_mesh
	mf_core.material_override = flame_core_mat
	mf_core.scale = Vector3(1.0, 1.0, 1.8)
	mf_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle_flash_root.add_child(mf_core)

	var mf_smoke := MeshInstance3D.new()
	var mfs_mesh := SphereMesh.new()
	mfs_mesh.radius = 0.11
	mfs_mesh.height = 0.22
	mf_smoke.mesh = mfs_mesh
	mf_smoke.material_override = smoke_mat
	mf_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle_flash_root.add_child(mf_smoke)

	motor_vfx_root = Node3D.new()
	motor_vfx_root.position = Vector3(0.0, 0.1621, 0.455)
	motor_vfx_root.visible = false
	add_child(motor_vfx_root)

	motor_jets_holder = Node3D.new()
	motor_vfx_root.add_child(motor_jets_holder)

	for ji in range(6):
		var ang: float = ji * TAU / 6.0
		var pivot := Node3D.new()
		pivot.rotation = Vector3(0.0, 0.0, ang)
		motor_jets_holder.add_child(pivot)

		var arm := Node3D.new()
		arm.position = Vector3(0.022, 0.0, 0.0)
		arm.rotation_degrees = Vector3(0.0, 22.0, 0.0)
		pivot.add_child(arm)

		var j_out := MeshInstance3D.new()
		var jo_mesh := CylinderMesh.new()
		jo_mesh.top_radius = 0.0055
		jo_mesh.bottom_radius = 0.022
		jo_mesh.height = 0.36
		jo_mesh.radial_segments = 14
		j_out.mesh = jo_mesh
		j_out.material_override = flame_outer_mat
		j_out.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		j_out.position = Vector3(0.0, 0.0, -0.18)
		j_out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(j_out)

		var j_in := MeshInstance3D.new()
		var ji_mesh := CylinderMesh.new()
		ji_mesh.top_radius = 0.0035
		ji_mesh.bottom_radius = 0.011
		ji_mesh.height = 0.20
		ji_mesh.radial_segments = 12
		j_in.mesh = ji_mesh
		j_in.material_override = flame_core_mat
		j_in.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		j_in.position = Vector3(0.0, 0.0, -0.10)
		j_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(j_in)

	var trail := MeshInstance3D.new()
	var tr_mesh := CylinderMesh.new()
	tr_mesh.top_radius = 0.028
	tr_mesh.bottom_radius = 0.13
	tr_mesh.height = 0.92
	tr_mesh.radial_segments = 20
	trail.mesh = tr_mesh
	trail.material_override = smoke_mat
	trail.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	trail.position = Vector3(0.0, 0.0, -0.58)
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motor_jets_holder.add_child(trail)

	motor_light = OmniLight3D.new()
	motor_light.light_color = Color(1.0, 0.68, 0.28)
	motor_light.light_energy = 2.8
	motor_light.omni_range = 2.2
	motor_light.position = Vector3(0.0, 0.0, -0.16)
	motor_vfx_root.add_child(motor_light)

func _stop_fire_vfx() -> void:
	firing_active = false
	flight_spin_active = false
	if vfx_tween and vfx_tween.is_valid():
		vfx_tween.kill()
	if muzzle_tween and muzzle_tween.is_valid():
		muzzle_tween.kill()
	if motor_tween and motor_tween.is_valid():
		motor_tween.kill()
	if backblast_root:
		backblast_root.visible = false
	if muzzle_flash_root:
		muzzle_flash_root.visible = false
	if motor_vfx_root:
		motor_vfx_root.visible = false

func _collect_and_setup(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		nodes_by_name[mi.name] = mi
		init_transforms[mi.name] = mi.transform
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: Material
		if mi.name == "interior_fill":
			mat = interior_mat
		elif mi.name == "usm_cover":
			mat = mat_usm_cover
		elif mi.name == "cover_breech" or mi.name == "cover_muzzle":
			mat = mat_canvas
		elif mi.name == "cover_breech_strap" or mi.name == "cover_muzzle_strap":
			mat = mat_leather
		elif mi.name.begins_with("rocket_"):
			mat = mat_rpg7_rocket
		else:
			mat = mat_rpg7
		if mi.mesh and mi.mesh.get_surface_count() > 0:
			for s in range(mi.mesh.get_surface_count()):
				mi.set_surface_override_material(s, mat)
	for child in node.get_children():
		_collect_and_setup(child)

func start_mode(mode_id: String) -> void:
	if not SCENARIOS.has(mode_id):
		return
	var was_loaded: bool = rocket_loaded
	_stop_fire_vfx()
	exploded_view = false
	rocket_loaded = false
	current_mode = mode_id
	current_step = 0
	_apply_current_step(was_loaded)

func next_step() -> void:
	if not SCENARIOS.has(current_mode):
		return
	var steps: Array = SCENARIOS[current_mode]
	if current_step < steps.size() - 1:
		_stop_fire_vfx()
		current_step += 1
		exploded_view = false
		rocket_loaded = false
		_apply_current_step(false)

func prev_step() -> void:
	if not SCENARIOS.has(current_mode):
		return
	if current_step > 0:
		_stop_fire_vfx()
		current_step -= 1
		exploded_view = false
		rocket_loaded = false
		_apply_current_step(false)

func finish_current_mode() -> void:
	if not SCENARIOS.has(current_mode):
		return
	_stop_fire_vfx()
	var steps: Array = SCENARIOS[current_mode]
	current_step = steps.size() - 1
	exploded_view = false
	rocket_loaded = false
	_apply_current_step(false)

func toggle_load_rocket() -> void:
	var was_covers_on: bool = (current_flags["covers_state"] == "on" and not exploded_view and not firing_active)
	var was_firing: bool = firing_active
	_stop_fire_vfx()
	rocket_loaded = not rocket_loaded
	exploded_view = false
	current_mode = ""
	current_step = 0
	_reset_flags()
	if rocket_loaded:
		current_flags["covers_state"] = "aside"
		current_flags["rocket_state"] = "loaded"
		_highlight_nodes(["rocket_warhead", "rocket_motor", "rocket_charge"])
		var stages: Array = []
		if was_covers_on:
			var f1: Dictionary = _make_flags("off", "beside")
			stages.append({"targets": _compute_targets_for(f1, false), "dur": 0.40, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		if not was_firing:
			var f2a: Dictionary = _make_flags("aside", "beside_front")
			stages.append({"targets": _compute_targets_for(f2a, false), "dur": 0.42, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		var f2b: Dictionary = _make_flags("aside", "front_pre")
		stages.append({"targets": _compute_targets_for(f2b, false), "dur": 0.36, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		var f3: Dictionary = _make_flags("aside", "front_seat")
		stages.append({"targets": _compute_targets_for(f3, false), "dur": 0.72, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_IN_OUT})
		var f4: Dictionary = _make_flags("aside", "loaded")
		stages.append({"targets": _compute_targets_for(f4, false), "dur": 0.25, "trans": Tween.TRANS_BACK, "ease": Tween.EASE_OUT})
		_animate_sequence(stages)
		camera_focus_requested.emit(CAM_LOADED[0], CAM_LOADED[1], CAM_LOADED[2], CAM_LOADED[3])
		scenario_updated.emit(
			"",
			0,
			0,
			"Боевое положение (заряжен)",
			"Чехлы сняты и убраны в сторону, мушка поднята, выстрел ПГ-7В плавно дослан в ствол гранатомёта и зафиксирован по вырезу.",
			false,
			true,
			false
		)
	else:
		_clear_highlight()
		var stages: Array = []
		var u1: Dictionary = _make_flags("aside", "front_seat")
		stages.append({"targets": _compute_targets_for(u1, false), "dur": 0.22, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_OUT})
		var u2: Dictionary = _make_flags("aside", "front_pre")
		stages.append({"targets": _compute_targets_for(u2, false), "dur": 0.72, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_IN_OUT})
		var u2b: Dictionary = _make_flags("aside", "beside_front")
		stages.append({"targets": _compute_targets_for(u2b, false), "dur": 0.34, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		var u3: Dictionary = _make_flags("off", "beside")
		stages.append({"targets": _compute_targets_for(u3, false), "dur": 0.44, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		var u4: Dictionary = _make_flags("on", "beside")
		stages.append({"targets": _compute_targets_for(u4, false), "dur": 0.42, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		_animate_sequence(stages)
		camera_focus_requested.emit(CAM_FULL[0], CAM_FULL[1], CAM_FULL[2], CAM_FULL[3])
		_emit_idle()

func toggle_fire_shot() -> void:
	if firing_active:
		_stop_fire_vfx()
		rocket_loaded = false
		exploded_view = false
		current_mode = ""
		current_step = 0
		_reset_flags()
		_clear_highlight()
		var r1: Dictionary = _make_flags("aside", "beside_front")
		var r2: Dictionary = _make_flags("off", "beside")
		var r3: Dictionary = _make_flags("on", "beside")
		_animate_sequence([
			{"targets": _compute_targets_for(r1, false), "dur": 0.45, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT},
			{"targets": _compute_targets_for(r2, false), "dur": 0.40, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT},
			{"targets": _compute_targets_for(r3, false), "dur": 0.40, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT},
		])
		camera_focus_requested.emit(CAM_FULL[0], CAM_FULL[1], CAM_FULL[2], CAM_FULL[3])
		_emit_idle()
		return

	var already_loaded: bool = (rocket_loaded and not exploded_view)
	var was_covers_on: bool = (current_flags["covers_state"] == "on" and not exploded_view)
	_stop_fire_vfx()
	firing_active = true
	rocket_loaded = false
	exploded_view = false
	current_mode = ""
	current_step = 0
	_clear_highlight()
	_reset_flags()
	current_flags["covers_state"] = "aside"
	current_flags["rocket_state"] = "flight_end"

	if active_tween and active_tween.is_valid():
		active_tween.kill()
	active_tween = create_tween()
	active_tween.set_parallel(false)

	var pre_stages: Array = []
	if not already_loaded:
		if was_covers_on:
			pre_stages.append({"targets": _compute_targets_for(_make_flags("off", "beside"), false), "dur": 0.32, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		pre_stages.append({"targets": _compute_targets_for(_make_flags("aside", "beside_front"), false), "dur": 0.32, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		pre_stages.append({"targets": _compute_targets_for(_make_flags("aside", "front_pre"), false), "dur": 0.28, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		pre_stages.append({"targets": _compute_targets_for(_make_flags("aside", "loaded"), false), "dur": 0.55, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_IN_OUT})
	for st in pre_stages:
		_append_stage_to_tween(active_tween, st)

	var f_cock: Dictionary = _make_flags("aside", "loaded")
	f_cock["hammer_cocked"] = true
	var f_strike: Dictionary = _make_flags("aside", "loaded")
	var f_launch: Dictionary = _make_flags("aside", "flight_launch")
	var f_end: Dictionary = _make_flags("aside", "flight_end")

	active_tween.tween_callback(func() -> void:
		camera_focus_requested.emit(CAM_FIRE_START[0], CAM_FIRE_START[1], CAM_FIRE_START[2], CAM_FIRE_START[3])
		scenario_updated.emit(
			"",
			0,
			3,
			"1. Взведение, спуск и накол капсюля",
			"Курок взводится и срывается с боевого взвода, ударяя по бойку. Воспламеняется капсюль-воспламенитель и пороховой заряд выстрела ПГ-7В.",
			false,
			false,
			true
		)
	)
	_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(f_cock, false), "dur": 0.28, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_OUT})
	_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(f_strike, false), "dur": 0.12, "trans": Tween.TRANS_EXPO, "ease": Tween.EASE_IN})

	active_tween.tween_callback(func() -> void:
		_trigger_launch_vfx()
		camera_focus_requested.emit(CAM_FIRE_LAUNCH[0], CAM_FIRE_LAUNCH[1], CAM_FIRE_LAUNCH[2], CAM_FIRE_LAUNCH[3])
		scenario_updated.emit(
			"",
			1,
			3,
			"2. Вылет из ствола (120 м/с) и реактивная струя",
			"Пороховой заряд полностью сгорает в стволе, разгоняя гранату до 120 м/с. Пороховые газы истекают назад через раструб (опасная зона позади стрелка — до 30 м).",
			false,
			false,
			true
		)
	)
	_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(f_launch, false), "dur": 0.56, "trans": Tween.TRANS_QUAD, "ease": Tween.EASE_OUT})

	active_tween.tween_callback(func() -> void:
		_trigger_motor_vfx()
		camera_focus_requested.emit(CAM_FIRE_FLIGHT[0], CAM_FIRE_FLIGHT[1], CAM_FIRE_FLIGHT[2], CAM_FIRE_FLIGHT[3])
		scenario_updated.emit(
			"",
			2,
			3,
			"3. Полёт и маршевый двигатель (300 м/с)",
			"На безопасном расстоянии 10–20 м от стрелка раскрывается стабилизатор, запускается реактивный двигатель (разгон до 300 м/с) и взводится взрыватель. Поверните камеру для осмотра гранаты в полёте.",
			false,
			false,
			true
		)
	)
	_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(f_end, false), "dur": 1.35, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
	active_tween.tween_callback(func() -> void:
		flight_spin_active = true
	)

func _trigger_launch_vfx() -> void:
	if vfx_tween and vfx_tween.is_valid():
		vfx_tween.kill()
	vfx_tween = create_tween()
	if backblast_root:
		backblast_root.visible = true
		backblast_root.scale = Vector3(0.45, 0.45, 0.25)
		backblast_light.light_energy = 5.0
		vfx_tween.tween_property(backblast_root, "scale", Vector3(1.25, 1.25, 1.45), 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		vfx_tween.parallel().tween_property(backblast_light, "light_energy", 0.0, 0.52)
		vfx_tween.tween_property(backblast_root, "scale", Vector3(1.55, 1.55, 0.05), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		vfx_tween.tween_callback(func() -> void: backblast_root.visible = false)
	if muzzle_flash_root:
		muzzle_flash_root.visible = true
		muzzle_flash_root.scale = Vector3(0.4, 0.4, 0.4)
		if muzzle_tween and muzzle_tween.is_valid():
			muzzle_tween.kill()
		muzzle_tween = create_tween()
		muzzle_tween.tween_property(muzzle_flash_root, "scale", Vector3(1.35, 1.35, 1.5), 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		muzzle_tween.tween_property(muzzle_flash_root, "scale", Vector3(0.05, 0.05, 0.05), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		muzzle_tween.tween_callback(func() -> void: muzzle_flash_root.visible = false)

func _trigger_motor_vfx() -> void:
	if motor_vfx_root:
		motor_vfx_root.visible = true
		motor_vfx_root.scale = Vector3(0.25, 0.25, 0.15)
		if motor_tween and motor_tween.is_valid():
			motor_tween.kill()
		motor_tween = create_tween()
		motor_tween.tween_property(motor_vfx_root, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func toggle_exploded_view() -> void:
	_stop_fire_vfx()
	exploded_view = not exploded_view
	rocket_loaded = false
	if exploded_view:
		_clear_highlight()
		_animate_to_state()
		camera_focus_requested.emit(CAM_FULL[0], 1.65, -40.0, -16.0)
		scenario_updated.emit(
			current_mode,
			current_step,
			SCENARIOS[current_mode].size() if SCENARIOS.has(current_mode) else 0,
			"Взрыв-схема РПГ-7",
			"Все основные узлы гранатомёта, защитные чехлы и выстрел разнесены в пространстве для наглядного изучения.",
			true,
			false,
			false
		)
	elif SCENARIOS.has(current_mode):
		_apply_current_step(false)
	else:
		_reset_flags()
		_animate_to_state()
		camera_focus_requested.emit(CAM_FULL[0], CAM_FULL[1], CAM_FULL[2], CAM_FULL[3])
		_emit_idle()

func _make_flags(cstate: String, rstate: String) -> Dictionary:
	return {
		"covers_state": cstate,
		"rocket_state": rstate,
		"usm_detached": false,
		"firing_pin_out": false,
		"usm_cover_off": false,
		"usm_parts_out": false,
		"hammer_cocked": false,
		"clamp_out": false,
		"sights_out": false,
	}

func _reset_flags() -> void:
	current_flags = _make_flags("on", "beside")

func _emit_idle() -> void:
	scenario_updated.emit(
		"",
		0,
		0,
		"Походное положение",
		"Гранатомёт зачехлён, выстрел ПГ-7В размещён рядом. Выберите режим разборки/сборки, «Зарядить выстрел» или «Выстрел в полёте».",
		false,
		false,
		false
	)

func _apply_current_step(extract_first: bool = false) -> void:
	var steps: Array = SCENARIOS[current_mode]
	var step: Dictionary = steps[current_step]
	_reset_flags()
	var step_flags: Dictionary = step["flags"]
	for k in step_flags.keys():
		if current_flags.has(k):
			current_flags[k] = step_flags[k]
	_highlight_nodes(step["highlight"])
	if extract_first:
		var pre1: Dictionary = _make_flags("aside", "front_pre")
		var pre2: Dictionary = _make_flags("aside", "beside_front")
		var stages: Array = [
			{"targets": _compute_targets_for(pre1, false), "dur": 0.55, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_IN_OUT},
			{"targets": _compute_targets_for(pre2, false), "dur": 0.30, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT},
			{"targets": _compute_targets_for(current_flags, false), "dur": anim_duration, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT},
		]
		_animate_sequence(stages)
	else:
		_animate_to_state()
	if step.has("cam"):
		var c: Array = step["cam"]
		camera_focus_requested.emit(c[0], c[1], c[2], c[3])
	scenario_updated.emit(current_mode, current_step, steps.size(), step["title"], step["desc"], false, false, false)

func _clear_highlight() -> void:
	for mi in highlighted_nodes:
		if is_instance_valid(mi):
			mi.material_overlay = null
	highlighted_nodes.clear()

func _highlight_nodes(names: Array) -> void:
	_clear_highlight()
	for n in names:
		if nodes_by_name.has(n):
			var mi: MeshInstance3D = nodes_by_name[n]
			mi.material_overlay = highlight_mat
			highlighted_nodes.append(mi)

func _offset_node(targets: Dictionary, n: String, delta: Vector3) -> void:
	if targets.has(n):
		var t: Transform3D = targets[n]
		t.origin += delta
		targets[n] = t

func _fold_front_sight(targets: Dictionary) -> void:
	if not targets.has("front_sight"):
		return
	var pivot: Vector3 = init_transforms["front_sight"].origin
	var rot_t := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-88.0)), Vector3.ZERO)
	var around_pivot := Transform3D(Basis.IDENTITY, pivot) * rot_t * Transform3D(Basis.IDENTITY, -pivot)
	targets["front_sight"] = around_pivot * init_transforms["front_sight"]
	if targets.has("front_sight_post"):
		targets["front_sight_post"] = around_pivot * init_transforms["front_sight_post"]

func _roll_rocket_around_bore(targets: Dictionary, roll_deg: float, z_offset: float) -> void:
	var axis_pt := Vector3(0.0, 0.1621, 0.0)
	var rot_t := Transform3D(Basis(Vector3.BACK, deg_to_rad(roll_deg)), Vector3.ZERO)
	var around_axis := Transform3D(Basis.IDENTITY, axis_pt) * rot_t * Transform3D(Basis.IDENTITY, -axis_pt)
	var shift := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, z_offset))
	for rn in ["rocket_warhead", "rocket_motor", "rocket_charge"]:
		if targets.has(rn):
			targets[rn] = shift * around_axis * init_transforms[rn]

func _compute_targets() -> Dictionary:
	return _compute_targets_for(current_flags, exploded_view)

func _compute_targets_for(flags: Dictionary, is_exploded: bool) -> Dictionary:
	var targets: Dictionary = {}
	for n in init_transforms.keys():
		targets[n] = init_transforms[n]

	if is_exploded:
		var offsets: Dictionary = {
			"cover_breech": Vector3(0.0, 0.0, -0.24),
			"cover_breech_strap": Vector3(0.0, 0.0, -0.24),
			"cover_muzzle": Vector3(0.0, 0.14, 0.18),
			"cover_muzzle_strap": Vector3(0.0, 0.14, 0.18),
			"rocket_warhead": Vector3(0.0, 0.0, 0.62),
			"rocket_motor": Vector3(0.0, 0.0, 0.44),
			"rocket_charge": Vector3(0.0, 0.0, 0.26),
			"barrel_clamp": Vector3(0.0, 0.13, 0.0),
			"clamp_bolt": Vector3(-0.04, 0.18, 0.0),
			"clamp_nut": Vector3(-0.08, 0.18, 0.0),
			"sight": Vector3(0.0, 0.15, 0.0),
			"sight_adjust": Vector3(0.0, 0.21, 0.0),
			"rear_sight_base": Vector3(0.0, 0.08, 0.0),
			"rpg7_part_06": Vector3(0.0, 0.04, 0.0),
			"front_sight": Vector3(0.0, 0.14, 0.04),
			"front_sight_post": Vector3(0.0, 0.18, 0.04),
			"front_sight_base": Vector3(0.0, 0.07, 0.02),
			"rpg7_part_05": Vector3(0.0, 0.03, 0.01),
			"rear_grip": Vector3(0.0, -0.11, 0.0),
			"usm_housing": Vector3(0.0, -0.13, 0.0),
			"usm_cover": Vector3(-0.095, -0.13, 0.0),
			"usm_screws": Vector3(-0.135, -0.13, 0.0),
			"usm_mainspring": Vector3(-0.048, -0.13, 0.0),
			"hammer": Vector3(0.0, -0.21, -0.05),
			"trigger": Vector3(0.0, -0.21, 0.05),
			"firing_pin": Vector3(0.0, -0.032, 0.0),
			"firing_pin_spring": Vector3(0.0, -0.056, 0.0),
			"firing_pin_plug": Vector3(0.0, -0.080, 0.0),
			"rpg7_part_03": Vector3(0.075, 0.0, 0.0),
			"rpg7_part_04": Vector3(-0.075, 0.0, 0.0),
		}
		for n in offsets.keys():
			_offset_node(targets, n, offsets[n])
		return targets

	var cstate: String = flags["covers_state"]
	if cstate == "on":
		_fold_front_sight(targets)
	elif cstate == "off":
		_offset_node(targets, "cover_breech", Vector3(0.0, 0.0, -0.22))
		_offset_node(targets, "cover_breech_strap", Vector3(0.0, 0.0, -0.22))
		_offset_node(targets, "cover_muzzle", Vector3(0.0, 0.0, 0.24))
		_offset_node(targets, "cover_muzzle_strap", Vector3(0.0, 0.0, 0.24))
	elif cstate == "aside":
		_offset_node(targets, "cover_breech", Vector3(-0.22, -0.095, 0.06))
		_offset_node(targets, "cover_breech_strap", Vector3(-0.22, -0.095, 0.06))
		_offset_node(targets, "cover_muzzle", Vector3(-0.22, -0.125, -0.22))
		_offset_node(targets, "cover_muzzle_strap", Vector3(-0.22, -0.125, -0.22))

	var rstate: String = flags["rocket_state"]
	if rstate == "beside":
		var base_side := Vector3(0.22, -0.115, -0.34)
		_offset_node(targets, "rocket_warhead", base_side)
		_offset_node(targets, "rocket_motor", base_side)
		_offset_node(targets, "rocket_charge", base_side)
	elif rstate == "beside_front":
		var bf := Vector3(0.22, 0.0, 0.62)
		_offset_node(targets, "rocket_warhead", bf)
		_offset_node(targets, "rocket_motor", bf)
		_offset_node(targets, "rocket_charge", bf)
	elif rstate == "beside_split":
		var base_split := Vector3(0.22, -0.115, -0.44)
		_offset_node(targets, "rocket_warhead", base_split + Vector3(0.0, 0.0, 0.24))
		_offset_node(targets, "rocket_motor", base_split + Vector3(0.0, 0.0, 0.12))
		_offset_node(targets, "rocket_charge", base_split)
	elif rstate == "front_pre":
		_roll_rocket_around_bore(targets, -18.0, 0.62)
	elif rstate == "front_seat":
		_roll_rocket_around_bore(targets, -18.0, 0.025)
	elif rstate == "flight_launch":
		_roll_rocket_around_bore(targets, 45.0, 1.08)
	elif rstate == "flight_end":
		_roll_rocket_around_bore(targets, 165.0, 2.62)

	if flags["usm_detached"]:
		var usm_drop := Vector3(0.0, -0.13, 0.0)
		_offset_node(targets, "usm_housing", usm_drop)
		_offset_node(targets, "rpg7_part_03", Vector3(0.075, 0.0, 0.0))
		_offset_node(targets, "rpg7_part_04", Vector3(-0.075, 0.0, 0.0))

		if flags["usm_cover_off"]:
			_offset_node(targets, "usm_cover", usm_drop + Vector3(-0.095, 0.0, 0.0))
			_offset_node(targets, "usm_screws", usm_drop + Vector3(-0.135, 0.0, 0.0))
		else:
			_offset_node(targets, "usm_cover", usm_drop)
			_offset_node(targets, "usm_screws", usm_drop)

		if flags["usm_parts_out"]:
			_offset_node(targets, "usm_mainspring", usm_drop + Vector3(-0.048, 0.0, 0.0))
			_offset_node(targets, "hammer", Vector3(0.0, -0.21, -0.055))
			_offset_node(targets, "trigger", Vector3(0.0, -0.21, 0.055))
		else:
			_offset_node(targets, "usm_mainspring", usm_drop)
			_offset_node(targets, "hammer", usm_drop)
			_offset_node(targets, "trigger", usm_drop)
	elif flags["hammer_cocked"] and targets.has("hammer"):
		var thc: Transform3D = targets["hammer"]
		thc.basis = Basis(Vector3.RIGHT, deg_to_rad(-52.0)) * thc.basis
		targets["hammer"] = thc

	if flags["firing_pin_out"]:
		_offset_node(targets, "firing_pin", Vector3(0.0, -0.032, 0.0))
		_offset_node(targets, "firing_pin_spring", Vector3(0.0, -0.056, 0.0))
		_offset_node(targets, "firing_pin_plug", Vector3(0.0, -0.080, 0.0))

	if flags["clamp_out"]:
		_offset_node(targets, "barrel_clamp", Vector3(0.0, 0.12, 0.0))
		_offset_node(targets, "clamp_bolt", Vector3(-0.04, 0.17, 0.0))
		_offset_node(targets, "clamp_nut", Vector3(-0.08, 0.17, 0.0))

	if flags["sights_out"]:
		_offset_node(targets, "sight", Vector3(0.0, 0.15, 0.0))
		_offset_node(targets, "sight_adjust", Vector3(0.0, 0.21, 0.0))
		_offset_node(targets, "rear_sight_base", Vector3(0.0, 0.08, 0.0))
		_offset_node(targets, "rpg7_part_06", Vector3(0.0, 0.04, 0.0))
		_offset_node(targets, "front_sight", Vector3(0.0, 0.14, 0.03))
		_offset_node(targets, "front_sight_post", Vector3(0.0, 0.18, 0.03))
		_offset_node(targets, "front_sight_base", Vector3(0.0, 0.07, 0.015))
		_offset_node(targets, "rpg7_part_05", Vector3(0.0, 0.03, 0.008))

	return targets

func _apply_instant_state() -> void:
	var targets: Dictionary = _compute_targets()
	for n in targets.keys():
		if nodes_by_name.has(n):
			nodes_by_name[n].transform = targets[n]

func _append_stage_to_tween(tw_root: Tween, stage: Dictionary) -> void:
	var targets: Dictionary = stage["targets"]
	var dur: float = stage["dur"]
	var tr: Tween.TransitionType = stage["trans"]
	var ea: Tween.EaseType = stage["ease"]
	var first_in_stage: bool = true
	for n in targets.keys():
		if nodes_by_name.has(n):
			var mi: MeshInstance3D = nodes_by_name[n]
			var tw: PropertyTweener
			if first_in_stage:
				tw = tw_root.tween_property(mi, "transform", targets[n], dur)
				first_in_stage = false
			else:
				tw = tw_root.parallel().tween_property(mi, "transform", targets[n], dur)
			tw.set_trans(tr).set_ease(ea)

func _animate_sequence(stages: Array) -> void:
	if active_tween and active_tween.is_valid():
		active_tween.kill()
	active_tween = create_tween()
	active_tween.set_parallel(false)
	for stage in stages:
		_append_stage_to_tween(active_tween, stage)

func _animate_to_state() -> void:
	var stages: Array = [
		{"targets": _compute_targets(), "dur": anim_duration, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT},
	]
	_animate_sequence(stages)
