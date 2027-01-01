class_name KnightArms
extends RefCounted
## As armas do Cavaleiro renegado (KnightModel): as duas adagas da primeira fase e a espada grande
## das outras. Todas ficam sempre no corpo: a que ele usa, nas mãos, e a outra guardada à vista (a
## espada nas costas, as adagas na cintura). Cada arma tem o rastro dela.

const DAGGERS: StringName = &"daggers"
const SWORD: StringName = &"sword"
## A espada nas costas e as adagas na cintura, no quadro do corpo (+X a esquerda, +Y para cima, +Z a
## frente): a pegada a partir do osso, para onde aponta a lâmina e para onde olha o chato dela.
## Provisório até as bainhas da arte; números do Claude.
const BACK_BONE: StringName = &"spine_03"
const BACK_GRIP: Vector3 = Vector3(-0.17, 0.36, -0.19)
## Open the diagonal past the left hip. A vertical carry drove the tip into the
## ground as the chest folded over twin_fangs and the last cut of fang_flurry.
const BACK_BLADE: Vector3 = Vector3(0.57, -0.9, -0.18)
const BACK_FACE: Vector3 = Vector3(0.0, 0.0, -1.0)
const HIP_BONE: StringName = &"pelvis"
const HIP_GRIP: Vector3 = Vector3(0.19, 0.06, 0.02)
const HIP_BLADE: Vector3 = Vector3(0.12, -0.85, -0.5)
const HIP_FACE: Vector3 = Vector3(1.0, 0.0, 0.0)

## What a cut of his leaves in the air (knight_cut.gdshader): lightning over the glass of the cut
## from the daggers, fire from the great sword, and in the berserk both from both (KnightPower;
## owner, 2027-01-01). The blade nearly whole and for longer than the steel of the hero: with the
## trail of everybody the one of a dagger was 5 cm wide and nobody saw the blow (owner,
## 2026-12-22). Numbers of Claude.
const CUT: Shader = preload("res://features/floor/knight_cut.gdshader")
const TRAIL_INNER_SHARE: float = 0.15
const TRAIL_SECONDS: Dictionary[StringName, float] = {SWORD: 0.46, DAGGERS: 0.34}
## The cut goes past the point of the blade and starts from a hair: a crescent, wide where it is new
## (owner, 2026-12-28, after the knight's fight he sent). The last part of it, this share of its
## width, is for what bursts out of its edge.
const TRAIL_OVERREACH: Dictionary[StringName, float] = {SWORD: 0.6, DAGGERS: 2.0}
const TRAIL_CROWN: Dictionary[StringName, float] = {SWORD: 0.25, DAGGERS: 0.22}
const TRAIL_TAPER: float = 0.55
const GLASS: Dictionary[StringName, float] = {SWORD: 0.0, DAGGERS: 0.55}
## Each dagger cuts in its own colour, fresh and aged, so two crescents that cross are told apart
## (Rellana, Elden Ring; owner, 2026-12-29: a blow without effect will not do): ice in the right
## hand, deep blue in the left.
const FANG_COLORS: Array[Color] = [Color(0.5, 0.9, 1.0), Color(0.42, 0.5, 1.0)]
const FANG_AGED: Array[Color] = [Color(0.06, 0.38, 0.95), Color(0.2, 0.12, 0.85)]
## The same in the berserk (owner, 2026-12-23: the blue turns purple): the great sword or the dagger
## of the right hand, and the one of the left.
const FURY_COLORS: Array[Color] = [Color(0.8, 0.5, 1.0), Color(0.62, 0.3, 1.0)]
const FURY_AGED: Array[Color] = [Color(0.4, 0.05, 0.95), Color(0.28, 0.04, 0.75)]
## The line of light the point of the great sword draws in the air while he runs or flies at the
## prey; the points of the daggers draw one of lightning (KnightThread).
const STREAM_ALPHA: float = 0.5
const STREAM_INNER_SHARE: float = 0.88
const STREAM_SECONDS: float = 0.34
const STREAM_GLOW: float = 2.4
## Finer than the one of his storm, and gone before he has turned once: as he whirls lying in the
## air each was a turn and a half long, and the two of them one white plate (film of 2027-01-01).
const THREAD_WIDTH: float = 0.022
const THREAD_SECONDS: float = 0.2
## As línguas de poder de cada fio da adaga, e o tamanho e a inclinação delas: nas asas abrem para
## fora, na ponta correm com a lâmina.
const TONGUES_PER_EDGE: int = 9
const WING_TONGUE: Vector3 = Vector3(0.075, 0.035, 0.0)
const TIP_TONGUE: Vector3 = Vector3(0.03, 0.065, 0.0)

var in_hand: StringName = &""

var _skeleton: Skeleton3D
var _is_raging: bool = false
## Por arma, cada peça: o nó, onde fica na mão, onde fica guardada, o rastro do corte, o da corrida
## (numa adaga, o raio) e o poder na lâmina.
var _pieces: Dictionary[StringName, Array] = {SWORD: [], DAGGERS: []}


func _init(skeleton: Skeleton3D, trails_in: Node3D, sword: Node3D, daggers: Array[Node3D]) -> void:
	_skeleton = skeleton

	for dagger in daggers:
		dagger.add_child(_dagger_power(dagger))

	_add(
		SWORD,
		sword,
		_in_right_hand(sword),
		_stowed(sword, BACK_BONE, BACK_GRIP, BACK_BLADE, BACK_FACE),
		trails_in
	)
	_add(
		DAGGERS,
		daggers[0],
		_in_right_hand(daggers[0]),
		_stowed(daggers[0], HIP_BONE, _right(HIP_GRIP), _right(HIP_BLADE), HIP_FACE),
		trails_in
	)
	_add(
		DAGGERS,
		daggers[1],
		_place(
			daggers[1],
			WeaponHands.OFF_BONE,
			# the blade is curved: turned over, the left one hooks the same way as the right
			WeaponHands.OFF_GRIP_BASIS * Basis(Vector3.UP, PI),
			WeaponHands.OFF_GRIP_OFFSET
		),
		_stowed(daggers[1], HIP_BONE, HIP_GRIP, HIP_BLADE, HIP_FACE),
		trails_in
	)


## Põe a arma nas mãos e guarda a outra; vazio, guarda as duas. O poder acende na que ele empunha,
## menos na que só descansa no colo dele (is_drawn falso).
func take(weapon: StringName, is_drawn: bool = true) -> void:
	in_hand = weapon

	for kind in _pieces:
		_carry(kind, kind == weapon)
		_charge(kind, kind == weapon and is_drawn)


## The berserk: fire and lightning on both, and what they leave in the air is of the colour of his
## fury.
func enrage() -> void:
	_is_raging = true

	for kind in _pieces:
		_charge(kind, kind == in_hand)

		for hand in _pieces[kind].size():
			var piece: Dictionary = _pieces[kind][hand]

			_dye(piece["look"], kind, hand)
			piece["blaze"].tint(FURY_COLORS[hand], KnightPower.brink_of(true))

			if piece["stream"] is KnightThread:
				piece["stream"].tint(FURY_COLORS[hand])


## A lâmina que está nas mãos risca o ar.
func cut(is_cutting: bool) -> void:
	for kind in _pieces:
		for piece: Dictionary in _pieces[kind]:
			_run_trail(piece["trail"], is_cutting and kind == in_hand)
			piece["blaze"].stoke(is_cutting and kind == in_hand)


## A frame in which the points of the blades in his hands draw a line behind him, or not. In the
## stop of a blow that landed (delta 0) all he left in the air waits with him: it went on growing
## old, and a straight line cut the fire in two where the blade had stopped (film of 2027-01-01).
func stream(is_fast: bool, delta: float) -> void:
	for kind in _pieces:
		for piece: Dictionary in _pieces[kind]:
			var is_on: bool = is_fast and kind == in_hand

			piece["trail"].waits = delta == 0.0

			if piece["stream"] is BladeTrail:
				piece["stream"].waits = delta == 0.0
				_run_trail(piece["stream"], is_on)
			elif delta > 0.0:
				piece["stream"].follow(_tip_of(piece["node"]).global_position, is_on, delta)


## How much of what is in his hands is on fire now (0 to 1).
func burning() -> float:
	var held: Array = _pieces.get(in_hand, [])

	return 0.0 if held.is_empty() else held[0]["blaze"].burning()


## He falls: the power of his weapons goes out with him.
func put_out() -> void:
	for kind in _pieces:
		_charge(kind, false)


## As pontas das lâminas que estão nas mãos.
func tips() -> Array:
	return _pieces.get(in_hand, []).map(
		func(piece: Dictionary) -> Node3D: return _tip_of(piece["node"])
	)


## A bit of a cut of his, for who draws it before its time (KnightStorm.warm).
static func sample() -> MeshInstance3D:
	return BladeTrail.sample(KnightPower.painted(CUT))


static func _tip_of(weapon: Node3D) -> Node3D:
	return weapon.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)


func _carry(kind: StringName, is_held: bool) -> void:
	for piece: Dictionary in _pieces[kind]:
		var place: Dictionary = piece["hand" if is_held else "stow"]
		var node: Node3D = piece["node"]

		if node.get_parent() != null:
			node.get_parent().remove_child(node)

		place["bone"].add_child(node)
		node.transform = place["at"]


## The power of that weapon is lit, or goes out.
func _charge(kind: StringName, is_lit: bool) -> void:
	var power: Vector2 = KnightPower.of(kind, _is_raging) if is_lit else Vector2.ZERO

	for piece: Dictionary in _pieces[kind]:
		piece["blaze"].light_up(power.x, power.y)

		if kind == SWORD:
			KnightPower.dress(piece["node"], is_lit, _is_raging)


func _run_trail(trail: BladeTrail, is_on: bool) -> void:
	if is_on:
		trail.start_cut()
	else:
		trail.stop_cut()


## The points of the two daggers, right and left; empty with the sword in his hands.
func fangs() -> PackedVector3Array:
	var points: PackedVector3Array = []

	if in_hand == DAGGERS:
		for tip: Node3D in tips():
			points.append(tip.global_position)

	return points


func _add(
	kind: StringName, node: Node3D, hand: Dictionary, stow: Dictionary, trails_in: Node3D
) -> void:
	var order: int = _pieces[kind].size()
	var trail: BladeTrail = _trail_of(node, trails_in, TRAIL_INNER_SHARE)
	var look: ShaderMaterial = KnightPower.painted(CUT)
	var blaze: KnightBlaze = KnightBlaze.new(kind)
	var piece: Dictionary = {"node": node, "hand": hand, "stow": stow}

	look.set_shader_parameter(&"crown", TRAIL_CROWN[kind])
	look.set_shader_parameter(&"glass_share", GLASS[kind])
	_dye(look, kind, order)
	trail.life_seconds = TRAIL_SECONDS[kind]
	trail.overreach = TRAIL_OVERREACH[kind]
	trail.taper = TRAIL_TAPER
	trail.look(look)
	blaze.tint(KnightPower.BLUE, KnightPower.brink_of(false))
	node.add_child(blaze)
	piece.merge({"trail": trail, "look": look, "blaze": blaze})
	piece["stream"] = _line_of(node, trails_in) if kind == SWORD else _thread_of(node, order)
	_pieces[kind].append(piece)


## The colours of its cut, and how much fire and lightning there is in it.
func _dye(look: ShaderMaterial, kind: StringName, hand: int) -> void:
	var power: Vector2 = KnightPower.of(kind, _is_raging)

	look.set_shader_parameter(&"fire_share", power.x)
	look.set_shader_parameter(&"volt_share", power.y)
	look.set_shader_parameter(&"fresh", FURY_COLORS[hand] if _is_raging else FANG_COLORS[hand])
	look.set_shader_parameter(&"aged", FURY_AGED[hand] if _is_raging else FANG_AGED[hand])
	look.set_shader_parameter(&"brink", KnightPower.brink_of(_is_raging))


func _line_of(node: Node3D, trails_in: Node3D) -> BladeTrail:
	var line: BladeTrail = _trail_of(node, trails_in, STREAM_INNER_SHARE)

	line.color = Color(KnightPower.FIRE, STREAM_ALPHA)
	line.life_seconds = STREAM_SECONDS
	line.is_soft_inside = true
	line.shine(STREAM_GLOW)

	return line


func _thread_of(node: Node3D, hand: int) -> KnightThread:
	var thread: KnightThread = KnightThread.new(FANG_COLORS[hand], THREAD_WIDTH, THREAD_SECONDS)

	node.add_child(thread)

	return thread


func _trail_of(node: Node3D, trails_in: Node3D, inner_share: float) -> BladeTrail:
	var trail: BladeTrail = BladeTrail.new()

	trail.inner_share = inner_share
	trails_in.add_child(trail)
	trail.follow(node.find_child(WeaponHands.BLADE_BASE_MARKER, true, false), _tip_of(node))

	return trail


func _in_right_hand(weapon: Node3D) -> Dictionary:
	return _place(
		weapon, WeaponHands.MAIN_BONE, WeaponHands.MAIN_GRIP_BASIS, WeaponHands.MAIN_GRIP_OFFSET
	)


## Presa no osso pela pegada, com estes eixos e a pegada neste ponto do quadro do osso.
func _place(weapon: Node3D, bone: StringName, basis: Basis, at: Vector3) -> Dictionary:
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	var grip: Node3D = weapon.find_child(WeaponHands.GRIP_MARKER, true, false)
	var sized: Basis = basis.scaled_local(weapon.scale)

	attachment.bone_name = bone
	_skeleton.add_child(attachment)

	return {"bone": attachment, "at": Transform3D(sized, at - sized * grip.position)}


## Guardada: a pegada a grip do osso, com a lâmina e o chato apontando no quadro do corpo.
func _stowed(
	weapon: Node3D, bone: StringName, grip: Vector3, blade: Vector3, face: Vector3
) -> Dictionary:
	var rest: Transform3D = _skeleton.get_bone_global_rest(_skeleton.find_bone(bone))
	var up: Vector3 = blade.normalized()
	var out: Vector3 = (face - up * up.dot(face)).normalized()
	var to_bone: Transform3D = (
		Transform3D(rest.basis.orthonormalized(), rest.origin).affine_inverse()
	)

	return _place(
		weapon, bone, to_bone.basis * Basis(up.cross(out), up, out), to_bone * (rest.origin + grip)
	)


## O mesmo poder da espada grande, solto dos dois fios da adaga.
func _dagger_power(dagger: Node3D) -> PowerWisps:
	var wisps: PowerWisps = PowerWisps.new()
	var blade: MeshInstance3D = BladeEnergy.blade_of(dagger)
	var roots: Array[Array] = []

	for side: float in [-1.0, 1.0]:
		var edge: Array[Vector3] = BladeEnergy.edge_of(blade.mesh, side)

		for index in TONGUES_PER_EDGE:
			var share: float = (index + 0.25 + side * 0.25) / TONGUES_PER_EDGE

			roots.append(
				[
					edge[roundi(share * (edge.size() - 1))],
					WING_TONGUE.lerp(TIP_TONGUE, share) * Vector3(side, 1.0, 1.0)
				]
			)

	wisps.mesh = PowerWisps.build(roots, 7)
	wisps.custom_aabb = wisps.mesh.get_aabb().grow(PowerWisps.REACH)
	wisps.lit = blade
	wisps.tracked = dagger.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)

	return wisps


func _right(point: Vector3) -> Vector3:
	return Vector3(-point.x, point.y, point.z)
