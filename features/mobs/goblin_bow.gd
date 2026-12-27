class_name GoblinBow
extends Node3D
## O arco do goblin arqueiro (Creature.is_archer), no lugar da cimitarra e do escudo que vêm na
## malha dele. Fica na mão esquerda; quando um tiro do repertório dele (GoblinArts.ARCHER) começa,
## a mão direita pega a corda, ela vem atrás da mão com a flecha encaixada, e no acerto volta. Na
## estocada, a flecha fica na mão. A aljava vai nas costas.

## Onde ficam as peças com o corpo em repouso, no espaço do modelo.
const GRIP: Vector3 = Vector3(0.19, 0.62, 0.42)
const FIST: Vector3 = PoseClips.GOBLIN["grip"]
const QUIVER: Transform3D = Transform3D(
	Basis(Vector3(0.866, -0.5, 0.0), Vector3(0.47, 0.814, -0.342), Vector3(0.171, 0.296, 0.94)),
	Vector3(-0.08, 0.86, -0.13)
)
## Segundos do golpe entre pegar a corda e soltar.
const DRAW_SECONDS: float = 0.3
## Segundos que o arco leva para se alinhar com a flecha, e para voltar.
const AIM_SECONDS: float = 0.12
const STAB: StringName = &"arrow_stab"

## O goblin sem cimitarra nem escudo: uma malha para todos os arqueiros.
static var _bare: Mesh

var _creature: Creature
var _fist: Node3D
var _arrow: MeshInstance3D
## As outras duas do leque.
var _spares: Array[MeshInstance3D] = []
var _strings: Array[MeshInstance3D] = []
var _aim: float = 0.0


## Troca as armas do corpo de creature, já montado.
static func give(creature: Creature) -> void:
	var body: CreatureBody = creature._body
	var skeleton: Skeleton3D
	var skin: MeshInstance3D
	var bow: GoblinBow = GoblinBow.new()
	var quiver: MeshInstance3D = _piece(ArcheryKit.quiver())

	if not body.has_model():
		bow.free()
		quiver.free()

		return

	skeleton = body._model.find_children("*", "Skeleton3D", true, false)[0]
	skin = body._model.find_children("*", "MeshInstance3D", true, false)[0]

	if _bare == null:
		BossTrappings.disarm(body._model, true)
		_bare = skin.mesh

	skin.mesh = _bare
	bow._creature = creature
	bow._fist = Node3D.new()
	_hang(skeleton, "forearm.L", bow, Transform3D(Basis(), GRIP))
	_hang(skeleton, "hand.R", bow._fist, Transform3D(Basis(), FIST))
	_hang(skeleton, "chest", quiver, QUIVER)
	body._meshes.append_array([quiver] + bow.find_children("*", "MeshInstance3D", true, false))


func _init() -> void:
	add_child(_piece(ArcheryKit.bow()))
	_arrow = _piece(ArcheryKit.arrow())
	_arrow.visible = false
	add_child(_arrow)

	for side in 2:
		_spares.append(_piece(ArcheryKit.arrow()))
		_spares[side].visible = false
		add_child(_spares[side])
		_strings.append(_piece(ArcheryKit.string()))
		add_child(_strings[side])

	_string_at(_resting())


func _process(delta: float) -> void:
	var artist: CreatureArtist = _creature._artist
	var is_drawn: bool = is_drawn()
	var is_stabbing: bool = artist.current() == STAB and artist.is_striking()
	var hang: Quaternion = Quaternion.IDENTITY

	_aim = move_toward(_aim, 1.0 if is_drawn else 0.0, delta / AIM_SECONDS)
	quaternion = hang

	if _aim > 0.0:
		_line_up()

	_string_at(to_local(_fist.global_position) if is_drawn else _resting())
	_arrow.visible = is_drawn or is_stabbing

	for spare in _spares:
		spare.visible = is_drawn and artist._move["shoots"] > 1

	if is_drawn:
		_nock()
	elif is_stabbing:
		_arrow.global_transform = Transform3D(
			_creature.global_basis.orthonormalized(),
			_fist.global_position + _creature.global_basis.z.normalized() * 0.12
		)


## A ponta da flecha na corda, de onde o tiro sai (ShotCharge).
func tip() -> Vector3:
	return _arrow.to_global(Vector3.BACK * ArcheryKit.ARROW_LENGTH * 0.5)


## A corda está na mão: do instante em que ela a pega até o tiro sair.
func is_drawn() -> bool:
	var artist: CreatureArtist = _creature._artist

	return (
		artist.is_striking()
		and artist._move.has("shoots")
		and artist._clock >= artist._move["strikes"][0].x - artist._move.get("draws", DRAW_SECONDS)
	)


## A flecha e o arco na mesma linha: a frente do arco aponta da mão da corda para a do arco.
func _line_up() -> void:
	var ahead: Vector3 = global_position - _fist.global_position
	var from: Quaternion = global_basis.get_rotation_quaternion()
	var size: Vector3 = global_basis.get_scale()
	var up: Vector3 = Vector3.UP

	if ahead.length() < 0.05 or absf(ahead.normalized().y) > 0.95:
		return

	up = up.rotated(ahead.normalized(), _creature._artist._move.get("cant", 0.0))
	global_basis = (
		Basis(from.slerp(Basis.looking_at(ahead, up, true).get_rotation_quaternion(), _aim))
		. scaled_local(size)
	)


func _nock() -> void:
	var hand: Vector3 = to_local(_fist.global_position)

	_arrow.basis = Basis.looking_at(-hand, Vector3.UP, true)
	_arrow.position = hand + _arrow.basis.z * ArcheryKit.ARROW_LENGTH * 0.5

	for side in 2:
		var spare: MeshInstance3D = _spares[side]

		spare.basis = _arrow.basis.rotated(Vector3.RIGHT, (side * 2.0 - 1.0) * ArtStrike.FAN)
		spare.position = hand + spare.basis.z * ArcheryKit.ARROW_LENGTH * 0.5


## A corda solta, no meio das duas pontas.
func _resting() -> Vector3:
	return (ArcheryKit.tip(1.0) + ArcheryKit.tip(-1.0)) * 0.5


func _string_at(nock: Vector3) -> void:
	for side in 2:
		var tip: Vector3 = ArcheryKit.tip(1.0 - 2.0 * side)
		var way: Vector3 = nock - tip

		_strings[side].transform = Transform3D(
			Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(
				Vector3(1.0, way.length(), 1.0)
			),
			tip
		)


static func _piece(mesh: Mesh) -> MeshInstance3D:
	var piece: MeshInstance3D = MeshInstance3D.new()

	piece.mesh = mesh

	return piece


## Prende piece ao osso, no lugar place do modelo em repouso.
static func _hang(skeleton: Skeleton3D, bone: String, piece: Node3D, place: Transform3D) -> void:
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	var at: Node3D = Node3D.new()

	holder.bone_name = bone
	skeleton.add_child(holder)
	holder.add_child(at)
	at.transform = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse() * place
	at.add_child(piece)
