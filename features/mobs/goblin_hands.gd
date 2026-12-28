class_name GoblinHands
extends RefCounted
## As mãos do goblin que troca de arma. Na malha dele a direita é um punho fundido à cimitarra,
## com o pulso esticado do braço à arma, e a esquerda sai rasgada com o escudo. Quem larga essas
## armas (o arqueiro, o rei, o capataz) fica com o braço até o pulso, um braçal por cima do corte e
## uma mão destas. Medidas em metros, com o corpo em repouso; números do Claude.

## Do osso da mão e da empunhadura do arco: até onde o braço fica.
const RIGHT_WAY: Vector3 = Vector3(-0.672, -0.713, -0.2)
const LEFT_WAY: Vector3 = Vector3(-0.4, 0.05, 0.915)
const RIGHT_REACH: float = -0.105
const LEFT_REACH: float = -0.15
## Onde a mão do arco fecha.
const BOW_GRIP: Vector3 = Vector3(0.19, 0.62, 0.42)
const RIGHT_GRIP: Vector3 = PoseClips.GOBLIN["grip"]

const SKIN: Color = Color("8f7f38")
const CLAW: Color = Color("33271c")

const STRING_HAND: Dictionary = {
	"way": RIGHT_WAY,
	"up": Vector3.BACK,
	"side": 1.0,
	"held": ArcheryKit.STRING_WIDTH,
	"wrist": Vector3(0.049, 0.054, 0.024),
	"arm":
	[Vector3(0.137, 0.13, -0.009), Vector3(0.07, 0.074, 0.024), Vector3(0.049, 0.054, 0.024)],
}
const BOW_HAND: Dictionary = {
	"way": LEFT_WAY,
	"up": Vector3.UP,
	"side": -1.0,
	"held": 0.027,
	"wrist": Vector3(0.052, -0.004, -0.085),
	"arm":
	[
		Vector3(0.097, -0.017, -0.215),
		Vector3(0.066, -0.009, -0.125),
		Vector3(0.052, -0.004, -0.085)
	],
}
## O punho da arma pesada. O pulso dele gira muito: é curto e o braçal, preso ao braço, entra nele.
const FIST: Dictionary = {
	"way": Vector3(-0.631, -0.609, 0.48),
	"up": PoseClips.GOBLIN["blade"],
	"side": 1.0,
	"held": 0.019,
	"wrist": Vector3(0.024, 0.022, -0.005),
	"arm":
	[Vector3(0.137, 0.13, -0.009), Vector3(0.063, 0.062, 0.01), Vector3(0.017, 0.016, -0.003)],
}
const FIST_SCALE: float = 1.22


## The string hand: a bracer, a palm guard and bare fingers hooked round the string, which passes
## through the origin. "Open" straightens the fingers.
static func string_hand() -> Mesh:
	return ArcheryKit.kept(
		&"string_hand",
		func() -> Mesh:
			return ArcheryKit.shifting(
				&"Open",
				ArcheryKit.arrays_of(_build_whole.bind(STRING_HAND, 0.0)),
				ArcheryKit.arrays_of(_build_whole.bind(STRING_HAND, 1.0))
			)
	)


## The left one with its bracer, shut round the leather of the bow or a shaft.
static func bow_hand() -> Mesh:
	return ArcheryKit.once(&"bow_hand", _build_whole.bind(BOW_HAND, 0.0))


## O braço do goblin até o pulso. Para o BossTrappings.disarm.
static func is_past_wrist(point: Vector3, bone: StringName, frees_left: bool) -> bool:
	if bone == &"hand.R":
		return true

	if bone == &"forearm.R":
		return (point - RIGHT_GRIP).dot(RIGHT_WAY) > RIGHT_REACH

	return frees_left and bone == &"forearm.L" and (point - BOW_GRIP).dot(LEFT_WAY) > LEFT_REACH


## Dá ao chefe o punho da arma e, sem escudo, a mão esquerda. Devolve as peças.
static func give_fists(model: Node3D, frees_left: bool) -> Array[MeshInstance3D]:
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var bracer: Mesh = ArcheryKit.once(&"fist_bracer", _lace_bracer.bind(FIST))
	var fist: Mesh = ArcheryKit.once(&"fist", _build_hand.bind(FIST, 0.0))
	var pieces: Array[MeshInstance3D] = [
		hang(skeleton, "forearm.R", bracer, Transform3D(Basis(), RIGHT_GRIP)),
		hang(
			skeleton,
			"hand.R",
			fist,
			Transform3D(Basis.from_scale(Vector3.ONE * FIST_SCALE), RIGHT_GRIP)
		),
	]

	if frees_left:
		pieces.append(hang(skeleton, "forearm.L", bow_hand(), Transform3D(Basis(), BOW_GRIP)))

	return pieces


## Prende mesh ao osso, no lugar place do modelo em repouso.
static func hang(
	skeleton: Skeleton3D, bone: String, mesh: Mesh, place: Transform3D
) -> MeshInstance3D:
	var piece: MeshInstance3D = MeshInstance3D.new()

	piece.mesh = mesh
	hang_node(skeleton, bone, piece, place)

	return piece


static func hang_node(
	skeleton: Skeleton3D, bone: String, piece: Node3D, place: Transform3D
) -> void:
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	var at: Node3D = Node3D.new()

	holder.bone_name = bone
	skeleton.add_child(holder)
	holder.add_child(at)
	at.transform = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse() * place
	at.add_child(piece)


static func _build_whole(tool: SurfaceTool, shape: Dictionary, opens: float) -> void:
	_lace_bracer(tool, shape)
	_build_hand(tool, shape, opens)


## The hand runs from wrist along way, its fingers side by side along up, and shuts round a rod of
## radius held at the origin. side is 1 for the right hand; opens straightens the fingers.
static func _build_hand(tool: SurfaceTool, shape: Dictionary, opens: float) -> void:
	var way: Vector3 = shape["way"]
	var up: Vector3 = shape["up"]
	var wrist: Vector3 = shape["wrist"]
	var held: float = shape["held"]
	var hide: Color = shape.get("hide", ArcheryKit.LEATHER)
	var trim: Color = shape.get("trim", ArcheryKit.THONG)
	var spread: Vector3 = (up - way * way.dot(up)).normalized()
	var inward: Vector3 = spread.cross(way) * (shape["side"] as float)
	var ring: float = held + 0.0105
	# A thin string lies in the bent joints; a thick grip lies in the palm.
	var knuckles: Vector3 = way * lerpf(-0.034, -0.004, smoothstep(0.0, 0.03, held)) - inward * ring

	var heel: Vector3 = (knuckles - wrist).normalized()

	# Thin from palm to back, wide across the knuckles.
	(
		ArcheryKit
		. tube(
			tool,
			[
				wrist - heel * 0.012,
				wrist - heel * 0.007,
				wrist,
				wrist.lerp(knuckles, 0.45),
				knuckles - way * 0.008,
				knuckles + way * 0.006,
				knuckles + way * 0.012,
			],
			[
				Vector2(0.001, 0.001),
				Vector2(0.018, 0.02),
				Vector2(0.026, 0.028),
				Vector2(0.024, 0.037),
				Vector2(0.021, 0.042),
				Vector2(0.015, 0.038),
				Vector2(0.001, 0.02),
			],
			[SKIN, SKIN, hide, hide, hide, trim, hide],
			12
		)
	)

	for digit in 4:
		var row: float = 1.5 - digit
		var long: float = [0.94, 1.06, 1.0, 0.78][digit]
		var root: Vector3 = knuckles + spread * row * 0.0195
		var fan: Vector3 = spread * row * 0.006 * opens
		# Shut: over the rod and back into the palm. Open: ahead, still a little bent.
		var bent: Array = [
			root + way * (0.031 + held * 0.25) * long + inward * held * 0.5,
			root + way * (0.04 + held * 0.1) * long + inward * (0.022 + held * 1.35),
			root + way * (0.018 - held * 0.2) * long + inward * (0.032 + held * 1.75),
		]
		var straight: Array = [
			root + (way * 0.031 - inward * 0.009) * long + fan,
			root + (way * 0.056 - inward * 0.007) * long + fan * 2.0,
			root + (way * 0.078 + inward * 0.003) * long + fan * 3.0,
		]
		var joints: Array = [root - way * 0.006]

		for joint in 3:
			joints.append((bent[joint] as Vector3).lerp(straight[joint], opens))

		_finger(tool, joints, [0.0115, 0.0112, 0.0098, 0.0078])

	# The thumb closes from the other side of the rod and lifts off with the others.
	var base: Vector3 = wrist.lerp(knuckles, 0.35) + spread * 0.03 + inward * 0.008
	var loose: Vector3 = (spread * 0.02 - inward * 0.004) * opens
	var round_it: Vector3 = inward * held

	_finger(
		tool,
		[
			base,
			base + way * 0.024 + spread * 0.011 + inward * 0.008 + round_it + loose * 0.4,
			base + way * 0.045 + spread * 0.004 + inward * 0.014 + round_it * 1.6 + loose,
			base + way * 0.06 - spread * 0.008 + inward * 0.016 + round_it * 1.4 + loose * 1.6,
		],
		[0.015, 0.0135, 0.0112, 0.0088]
	)


## A bracer over the end of the forearm, from arm[0] to arm[1], and the bare wrist, rounded off at
## arm[2] so it turns inside the hand without a gap.
static func _lace_bracer(tool: SurfaceTool, shape: Dictionary) -> void:
	var arm: PackedVector3Array = shape["arm"]
	var hide: Color = shape.get("hide", ArcheryKit.LEATHER)
	var trim: Color = shape.get("trim", ArcheryKit.THONG)
	var along: Vector3 = (arm[1] - arm[0]).normalized()
	var cuff: Vector3 = arm[1].lerp(arm[2], 0.3)
	var points: Array = [
		arm[0] - along * 0.006,
		arm[0],
		arm[0] + along * 0.014,
		arm[0] + along * 0.022,
		arm[1] - along * 0.012,
		arm[1],
		cuff,
		cuff,
		arm[2],
		arm[2] + along * 0.012,
		arm[2] + along * 0.018,
	]
	var girths: Array = [
		0.044, 0.053, 0.053, 0.05, 0.044, 0.046, 0.043, 0.0285, 0.0275, 0.021, 0.001
	]
	var paints: Array = [hide, trim, trim, hide, hide, trim, hide, SKIN, SKIN, SKIN, SKIN]

	for ring in girths.size():
		girths[ring] = Vector2.ONE * girths[ring]

	ArcheryKit.tube(tool, points, girths, paints, 12)


## Rounded joints, and a dark claw past the last one.
static func _finger(tool: SurfaceTool, joints: Array, girths: Array) -> void:
	var tip: Vector3 = joints[3]
	var way: Vector3 = (tip - (joints[2] as Vector3)).normalized()
	var points: Array = []
	var radii: Array = []
	var colors: Array = []

	for joint in 3:
		var after: Vector3 = joints[joint + 1]

		points.append_array([joints[joint], (joints[joint] as Vector3).lerp(after, 0.5)])
		radii.append_array([girths[joint], lerpf(girths[joint], girths[joint + 1], 0.5) * 0.92])
		colors.append_array([SKIN * (1.12 if joint > 0 else 0.95), SKIN])

	points.append_array([tip, tip + way * 0.004, tip + way * 0.005, tip + way * 0.018])
	radii.append_array([girths[3], girths[3] * 0.8, girths[3] * 0.72, 0.001])
	colors.append_array([SKIN, SKIN, CLAW, CLAW * 1.5])

	for ring in radii.size():
		radii[ring] = Vector2.ONE * radii[ring]

	ArcheryKit.tube(tool, points, radii, colors, 8)
