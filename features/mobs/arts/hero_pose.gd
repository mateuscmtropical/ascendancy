class_name HeroPose
extends PoseClips
## PoseClips no esqueleto do herói, para quem luta com ele e atira (a armadura viva da besta e a do
## cajado). As poses partem da guarda de quem segura a arma, um quadro de um clipe, e não do
## esqueleto em repouso: a que não diz nada é a guarda, com os dedos fechados na arma.
## "top", no lugar de "plane", diz para onde olha o lado de cima da arma.

## As medidas da arma (grip, blade, edge e a ponta de left) saem da guarda.
const RIG: Dictionary = {
	"legs":
	[
		["thigh_l", "calf_l", "foot_l", Vector3(0.15, 0, 1)],
		["thigh_r", "calf_r", "foot_r", Vector3(-0.15, 0, 1)]
	],
	"weapon": ["upperarm_r", "lowerarm_r", "hand_r", Vector3(-0.7, -0.7, -0.2)],
	"left": ["upperarm_l", "lowerarm_l", Vector3.ZERO, Vector3(0.7, -0.7, -0.2)],
	"head_free": 80.0,
}
const WORDS: Dictionary = {"pelvis": "hips", "neck_01": "neck", "Head": "head"}
## O giro de "chest" repartido pela coluna.
const TRUNK: Dictionary = {"spine_01": 0.3, "spine_02": 0.35, "spine_03": 0.35}
## Os dedos ficam como na guarda: um quadro só.
const FINGERS: Array[String] = ["index", "middle", "pinky", "ring", "thumb"]


## Quem monta os clipes de quem fica na guarda guard (um quadro dela) com a arma no lugar weapon da
## mão; long, o eixo da arma que aponta, e top, o de cima.
static func maker(
	skeleton: Skeleton3D, guard: Animation, weapon: Transform3D, long: Vector3, top: Vector3
) -> HeroPose:
	var made: HeroPose = HeroPose.new()
	var rig: Dictionary = RIG.duplicate(true)
	var spots: Array[Transform3D] = _spots(skeleton, guard)
	var held: Transform3D = spots[skeleton.find_bone("hand_r")] * weapon

	rig["grip"] = held.origin
	rig["blade"] = (held.basis * long).normalized()
	rig["edge"] = (held.basis * top).normalized()
	rig["left"][2] = spots[skeleton.find_bone("hand_l")].origin
	made._study(skeleton, rig)
	made._words = WORDS
	made._rest = spots
	made._posed = spots.duplicate()
	made._track_path = String(guard.track_get_path(0).get_concatenated_names())

	return made


func make(clip: Dictionary) -> Animation:
	var made: Animation = super(clip.merged({"keys": _home(clip["keys"])}, true))

	for track in made.get_track_count():
		var bone: String = made.track_get_path(track).get_concatenated_subnames()

		if not FINGERS.any(func(finger: String) -> bool: return bone.begins_with(finger)):
			continue

		while made.track_get_key_count(track) > 1:
			made.track_remove_key(track, 1)

	return made


## A pose "guard" é a volta à guarda de tudo o que as de antes mexeram.
func _home(keys: Array) -> Array:
	var moved: Dictionary = {}

	return keys.map(
		func(key: Array) -> Array:
			if key[2] is Dictionary:
				moved.merge(key[2])

				return key

			var home: Dictionary = {}

			for part: String in moved:
				home[part] = _at_rest(part)

			return [key[0], key[1], home]
	)


func _at_rest(part: String) -> Variant:
	# A mão esquerda da guarda está solta: "free" volta a 1, senão ela iria para a arma.
	if part == "free":
		return 1.0

	return _rig["edge"] if part == "top" else super(part)


## A mão esquerda vai com o antebraço.
func _reach_left(goal: Vector3, follow: Basis) -> void:
	super(goal, follow)
	_carry(_skeleton.find_bone(_rig["left"][1]))


func _turn(pose: Dictionary, part: String) -> Basis:
	if TRUNK.has(part):
		return Basis.from_euler(pose.get("chest", Vector3.ZERO) * TRUNK[part] * PI / 180.0)

	return super(pose, part)


## Onde está cada osso no primeiro quadro de guard, no espaço do esqueleto.
static func _spots(skeleton: Skeleton3D, guard: Animation) -> Array[Transform3D]:
	var spots: Array[Transform3D] = []

	for bone in skeleton.get_bone_count():
		var local: Transform3D = skeleton.get_bone_rest(bone)
		var above: int = skeleton.get_bone_parent(bone)
		var path: NodePath = NodePath(
			(
				"%s:%s"
				% [guard.track_get_path(0).get_concatenated_names(), skeleton.get_bone_name(bone)]
			)
		)
		var turn: int = guard.find_track(path, Animation.TYPE_ROTATION_3D)
		var spot: int = guard.find_track(path, Animation.TYPE_POSITION_3D)

		if turn >= 0:
			local.basis = Basis(guard.rotation_track_interpolate(turn, 0.0))

		if spot >= 0:
			local.origin = guard.position_track_interpolate(spot, 0.0)

		spots.append(spots[above] * local if above >= 0 else local)

	return spots
