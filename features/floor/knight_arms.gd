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

## O corte dele deixa o poder azul no ar: a lâmina quase toda e por mais tempo que o aço do herói.
## Com o rastro de todos, o da adaga tinha 5 cm e ninguém via o golpe (dono, 22/12). Do Claude.
const TRAIL_COLOR: Color = Color(0.2, 0.55, 1.0, 0.75)
const TRAIL_INNER_SHARE: float = 0.15
const TRAIL_SECONDS: float = 0.27
const TRAIL_GLOW: float = 2.4
## The cut goes past the point of the blade and starts from a hair: a crescent, wide where it is
## new, with thin arcs that outlive it (owner, 2026-12-28, after the knight's fight he sent). The
## colour it ages to, and each arc as from, to and strength across the blade.
const TRAIL_AGED: Color = Color(0.07, 0.16, 0.85, 1.0)
const TRAIL_OVERREACH: Dictionary[StringName, float] = {SWORD: 0.2, DAGGERS: 1.35}
const TRAIL_TAPER: float = 0.55
const TRAIL_ECHOES: Array[Vector3] = [Vector3(0.55, 0.575, 0.3)]
## The great sword leaves more of itself in the air (owner, 2026-12-31, on the film he sent): it
## lasts longer, and an arc runs outside the crescent and another near the hilt.
const SWORD_TRAIL_SECONDS: float = 0.36
const SWORD_ECHOES: Array[Vector3] = [
	Vector3(0.55, 0.572, 0.32), Vector3(0.32, 0.332, 0.22), Vector3(1.3, 1.316, 0.42)
]
const SWORD_THICKNESS: float = 0.6
const SWORD_LINE: float = 4.6
## See-through and combed: as a plain ribbon of light the cut was a white plate (seen in the film).
const CUT_GLASS: Shader = preload("res://features/combat/cut_glass.gdshader")
## Each dagger cuts in its own colour, fresh and aged, so two crescents that cross are told apart
## (Rellana, Elden Ring; owner, 2026-12-29: a blow without effect will not do): ice in the right
## hand, deep blue in the left.
const FANG_COLORS: Array[Color] = [Color(0.5, 0.9, 1.0), Color(0.42, 0.5, 1.0)]
const FANG_AGED: Array[Color] = [Color(0.06, 0.38, 0.95), Color(0.2, 0.12, 0.85)]
## The same in the berserk (owner, 2026-12-23: the blue turns purple): the great sword or the dagger
## of the right hand, and the one of the left.
const FURY_COLORS: Array[Color] = [Color(0.8, 0.5, 1.0), Color(0.62, 0.3, 1.0)]
const FURY_AGED: Array[Color] = [Color(0.4, 0.05, 0.95), Color(0.28, 0.04, 0.75)]
const FANG_THICKNESS: float = 0.62
const FANG_LINE: float = 5.2
## The line the point draws in the air while he runs or flies at the prey.
const STREAM_COLOR: Color = Color(0.25, 0.6, 1.0, 0.5)
const STREAM_INNER_SHARE: float = 0.88
const STREAM_SECONDS: float = 0.34
## As línguas de poder de cada fio da adaga, e o tamanho e a inclinação delas: nas asas abrem para
## fora, na ponta correm com a lâmina.
const TONGUES_PER_EDGE: int = 9
const WING_TONGUE: Vector3 = Vector3(0.075, 0.035, 0.0)
const TIP_TONGUE: Vector3 = Vector3(0.03, 0.065, 0.0)

var in_hand: StringName = &""

var _skeleton: Skeleton3D
## Por arma, cada peça: o nó, onde fica na mão, onde fica guardada, o rastro do corte e o da
## corrida.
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


## Põe a arma nas mãos e guarda a outra; vazio, guarda as duas.
func take(weapon: StringName) -> void:
	in_hand = weapon

	for kind in _pieces:
		_carry(kind, kind == weapon)


## The berserk: what the blades leave in the air is of the colour of his fury.
func enrage() -> void:
	for kind in _pieces:
		for hand in _pieces[kind].size():
			var piece: Dictionary = _pieces[kind][hand]

			piece["look"].set_shader_parameter(&"fresh", FURY_COLORS[hand])
			piece["look"].set_shader_parameter(&"aged", FURY_AGED[hand])
			piece["trail"].color = Color(FURY_COLORS[hand], TRAIL_COLOR.a)
			piece["trail"].aged_color = FURY_AGED[hand]
			piece["stream"].color = Color(FURY_COLORS[hand], STREAM_COLOR.a)


## A lâmina que está nas mãos risca o ar.
func cut(is_cutting: bool) -> void:
	for kind in _pieces:
		_cut_with(kind, is_cutting and kind == in_hand)


## The points of the blades in his hands draw a line behind him.
func stream(is_fast: bool) -> void:
	for kind in _pieces:
		for piece: Dictionary in _pieces[kind]:
			_run_trail(piece["stream"], is_fast and kind == in_hand)


## As pontas das lâminas que estão nas mãos.
func tips() -> Array:
	return _pieces.get(in_hand, []).map(
		func(piece: Dictionary) -> Node3D:
			return piece["node"].find_child(WeaponHands.BLADE_TIP_MARKER, true, false)
	)


func _carry(kind: StringName, is_held: bool) -> void:
	for piece: Dictionary in _pieces[kind]:
		var place: Dictionary = piece["hand" if is_held else "stow"]
		var node: Node3D = piece["node"]

		if node.get_parent() != null:
			node.get_parent().remove_child(node)

		place["bone"].add_child(node)
		node.transform = place["at"]


func _cut_with(kind: StringName, is_cutting: bool) -> void:
	for piece: Dictionary in _pieces[kind]:
		_run_trail(piece["trail"], is_cutting)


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
	var trail: BladeTrail = _trail_of(node, trails_in, TRAIL_COLOR, TRAIL_INNER_SHARE)
	var line: BladeTrail = _trail_of(node, trails_in, STREAM_COLOR, STREAM_INNER_SHARE)
	var look: ShaderMaterial = _glass() if kind == SWORD else _fang_glass(_pieces[kind].size())
	var piece: Dictionary = {"node": node, "hand": hand, "stow": stow}

	trail.life_seconds = SWORD_TRAIL_SECONDS if kind == SWORD else TRAIL_SECONDS
	trail.aged_color = TRAIL_AGED
	trail.overreach = TRAIL_OVERREACH[kind]
	trail.taper = TRAIL_TAPER
	trail.echoes = SWORD_ECHOES if kind == SWORD else TRAIL_ECHOES
	trail.look(look, true)
	line.life_seconds = STREAM_SECONDS
	piece.merge({"trail": trail, "stream": line, "look": look})
	_pieces[kind].append(piece)


static func _glass() -> ShaderMaterial:
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = CUT_GLASS
	look.set_shader_parameter(&"thickness", SWORD_THICKNESS)
	look.set_shader_parameter(&"line_glow", SWORD_LINE)

	return look


static func _fang_glass(hand: int) -> ShaderMaterial:
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = CUT_GLASS
	look.set_shader_parameter(&"fresh", FANG_COLORS[hand])
	look.set_shader_parameter(&"aged", FANG_AGED[hand])
	look.set_shader_parameter(&"thickness", FANG_THICKNESS)
	look.set_shader_parameter(&"line_glow", FANG_LINE)

	return look


func _trail_of(node: Node3D, trails_in: Node3D, color: Color, inner_share: float) -> BladeTrail:
	var trail: BladeTrail = BladeTrail.new()

	trail.color = color
	trail.inner_share = inner_share
	trail.is_soft_inside = true
	trail.shine(TRAIL_GLOW)
	trails_in.add_child(trail)
	trail.follow(
		node.find_child(WeaponHands.BLADE_BASE_MARKER, true, false),
		node.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)
	)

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
