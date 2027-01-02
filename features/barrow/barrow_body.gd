class_name BarrowBody
extends Node3D
## O corpo da Old Barrow: as peças de art/old_barrow (tools_src/build_old_barrow.py) penduradas nas
## juntas e postas em pose pelo passo (BarrowGait). O tronco (hull) é um corpo só que carrega quem
## está em cima; as patas vivem no mundo, cada uma plantada no seu ponto da estrada. Eixos do
## tronco: +z é a frente dela e y 0 o chão quando está de pé. Medidas do modelo e poses: números do
## Claude, dono não escolheu.

const PART_PATH: String = "res://art/old_barrow/%s.gltf"
## Deitada, a barriga encosta no chão; andando, vai um pouco agachada.
const SIT_DROP: float = 4.6
const WALK_CROUCH: float = 0.6
const BOB: float = 0.16
const ROLL: float = 0.022
const HEAD_JOINT: Vector3 = Vector3(0.0, 5.35, 19.4)
## Deitada, o pescoço ergue a cabeça: o queixo fica no chão, não enterrado.
const HEAD_LIFT: float = 2.5
const HEAD_TILT: float = 0.14
const JAW_JOINT: Vector3 = Vector3(0.0, -0.75, 0.9)
const EYE_JOINT: Vector3 = Vector3(1.2, 0.52, 2.5)
## Até onde a cabeça vira para olhar alguém, e a pressa dela.
const LOOK_LIMIT: float = 0.45
const LOOK_SPEED: float = 0.7
const LOOK_REACH: float = 60.0
## Anéis do pescoço: lugar e tamanho.
const NECK: Array[Vector4] = [
	Vector4(0.0, 6.2, 14.4, 1.0), Vector4(0.0, 6.0, 16.2, 0.94), Vector4(0.0, 5.7, 17.9, 0.88)
]
const TAIL_JOINT: Vector3 = Vector3(0.0, 9.3, -17.4)
const TAIL_RINGS: int = 7
const TAIL_STEP: float = 2.0
const TAIL_DROOP: float = 0.22
const TAIL_SWAY: float = 0.05
## Deitada, a cauda vira a rampa: do pé da escada até o chão, reta.
const RAMP_TOP: Vector3 = Vector3(0.0, 9.3, -19.0)
const RAMP_SLOPE: float = 0.36
const LIDS_AWAKE: float = -0.35
const LIDS_SHUT: float = 1.15
## Quanto os mastros, cordas e bandeirinhas sobem acima do modelo original para não tapar a câmera.
const BUNTING_LIFT: float = 1.1
const BUNTING_LOW_Y: float = 18.8
const BUNTING_FULL_Y: float = 19.5
const BUNTING_FADE_MIN: float = 1.4
const BUNTING_FADE_MAX: float = 3.2
## Folga abaixo das tábuas da escada traseira e do patamar ao rebaixar o casco.
const SHELL_STAIR_CLEARANCE: float = 0.24
const SHELL_LANDING_CLEARANCE: float = 0.22
const SHELL_CARVE_FEATHER: float = 0.9

var hull: BarrowHide = BarrowHide.new()
var stride: float = BarrowGait.STRIDE
## Onde cada pata está agora (a sola, no mundo).
var soles: Dictionary[BarrowGait.Leg, Vector3] = {}

var _ramp: CollisionShape3D
var _uppers: Dictionary[BarrowGait.Leg, Node3D] = {}
var _lowers: Dictionary[BarrowGait.Leg, Node3D] = {}
var _feet: Dictionary[BarrowGait.Leg, AnimatableBody3D] = {}
var _neck: Array[Node3D] = []
var _head: Node3D
var _jaw: Node3D
var _lids: Array[Node3D] = []
var _tail: Array[Node3D] = []
var _tail_planks: Array[Node3D] = []
var _tail_rest_sit: float = NAN
var _tail_rest_turn: float = NAN
var _look: float = 0.0
var _seconds: float = 0.0
var _startle: float = 0.0


func _init() -> void:
	name = "Body"
	hull.name = "Hull"
	hull.sync_to_physics = false
	add_child(hull)
	hull.add_child(_carved_shell())
	hull.add_child(_part("belly"))
	hull.add_child(_raised_deck())
	_hang_neck_and_head()
	_hang_tail()

	for leg: BarrowGait.Leg in BarrowGait.HIPS:
		_hang_leg(leg)

	BarrowHull.shape(hull)
	_ramp = BarrowHull.ramp(RAMP_TOP, RAMP_SLOPE, SIT_DROP)
	hull.add_child(_ramp)


## A pose inteira. stand é o tronco no nível do chão (o meio dela, com rumo e ladeira), foot_of dá
## a sola de cada pata: (Leg, passo inteiro) -> Transform3D plantado no chão.
func pose(
	stand: Transform3D, moment: BarrowTimetable.Moment, pace: float, foot_of: Callable
) -> void:
	var turn: float = moment.travelled / stride * TAU
	var drop: float = SIT_DROP * moment.sit + WALK_CROUCH * pace
	var sway: Basis = Basis(Vector3.BACK, ROLL * pace * sin(turn))
	var lift: float = BOB * pace * cos(turn * 2.0) - drop

	var placed: Transform3D = Transform3D(stand.basis * sway, stand.origin + Vector3.UP * lift)

	# Reassentar o casco imóvel também sujaria a transformação de toda a feira.
	# Igualdade exata: se o chão ceder enquanto ela repousa, o convés desce com ele.
	if pace != 0.0 or hull.global_transform != placed:
		hull.global_transform = placed
	var ramp_closed: bool = moment.sit < 0.98
	if _ramp.disabled != ramp_closed:
		_ramp.disabled = ramp_closed

	for leg: BarrowGait.Leg in BarrowGait.HIPS:
		_pose_leg(leg, moment.travelled, pace, foot_of)

	_pose_tail(moment.sit, pace, turn)


## A cara: pisca, olha para quem está na frente, mastiga deitada e dorme de noite.
func live(delta: float, moment: BarrowTimetable.Moment, watched: Vector3, is_night: bool) -> void:
	var local: Vector3 = hull.global_transform.affine_inverse() * watched - HEAD_JOINT
	var is_seen: bool = local.z > 1.0 and local.length() < LOOK_REACH
	var wanted: float = clampf(atan2(local.x, local.z), -LOOK_LIMIT, LOOK_LIMIT) if is_seen else 0.0
	var is_asleep: bool = is_night and moment.sit > 0.9
	var blink: float = smoothstep(0.96, 0.98, fposmod(_seconds * 0.17, 1.0))
	var lids: float = lerpf(LIDS_AWAKE, LIDS_SHUT, maxf(blink, float(is_asleep)))
	var breath: float = sin(_seconds * 0.9)
	var head_at: Vector3 = HEAD_JOINT + Vector3.UP * (HEAD_LIFT * moment.sit + 0.08 * breath)

	_seconds += delta
	_startle = maxf(_startle - delta * 0.5, 0.0)
	_look = move_toward(_look, wanted, LOOK_SPEED * delta)
	_head.transform = Transform3D(
		Basis.from_euler(Vector3(HEAD_TILT - 0.02 * breath - 0.18 * _startle, _look, 0.0)), head_at
	)
	_jaw.rotation.x = 0.05 + 0.06 * moment.sit * (1.0 + sin(_seconds * 1.6)) + 0.35 * _startle

	for lid in _lids:
		lid.rotation.x = lerpf(lids, LIDS_AWAKE - 0.35, _startle)

	for index in _neck.size():
		var ring: Vector4 = NECK[index]
		var share: float = (index + 1.0) / (_neck.size() + 1.0)

		_neck[index].position = Vector3(ring.x, ring.y + (head_at.y - HEAD_JOINT.y) * share, ring.z)
		_neck[index].rotation = Vector3(
			0.1 + 0.06 * index - 0.3 * moment.sit * share, _look * share, 0.0
		)


## Levou uma pancada: arregala o olho, ergue a cabeça e abre a boca.
func startle() -> void:
	_startle = 1.0


func head() -> Node3D:
	return _head


func _pose_leg(leg: BarrowGait.Leg, travelled: float, pace: float, foot_of: Callable) -> void:
	var step: Vector2 = BarrowGait.step_at(leg, travelled, stride)
	var sole: Transform3D = foot_of.call(leg, step.x)
	var ahead: Vector3 = hull.global_basis.z
	var ankle: Vector3
	var hip: Vector3
	var knee: Vector3

	if step.y > 0.0:
		sole = sole.interpolate_with(foot_of.call(leg, step.x + 1.0), smoothstep(0.0, 1.0, step.y))
		sole.origin.y += BarrowGait.LIFT * pace * sin(step.y * PI)

	soles[leg] = sole.origin
	ankle = sole.origin + Vector3.UP * BarrowGait.ANKLE_HEIGHT
	hip = BarrowGait.slid_hip(hull.global_transform * BarrowGait.HIPS[leg], ankle)
	knee = BarrowGait.knee_of(
		hip,
		ankle,
		ahead * BarrowGait.BENDS[leg] + hull.global_basis.x * signf(BarrowGait.HIPS[leg].x) * 0.35
	)
	_uppers[leg].global_transform = BarrowGait.bone(hip, knee, ahead)
	_lowers[leg].global_transform = BarrowGait.bone(knee, ankle, ahead)
	_feet[leg].global_transform = Transform3D(
		sole.basis * Basis(Vector3.RIGHT, 0.45 * pace * sin(step.y * PI)), ankle
	)


## De pé a cauda pende e balança com o passo; deitada, os anéis fazem uma linha só até o chão.
func _pose_tail(sit: float, pace: float, turn: float) -> void:
	# Anéis e piso da rampa são locais ao casco. Mesmo que o chão ceda, o
	# movimento do pai já os leva; só mudam de pose se algum parâmetro mudar.
	if pace == 0.0:
		if _tail_rest_sit == sit and _tail_rest_turn == turn:
			return
		_tail_rest_sit = sit
		_tail_rest_turn = turn
	else:
		_tail_rest_sit = NAN

	var at: Transform3D = Transform3D(Basis.IDENTITY, TAIL_JOINT)

	for index in _tail.size():
		# O primeiro anel é reto (sai do casco); o segundo quebra para baixo e leva os outros.
		var pitch: float = lerpf(TAIL_DROOP, RAMP_SLOPE, sit) if index == 1 else 0.0
		var yaw: float = TAIL_SWAY * (1.0 - sit) * (0.25 + pace) * sin(turn - index * 0.7)
		var scale_across: float = 2.0 - 0.2 * index

		at.basis = at.basis * Basis.from_euler(Vector3(-pitch, yaw, 0.0))
		_tail[index].transform = at.scaled_local(
			Vector3.ONE * scale_across if index < TAIL_RINGS else Vector3.ONE
		)
		_tail_planks[index].transform = at
		at.origin -= at.basis.z * TAIL_STEP


func _hang_leg(leg: BarrowGait.Leg) -> void:
	var foot: AnimatableBody3D = AnimatableBody3D.new()

	_uppers[leg] = _part("leg_upper")
	_lowers[leg] = _part("leg_lower")
	_feet[leg] = foot
	foot.sync_to_physics = false
	foot.add_child(_part("foot"))
	foot.add_child(BarrowHull.pillar())
	add_child(_uppers[leg])
	add_child(_lowers[leg])
	add_child(foot)


func _hang_neck_and_head() -> void:
	for ring in NECK:
		var part: Node3D = _part("neck")

		part.scale = Vector3.ONE * ring.w
		_neck.append(part)
		hull.add_child(part)

	_head = _part("head")
	_jaw = _part("jaw")
	_jaw.position = JAW_JOINT
	_head.add_child(_jaw)

	for side: float in [-1.0, 1.0]:
		var lid: Node3D = _part("lid")

		lid.position = EYE_JOINT * Vector3(side, 1.0, 1.0)
		_lids.append(lid)
		_head.add_child(lid)

	hull.add_child(_head)


func _hang_tail() -> void:
	for index in TAIL_RINGS + 1:
		var planks: Node3D = _part("tail_steps")

		_tail.append(_part("tail" if index < TAIL_RINGS else "tail_club"))
		_tail_planks.append(planks)
		hull.add_child(_tail.back())
		hull.add_child(planks)


static func _part(part_name: String) -> Node3D:
	return (load(PART_PATH % part_name) as PackedScene).instantiate()


## Altura máxima do casco (no tronco) sob a escada traseira superior e o patamar, com transição
## suave fora deles; devolve INF onde o casco fica intacto.
static func carved_shell_y(point: Vector3) -> float:
	var y: float = point.y
	# Escada traseira superior: (0, 16.9, -6.75) -> (0, 13.2, -11.9), largura 2.1 m.
	var stair_dx: float = maxf(absf(point.x) - 1.25, 0.0)
	var stair_dz: float = maxf(maxf(-12.1 - point.z, point.z - (-6.7)), 0.0)
	var stair_dist: float = sqrt(stair_dx * stair_dx + stair_dz * stair_dz)

	if stair_dist < SHELL_CARVE_FEATHER:
		var share: float = clampf((point.z - (-6.75)) / (-11.9 - (-6.75)), 0.0, 1.0)
		var ceil_y: float = lerpf(BarrowHull.DECK_Y - 0.1, BarrowHull.LANDING_Y, share) - SHELL_STAIR_CLEARANCE
		var blend: float = 1.0 - smoothstep(0.0, SHELL_CARVE_FEATHER, stair_dist)

		y = lerpf(y, minf(y, ceil_y), blend)

	# Patamar traseiro: x em [-3.15..6.75], z em [-14.15..-11.85], piso em LANDING_Y (13.2).
	var land_dx: float = maxf(maxf(-3.15 - point.x, point.x - 6.75), 0.0)
	var land_dz: float = maxf(maxf(-14.15 - point.z, point.z - (-11.85)), 0.0)
	var land_feather: float = 0.5 if point.z > -11.85 and point.x > 1.3 else SHELL_CARVE_FEATHER
	var land_dist: float = sqrt(land_dx * land_dx + land_dz * land_dz)

	if land_dist < land_feather:
		var ceil_y: float = BarrowHull.LANDING_Y - SHELL_LANDING_CLEARANCE
		var blend: float = 1.0 - smoothstep(0.0, land_feather, land_dist)

		y = lerpf(y, minf(y, ceil_y), blend)

	return y


## Rebaixa suavemente o casco debaixo da escada traseira superior e do patamar para que terra e
## placas ósseas não atravessem os degraus nem o piso.
static func _carved_shell() -> Node3D:
	var shell: Node3D = _part("shell")

	for part: MeshInstance3D in shell.find_children("*", "MeshInstance3D", true, false):
		var source: Mesh = part.mesh

		if source == null:
			continue

		var carved: ArrayMesh = ArrayMesh.new()

		for surface in source.get_surface_count():
			var arrays: Array = source.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]

			for index in vertices.size():
				var point: Vector3 = vertices[index]
				var next_y: float = carved_shell_y(point)

				if next_y < point.y:
					vertices[index] = Vector3(point.x, next_y, point.z)

			arrays[Mesh.ARRAY_VERTEX] = vertices
			carved.add_surface_from_arrays(
				Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, source.surface_get_format(surface)
			)
			carved.surface_set_material(surface, source.surface_get_material(surface))

		part.mesh = carved

	return shell


## Sobe os mastros, cordas e bandeirinhas do convés (vértices acima de BUNTING_LOW_Y) para a câmera
## passar livre por baixo sem perder nenhuma bandeirinha. Se o .gltf já foi reconstruído alto, não
## mexe duas vezes.
static func _raised_deck() -> Node3D:
	var deck: Node3D = _part("deck")

	for part: MeshInstance3D in deck.find_children("*", "MeshInstance3D", true, false):
		var source: Mesh = part.mesh

		if source == null or source.get_aabb().end.y > 22.0:
			continue

		var lifted: ArrayMesh = ArrayMesh.new()

		for surface in source.get_surface_count():
			var arrays: Array = source.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var changed: bool = false

			for index in vertices.size():
				var point: Vector3 = vertices[index]

				if point.y > BUNTING_LOW_Y:
					var share: float = 1.0 if point.y >= BUNTING_FULL_Y else 0.5

					vertices[index] = point + Vector3.UP * (BUNTING_LIFT * share)
					changed = true

			if changed:
				arrays[Mesh.ARRAY_VERTEX] = vertices

			var mat: Material = source.surface_get_material(surface)

			if mat is BaseMaterial3D and mat.resource_name == "M_barrow_cloth":
				var faded: BaseMaterial3D = mat.duplicate() as BaseMaterial3D

				faded.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				faded.distance_fade_min_distance = BUNTING_FADE_MIN
				faded.distance_fade_max_distance = BUNTING_FADE_MAX
				mat = faded

			lifted.add_surface_from_arrays(
				Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, source.surface_get_format(surface)
			)
			lifted.surface_set_material(surface, mat)

		part.mesh = lifted

	return deck
