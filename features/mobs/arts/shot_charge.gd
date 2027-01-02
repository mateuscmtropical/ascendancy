class_name ShotCharge
extends Node3D
## O tiro antes de sair: o orbe que acende na cabeça do cajado, o lodo que se junta na boca. Cresce
## no aviso, no lugar de onde vai sair (muzzle_of), e estala quando sai. Só de quem o golpe diz de
## onde sai ("leaves"); a flecha do goblin já está na corda (GoblinBow).

## Segundos antes do acerto em que começa a crescer.
const GROWS: float = 0.42
## O estalo da saída: quanto cresce e em quanto tempo some.
const POP: float = 1.7
const POP_SECONDS: float = 0.09
const THROBS: float = 34.0
## Mais longe que isto do corpo (alturas dele), o osso ainda não foi posto: sai do peito.
const STRAY: float = 3.0
## O herói mais perto da ponta que isto: também sai do peito.
const CLOSE: float = 0.4

var _creature: Creature
var _shown: MeshInstance3D = MeshInstance3D.new()
var _popped: float = 0.0
var _seconds: float = 0.0


## Dá a carga a quem tem um golpe que a junta.
static func give(creature: Creature, moves: Dictionary) -> void:
	var charge: ShotCharge

	if not moves.values().any(
		func(move: Dictionary) -> bool: return _mesh_of(creature, move) != null
	):
		return

	charge = ShotCharge.new()
	charge._creature = creature
	creature.add_child(charge)


## De onde sai o tiro de move, no mundo; otherwise, se o golpe não diz.
static func muzzle_of(creature: Creature, move: Dictionary, otherwise: Vector3) -> Vector3:
	var model: Node = creature._body._model
	var leaves: Array = move.get("leaves", [])
	var arms: ArmorArms = ArmorArms.of(creature._body) if move.has("roams") else null
	var skeleton: Skeleton3D
	var spot: Vector3 = otherwise
	# A armadura da besta também é arqueira (is_archer), e não tem arco: o dela sai pelo leaves.
	var bows: Array = (
		creature.find_children("*", "GoblinBow", true, false) if creature.is_archer else []
	)

	if not bows.is_empty():
		spot = (bows[0] as GoblinBow).tip()
	elif model != null and model.has_method(&"muzzle"):
		spot = model.call(&"muzzle")
	elif arms != null:
		spot = arms.spot_of(StringName(leaves[0]), leaves[1])
	elif model != null and not leaves.is_empty():
		skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
		spot = _on_bone(skeleton, skeleton.find_bone(leaves[0]), leaves[1], leaves.size() > 2)

	# De cara com o herói, a ponta passaria dele: o tiro sairia para trás.
	if creature.prey != null:
		var here: Vector3 = creature.global_position

		if (
			creature._flat(spot - here).length() + CLOSE
			> creature._flat(creature.prey.global_position - here).length()
		):
			return otherwise

	if spot.distance_to(otherwise) >= STRAY * creature.body_size().y:
		return otherwise

	if spot.distance_squared_to(otherwise) > 0.0001 and creature.is_inside_tree():
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			otherwise, spot, Destruction.WORLD_LAYER
		)

		if not creature.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return otherwise

	return spot


## O ponto preso ao osso, contado dele ou do modelo em repouso.
static func _on_bone(skeleton: Skeleton3D, bone: int, point: Vector3, is_rest: bool) -> Vector3:
	if is_rest:
		point = skeleton.get_bone_global_rest(bone).affine_inverse() * point

	return skeleton.global_transform * skeleton.get_bone_global_pose(bone) * point


static func _mesh_of(creature: Creature, move: Dictionary) -> Mesh:
	if move.has("spits"):
		return BogGlob.lump(move.get("tint", BogGlob.LUMP_COLOR))

	if (
		move.has("shoots")
		and creature.tactics != null
		and creature.tactics.role == ArmorTactics.MAGE
	):
		return ArmorSpells.orb()

	return null


func _ready() -> void:
	top_level = true
	_shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shown.visible = false
	add_child(_shown)


func _process(delta: float) -> void:
	var artist: CreatureArtist = _creature._artist
	var left: float = artist.seconds_to_strike()
	var share: float = 1.0 - left / GROWS

	_seconds += delta

	if left == INF or share <= 0.0:
		_pop(delta)

		return

	_shown.mesh = _mesh_of(_creature, artist._move)
	_shown.visible = _shown.mesh != null
	_popped = POP_SECONDS
	_shown.scale = (
		Vector3.ONE * maxf(share * (2.0 - share) * (1.0 + 0.07 * sin(_seconds * THROBS)), 0.05)
	)
	global_position = muzzle_of(_creature, artist._move, _creature.global_position + Vector3.UP)


## Saiu: um estalo no lugar, e some.
func _pop(delta: float) -> void:
	if not _shown.visible:
		return

	_popped -= delta
	_shown.scale = Vector3.ONE * lerpf(0.05, POP, clampf(_popped / POP_SECONDS, 0.0, 1.0))
	_shown.visible = _popped > 0.0
