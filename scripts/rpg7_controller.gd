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
var stabilizer_root: Node3D
var stabilizer_fins: Array[Node3D] = []
var fin_tween: Tween

var current_mode: String = ""
var current_step: int = 0
var exploded_view: bool = false
var rocket_loaded: bool = false
var firing_active: bool = false
var flight_spin_active: bool = false
var vfx_time: float = 0.0

var current_flags: Dictionary = {
	"covers_state": "on",
	"rocket_state": "in_bag",
	"bag_open": false,
	"usm_detached": false,
	"firing_pin_out": false,
	"usm_cover_off": false,
	"usm_parts_out": false,
	"hammer_cocked": false,
	"clamp_out": false,
	"sights_out": false,
}

const CAM_FULL: Array = [Vector3(0.11, 0.12, 0.06), 1.62, -30.0, -21.0]
const CAM_COVERS: Array = [Vector3(0.0, 0.15, 0.02), 1.56, -40.0, -15.0]
const CAM_BAG: Array = [Vector3(0.28, 0.09, 0.08), 1.05, -22.0, -32.0]
const CAM_ROCKET: Array = [Vector3(0.26, 0.11, 0.08), 1.15, -24.0, -26.0]
const CAM_LOADED: Array = [Vector3(0.04, 0.15, 0.36), 1.65, -42.0, -15.0]
const CAM_FIRE_START: Array = [Vector3(0.0, 0.16, 0.12), 1.68, -48.0, -14.0]
const CAM_FIRE_LAUNCH: Array = [Vector3(0.0, 0.16, 0.68), 2.05, -46.0, -14.0]
const CAM_FIRE_FLIGHT: Array = [Vector3(0.0, 0.16, 3.02), 1.12, -38.0, -14.0]
const CAM_USM: Array = [Vector3(-0.03, -0.02, 0.285), 0.46, -72.0, -8.0]
const CAM_FIRING_PIN: Array = [Vector3(0.0, 0.04, 0.25), 0.44, -48.0, -8.0]
const CAM_TOP: Array = [Vector3(0.0, 0.22, 0.22), 0.85, -52.0, -24.0]

const SHOT_FULL_DESC: String = "1. Взведение, спуск и накол капсюля:\nКурок взводится и срывается с боевого взвода, ударяя по бойку. Воспламеняется капсюль-воспламенитель и стартовый пороховой заряд выстрела ПГ-7В.\n\n2. Вылет из ствола (120 м/с) и сброс заряда:\nПороховой заряд полностью сгорает в стволе, разгоняя гранату до 120 м/с. Пороховые газы выходят назад через раструб (опасная зона позади стрелка — до 30 м). Пенал порохового заряда сбрасывается, освобождая 4 стальных пера стабилизатора.\n\n3. Полёт и маршевый двигатель (300 м/с):\nНа безопасном расстоянии 10–20 м от стрелка стабилизатор полностью раскрыт, запускается 6-сопловый реактивный (маршевый) двигатель (разгон со 120 до 300 м/с) и взводится взрыватель. Поверните камеру для осмотра гранаты в полёте."

const SCENARIOS: Dictionary = {
	"partial_disassembly": [
		{
			"title": "1. Снять чехлы (казённый и дульный)",
			"desc": "Снять брезентовые защитные чехлы сначала с казённой (раструба), а затем с дульной части гранатомёта. Выстрел ПГ-7В остаётся в штатной брезентовой сумке. У РПГ-7Д при необходимости разъединить ствол.",
			"flags": {"covers_state": "off", "rocket_state": "in_bag", "bag_open": false},
			"highlight": ["cover_breech", "cover_breech_strap", "cover_muzzle", "cover_muzzle_strap"],
			"cam": CAM_COVERS,
		},
		{
			"title": "2. Отделить ударно-спусковой механизм",
			"desc": "Положить гранатомёт планкой для кронштейна оптического прицела вниз. Ключом-отвёрткой утопить разрезную часть чеки, вытолкнуть её выколоткой и, взявшись за рукоятку, отделить УСМ от ствола.",
			"flags": {"covers_state": "aside", "rocket_state": "in_bag", "bag_open": false, "usm_detached": true},
			"highlight": ["usm_housing", "usm_cover", "usm_screws", "hammer", "trigger", "rpg7_part_03", "rpg7_part_04"],
			"cam": CAM_USM,
		},
		{
			"title": "3. Отделить бойковый механизм",
			"desc": "Повернуть гранатомёт бойковым механизмом вверх. Ключом-отвёрткой вывинтить ниппель и вынуть из основания боёк, пружину бойка и опорную втулку.",
			"flags": {"covers_state": "aside", "rocket_state": "in_bag", "bag_open": false, "usm_detached": true, "firing_pin_out": true},
			"highlight": ["firing_pin", "firing_pin_spring", "firing_pin_plug"],
			"cam": CAM_FIRING_PIN,
		},
		{
			"title": "4. Отделить крышку корпуса УСМ",
			"desc": "Ключом-отвёрткой вывинтить четыре винта и снять крышку корпуса УСМ — открывается доступ к курку, боевой пружине со стержнем и спусковому крючку для чистки и смазки.",
			"flags": {"covers_state": "aside", "rocket_state": "in_bag", "bag_open": false, "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true},
			"highlight": ["usm_cover", "usm_screws", "usm_mainspring"],
			"cam": CAM_USM,
		},
		{
			"title": "5. Неполная разборка завершена",
			"desc": "Основные узлы отделены для чистки, смазки и осмотра. Не применяйте излишних усилий и резких ударов. Для обратной сборки выберите режим «Сборка (после неполной)».",
			"flags": {"covers_state": "aside", "rocket_state": "in_bag", "bag_open": false, "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true},
			"highlight": [],
			"cam": CAM_FULL,
		},
	],
	"full_disassembly": [
		{
			"title": "1. Снять чехлы (казённый и дульный)",
			"desc": "Полная разборка проводится при сильном загрязнении, после дождя/снега, при смене смазки или ремонте. Снять брезентовые чехлы сначала с казённой, затем с дульной части гранатомёта.",
			"flags": {"covers_state": "off", "rocket_state": "in_bag", "bag_open": false},
			"highlight": ["cover_breech", "cover_breech_strap", "cover_muzzle", "cover_muzzle_strap"],
			"cam": CAM_COVERS,
		},
		{
			"title": "2. Извлечь и осмотреть части выстрела ПГ-7В",
			"desc": "Раскрыть клапаны брезентовой сумки, извлечь гранату и отдельно пороховой заряд из бокового кармана, осмотреть боевую часть, реактивный двигатель и пороховой заряд.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true},
			"highlight": ["rocket_warhead", "rocket_motor", "rocket_charge"],
			"cam": CAM_ROCKET,
		},
		{
			"title": "3. Отделить ударно-спусковой механизм",
			"desc": "Утопить ключом-отвёрткой разрезную часть чеки, вытолкнуть её выколоткой и отделить ударно-спусковой механизм с рукояткой от ствола.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true, "usm_detached": true},
			"highlight": ["usm_housing", "usm_cover", "usm_screws", "hammer", "trigger", "rpg7_part_03", "rpg7_part_04"],
			"cam": CAM_USM,
		},
		{
			"title": "4. Разобрать бойковый механизм",
			"desc": "Вывинтить ниппель ключом-отвёрткой, извлечь пружину и боёк из основания.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true, "usm_detached": true, "firing_pin_out": true},
			"highlight": ["firing_pin", "firing_pin_spring", "firing_pin_plug"],
			"cam": CAM_FIRING_PIN,
		},
		{
			"title": "5. Разобрать УСМ",
			"desc": "Вывинтить 4 винта и снять крышку корпуса УСМ; извлечь стержень с боевой пружиной, курок и спусковой крючок. Важно по НСД: отделять шептало при войсковой разборке запрещается!",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true, "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true},
			"highlight": ["usm_cover", "usm_screws", "usm_mainspring", "hammer", "trigger"],
			"cam": CAM_USM,
		},
		{
			"title": "6. Ослабить хомуты и осмотреть накладки",
			"desc": "Вывинтить винты стяжных хомутов, сдвинуть хомуты и отделить деревянные теплозащитные накладки от трубы ствола.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true, "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true, "clamp_out": true},
			"highlight": ["barrel_clamp", "clamp_bolt", "clamp_nut"],
			"cam": CAM_TOP,
		},
		{
			"title": "7. Демонтировать прицельные приспособления",
			"desc": "При ремонте или глубокой чистке демонтируются узлы механического прицела: прицельная планка с хомутиком, мушка и основания прицела.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true, "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true, "clamp_out": true, "sights_out": true},
			"highlight": ["sight", "sight_adjust", "rear_sight_base", "front_sight", "front_sight_base", "front_sight_post"],
			"cam": CAM_TOP,
		},
		{
			"title": "8. Полная разборка завершена",
			"desc": "Все узлы гранатомёта и выстрела разобраны для глубокой чистки, смены смазки или ремонта. Для обратной сборки выберите режим «Сборка (после полной)».",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true, "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true, "clamp_out": true, "sights_out": true},
			"highlight": [],
			"cam": CAM_FULL,
		},
	],
	"partial_assembly": [
		{
			"title": "1. Присоединить крышку корпуса УСМ",
			"desc": "Поставить на место крышку корпуса УСМ и ввинтить четыре винта (у гранатомёта с ночным прицелом сначала ввинтить два нижних винта, затем верхними закрепить основание светоблокировки).",
			"flags": {"covers_state": "aside", "rocket_state": "in_bag", "bag_open": false, "usm_detached": true, "firing_pin_out": true},
			"highlight": ["usm_cover", "usm_screws", "usm_housing"],
			"cam": CAM_USM,
		},
		{
			"title": "2. Присоединить бойковый механизм",
			"desc": "Надеть на боёк пружину, вставить боёк с пружиной в основание бойкового механизма, ввинтить ниппель ключом-отвёрткой до упора.",
			"flags": {"covers_state": "aside", "rocket_state": "in_bag", "bag_open": false, "usm_detached": true},
			"highlight": ["firing_pin", "firing_pin_spring", "firing_pin_plug"],
			"cam": CAM_FIRING_PIN,
		},
		{
			"title": "3. Присоединить УСМ к стволу",
			"desc": "Ввести выступ основания бойкового механизма в вырез на корпусе УСМ, прижать УСМ к стволу и вставить чеку в отверстие.",
			"flags": {"covers_state": "aside", "rocket_state": "in_bag", "bag_open": false},
			"highlight": ["usm_housing", "rpg7_part_03", "rpg7_part_04"],
			"cam": CAM_USM,
		},
		{
			"title": "4. Проверить правильность сборки",
			"desc": "Поставить курок на боевой взвод и нажать на спусковой крючок — убедиться в чёткой работе УСМ и энергичном ударе курка по бойку.",
			"flags": {"covers_state": "aside", "rocket_state": "in_bag", "bag_open": false, "hammer_cocked": true},
			"highlight": ["hammer", "trigger"],
			"cam": CAM_USM,
		},
		{
			"title": "5. Спуск курка и надевание чехлов",
			"desc": "Спустить курок, сложить мушку и надеть защитные брезентовые чехлы сначала на дульную, а затем на казённую часть гранатомёта.",
			"flags": {"covers_state": "on", "rocket_state": "in_bag", "bag_open": false},
			"highlight": ["cover_breech", "cover_breech_strap", "cover_muzzle", "cover_muzzle_strap"],
			"cam": CAM_COVERS,
		},
		{
			"title": "6. Сборка после неполной разборки завершена",
			"desc": "Гранатомёт полностью собран, проверен и зачехлён после неполной разборки. Выстрел ПГ-7В уложен в штатную сумку.",
			"flags": {"covers_state": "on", "rocket_state": "in_bag", "bag_open": false},
			"highlight": [],
			"cam": CAM_FULL,
		},
	],
	"full_assembly": [
		{
			"title": "1. Установить прицельные приспособления",
			"desc": "Установить на ствол основания и узлы механического прицела: прицельную планку с хомутиком и мушку.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true, "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true, "clamp_out": true},
			"highlight": ["sight", "sight_adjust", "rear_sight_base", "front_sight", "front_sight_base", "front_sight_post"],
			"cam": CAM_TOP,
		},
		{
			"title": "2. Установить накладки и затянуть хомут",
			"desc": "Надеть деревянные теплозащитные накладки на ствол, надвинуть стяжные хомуты и надёжно затянуть их винты с гайками.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true, "usm_detached": true, "firing_pin_out": true, "usm_cover_off": true, "usm_parts_out": true},
			"highlight": ["barrel_clamp", "clamp_bolt", "clamp_nut"],
			"cam": CAM_TOP,
		},
		{
			"title": "3. Собрать УСМ и крышку корпуса",
			"desc": "Установить в корпус УСМ курок, боевую пружину со стержнем и спусковой крючок, затем закрыть крышку и ввинтить четыре винта.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true, "usm_detached": true, "firing_pin_out": true},
			"highlight": ["usm_housing", "usm_cover", "usm_screws", "usm_mainspring", "hammer", "trigger"],
			"cam": CAM_USM,
		},
		{
			"title": "4. Присоединить бойковый механизм",
			"desc": "Собрать боёк с пружиной, вставить в основание и закрутить ниппель ключом-отвёрткой до упора.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true, "usm_detached": true},
			"highlight": ["firing_pin", "firing_pin_spring", "firing_pin_plug"],
			"cam": CAM_FIRING_PIN,
		},
		{
			"title": "5. Присоединить УСМ и вставить чеку",
			"desc": "Совместить выступ основания бойкового механизма с вырезом на корпусе УСМ, прижать УСМ к стволу и зафиксировать чекой.",
			"flags": {"covers_state": "aside", "rocket_state": "beside_split", "bag_open": true},
			"highlight": ["usm_housing", "rpg7_part_03", "rpg7_part_04"],
			"cam": CAM_USM,
		},
		{
			"title": "6. Проверить УСМ и уложить выстрел в сумку",
			"desc": "Поставить курок на боевой взвод и проверить спуск; уложить боевую часть с двигателем в основное отделение сумки, а пороховой заряд — в боковой карман.",
			"flags": {"covers_state": "aside", "rocket_state": "in_bag", "bag_open": true, "hammer_cocked": true},
			"highlight": ["hammer", "rocket_warhead", "rocket_motor", "rocket_charge"],
			"cam": CAM_BAG,
		},
		{
			"title": "7. Закрыть сумку и надеть чехлы",
			"desc": "Спустить курок, сложить мушку, закрыть клапаны брезентовой сумки и надеть защитные чехлы сначала на дульную, затем на казённую часть гранатомёта.",
			"flags": {"covers_state": "on", "rocket_state": "in_bag", "bag_open": false},
			"highlight": ["cover_breech", "cover_breech_strap", "cover_muzzle", "cover_muzzle_strap", "bag_flap_left", "bag_flap_right", "bag_flap_top"],
			"cam": CAM_FULL,
		},
		{
			"title": "8. Полная сборка завершена",
			"desc": "Гранатомёт полностью собран после полной разборки, работа механизмов проверена, выстрел уложен в сумку, защитные чехлы надеты.",
			"flags": {"covers_state": "on", "rocket_state": "in_bag", "bag_open": false},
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
	if nodes_by_name.has("rocket_motor"):
		var dz: float = nodes_by_name["rocket_motor"].transform.origin.z - init_transforms["rocket_motor"].origin.z
		if motor_vfx_root and motor_vfx_root.visible:
			motor_vfx_root.position = Vector3(0.0, 0.1621, 0.455 + dz)
			if motor_jets_holder:
				var pulse: float = 0.94 + 0.10 * sin(vfx_time * 48.0) + 0.04 * cos(vfx_time * 83.0)
				motor_jets_holder.scale = Vector3(1.0, 1.0, pulse)
			if motor_light:
				motor_light.light_energy = 2.6 + 0.65 * sin(vfx_time * 44.0)
		if stabilizer_root and stabilizer_root.visible:
			stabilizer_root.position = Vector3(0.0, 0.1621, 0.250 + dz)
			if flight_spin_active:
				stabilizer_root.rotation.z += deg_to_rad(210.0 * delta)
	if flight_spin_active:
		var axis_pt := Vector3(0.0, 0.1621, 0.0)
		var step_rot := Transform3D(Basis(Vector3.BACK, deg_to_rad(210.0 * delta)), Vector3.ZERO)
		var around_axis := Transform3D(Basis.IDENTITY, axis_pt) * step_rot * Transform3D(Basis.IDENTITY, -axis_pt)
		for rn in ["rocket_warhead", "rocket_motor"]:
			if nodes_by_name.has(rn):
				var mi: MeshInstance3D = nodes_by_name[rn]
				mi.transform = around_axis * mi.transform

func _make_jet_flame_mat(intensity: float, speed: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float intensity = 1.3;
uniform float speed = 34.0;
void vertex() {
	float t = UV.y;
	float pinch = 1.0 + 0.22 * sin(t * 20.0 - TIME * speed) * (1.0 - t) * smoothstep(0.0, 0.12, t);
	VERTEX.xz *= pinch;
}
void fragment() {
	float t = UV.y;
	float turb = 0.78 + 0.22 * sin(UV.x * 25.13 + TIME * 19.0) * sin(t * 28.0 - TIME * speed);
	float diamond = 0.85 + 0.30 * pow(max(0.0, sin(t * 22.0)), 2.0) * (1.0 - t);
	float fres = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 0.65);
	float fade_head = smoothstep(0.0, 0.06, t);
	float fade_tail = pow(clamp(1.0 - t, 0.0, 1.0), 1.45);
	vec3 c_core = vec3(1.0, 0.97, 0.86);
	vec3 c_mid = vec3(1.0, 0.56, 0.10);
	vec3 c_tip = vec3(0.92, 0.18, 0.02);
	vec3 col = mix(c_core, c_mid, smoothstep(0.06, 0.38, t));
	col = mix(col, c_tip, smoothstep(0.38, 0.88, t));
	ALBEDO = col * intensity * diamond * turb;
	ALPHA = clamp(fade_head * fade_tail * fres * turb * 0.95, 0.0, 1.0);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("intensity", intensity)
	sm.set_shader_parameter("speed", speed)
	return sm

func _make_smoke_cone_mat(opacity: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float opacity = 0.26;
void fragment() {
	float t = UV.y;
	float wisp = 0.72 + 0.28 * sin(UV.x * 18.85 + t * 14.0 - TIME * 12.0);
	float fres = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 0.85);
	float fade = smoothstep(0.0, 0.16, t) * pow(clamp(1.0 - t, 0.0, 1.0), 1.6);
	ALBEDO = vec3(0.76, 0.77, 0.74);
	ALPHA = clamp(opacity * fade * fres * wisp, 0.0, 1.0);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("opacity", opacity)
	return sm

func _make_sharp_cone(top_r: float, bot_r: float, h: float, mat: Material, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 12
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	mi.material_override = mat
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	mi.position = Vector3(0.0, 0.0, -h * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _build_fire_vfx() -> void:
	var jet_outer_mat := _make_jet_flame_mat(1.35, 38.0)
	var jet_core_mat := _make_jet_flame_mat(2.1, 46.0)
	var smoke_jet_mat := _make_smoke_cone_mat(0.24)
	var smoke_bb_mat := _make_smoke_cone_mat(0.32)

	backblast_root = Node3D.new()
	backblast_root.position = Vector3(0.0, 0.1621, -0.49)
	backblast_root.visible = false
	add_child(backblast_root)

	backblast_root.add_child(_make_sharp_cone(0.052, 0.002, 0.88, jet_outer_mat, 22))
	backblast_root.add_child(_make_sharp_cone(0.028, 0.001, 0.48, jet_core_mat, 18))
	backblast_root.add_child(_make_sharp_cone(0.056, 0.16, 1.18, smoke_bb_mat, 22))

	for bi in range(4):
		var bp := Node3D.new()
		bp.rotation = Vector3(0.0, 0.0, bi * PI * 0.5 + 0.35)
		backblast_root.add_child(bp)
		var barm := Node3D.new()
		barm.position = Vector3(0.036, 0.0, 0.0)
		barm.rotation_degrees = Vector3(0.0, 14.0, 0.0)
		bp.add_child(barm)
		barm.add_child(_make_sharp_cone(0.014, 0.001, 0.52, jet_outer_mat, 12))

	backblast_light = OmniLight3D.new()
	backblast_light.light_color = Color(1.0, 0.62, 0.22)
	backblast_light.light_energy = 4.5
	backblast_light.omni_range = 2.6
	backblast_light.position = Vector3(0.0, 0.0, -0.22)
	backblast_root.add_child(backblast_light)

	muzzle_flash_root = Node3D.new()
	muzzle_flash_root.position = Vector3(0.0, 0.1621, 0.485)
	muzzle_flash_root.visible = false
	add_child(muzzle_flash_root)

	var mf_fwd := _make_sharp_cone(0.032, 0.001, 0.36, jet_core_mat, 16)
	mf_fwd.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mf_fwd.position = Vector3(0.0, 0.0, 0.18)
	muzzle_flash_root.add_child(mf_fwd)

	for mi_idx in range(4):
		var mp := Node3D.new()
		mp.rotation = Vector3(0.0, 0.0, mi_idx * PI * 0.5 + 0.4)
		muzzle_flash_root.add_child(mp)
		var marm := Node3D.new()
		marm.position = Vector3(0.022, 0.0, 0.02)
		marm.rotation_degrees = Vector3(0.0, -40.0, 0.0)
		mp.add_child(marm)
		var spk := _make_sharp_cone(0.014, 0.001, 0.22, jet_outer_mat, 12)
		spk.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		spk.position = Vector3(0.0, 0.0, 0.11)
		marm.add_child(spk)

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
		arm.position = Vector3(0.021, 0.0, 0.0)
		arm.rotation_degrees = Vector3(0.0, 21.0, 0.0)
		pivot.add_child(arm)

		arm.add_child(_make_sharp_cone(0.0085, 0.0004, 0.46, jet_outer_mat, 14))
		arm.add_child(_make_sharp_cone(0.0048, 0.0002, 0.26, jet_core_mat, 12))

	var trail := _make_sharp_cone(0.016, 0.085, 1.05, smoke_jet_mat, 18)
	trail.position = Vector3(0.0, 0.0, -0.62)
	motor_jets_holder.add_child(trail)

	motor_light = OmniLight3D.new()
	motor_light.light_color = Color(1.0, 0.68, 0.28)
	motor_light.light_energy = 2.8
	motor_light.omni_range = 2.2
	motor_light.position = Vector3(0.0, 0.0, -0.18)
	motor_vfx_root.add_child(motor_light)

	stabilizer_root = Node3D.new()
	stabilizer_root.position = Vector3(0.0, 0.1621, 0.250)
	stabilizer_root.visible = false
	add_child(stabilizer_root)

	var tail_tube := MeshInstance3D.new()
	var tt_mesh := CylinderMesh.new()
	tt_mesh.top_radius = 0.0085
	tt_mesh.bottom_radius = 0.0075
	tt_mesh.height = 0.22
	tt_mesh.radial_segments = 20
	tail_tube.mesh = tt_mesh
	tail_tube.material_override = mat_rpg7
	tail_tube.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	tail_tube.position = Vector3(0.0, 0.0, -0.11)
	tail_tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stabilizer_root.add_child(tail_tube)

	var tail_ring := MeshInstance3D.new()
	var tr_ring := CylinderMesh.new()
	tr_ring.top_radius = 0.0135
	tr_ring.bottom_radius = 0.0135
	tr_ring.height = 0.018
	tr_ring.radial_segments = 20
	tail_ring.mesh = tr_ring
	tail_ring.material_override = mat_rpg7_rocket
	tail_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	tail_ring.position = Vector3(0.0, 0.0, -0.21)
	tail_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stabilizer_root.add_child(tail_ring)

	stabilizer_fins.clear()
	for fi in range(4):
		var f_radial := Node3D.new()
		f_radial.rotation = Vector3(0.0, 0.0, fi * PI * 0.5 + PI * 0.25)
		f_radial.position = Vector3(0.0, 0.0, -0.195)
		stabilizer_root.add_child(f_radial)

		var f_hinge := Node3D.new()
		f_hinge.position = Vector3(0.009, 0.0, 0.0)
		f_radial.add_child(f_hinge)

		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.0022, 0.026, 0.132)
		blade.mesh = bm
		blade.material_override = mat_rpg7
		blade.position = Vector3(0.0, 0.0, 0.066)
		blade.rotation_degrees = Vector3(0.0, 0.0, 8.0)
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f_hinge.add_child(blade)
		stabilizer_fins.append(f_hinge)

func _stop_fire_vfx() -> void:
	firing_active = false
	flight_spin_active = false
	if vfx_tween and vfx_tween.is_valid():
		vfx_tween.kill()
	if muzzle_tween and muzzle_tween.is_valid():
		muzzle_tween.kill()
	if motor_tween and motor_tween.is_valid():
		motor_tween.kill()
	if fin_tween and fin_tween.is_valid():
		fin_tween.kill()
	if backblast_root:
		backblast_root.visible = false
	if muzzle_flash_root:
		muzzle_flash_root.visible = false
	if motor_vfx_root:
		motor_vfx_root.visible = false
	if stabilizer_root:
		stabilizer_root.visible = false
		stabilizer_root.rotation = Vector3.ZERO
	for fh in stabilizer_fins:
		fh.rotation_degrees = Vector3.ZERO
	if nodes_by_name.has("rocket_charge"):
		nodes_by_name["rocket_charge"].visible = true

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
		elif mi.name == "cover_breech" or mi.name == "cover_muzzle" or mi.name == "bag_body" or mi.name.begins_with("bag_flap_"):
			mat = mat_canvas
		elif mi.name == "cover_breech_strap" or mi.name == "cover_muzzle_strap" or mi.name == "bag_straps" or mi.name.begins_with("bag_clasp_"):
			mat = mat_leather
		elif mi.name.begins_with("rocket_") or mi.name.begins_with("bag_spare_"):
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
		current_flags["bag_open"] = true
		_highlight_nodes(["rocket_warhead", "rocket_motor", "rocket_charge"])
		if active_tween and active_tween.is_valid():
			active_tween.kill()
		active_tween = create_tween()
		active_tween.set_parallel(false)
		if not was_firing:
			camera_focus_requested.emit(CAM_BAG[0], CAM_BAG[1], CAM_BAG[2], CAM_BAG[3])
			var c_step1: String = "off" if was_covers_on else "aside"
			var f_top: Dictionary = _make_flags(c_step1, "in_bag", false)
			f_top["bag_top_only"] = true
			_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(f_top, false), "dur": 0.34, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
			_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags(c_step1, "in_bag", true), false), "dur": 0.34, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
			_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "bag_extract", true), false), "dur": 0.48, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
			_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "bag_align", true), false), "dur": 0.38, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
			_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "bag_assembled", true), false), "dur": 0.50, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_IN_OUT})
			active_tween.tween_callback(func() -> void:
				camera_focus_requested.emit(CAM_LOADED[0], CAM_LOADED[1], CAM_LOADED[2], CAM_LOADED[3])
			)
			_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "beside_front", true), false), "dur": 0.40, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		else:
			camera_focus_requested.emit(CAM_LOADED[0], CAM_LOADED[1], CAM_LOADED[2], CAM_LOADED[3])
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "front_pre", true), false), "dur": 0.34, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "front_seat", true), false), "dur": 0.68, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_IN_OUT})
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "loaded", true), false), "dur": 0.24, "trans": Tween.TRANS_BACK, "ease": Tween.EASE_OUT})
		scenario_updated.emit(
			"",
			0,
			0,
			"Боевое положение (заряжен)",
			"Верхний и боковые клапаны 2-местной сумки раскрыты, граната и пороховой заряд из переднего кармана извлечены и свинчены вместе; чехлы сняты, выстрел ПГ-7В дослан в ствол.",
			false,
			true,
			false
		)
	else:
		_clear_highlight()
		if active_tween and active_tween.is_valid():
			active_tween.kill()
		active_tween = create_tween()
		active_tween.set_parallel(false)
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "front_seat", true), false), "dur": 0.22, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_OUT})
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "front_pre", true), false), "dur": 0.68, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_IN_OUT})
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "beside_front", true), false), "dur": 0.32, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		active_tween.tween_callback(func() -> void:
			camera_focus_requested.emit(CAM_FULL[0], CAM_FULL[1], CAM_FULL[2], CAM_FULL[3])
		)
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "bag_assembled", true), false), "dur": 0.38, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "bag_align", true), false), "dur": 0.42, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_IN_OUT})
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("aside", "bag_extract", true), false), "dur": 0.34, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("off", "in_bag", true), false), "dur": 0.44, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		var u_close_sides: Dictionary = _make_flags("off", "in_bag", false)
		u_close_sides["bag_top_only"] = true
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(u_close_sides, false), "dur": 0.30, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(_make_flags("on", "in_bag", false), false), "dur": 0.36, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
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
		_animate_sequence([
			{"targets": _compute_targets_for(_make_flags("aside", "bag_extract", true), false), "dur": 0.42, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT},
			{"targets": _compute_targets_for(_make_flags("off", "in_bag", true), false), "dur": 0.42, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT},
			{"targets": _compute_targets_for(_make_flags("on", "in_bag", false), false), "dur": 0.42, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT},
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
	current_flags["bag_open"] = true

	if active_tween and active_tween.is_valid():
		active_tween.kill()
	active_tween = create_tween()
	active_tween.set_parallel(false)

	var pre_stages: Array = []
	if not already_loaded:
		var c1: String = "off" if was_covers_on else "aside"
		pre_stages.append({"targets": _compute_targets_for(_make_flags(c1, "in_bag", true), false), "dur": 0.30, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		pre_stages.append({"targets": _compute_targets_for(_make_flags("aside", "bag_extract", true), false), "dur": 0.32, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		pre_stages.append({"targets": _compute_targets_for(_make_flags("aside", "bag_align", true), false), "dur": 0.26, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		pre_stages.append({"targets": _compute_targets_for(_make_flags("aside", "bag_assembled", true), false), "dur": 0.34, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_IN_OUT})
		pre_stages.append({"targets": _compute_targets_for(_make_flags("aside", "beside_front", true), false), "dur": 0.30, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		pre_stages.append({"targets": _compute_targets_for(_make_flags("aside", "front_pre", true), false), "dur": 0.26, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
		pre_stages.append({"targets": _compute_targets_for(_make_flags("aside", "loaded", true), false), "dur": 0.52, "trans": Tween.TRANS_SINE, "ease": Tween.EASE_IN_OUT})
	for st in pre_stages:
		_append_stage_to_tween(active_tween, st)

	var f_cock: Dictionary = _make_flags("aside", "loaded", true)
	f_cock["hammer_cocked"] = true
	var f_strike: Dictionary = _make_flags("aside", "loaded", true)
	var f_launch: Dictionary = _make_flags("aside", "flight_launch", true)
	var f_end: Dictionary = _make_flags("aside", "flight_end", true)

	active_tween.tween_callback(func() -> void:
		camera_focus_requested.emit(CAM_FIRE_START[0], CAM_FIRE_START[1], CAM_FIRE_START[2], CAM_FIRE_START[3])
		scenario_updated.emit(
			"",
			0,
			3,
			"Выстрел и полёт гранаты ПГ-7В",
			SHOT_FULL_DESC,
			false,
			false,
			true
		)
	)
	_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(f_cock, false), "dur": 0.28, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_OUT})
	_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(f_strike, false), "dur": 0.12, "trans": Tween.TRANS_EXPO, "ease": Tween.EASE_IN})

	active_tween.tween_callback(func() -> void:
		_trigger_launch_vfx()
		_trigger_stabilizer_unfold()
		camera_focus_requested.emit(CAM_FIRE_LAUNCH[0], CAM_FIRE_LAUNCH[1], CAM_FIRE_LAUNCH[2], CAM_FIRE_LAUNCH[3])
		scenario_updated.emit(
			"",
			1,
			3,
			"Выстрел и полёт гранаты ПГ-7В",
			SHOT_FULL_DESC,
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
			"Выстрел и полёт гранаты ПГ-7В",
			SHOT_FULL_DESC,
			false,
			false,
			true
		)
	)
	_append_stage_to_tween(active_tween, {"targets": _compute_targets_for(f_end, false), "dur": 1.35, "trans": Tween.TRANS_CUBIC, "ease": Tween.EASE_IN_OUT})
	active_tween.tween_callback(func() -> void:
		flight_spin_active = true
	)

func _trigger_stabilizer_unfold() -> void:
	if stabilizer_root:
		stabilizer_root.visible = true
		stabilizer_root.rotation = Vector3.ZERO
	for fh in stabilizer_fins:
		fh.rotation_degrees = Vector3.ZERO
	if fin_tween and fin_tween.is_valid():
		fin_tween.kill()
	fin_tween = create_tween()
	fin_tween.tween_interval(0.20)
	var first_f: bool = true
	for fh in stabilizer_fins:
		if first_f:
			fin_tween.tween_property(fh, "rotation_degrees:y", 104.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			first_f = false
		else:
			fin_tween.parallel().tween_property(fh, "rotation_degrees:y", 104.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fin_tween.tween_interval(0.10)
	fin_tween.tween_callback(func() -> void:
		if nodes_by_name.has("rocket_charge"):
			nodes_by_name["rocket_charge"].visible = false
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

func _make_flags(cstate: String, rstate: String, bag_is_open: bool = false) -> Dictionary:
	return {
		"covers_state": cstate,
		"rocket_state": rstate,
		"bag_open": bag_is_open,
		"usm_detached": false,
		"firing_pin_out": false,
		"usm_cover_off": false,
		"usm_parts_out": false,
		"hammer_cocked": false,
		"clamp_out": false,
		"sights_out": false,
	}

func _reset_flags() -> void:
	current_flags = _make_flags("on", "in_bag", false)

func _emit_idle() -> void:
	scenario_updated.emit(
		"",
		0,
		0,
		"Походное положение",
		"Гранатомёт зачехлён, а выстрел ПГ-7В в разобранном виде находится в штатной брезентовой сумке (граната в основном отсеке, пороховой заряд — в боковом кармане). Выберите режим разборки/сборки, «Зарядить выстрел» или «Выстрел в полёте».",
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
		var pre1: Dictionary = _make_flags("aside", "front_pre", true)
		var pre2: Dictionary = _make_flags("aside", "beside_front", true)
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

func _rotate_around_origin(targets: Dictionary, n: String, axis: Vector3, deg: float) -> void:
	if not targets.has(n):
		return
	var orig: Transform3D = init_transforms[n]
	var t := Transform3D(Basis(axis, deg_to_rad(deg)) * orig.basis, orig.origin)
	targets[n] = t

func _open_bag_top_only(targets: Dictionary) -> void:
	_rotate_around_origin(targets, "bag_flap_top", Vector3.RIGHT, 124.0)
	_rotate_around_origin(targets, "bag_clasp_top", Vector3.RIGHT, 124.0)

func _open_bag_flaps(targets: Dictionary) -> void:
	_open_bag_top_only(targets)
	_rotate_around_origin(targets, "bag_flap_left", Vector3.BACK, 136.0)
	_rotate_around_origin(targets, "bag_clasp_left", Vector3.BACK, 136.0)
	_rotate_around_origin(targets, "bag_flap_right", Vector3.BACK, -136.0)
	_rotate_around_origin(targets, "bag_clasp_right", Vector3.BACK, -136.0)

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
		_open_bag_flaps(targets)
		return targets

	if flags.get("bag_open", false):
		_open_bag_flaps(targets)
	elif flags.get("bag_top_only", false):
		_open_bag_top_only(targets)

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
	if rstate == "in_bag":
		var g_bag := Vector3(0.237, -0.115, -0.44)
		_offset_node(targets, "rocket_warhead", g_bag)
		_offset_node(targets, "rocket_motor", g_bag)
		_offset_node(targets, "rocket_charge", Vector3(0.263, -0.060, -0.145))
	elif rstate == "bag_extract":
		var g_ext := Vector3(0.237, 0.03, 0.16)
		_offset_node(targets, "rocket_warhead", g_ext)
		_offset_node(targets, "rocket_motor", g_ext)
		_offset_node(targets, "rocket_charge", Vector3(0.263, 0.03, 0.12))
	elif rstate == "bag_align":
		var g_aln := Vector3(0.237, 0.03, 0.16)
		_offset_node(targets, "rocket_warhead", g_aln)
		_offset_node(targets, "rocket_motor", g_aln)
		if targets.has("rocket_charge"):
			var axis_pt := Vector3(0.0, 0.1621, 0.0)
			var rot_c := Transform3D(Basis(Vector3.BACK, deg_to_rad(-180.0)), Vector3.ZERO)
			var around_c := Transform3D(Basis.IDENTITY, axis_pt) * rot_c * Transform3D(Basis.IDENTITY, -axis_pt)
			targets["rocket_charge"] = Transform3D(Basis.IDENTITY, Vector3(0.237, 0.03, 0.0)) * around_c * init_transforms["rocket_charge"]
	elif rstate == "bag_assembled":
		var g_asm := Vector3(0.237, 0.03, 0.16)
		_offset_node(targets, "rocket_warhead", g_asm)
		_offset_node(targets, "rocket_motor", g_asm)
		_offset_node(targets, "rocket_charge", g_asm)
	elif rstate == "beside_front":
		var bf := Vector3(0.237, 0.0, 0.62)
		_offset_node(targets, "rocket_warhead", bf)
		_offset_node(targets, "rocket_motor", bf)
		_offset_node(targets, "rocket_charge", bf)
	elif rstate == "beside_split":
		_offset_node(targets, "rocket_warhead", Vector3(0.237, 0.06, -0.20))
		_offset_node(targets, "rocket_motor", Vector3(0.237, 0.06, -0.32))
		_offset_node(targets, "rocket_charge", Vector3(0.237, 0.06, -0.44))
	elif rstate == "front_pre":
		_roll_rocket_around_bore(targets, -18.0, 0.62)
	elif rstate == "front_seat":
		_roll_rocket_around_bore(targets, -18.0, 0.025)
	elif rstate == "flight_launch":
		_roll_rocket_around_bore(targets, 45.0, 1.08)
		if targets.has("rocket_charge"):
			var rc_shed: Transform3D = init_transforms["rocket_charge"]
			rc_shed.origin += Vector3(0.03, -0.14, 0.36)
			rc_shed.basis = Basis(Vector3.RIGHT, deg_to_rad(28.0)) * rc_shed.basis
			targets["rocket_charge"] = rc_shed
	elif rstate == "flight_end":
		_roll_rocket_around_bore(targets, 165.0, 2.62)
		if targets.has("rocket_charge"):
			var rc_gone: Transform3D = init_transforms["rocket_charge"]
			rc_gone.origin += Vector3(0.06, -0.35, 0.32)
			targets["rocket_charge"] = rc_gone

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
