class_name KeepYard
extends Node3D
## O que se encontra diante do portão do castelo das armaduras vivas (SealedKeep), no espaço dele (a
## frente é +z): as que caíram guardando a porta (ArmorKeepPlan.FALLEN), com armas, flechas e
## barricada pelo chão, e entre elas as quatro mais fracas da masmorra, enferrujadas
## (ArmorRank.RUSTED): quem chega não sabe qual vai se levantar. Pedido do dono (01/01). Lá dentro
## elas ficam mais fortes a cada salão (HallGuards). Números e lugares do Claude.

const STATUE_SCENE: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const WEAPON: String = "res://art/weapons/%s.glb"
const BAND: String = "Gate of swords"
const KNEELING: String = "kneel"
## Os guerreiros que ainda se levantam: [pose, lugar, giro]. De frente para quem chega do campo; de
## onde a demo começa (KeepVisit.ARRIVAL) eles ainda não o veem, e do degrau por onde se sai
## (SealedKeep.DOORSTEP) não o sentem (ArmorTactics.PRESENCE).
const GUARDS: Array[Array] = [
	["kneel", Vector2(-1.7, 22.6), 5.0],
	["laid", Vector2(3.4, 20.2), -16.0],
	["slump", Vector2(-5.0, 19.2), 24.0],
	["kneel", Vector2(1.2, 18.7), -4.0],
]
## Até onde eles andam, e de quão longe veem.
const GROUND: Rect2 = Rect2(-7.0, 7.4, 14.0, 24.0)
const SIGHT: float = 10.5
## Do portão ao chão do mundo: o piso do castelo fica um dedo acima dele (Dungeon.LIFT).
const DROP: float = -0.05
## De mais longe que isto não se desenham as caídas nem as coisas pequenas.
const SEEN_FROM: float = 75.0
const LITTER_FROM: float = 55.0
const FADE: float = 8.0
## Pedaços do castelo e da barricada, com o sólido deles: [peça, lugar, giro, tamanho].
const RUINS: Array[Array] = [
	["stakes", Vector3(-10.2, 0.0, 20.6), 62.0, 1.0],
	["stakes", Vector3(9.6, 0.0, 20.8), -48.0, 0.92],
	["rubble_s", Vector3(-10.4, 0.0, 12.6), 70.0, 0.8],
	["rubble_s", Vector3(10.6, 0.0, 9.2), 200.0, 0.95],
	["rubble_m", Vector3(14.6, 0.0, 10.4), 130.0, 0.75],
	["tuft_c", Vector3(-11.3, 0.0, 18.2), 20.0, 1.0],
	["tuft_c", Vector3(9.0, 0.0, 23.6), 140.0, 0.9],
	["tuft_b", Vector3(-5.9, 0.0, 14.2), 60.0, 1.1],
	["tuft_b", Vector3(6.6, 0.0, 12.4), 240.0, 1.2],
]
## Armas soltas: [arma, lugar, graus em torno de x, y e z]. A lâmina é o +y delas: a 90 graus em x a
## arma está deitada, e perto de 180, fincada de ponta.
const WEAPONS: Array[Array] = [
	["espada_longa", Vector3(-3.5, 0.84, 13.3), Vector3(172.0, 30.0, 6.0)],
	["espada_longa", Vector3(2.3, 0.8, 25.8), Vector3(166.0, 110.0, -10.0)],
	["espada_longa", Vector3(-8.3, 0.82, 22.9), Vector3(176.0, 65.0, 12.0)],
	["espada_longa", Vector3(0.9, 0.025, 28.2), Vector3(90.0, 62.0, 0.0)],
	["espada_longa", Vector3(7.1, 0.025, 13.5), Vector3(90.0, 205.0, 0.0)],
	["escudo_do_juramento", Vector3(-2.4, 0.03, 27.0), Vector3(-86.0, 40.0, 0.0)],
	["escudo_do_juramento", Vector3(5.9, 0.03, 20.2), Vector3(-83.0, 160.0, 4.0)],
	["escudo_do_juramento", Vector3(-8.7, 0.03, 15.0), Vector3(-88.0, 128.0, 3.0)],
	["lanca", Vector3(-6.8, 0.03, 21.2), Vector3(90.0, 118.0, 0.0)],
	["lanca", Vector3(8.6, 0.86, 16.2), Vector3(158.0, 20.0, 14.0)],
	["machado", Vector3(1.5, 0.03, 15.6), Vector3(90.0, -35.0, 0.0)],
]
## Flechas que erraram, fincadas: [lugar, para onde tombam, quanto].
const ARROWS: Array[Array] = [
	[Vector2(-3.4, 23.4), 20.0, 28.0],
	[Vector2(-2.6, 23.0), 35.0, 22.0],
	[Vector2(0.4, 25.3), 10.0, 34.0],
	[Vector2(1.2, 20.9), -25.0, 26.0],
	[Vector2(5.1, 22.2), -10.0, 18.0],
	[Vector2(-3.6, 19.9), 50.0, 30.0],
	[Vector2(-1.1, 17.7), 5.0, 24.0],
	[Vector2(0.9, 13.9), -18.0, 32.0],
	[Vector2(-2.3, 15.3), 28.0, 20.0],
	[Vector2(6.3, 16.0), -40.0, 27.0],
	[Vector2(0.2, 30.4), 14.0, 36.0],
	[Vector2(-7.6, 17.6), 44.0, 25.0],
]
const ARROW_SIZE: float = 1.15
## A que morreu de joelhos para o passo de quem esbarra nela.
const KNEELING_BODY: Vector3 = Vector3(0.7, 1.2, 0.7)
## A terra com palha e pedrinhas que se vê de perto: x, z e raio. Rasa, para pintar o chão e não as
## costas de quem está de joelhos nele.
const EARTH_DEPTH: float = 0.5
const EARTH: Array[Vector3] = [
	Vector3(0.3, 5.6, 5.6),
	Vector3(-0.6, 12.2, 4.9),
	Vector3(0.9, 17.8, 3.7),
	Vector3(-0.9, 23.6, 3.1),
	Vector3(-0.7, 29.2, 2.5),
	Vector3(-1.1, 35.4, 2.1),
]

var pen: CreaturePen

var _kit: DungeonKit
var _body: StaticBody3D = StaticBody3D.new()


## front: o portão no espaço do castelo; castle: o castelo no mundo.
static func make(kit: DungeonKit, front: Transform3D, castle: Transform3D) -> KeepYard:
	var yard: KeepYard = KeepYard.new()

	yard.name = "Yard"
	yard.transform = front.translated_local(Vector3.UP * DROP)
	yard._kit = kit
	yard._body.name = "Solid"
	yard.add_child(yard._body)
	ArmorKeepPlan.FALLEN.map(yard._lay_down)
	RUINS.map(yard._place_ruin)
	WEAPONS.map(yard._drop_weapon)
	yard.add_child(yard._loose_arrows())
	EARTH.map(yard._tread)
	yard.pen = yard._pen_in(castle * yard.transform)
	yard.add_child(yard.pen)

	return yard


## Os que se levantam, num cercado do mundo (CreatureRings): somem de longe e voltam depois de
## mortos, como os bichos do campo.
func _pen_in(world: Transform3D) -> CreaturePen:
	var guards: CreaturePen = CreaturePen.new()
	var corner: Vector3 = world * _spot(GROUND.position)
	var across: Vector3 = world * _spot(GROUND.end) - corner

	guards.name = "Guards"
	guards.species = Creature.Species.LIVING_ARMOR
	guards.rank = ArmorRank.of(ArmorRank.Grade.RUSTED)
	guards.band = BAND
	guards.sight = SIGHT
	guards.floor_height = world.origin.y
	guards.area = Rect2(corner.x, corner.z, across.x, across.z).abs()

	for listed: Array in GUARDS:
		var spot: Vector3 = world * _spot(listed[1])
		var ahead: Vector3 = world.basis * (Basis(Vector3.UP, deg_to_rad(listed[2])).z)

		guards.spots.append(Vector2(spot.x, spot.z))
		guards.facings.append(rad_to_deg(atan2(ahead.x, ahead.z)))
		guards.roles.append(ArmorTactics.WARRIOR)
		guards.poses.append(listed[0])

	return guards


## Uma das que caíram: a mesma armadura das que se levantam, do mesmo aço enferrujado.
func _lay_down(listed: Array) -> void:
	var fallen: LivingArmorModel = STATUE_SCENE.instantiate()
	var meshes: Array[GeometryInstance3D] = []

	meshes.assign(fallen.find_children("*", "GeometryInstance3D", true, false))
	CreatureBodyTables.prepare_model(fallen, meshes, Creature.Species.LIVING_ARMOR)
	fallen.name = "Fallen"
	fallen.is_statue = true
	fallen.role = listed[0]
	fallen.rest_pose = listed[1]
	fallen.rank = ArmorRank.of(ArmorRank.Grade.RUSTED)
	fallen.position = _spot(listed[2])
	fallen.rotation_degrees.y = listed[3]
	# As armas dela só nascem no _ready.
	fallen.ready.connect(_keep_off_the_earth.bind(fallen, SEEN_FROM))
	add_child(fallen, true)

	if listed[1] == KNEELING:
		var block: BoxShape3D = BoxShape3D.new()

		block.size = KNEELING_BODY
		DungeonGate.add_solids(
			_body,
			[[block, Transform3D(Basis(), fallen.position + Vector3.UP * block.size.y * 0.5)]]
		)


func _place_ruin(listed: Array) -> void:
	var shown: MeshInstance3D = MeshInstance3D.new()

	shown.name = "Ruin"
	shown.mesh = _kit.mesh_of(listed[0])
	shown.transform = HallsPlan.placed(listed[1], listed[2], Vector3.ONE * float(listed[3]))
	_see_from(shown, SEEN_FROM)
	add_child(shown, true)
	DungeonGate.add_solids(
		_body,
		_kit.shapes_of(listed[0]).map(
			func(solid: Array) -> Array: return [solid[0], shown.transform * solid[1]]
		)
	)


func _drop_weapon(listed: Array) -> void:
	var weapon: Node3D = BanditModel.keep_scene(WEAPON % listed[0]).instantiate()

	weapon.name = "Weapon"
	weapon.position = listed[1]
	weapon.rotation_degrees = listed[2]
	_keep_off_the_earth(weapon, LITTER_FROM)
	add_child(weapon, true)


func _loose_arrows() -> MultiMeshInstance3D:
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var arrows: MultiMesh = MultiMesh.new()

	arrows.transform_format = MultiMesh.TRANSFORM_3D
	arrows.mesh = ArcheryKit.arrow()
	arrows.instance_count = ARROWS.size()

	for index in ARROWS.size():
		arrows.set_instance_transform(index, _stuck(ARROWS[index]))

	shown.name = "Arrows"
	shown.multimesh = arrows
	shown.layers = CharacterModel.BODY_LAYER
	_see_from(shown, LITTER_FROM)

	return shown


## A flecha voa para +z: cai de ponta, tombada para de onde veio.
static func _stuck(listed: Array) -> Transform3D:
	var turn: Basis = (
		Basis(Vector3.UP, deg_to_rad(listed[1]))
		* Basis(Vector3.RIGHT, deg_to_rad(90.0 + listed[2]))
	)
	var half: float = ArcheryKit.ARROW_LENGTH * ARROW_SIZE * 0.5

	return Transform3D(
		turn.scaled(Vector3.ONE * ARROW_SIZE), _spot(listed[0]) - turn.z * half * 0.72
	)


func _tread(patch: Vector3) -> void:
	var earth: TroddenGround = TroddenGround.new(Vector3(patch.x, 0.0, patch.y), patch.z)

	earth.spares_grass = true
	earth.size.y = EARTH_DEPTH
	add_child(earth, true)


## A terra do pátio é um decalque, que pinta tudo o que encosta nela: não o que está caído por cima.
static func _keep_off_the_earth(thing: Node3D, metres: float) -> void:
	for part: GeometryInstance3D in thing.find_children("*", "GeometryInstance3D", true, false):
		part.layers = CharacterModel.BODY_LAYER
		_see_from(part, metres)


static func _see_from(shown: GeometryInstance3D, metres: float) -> void:
	shown.visibility_range_end = metres
	shown.visibility_range_end_margin = FADE


static func _spot(at: Vector2) -> Vector3:
	return Vector3(at.x, 0.0, at.y)
