class_name LockjawModel
extends Node3D
## O corpo do Lockjaw: o baú do kit do castelo, igual ao DungeonChest, com o que mora nele
## (tools_src/build_lockjaw.py): duas gengivas de dentes, a língua em gomos, dois olhos de haste, a
## barriga mole e seis pernas de duas partes. Sem AnimationPlayer: a boca, a língua e as pernas são
## conta em cima do relógio do golpe (CreatureArtist); o salto, o giro e o empinar são do ArtBody.
## Montado no _init para o corpo do bicho já achar as malhas (o clarão de quem apanha).

const MODEL: PackedScene = preload("res://art/creatures/lockjaw/lockjaw.glb")
## Do chão ao fundo da caixa, em pé.
const STAND: float = 0.5
const RISE_SECONDS: float = 0.28
const RIM: Vector3 = Vector3(0.0, 0.5, 0.0)
## A gengiva de cima, no espaço da tampa (a dobradiça é a origem).
const PALATE: Vector3 = Vector3(0.0, -0.01, 0.36)
const LEGS: int = 6
const HIP: Vector3 = Vector3(0.42, 0.04, 0.24)
const SPREAD: Array[float] = [-40.0, 0.0, 40.0]
const KNEE: Vector3 = Vector3(0.38, 0.2, 0.0)
const STRIDE: float = 11.0
## Quanto a boca abre (graus): em guarda, no auge do golpe, e a fresta da respiração.
const AJAR: float = 24.0
const GAPE: float = 78.0
const BREATH: float = 7.0
const BREATH_EVERY: float = 6.5
const BREATH_SECONDS: float = 1.9
## A boca abre nisto antes do acerto e fecha de uma vez no fim.
const OPENS_BEFORE: float = 0.34
const SNAP_SECONDS: float = 0.07
const LINKS: int = 8
const LINK_LONG: float = 0.2
## A língua sai e volta em torno do acerto.
const TONGUE_OUT: float = 0.13
const TONGUE_BACK: float = 0.32
const TONGUE_COIL: float = 0.34

static var _meshes: Dictionary[StringName, Mesh] = {}

var _creature: Creature
var _tactics: LockjawTactics
var _body: Node3D = Node3D.new()
var _lid: Node3D = Node3D.new()
var _gum_low: MeshInstance3D
var _gum_high: MeshInstance3D
var _belly: MeshInstance3D
var _eyes: Array[Node3D] = []
var _links: Array[Node3D] = []
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _seconds: float = 0.0
var _gait: float = 0.0
var _last_spot: Vector3
var _risen: float = 0.0
var _jaw: float = 0.0
var _dead: float = 0.0


func _init() -> void:
	var kit: DungeonKit = DungeonKit.of(LockjawTactics.KIT)

	add_child(_body)
	_put(kit.mesh_of("chest"), _body, Vector3.UP * STAND)
	_lid.position = Vector3.UP * STAND + DungeonChest.LID_SPOT
	_body.add_child(_lid)
	_put(kit.mesh_of("chest_lid"), _lid, Vector3.ZERO)
	_gum_low = _put(_piece(&"gum_low"), _body, Vector3.UP * STAND + RIM)
	_gum_high = _put(_piece(&"gum_high"), _lid, PALATE)
	_belly = _put(_piece(&"belly"), _body, Vector3.UP * STAND)

	for side in [-1.0, 1.0]:
		_eyes.append(_put(_piece(&"eye"), _body, Vector3(0.3 * side, STAND + 0.5, 0.1)))

	for index in LINKS:
		_links.append(_put(_piece(&"tip" if index == LINKS - 1 else &"link"), _body, Vector3.ZERO))

	for index in LEGS:
		var side: float = 1.0 if index < 3 else -1.0
		var joint: Node3D = Node3D.new()
		var knee: Node3D = Node3D.new()

		joint.position = Vector3(HIP.x * side, STAND + HIP.y, HIP.z * (1.0 - index % 3))
		knee.position = KNEE
		_body.add_child(joint)
		_put(_piece(&"thigh"), joint, Vector3.ZERO)
		joint.add_child(knee)
		_put(_piece(&"shin"), knee, Vector3.ZERO)
		_thighs.append(joint)
		_shins.append(knee)


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_tactics = _creature.tactics as LockjawTactics if _creature != null else null
	_seconds = randf() * BREATH_EVERY
	_last_spot = global_position
	pose(0.0)


func _process(delta: float) -> void:
	pose(delta)


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var moved: float = global_position.distance_to(_last_spot)
	var is_asleep: bool = _tactics != null and _tactics.is_asleep
	var is_shut: bool = _tactics != null and _tactics.is_shut()

	_last_spot = global_position
	_seconds += delta
	_gait += moved * STRIDE * 0.5 + delta * (1.5 if not is_asleep else 0.0)

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 3.0)

	_risen = move_toward(_risen, 0.0 if is_asleep or is_shut else 1.0, delta / RISE_SECONDS)
	_open(is_asleep, is_shut, delta)
	_stand()
	_reach()

	for index in LEGS:
		_bend(index)


## A boca: a fresta de quem dorme, fechada na madeira, ou aberta conforme o próximo acerto.
func _open(is_asleep: bool, is_shut: bool, delta: float) -> void:
	var wanted: float = AJAR + sin(_seconds * 3.1) * 5.0
	var swift: float = 14.0

	if is_asleep:
		wanted = BREATH * _breath()
		swift = 8.0
	elif is_shut:
		wanted = 0.0
		swift = 30.0
	elif _dead > 0.0 or _creature != null and _creature._stun > 0.0:
		wanted = GAPE * 0.8 + sin(_seconds * 17.0) * 6.0 * (1.0 - _dead)
	elif _is_acting():
		wanted = _bite_angle(_creature._artist._move, _creature._artist._clock)
		swift = 45.0

	_jaw = lerpf(_jaw, wanted, minf(delta * swift, 1.0))
	_lid.rotation_degrees.x = -_jaw


## De quando em quando, um suspiro: 0 fechado, 1 a fresta inteira.
func _breath() -> float:
	return sin(clampf(fmod(_seconds, BREATH_EVERY) / BREATH_SECONDS, 0.0, 1.0) * PI)


## Escancara antes de cada acerto e bate os dentes nele; com a língua fora, fica aberta.
func _bite_angle(move: Dictionary, clock: float) -> float:
	for strike: Vector4 in move.get("strikes", []):
		if move.has("tongue") and absf(clock - strike.x) < TONGUE_BACK:
			return GAPE * 0.75

		if clock < strike.x - SNAP_SECONDS:
			return lerpf(AJAR, GAPE, smoothstep(strike.x - OPENS_BEFORE, strike.x - 0.12, clock))

		if clock < strike.x + 0.1:
			return 0.0

	return AJAR


## Em pé sobre as pernas ou pousado no chão; os dentes, os olhos e a barriga crescem com isso.
func _stand() -> void:
	var up: float = smoothstep(0.0, 1.0, _risen)
	var peek: float = maxf(up, clampf(_jaw / BREATH, 0.0, 1.0) * 0.55)
	var sag: float = sin(_gait * 2.0) * 0.02 * up

	_body.position.y = -STAND * (1.0 - up) + sag - _dead * STAND * 0.8
	_body.rotation.z = sin(_gait) * 0.03 * up + _dead * 0.12
	_gum_low.scale = Vector3(1.0, maxf(up, 0.05), 1.0)
	_gum_high.scale = _gum_low.scale
	_belly.visible = up > 0.05
	_belly.scale = Vector3(1.0, maxf(up, 0.05) * (1.0 + 0.08 * sin(_seconds * 4.0)), 1.0)

	for index in 2:
		var side: float = -1.0 if index == 0 else 1.0

		_eyes[index].visible = peek > 0.05
		_eyes[index].scale = Vector3.ONE * lerpf(0.55, 1.0, up)
		_eyes[index].position = Vector3(
			lerpf(0.34, 0.5, up) * side, STAND + lerpf(0.46, 0.52, up), lerpf(0.3, 0.33, up)
		)
		_eyes[index].rotation = Vector3(
			0.1 * up, sin(_seconds * 1.7 + index) * 0.3, -side * 0.6 * up
		)


## A língua: enrolada na boca, para fora no acerto, em arco quando gira.
func _reach() -> void:
	var out: float = 0.0
	var is_seen: bool = _jaw > AJAR * 0.6 and _risen > 0.5
	var move: Dictionary = _creature._artist._move if _is_acting() else {}
	var long: float = TONGUE_COIL

	if move.has("tongue"):
		out = _tongue_share(move, _creature._artist._clock)
		long = lerpf(TONGUE_COIL, move["tongue"], out)

	for index in LINKS:
		var share: float = float(index) / (LINKS - 1)
		var wave: float = sin(_seconds * 9.0 - share * 5.0)
		var link: Node3D = _links[index]

		link.visible = is_seen
		link.position = Vector3(
			wave * lerpf(0.05, 0.09 * out, out) * share,
			STAND + 0.56 + sin(share * PI) * lerpf(0.05, 0.16, out) - share * lerpf(0.1, 0.05, out),
			0.05 + share * long
		)
		link.rotation = Vector3(0.0, wave * 0.3 * share, 0.0)
		link.scale = Vector3(
			lerpf(1.0, 0.55, share), 1.0, maxf(long / (LINKS - 1) / LINK_LONG * 1.25, 0.6)
		)


## 0 na boca, 1 toda fora.
func _tongue_share(move: Dictionary, clock: float) -> float:
	var out: float = 0.0
	var spin: Vector3 = move.get("spin", Vector3.ZERO)

	for strike: Vector4 in move["strikes"]:
		out = maxf(out, smoothstep(strike.x - TONGUE_OUT, strike.x, clock))

		if clock > strike.x:
			out = 1.0 - smoothstep(strike.x + 0.05, strike.x + TONGUE_BACK, clock)

	if spin.y > 0.0:
		out = maxf(out, smoothstep(spin.x, spin.x + 0.12, clock))
		out *= 1.0 - smoothstep(spin.y, spin.y + 0.2, clock)

	return out


## Três de cada lado, em contratempo; pousado, dobram-se debaixo da caixa.
func _bend(index: int) -> void:
	var side: float = 1.0 if index < 3 else -1.0
	var phase: float = _gait + (index % 3) * PI + (0.0 if side > 0.0 else PI)
	var lift: float = maxf(sin(phase), 0.0) * 0.32
	var swing: float = cos(phase) * 0.28
	var turn: float = deg_to_rad(SPREAD[index % 3]) * side
	var up: float = smoothstep(0.0, 1.0, _risen)
	var is_flying: bool = _is_acting() and _creature._body._lift.position.y > 0.25
	var fold: float = -0.5 if is_flying else 0.0

	lift = lerpf(1.0, 0.55 if is_flying else lift, up) - _dead * 0.5
	_thighs[index].visible = up > 0.05
	_thighs[index].basis = (
		Basis(Vector3.UP, (0.0 if side > 0.0 else PI) + turn + swing)
		* Basis(Vector3.BACK, lift)
		* Basis.from_scale(Vector3.ONE * maxf(up, 0.05))
	)
	_shins[index].basis = Basis(Vector3.BACK, -fold - lift * 0.6 + _dead * 0.9)


func _is_acting() -> bool:
	return _creature != null and _creature._artist != null and _creature._artist.is_busy()


static func _piece(piece: StringName) -> Mesh:
	if _meshes.is_empty():
		var source: Node = MODEL.instantiate()

		TowerRoc.paint(source)

		for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			_meshes[StringName(mesh.name)] = mesh.mesh

		source.free()

	return _meshes[piece]


static func _put(mesh: Mesh, parent: Node3D, spot: Vector3) -> MeshInstance3D:
	var shown: MeshInstance3D = MeshInstance3D.new()

	shown.mesh = mesh
	shown.position = spot
	parent.add_child(shown)

	return shown
