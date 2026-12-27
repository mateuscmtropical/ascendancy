class_name PoseClips
extends RefCounted
## Clipes de golpe para o esqueleto dos bichos (chefes de corpo de bicho), montados de poucas poses:
## o corpo por giros, e as mãos, a arma e os pés por onde estão, com o joelho e o cotovelo achados
## por conta (cinemática inversa). Assim o pé fica no chão quando o corpo abaixa e a arma risca um
## arco de verdade. Uma vez por esqueleto, na hora em que o chefe nasce.
##
## Eixos do modelo em repouso: x para a esquerda dele, y para cima, z para a frente. Um clipe é
## {"seconds", "loop", "keys": [[segundo, chegada, pose], ...]}; o que a pose não diz fica como na
## pose de antes. chegada: "ease" (sai e chega devagar), "in" (acelera até a pose: o golpe), "out"
## (chega freando), "line". A pose:
## - osso: Vector3 de graus (x inclina para a frente, y vira para a esquerda, z tomba para a
##   direita), somados aos do osso de cima; "@osso", os mesmos graus contados do chão;
## - "hips_at": quanto o quadril sai do lugar; "root_at": o corpo inteiro;
## - "hand": onde fica a mão da arma, "blade": para onde ela aponta, "plane": o eixo em volta do
##   qual ela é brandida (de cima para baixo ACROSS, de lado UPRIGHT), que vira o gume; os três
##   seguem o peito; "on_shaft": a quantos metros da mão da arma a outra segura o cabo; "free": 1 se
##   a outra mão larga o cabo e vai para "left";
## - "foot.L", "forefoot.R"...: quanto o pé sai do lugar;
## - "hand.L", "hand.R": onde fica cada mão de quem não segura arma (seguem o peito); o braço de
##   lodo estica até lá; "@hand.L", o mesmo ponto contado do chão;
## - "swell": quanto o corpo inteiro engorda, cresce e avança (1, 1, 1 em repouso);
## - "spin": graus que o corpo inteiro já rodou (o giro da cauda).

const FRAMES_PER_SECOND: float = 30.0
const GROUND: String = "@"
const FULL_REACH: float = 0.995
const NECK_SHARE: float = 0.4
const SHIELD_LIFTS: int = 6
const ACROSS: Vector3 = Vector3(-1.0, 0.0, 0.0)
const UPRIGHT: Vector3 = Vector3(0.0, 1.0, 0.0)

## Um esqueleto de bicho: legs, [coxa, canela, pé, para onde o joelho dobra]; e, de quem segura
## arma, weapon: [braço, antebraço, mão, para onde o cotovelo dobra], grip e blade (onde ela é
## segura e para onde aponta em repouso), edge (o eixo da cabeça dela), left: [braço, antebraço,
## ponta da mão em repouso, cotovelo]; head_free, quantos graus a cabeça vira contra o peito, com o
## pescoço levando parte disso (além daí a pele estica); shield, [centro, frente, raio] do escudo
## na mão esquerda: a mão sobe o que faltar para ele não entrar no chão.
const GOBLIN: Dictionary = {
	"legs":
	[
		["thigh.L", "shin.L", "foot.L", Vector3(0.3, 0, 1)],
		["thigh.R", "shin.R", "foot.R", Vector3(-0.3, 0, 1)]
	],
	"weapon": ["arm.R", "forearm.R", "hand.R", Vector3(-0.8, -0.5, -0.5)],
	"grip": Vector3(-0.485, 0.535, 0.085),
	"blade": Vector3(0.369, 0.316, 0.874),
	"edge": Vector3(-0.123, 0.949, -0.291),
	"left": ["arm.L", "forearm.L", Vector3(0.185, 0.61, 0.4), Vector3(0.8, -0.6, -0.4)],
	"head_free": 55.0,
	"shield": [Vector3(0.2, 0.64, 0.39), Vector3(0.411, 0.0, 0.911), 0.33],
}
const WOLF: Dictionary = {
	"legs":
	[
		["shoulder.L", "forearm.L", "forefoot.L", Vector3(0, 0, -1)],
		["shoulder.R", "forearm.R", "forefoot.R", Vector3(0, 0, -1)],
		["thigh.L", "shin.L", "hindfoot.L", Vector3(0, 0, 1)],
		["thigh.R", "shin.R", "hindfoot.R", Vector3(0, 0, 1)],
	],
}
## hands, de quem luta de mãos livres: [braço, antebraço, ponta da mão em repouso, cotovelo, nome na
## pose]; stretches, os ossos que saem do lugar quando o braço estica.
const SLIME: Dictionary = {
	"legs":
	[
		["thigh.L", "shin.L", "foot.L", Vector3(0.3, 0, 1)],
		["thigh.R", "shin.R", "foot.R", Vector3(-0.3, 0, 1)]
	],
	"hands":
	[
		["arm.L", "forearm.L", Vector3(0.47, 0.66, 0), Vector3(0.6, -0.5, -0.6), "hand.L"],
		["arm.R", "forearm.R", Vector3(-0.47, 0.66, 0), Vector3(-0.6, -0.5, -0.6), "hand.R"]
	],
	"stretches": ["forearm.L", "forearm.R"],
}

var _skeleton: Skeleton3D
var _rig: Dictionary
var _rest: Array[Transform3D] = []
var _posed: Array[Transform3D] = []
var _track_path: String
var _bulk: float = 1.0
var _limits: GoblinGrip
## O nome de cada osso na pose, de quem tem outro (HeroPose).
var _words: Dictionary = {}


## Põe os clipes na biblioteca do player do modelo; bulk, quantas vezes o peito dele é maior.
static func add_to(
	player: AnimationPlayer,
	skeleton: Skeleton3D,
	rig: Dictionary,
	clips: Dictionary,
	bulk: float = 1.0
) -> void:
	var maker: PoseClips = PoseClips.new()
	var library: AnimationLibrary = player.get_animation_library(&"")

	maker._study(skeleton, rig)
	maker._bulk = bulk
	maker._track_path = String(player.get_node(player.root_node).get_path_to(skeleton))

	for clip: StringName in clips:
		if library.has_animation(clip):
			library.remove_animation(clip)

		library.add_animation(clip, maker.make(clips[clip]))


func make(clip: Dictionary) -> Animation:
	var made: Animation = Animation.new()
	var frames: int = ceili(clip["seconds"] * FRAMES_PER_SECOND)
	var keys: Array = _full_keys(clip["keys"])
	var hips: int = _skeleton.find_bone(_words.find_key("hips") if _words else "hips")
	var tracks: Array = range(_skeleton.get_bone_count()).map(
		func(bone: int) -> int: return _track(made, Animation.TYPE_ROTATION_3D, bone)
	)
	var moved: Dictionary[int, int] = {hips: _track(made, Animation.TYPE_POSITION_3D, hips)}
	var root: int = _skeleton.find_bone("root")
	var swell_track: int = -1

	for bone: String in _rig.get("stretches", []):
		var arm: int = _skeleton.find_bone(bone)

		moved[arm] = _track(made, Animation.TYPE_POSITION_3D, arm)

	if keys[0][2].has("swell"):
		swell_track = _track(made, Animation.TYPE_SCALE_3D, root)

	_limits = clip.get("limits")
	made.length = clip["seconds"]
	made.loop_mode = Animation.LOOP_LINEAR if clip.get("loop", false) else Animation.LOOP_NONE

	for frame in frames + 1:
		var second: float = minf(frame / FRAMES_PER_SECOND, made.length)

		var pose: Dictionary = _pose_at(keys, second)

		_strike_pose(pose)

		if swell_track >= 0:
			var grown: Vector3 = _rest[root].basis.inverse() * (pose["swell"] as Vector3)

			made.scale_track_insert_key(swell_track, second, grown.abs())

		for bone in _posed.size():
			var local: Transform3D = _above(bone).affine_inverse() * _posed[bone]

			made.rotation_track_insert_key(
				tracks[bone], second, local.basis.get_rotation_quaternion()
			)

			if moved.has(bone):
				made.position_track_insert_key(moved[bone], second, local.origin)

	return made


## Onde fica cada osso (no espaço do modelo) na pose de agora: para os testes.
func spot_of(bone: String) -> Vector3:
	return _posed[_skeleton.find_bone(bone)].origin


func _study(skeleton: Skeleton3D, rig: Dictionary) -> void:
	_skeleton = skeleton
	_rig = rig

	for bone in skeleton.get_bone_count():
		_rest.append(skeleton.get_bone_global_rest(bone))

	_posed = _rest.duplicate()


func _track(clip: Animation, kind: Animation.TrackType, bone: int) -> int:
	var track: int = clip.add_track(kind)

	clip.track_set_path(track, NodePath("%s:%s" % [_track_path, _skeleton.get_bone_name(bone)]))

	return track


## Cada pose com tudo o que as de antes já diziam.
func _full_keys(keys: Array) -> Array:
	var known: Dictionary = {}
	var full: Array = []

	for key: Array in keys:
		for part: String in key[2]:
			if not known.has(part):
				# Quem só aparece numa pose adiante parte do repouso.
				for before: Array in full:
					before[2][part] = _at_rest(part)

			known[part] = key[2][part]

		full.append([key[0], key[1], known.duplicate()])

	return full


func _at_rest(part: String) -> Variant:
	var hands: Array = _rig.get("hands", [])
	var rest: Dictionary[String, Variant] = {
		"hand": _rig.get("grip"),
		"blade": _rig.get("blade"),
		"plane": ACROSS,
		"on_shaft": 0.0,
		"free": 0.0,
		"spin": 0.0,
		"swell": Vector3.ONE,
		"left": _rig.get("left", [0, 0, Vector3.ZERO])[2],
	}

	for arm: Array in hands:
		rest[arm[4]] = arm[2]

	return rest.get(part, Vector3.ZERO)


func _pose_at(keys: Array, second: float) -> Dictionary:
	var after: int = keys.find_custom(func(key: Array) -> bool: return key[0] >= second)
	var pose: Dictionary = {}
	var share: float

	if after <= 0:
		return keys[0 if after == 0 else -1][2]

	share = _eased(keys[after][1], inverse_lerp(keys[after - 1][0], keys[after][0], second))

	for part: String in keys[after][2]:
		var from: Variant = keys[after - 1][2][part]
		var to: Variant = keys[after][2][part]

		if part in ["blade", "plane", "top"]:
			pose[part] = (from as Vector3).normalized().slerp((to as Vector3).normalized(), share)
		else:
			pose[part] = lerp(from, to, share)

	return pose


static func _eased(way: String, share: float) -> float:
	match way:
		"in":
			return share * share * share
		"out":
			return 1.0 - pow(1.0 - share, 3.0)
		"line":
			return share

	return smoothstep(0.0, 1.0, share)


func _strike_pose(pose: Dictionary) -> void:
	for bone in _posed.size():
		_pose_bone(bone, pose)

	for leg: Array in _rig["legs"]:
		var foot: int = _skeleton.find_bone(leg[2])
		var goal: Vector3 = (
			_rest[foot].origin + pose.get(leg[2], Vector3.ZERO) + pose.get("root_at", Vector3.ZERO)
		)

		if _rig.has("hocks"):
			_wolf_leg(leg, foot, goal)
		else:
			_reach(
				_skeleton.find_bone(leg[0]),
				_skeleton.find_bone(leg[1]),
				foot,
				_rest[foot].origin,
				goal,
				leg[3]
			)
		_posed[foot] = Transform3D(_turn(pose, "@" + leg[2]) * _rest[foot].basis, goal)
		_carry(foot)

	if _rig.has("weapon") and pose.has("hand"):
		_wield(pose)

	for arm: Array in _rig.get("hands", []):
		if pose.has(GROUND + arm[4]):
			_plant(arm, pose[GROUND + arm[4]])
		elif pose.has(arm[4]):
			_hold_out(arm, pose[arm[4]])

	if pose.has("spin"):
		var turned: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(pose["spin"])))

		for bone in _posed.size():
			_posed[bone] = turned * _posed[bone]


## Só o lobo tem o quarto segmento. Resolve primeiro o pulso ou jarrete, depois
## o cotovelo ou joelho. O metatarso aponta à frente mesmo com a perna recolhida.
func _wolf_leg(leg: Array, foot: int, goal: Vector3) -> void:
	var upper: int = _skeleton.find_bone(leg[0])
	var lower: int = _skeleton.find_bone(leg[1])
	var ankle: int = _skeleton.get_bone_parent(foot)
	var rest: Vector3 = _rest[foot].origin - _rest[ankle].origin
	var line: Vector3 = (goal - _posed[upper].origin).normalized()
	var tilt: float = -18.0 if leg[3].z > 0 else -4.0
	var end: Vector3 = goal - line.rotated(Vector3.RIGHT, deg_to_rad(tilt)) * rest.length()

	_reach(upper, lower, ankle, _rest[ankle].origin, end, leg[3])
	_aim(ankle, rest, goal - _posed[ankle].origin)


func _hold_out(arm: Array, goal: Vector3) -> void:
	var chest: int = _skeleton.get_bone_parent(_skeleton.find_bone(arm[0]))
	var follow: Transform3D = _posed[chest] * _rest[chest].affine_inverse()

	_plant(arm, follow * goal, follow.basis * (arm[3] as Vector3))


## A mão num ponto contado do chão, e não do peito: a que ele finca para se puxar.
func _plant(arm: Array, goal: Vector3, bend: Vector3 = arm[3]) -> void:
	_reach(_skeleton.find_bone(arm[0]), _skeleton.find_bone(arm[1]), -1, arm[2], goal, bend)


func _pose_bone(bone: int, pose: Dictionary) -> void:
	var known: String = _skeleton.get_bone_name(bone)
	var called: String = _words.get(known, known)
	var above: int = _skeleton.get_bone_parent(bone)
	var carried: Transform3D = _rest[bone]

	if above >= 0:
		carried = _posed[above] * _rest[above].affine_inverse() * _rest[bone]

	if called == "hips":
		carried.origin = (
			_rest[bone].origin
			+ pose.get("hips_at", Vector3.ZERO)
			+ pose.get("root_at", Vector3.ZERO)
		)

	if called == "neck" and pose.has("@head") and _rig.has("head_free"):
		carried.basis = (
			_moved(above)
			* Basis(Quaternion.IDENTITY.slerp(_head_turn(pose, above), NECK_SHARE))
			* _rest[bone].basis
		)
	elif called == "head" and pose.has("@head") and _rig.has("head_free"):
		var chest: int = _skeleton.get_bone_parent(above)

		carried.basis = _moved(chest) * Basis(_head_turn(pose, chest)) * _rest[bone].basis
	elif pose.has(GROUND + called):
		carried.basis = _turn(pose, GROUND + called) * _rest[bone].basis
	elif above >= 0:
		carried.basis = (_moved(above) * _turn(pose, called) * _rest[bone].basis)

	_posed[bone] = carried


## O giro da cabeça contra o peito, sem passar do que o pescoço aguenta.
func _head_turn(pose: Dictionary, chest: int) -> Quaternion:
	var turn: Quaternion = (
		(_moved(chest).inverse() * _turn(pose, "@head")).get_rotation_quaternion()
	)
	var most: float = deg_to_rad(_rig["head_free"])

	return Quaternion.IDENTITY.slerp(turn, minf(most / maxf(turn.get_angle(), 0.001), 1.0))


## O giro do osso desde o repouso.
func _moved(bone: int) -> Basis:
	return _posed[bone].basis * _rest[bone].basis.inverse()


func _turn(pose: Dictionary, part: String) -> Basis:
	var degrees: Vector3 = pose.get(part, Vector3.ZERO)

	return Basis.from_euler(degrees * PI / 180.0)


## A mão da arma, a arma e a outra mão.
func _wield(pose: Dictionary) -> void:
	var arm: Array = _rig["weapon"]
	var hand: int = _skeleton.find_bone(arm[2])
	var chest: int = _skeleton.get_bone_parent(_skeleton.find_bone(arm[0]))
	var follow: Transform3D = _posed[chest] * _rest[chest].affine_inverse()
	var grip: Vector3 = follow * (pose["hand"] as Vector3)
	var way: Vector3 = follow.basis * (pose.get("blade", _rig["blade"]) as Vector3).normalized()

	if _limits != null:
		# Os adereços crescem a partir do peito, não do chão.
		var floor_y := _posed[chest].origin.y * (1.0 - 1.0 / _bulk)

		grip.y = maxf(grip.y, floor_y + _limits.wrist_height)
		way = _limits.direction(way, grip.y - floor_y)

	var plane: Vector3 = follow.basis * (pose.get("plane", ACROSS) as Vector3)
	var edge: Vector3 = follow.basis * pose["top"] if pose.has("top") else plane.cross(way)
	var held: Basis = _frame(way, edge) * _frame(_rig["blade"], _rig["edge"]).inverse()
	var wrist: Vector3 = grip - held * ((_rig["grip"] as Vector3) - _rest[hand].origin)

	_reach(
		_skeleton.find_bone(arm[0]),
		_skeleton.find_bone(arm[1]),
		hand,
		_rest[hand].origin,
		wrist,
		follow.basis * (arm[3] as Vector3)
	)
	_posed[hand] = Transform3D(held * _rest[hand].basis, _posed[hand].origin)
	grip = _posed[hand].origin + held * ((_rig["grip"] as Vector3) - _rest[hand].origin)
	_carry(hand)

	if pose.has("on_shaft") or pose.has("left"):
		var free: Vector3 = follow * (pose.get("left", _rig["left"][2]) as Vector3)

		_reach_left(
			(grip + way * (pose.get("on_shaft", 0.0) as float)).lerp(free, pose.get("free", 0.0)),
			follow.basis
		)


func _reach_left(goal: Vector3, follow: Basis) -> void:
	var arm: Array = _rig["left"]
	var upper: int = _skeleton.find_bone(arm[0])
	var lower: int = _skeleton.find_bone(arm[1])

	for attempt in SHIELD_LIFTS:
		var sunk: float

		_reach(upper, lower, -1, arm[2], goal, follow * (arm[3] as Vector3))
		sunk = _sunk_shield(lower)

		if sunk <= 0.0:
			break

		goal.y += sunk


## Quanto a borda de baixo do escudo passa do chão, com o braço como está.
func _sunk_shield(forearm: int) -> float:
	var shield: Array = _rig.get("shield", [])
	var held: Transform3D
	var way: Vector3
	var chest: float
	var lowest: float

	if shield.is_empty():
		return 0.0

	held = _posed[forearm] * _rest[forearm].affine_inverse()
	way = (held.basis * (shield[1] as Vector3)).normalized()

	chest = _posed[_skeleton.find_bone("chest")].origin.y
	lowest = (held * (shield[0] as Vector3)).y - (shield[2] as float) * sqrt(1.0 - way.y * way.y)

	return -(chest + (lowest - chest) * _bulk) / _bulk


static func _frame(way: Vector3, edge: Vector3) -> Basis:
	var ahead: Vector3 = way.normalized()
	var side: Vector3 = ahead.cross(edge).normalized()

	return Basis(side, side.cross(ahead), -ahead)


## Dois ossos levam a ponta (end, em repouso em tip) até goal, dobrando para o lado de bend.
func _reach(upper: int, lower: int, end: int, tip: Vector3, goal: Vector3, bend: Vector3) -> void:
	var start: Vector3 = _posed[upper].origin
	var first: float = _rest[upper].origin.distance_to(_rest[lower].origin)
	var second: float = _rest[lower].origin.distance_to(tip)
	var offset: Vector3 = goal - start

	# Braço de lodo não acaba: o osso de cima estica o que faltar.
	if _skeleton.get_bone_name(lower) in _rig.get("stretches", []):
		first = maxf(first, offset.length() / FULL_REACH - second)

	var long: float = clampf(
		offset.length(), absf(first - second) + 0.01, (first + second) * FULL_REACH
	)
	var ahead: Vector3 = offset.normalized()
	var aside: Vector3 = (bend - ahead * bend.dot(ahead)).normalized()
	var along: float = (first * first - second * second + long * long) / (2.0 * long)
	var joint: Vector3 = (
		start + ahead * along + aside * sqrt(maxf(first * first - along * along, 0.0))
	)

	_aim(upper, _rest[lower].origin - _rest[upper].origin, joint - start)
	_posed[lower].origin = joint
	_aim(lower, tip - _rest[lower].origin, start + ahead * long - joint)

	if end >= 0:
		_posed[end].origin = start + ahead * long


## Vira o osso do que ele já está até a direção pedida, sem torcer.
func _aim(bone: int, rest_way: Vector3, way: Vector3) -> void:
	var now: Vector3 = _moved(bone) * rest_way
	var turn: Quaternion = Quaternion(now.normalized(), way.normalized())

	_posed[bone].basis = Basis(turn) * _posed[bone].basis


## Os filhos do osso que mudou vão com ele.
func _carry(bone: int) -> void:
	for child in _skeleton.get_bone_children(bone):
		_posed[child] = _posed[bone] * _rest[bone].affine_inverse() * _rest[child]
		_carry(child)


func _above(bone: int) -> Transform3D:
	var above: int = _skeleton.get_bone_parent(bone)

	return _posed[above] if above >= 0 else Transform3D.IDENTITY
