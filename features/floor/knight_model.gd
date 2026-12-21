class_name KnightModel
extends Node3D
## Corpo do Cavaleiro renegado (boss_2): a armadura de art/bosses/forsworn_knight.glb sobre o
## esqueleto do herói, com a espada de duas mãos dele na mão e a capa rasgada em ossos soltos
## (ApparelSway). Os golpes têm o nome do BossCatalog e são clipes só dele (tools_src/
## boss_knight_moves.py); guarda, passo e corrida são os da arma pesada do herói, no mesmo
## esqueleto. Olhos, veios das placas e fios da lâmina brilham azul (o aço azul-escuro com
## frestas de luz); na segunda fase (kindle) brilham mais forte e a lâmina solta faíscas.

const MELEE: AnimationLibrary = preload("res://art/animations/melee.glb")
const MOVES: AnimationLibrary = preload("res://art/animations/boss_knight.glb")
## Clipe que o CreatureBody pede -> clipe da arma pesada do herói.
const GAIT_SOURCES: Dictionary[StringName, StringName] = {
	&"Idle": &"Guard_Heavy_2H",
	&"Walk": &"Walk_Heavy_2H",
	&"Run": &"Run_Heavy_2H",
}
const SWORD: PackedScene = preload("res://art/weapons/espada_renegada.glb")
const SPIN_CLIP: StringName = &"wide_spin"
## O corpo dá a volta inteira entre estes segundos do clipe do giro; o acerto cai no meio.
const SPIN_SECONDS: Vector2 = Vector2(0.6, 1.0)
const EYES_MATERIAL: String = "M_KnightEyes"
const VEINS_MATERIAL: String = "M_KnightVeins"
const PANELS_MATERIAL: String = "M_KnightPanels"
const RUNES_MATERIAL: String = "M_KnightRunes"
const GLOW_COLOR: Color = Color(0.3, 0.65, 1.0)
const CALM_GLOW: float = 2.0
const KINDLED_GLOW: float = 7.0
## As placas inteiras acesas brilham menos que os fios, para não virarem branco.
const PANELS_SHARE: float = 0.55
const KINDLE_SECONDS: float = 0.6
const LIGHT_ENERGY: float = 1.6
const SPARKS: int = 28

var _eyes: StandardMaterial3D
var _veins: StandardMaterial3D
var _panels: StandardMaterial3D
var _runes: StandardMaterial3D
var _light: OmniLight3D = OmniLight3D.new()
var _sparks: CPUParticles3D = CPUParticles3D.new()
var _trail: BladeTrail = BladeTrail.new()

@onready var _body: Node3D = $Body
@onready var _animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	var skeleton: Skeleton3D = _body.get_node(CharacterModel.SKELETON_PATH)
	var sword: Node3D = SWORD.instantiate()

	_add_clips()
	_hold(sword, skeleton)
	ApparelSway.attach(skeleton, skeleton, ApparelSway.KNIGHT_PADDING)
	ApparelSway.attach(skeleton, skeleton, 0.0, ApparelSway.PLUME_PREFIX)
	_eyes = _own_material(_body, EYES_MATERIAL)
	_veins = _own_material(_body, VEINS_MATERIAL)
	_panels = _own_material(_body, PANELS_MATERIAL)
	_runes = _own_material(sword, RUNES_MATERIAL)

	for material in [_eyes, _veins, _runes]:
		_glow(material, CALM_GLOW)

	_glow(_panels, CALM_GLOW * PANELS_SHARE)

	_add_sparks(sword)
	add_child(_trail)
	_trail.follow(
		sword.find_child(WeaponHands.BLADE_BASE_MARKER, true, false),
		sword.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)
	)
	_animation_player.play(&"Idle")


## O giro: o clipe guarda a pose com a espada esticada e o corpo todo roda por cima dela.
func _process(_delta: float) -> void:
	var is_spinning: bool = _animation_player.current_animation == SPIN_CLIP
	var seconds: float = _animation_player.current_animation_position if is_spinning else 0.0

	_body.rotation.y = TAU * smoothstep(SPIN_SECONDS.x, SPIN_SECONDS.y, seconds)


## A lâmina risca o ar.
func cut(is_cutting: bool) -> void:
	if is_cutting:
		_trail.start_cut()
	else:
		_trail.stop_cut()


func kindle() -> void:
	var tween: Tween = create_tween()

	_sparks.emitting = true
	tween.tween_property(_light, "light_energy", LIGHT_ENERGY, KINDLE_SECONDS)

	for material in [_eyes, _veins, _runes]:
		_glow(material, KINDLED_GLOW)

	_glow(_panels, KINDLED_GLOW * PANELS_SHARE)


func is_kindled() -> bool:
	return _sparks.emitting


func _add_clips() -> void:
	var library: AnimationLibrary = AnimationLibrary.new()

	for clip in GAIT_SOURCES:
		library.add_animation(clip, MELEE.get_animation(GAIT_SOURCES[clip]))

	for clip in MOVES.get_animation_list():
		library.add_animation(clip, MOVES.get_animation(clip))

	_animation_player.add_animation_library(&"", library)


## Prende a espada na mão pela pegada, como WeaponHands faz com a do herói.
func _hold(sword: Node3D, skeleton: Skeleton3D) -> void:
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	var grip: Node3D = sword.find_child(WeaponHands.GRIP_MARKER, true, false)

	attachment.bone_name = WeaponHands.MAIN_BONE
	skeleton.add_child(attachment)
	sword.basis = WeaponHands.MAIN_GRIP_BASIS
	sword.position = WeaponHands.MAIN_GRIP_OFFSET - sword.basis * grip.position
	attachment.add_child(sword)


## Uma cópia só deste cavaleiro do material de nome material_name, já posta na malha.
func _own_material(root: Node3D, material_name: String) -> StandardMaterial3D:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var surface: int = _surface_of(mesh, material_name)

		if surface >= 0:
			var material: StandardMaterial3D = mesh.get_active_material(surface).duplicate()

			mesh.set_surface_override_material(surface, material)

			return material

	return StandardMaterial3D.new()


func _surface_of(mesh: MeshInstance3D, material_name: String) -> int:
	for surface in mesh.mesh.get_surface_count():
		if mesh.get_active_material(surface).resource_name == material_name:
			return surface

	return -1


func _glow(material: StandardMaterial3D, energy: float) -> void:
	material.emission_enabled = true
	material.emission = GLOW_COLOR
	material.emission_energy_multiplier = energy


## Faíscas azuis que sobem da lâmina acesa e a luz dela no corpo e no chão.
func _add_sparks(sword: Node3D) -> void:
	var spark: QuadMesh = QuadMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	var tip: Node3D = sword.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_color = GLOW_COLOR
	material.emission_enabled = true
	material.emission = GLOW_COLOR
	material.emission_energy_multiplier = 3.0
	spark.size = Vector2(0.022, 0.022)
	spark.material = material
	_sparks.mesh = spark
	_sparks.amount = SPARKS
	_sparks.lifetime = 0.9
	_sparks.emitting = false
	_sparks.local_coords = false
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(0.04, tip.position.y * 0.4, 0.02)
	_sparks.position.y = tip.position.y * 0.55
	_sparks.direction = Vector3.UP
	_sparks.spread = 40.0
	_sparks.gravity = Vector3(0.0, 1.2, 0.0)
	_sparks.initial_velocity_min = 0.1
	_sparks.initial_velocity_max = 0.5
	_sparks.scale_amount_min = 0.4
	sword.add_child(_sparks)
	_light.position.y = tip.position.y * 0.6
	_light.light_color = GLOW_COLOR
	_light.light_energy = 0.0
	_light.omni_range = 4.0
	_light.shadow_enabled = false
	sword.add_child(_light)
