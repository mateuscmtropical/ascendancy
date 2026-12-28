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

@export_range(0.2, 0.8, 0.01) var full_draw_metres: float = 0.55
@export_range(0.04, 0.2, 0.01) var settle_seconds: float = 0.12

var _fingers: MeshInstance3D
var _wood: MeshInstance3D
var _bend: float = 0.0
var _rebound: float = 0.0
var _released: float = INF
var _draw_move: StringName = &""
var _creature: Creature
var _fist: MeshInstance3D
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
		_bare = _free_string_hand(skin.mesh)

	skin.mesh = _bare
	bow._creature = creature
	bow._fist = _piece(ArcheryKit.palm())
	bow._fingers = _piece(ArcheryKit.fingers())
	bow._fist.add_child(bow._fingers)
	body._meshes.append(bow._fist)
	body._meshes.append(bow._fingers)
	_hang(skeleton, "forearm.L", bow, Transform3D(Basis(), GRIP))
	_hang(skeleton, "hand.R", bow._fist, Transform3D(Basis(), FIST))
	_hang(skeleton, "chest", quiver, QUIVER)
	body._meshes.append_array([quiver] + bow.find_children("*", "MeshInstance3D", true, false))


## Removing the scimitar leaves two disconnected islands on the hand bone
## (the closed fist and the guard). The fingers now open with the string.
## Prepare this skin once for the archers alone.
static func _free_string_hand(skin: Mesh) -> ArrayMesh:
	var arrays: Array = skin.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept: PackedInt32Array = []
	var wrist: ArrayMesh = ArrayMesh.new()
	var fist: AABB = AABB(Vector3(-0.54, 0.46, 0.03), Vector3(0.094, 0.1, 0.09))
	var guard: AABB = AABB(Vector3(-0.46, 0.45, 0.27), Vector3(0.05, 0.06, 0.04))

	for corner in range(0, indices.size(), 3):
		var point: Vector3 = vertices[indices[corner]]
		if not fist.has_point(point) and not guard.has_point(point):
			kept.append_array(indices.slice(corner, corner + 3))
	arrays[Mesh.ARRAY_INDEX] = kept
	wrist.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	wrist.surface_set_material(0, skin.surface_get_material(0))
	return wrist


func _init() -> void:
	_wood = _piece(ArcheryKit.bow())
	add_child(_wood)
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

	_flex(artist, is_drawn, delta)
	var opens: float = 0.0 if is_drawn else 1.0 - smoothstep(0.02, 0.36, _released)
	_fingers.rotation.x = opens * 0.84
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


## Store the draw in the limbs. On release they pass the resting position
## once before settling. Only the visual string moves during this follow-through.
func _flex(artist: CreatureArtist, drawing: bool, delta: float) -> void:
	if drawing:
		var hand: Vector3 = to_local(_fist.global_position)
		_bend = smoothstep(0.0, full_draw_metres, hand.distance_to(_resting()))
		_rebound = _bend
		_draw_move = artist.current()
		_released = 0.0
		_wood.set_blend_shape_value(0, _bend)
		_string_at(hand)
		return

	var settled: bool = _released >= settle_seconds
	_released += delta
	if settled:
		return

	# Physics can cross the release between two draws. Account for the
	# elapsed part of the shot, even when a second attack has already begun.
	if artist.current() == _draw_move:
		var since: float = artist._clock - artist._move["strikes"][0].x
		_released = maxf(_released, since / artist._pace)
	elif artist.is_busy():
		_released = maxf(_released, settle_seconds)
	var t: float = minf(_released / settle_seconds, 1.0)
	var recoil: float = _rebound * (1.0 - t) * (1.0 - t) * cos(t * TAU * 1.25)
	_bend = maxf(0.0, recoil)
	_wood.set_blend_shape_value(0, _bend)
	_string_at(_resting() + Vector3.FORWARD * (0.19 * _bend + 0.05 * recoil))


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
		tip += ArcheryKit.deflection(tip.y) * _bend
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
