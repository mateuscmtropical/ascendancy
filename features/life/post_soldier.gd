class_name PostSoldier
extends WalkingNpc
## Soldado da guarnição de um posto (PostGarrison): um morador de armadura de ferro, capa na cor da
## bandeira do posto e arma, parado no lugar dele ou de ronda. Longe da vila não há navmesh: a ronda
## anda em linha reta de ponto em ponto, por um caminho que o posto deixa livre, com a altura do
## chão do mundo.

enum Arm { SPEAR, SWORD_AND_SHIELD, SHEATHED_SWORD }

const BODIES: Dictionary[String, PackedScene] = {
	"male": preload("res://art/characters/adventurer_male.gltf"),
	"female": preload("res://art/characters/adventurer_female.gltf"),
}
const ARMOR: Array[StringName] = [
	&"peitoral_ferro", &"manoplas_ferro", &"grevas_ferro", &"botas_couro", &"capa_viagem"
]
const HELMET: StringName = &"elmo_ferro"
const CAPE: StringName = &"capa_viagem"
## O vermelho da bandeira do posto (WildsPlaceParts.Part.BANNER_RED). Número do Claude.
const CAPE_DYE: Color = Color(0.62, 0.12, 0.1)
const SPEAR: String = "lanca"
const SWORD: String = "espada_longa"
const SHIELD: String = "broquel"
## Com a lança em pé ao lado do corpo, o pé dela fica a esta altura do chão.
const SPEAR_FOOT: float = 0.02
const ARRIVED: float = 0.3
## Os trejeitos de quem segura a lança no chão: os de ombro e de braço levavam a lança junto.
const SPEAR_GESTURES: Array[IdleGestures.Gesture] = [
	IdleGestures.Gesture.LOOK_AROUND,
	IdleGestures.Gesture.SHIFT_WEIGHT,
]
const WALKER_SCENE: String = "res://features/hub/walking_npc.tscn"

var sex: String = "male"
var arm: Arm = Arm.SHEATHED_SWORD
var has_helmet: bool = true
## Os cantos da ronda, em laço (vazio = de sentinela).
var beat: PackedVector2Array = PackedVector2Array()
## Altura do chão em (x, z).
var ground: Callable = Callable()

var _corner: int = 0
var _rest_left: float = 0.0
var _arming: Dictionary[Arm, Callable] = {
	Arm.SPEAR: _stand_spear,
	Arm.SWORD_AND_SHIELD: _draw_sword_and_shield,
	Arm.SHEATHED_SWORD: _sheathe_sword,
}


## Tudo que um soldado veste e segura. Quem cria os soldados guarda: sem dono, o Godot solta a cena
## e cada soldado lia os arquivos de novo (guarnição de 220 a 310 ms; guardando, uns 60).
static func kit() -> Array[Resource]:
	var scenes: Array[Resource] = [load(WALKER_SCENE)]

	for piece in ARMOR + ([HELMET] as Array[StringName]):
		scenes.append(load(PlayerOutfit.WORN_PATH % [piece, "male"]))
		scenes.append(load(PlayerOutfit.WORN_PATH % [piece, "female"]))

	for weapon: String in [SPEAR, SWORD, SHIELD]:
		scenes.append(load(WeaponHands.WEAPON_PATH % weapon))

	return scenes


static func new_soldier() -> PostSoldier:
	var soldier: Node = load(WALKER_SCENE).instantiate()

	soldier.set_script(PostSoldier)

	return soldier as PostSoldier


func _ready() -> void:
	activity = Activity.STAND
	body_scene = BODIES[sex]
	super()
	_put_armor_on()
	_arming[arm].call()

	if arm == Arm.SPEAR:
		_model.fidget_choices = SPEAR_GESTURES

	set_physics_process(not beat.is_empty())

	if not beat.is_empty():
		_set_off()


func _physics_process(delta: float) -> void:
	var to_corner: Vector2

	if _rest_left > 0.0:
		_rest(delta)

		return

	to_corner = beat[_corner] - Vector2(global_position.x, global_position.z)

	if to_corner.length() < ARRIVED:
		_arrive()

		return

	velocity = Vector3(to_corner.x, 0.0, to_corner.y).normalized() * walk_speed
	rotation.y = lerp_angle(rotation.y, atan2(velocity.x, velocity.z), TURN_SPEED * delta)
	_step_to(global_position + velocity * delta)


func model() -> CharacterModel:
	return _model


## O pano da capa só balança onde o corpo aparece: o simulador refaz o esqueleto todo quadro.
func let_cape_swing(is_swinging: bool) -> void:
	for sway: ApparelSway in _model.skeleton().find_children("*", "ApparelSway", true, false):
		sway.active = is_swinging


func _step_to(spot: Vector3) -> void:
	var height: float = ground.call(spot.x, spot.z)

	# O pedaço de chão debaixo dele ainda não carregou: segue na altura em que vinha.
	spot.y = spot.y if is_nan(height) else height
	global_position = spot


func _set_off() -> void:
	_model.play_animation(walk_animation)
	_pace_walk()


func _arrive() -> void:
	_corner = next_route_index(_corner, beat.size())
	_rest_left = pause_seconds * _rng.randf_range(1.0 - PAUSE_SPREAD, 1.0 + PAUSE_SPREAD)
	velocity = Vector3.ZERO
	_model.play_animation(idle_animation)


func _rest(delta: float) -> void:
	_rest_left -= delta

	if _rest_left <= 0.0:
		_set_off()


func _put_armor_on() -> void:
	var skeleton: Skeleton3D = _model.skeleton()

	for piece in ARMOR + ([HELMET] if has_helmet else []) as Array[StringName]:
		_put_on(piece, skeleton)

	for strand: Node3D in skeleton.get_children().filter(PlayerOutfit.is_hair):
		strand.visible = not has_helmet


func _put_on(piece: StringName, skeleton: Skeleton3D) -> void:
	var mesh: MeshInstance3D = PlayerOutfit.put_on(piece, skeleton, sex)

	CharacterModel.hide_from_afar(mesh)

	if piece == CAPE:
		_dye(mesh)


func _dye(mesh: MeshInstance3D) -> void:
	for surface in mesh.mesh.get_surface_count():
		var cloth: StandardMaterial3D = mesh.get_active_material(surface).duplicate()

		cloth.albedo_color = CAPE_DYE
		mesh.set_surface_override_material(surface, cloth)


## A lança de pé, encostada no chão, na mão direita caída ao lado do corpo.
func _stand_spear() -> void:
	var holder: BoneAttachment3D = WeaponMounts.hold(
		_model, SPEAR, WeaponHands.MAIN_BONE, Basis.IDENTITY, Vector3.ZERO
	)
	var spear: Node3D = WeaponMounts.weapon_of(holder)
	var palm: Vector3 = holder.global_transform * WeaponHands.MAIN_GRIP_OFFSET
	var foot: float = _lowest_of(spear)

	spear.global_transform = Transform3D(
		global_basis.orthonormalized(),
		Vector3(palm.x, global_position.y + SPEAR_FOOT - foot, palm.z)
	)
	_hide_arms(holder)


func _draw_sword_and_shield() -> void:
	for held: BoneAttachment3D in [
		WeaponMounts.hold(
			_model,
			SWORD,
			WeaponHands.MAIN_BONE,
			WeaponHands.MAIN_GRIP_BASIS,
			WeaponHands.MAIN_GRIP_OFFSET
		),
		WeaponMounts.hold(
			_model,
			SHIELD,
			WeaponHands.OFF_BONE,
			WeaponHands.OFF_GRIP_BASIS,
			WeaponHands.OFF_GRIP_OFFSET
		),
	]:
		_hide_arms(held)


func _sheathe_sword() -> void:
	_hide_arms(WeaponMounts.sheathe(_model, SWORD))
	_hide_arms(WeaponMounts.scabbard(_model, SWORD))


## O ponto mais baixo da arma, no espaço dela.
func _lowest_of(weapon: Node3D) -> float:
	var lowest: float = 0.0

	for mesh: MeshInstance3D in weapon.find_children("*", "MeshInstance3D", true, false):
		lowest = minf(lowest, (mesh.transform * mesh.get_aabb()).position.y)

	return lowest


func _hide_arms(holder: Node) -> void:
	for mesh: GeometryInstance3D in holder.find_children("*", "GeometryInstance3D", true, false):
		CharacterModel.hide_from_afar(mesh)
