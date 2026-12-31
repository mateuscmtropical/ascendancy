class_name LakeSleeper
extends Node3D
## A companheira da Old Barrow. A ilha do Grande Lago é o casco dela: dorme há séculos debaixo do
## elo caído, com a cabeça para fora da água na ponta norte, onde de longe parece uma rocha.
## Quem passa perto da cara dela vê um olho abrir, olhar e fechar. É a cabeça da Old Barrow
## (tools_src/build_old_barrow.py) no tamanho da ilha. Referência: a tartaruga que era uma ilha, em
## Zelda Majora's Mask.
##
## Vencido o chefe do andar, a âncora está solta (docs/review/andar1_completo.md, §6.4): na primeira
## vez em que alguém volta ao lago ela ergue a cabeça da água, abre os olhos de vez e chama, e de
## longe a Old Barrow responde. Daí em diante fica acordada: segue com a cara quem chega perto e,
## sem ninguém, olha para onde a companheira anda. "Restaurar mundo" a põe para dormir de novo.
## Números do Claude.

signal woke
## Ergueu-se (rise) e o chamado dela saiu (called).
signal rose
signal called

const PARTS: String = "res://art/old_barrow/%s.gltf"
const SIZE: float = 5.0
const JAW: Vector3 = Vector3(0.0, -0.75, 0.9)
const EYE: Vector3 = Vector3(1.2, 0.52, 2.5)
## Anéis do pescoço, da cabeça para dentro da ilha: quanto para trás, para baixo e o tamanho.
const NECK: Array[Vector3] = [
	Vector3(2.0, 0.3, 0.92), Vector3(4.2, 0.9, 1.0), Vector3(6.6, 1.9, 1.06)
]
const SHUT: float = 1.15
const OPEN: float = -0.1
## A que distância do meio da cara o olho abre, e longe de quanto ela volta a poder abrir.
const STIRS: float = 62.0
const FORGETS: float = 150.0
const OPEN_SECONDS: float = 2.6
const LOOK_SECONDS: float = 6.0
const SECTION: String = "drowned_link"
const KEY: String = "awake"
const JAILER: StringName = &"floor_boss"
## Acordada, nas unidades dela: onde a cabeça fica e por onde o pescoço sai da ilha.
const RISEN: Vector3 = Vector3(0.0, 2.7, 1.8)
const ROOT: Vector3 = Vector3(0.0, -2.9, -7.4)
const RINGS: int = 6
const RING_SIZE: Vector2 = Vector2(0.92, 1.14)
## Quanto os dois puxadores da curva do pescoço saem da ilha e da nuca.
const BEND: Vector2 = Vector2(4.6, 3.4)
const RISE_SECONDS: float = 13.0
## De quanto em quanto tempo olha se a âncora foi solta, e de que distância isso acontece.
const WATCH_SECONDS: float = 2.5
const RISES_FROM: float = 620.0
const TREMOR: float = 0.6
const TREMORS: int = 5
const CALL_SOUND: AudioStream = preload("res://art/audio/creatures/cow_moo.tres")
const CALL_PITCH: float = 0.24
const CALL_SECONDS: float = 5.0
const CALL_GAP: Vector2 = Vector2(150.0, 260.0)
const JAW_SHUT: float = 0.05
const JAW_OPEN: float = 0.5
const GAZES_FROM: float = 230.0
const GAZE_YAW: float = 0.75
const GAZE_PITCH: Vector2 = Vector2(-0.12, 0.34)
const GAZE_RATE: float = 0.7
const BREATH: float = 0.05
const BLINK_GAP: Vector2 = Vector2(5.0, 12.0)
const BLINK_SECONDS: float = 0.9
const SPRAY_DROP: float = 25.0
const SPRAYS: Array[Vector3] = [
	Vector3(-1.5, -0.5, 0.4),
	Vector3(1.5, -0.5, 0.4),
	Vector3(0.0, -0.5, 2.9),
	Vector3(0.0, -0.5, -2.0)
]

var lids: Array[Node3D] = []
var rings: Array[Node3D] = []
var head: Node3D = Node3D.new()
var is_stirring: bool = false
## Acordada de vez; risen vai de 0 (a cara na água) a 1 (a cabeça erguida).
var is_awake: bool = false
var risen: float = 0.0:
	set = _set_risen
## Onde a companheira está agora no mundo; sem ninguém, olha em frente.
var mate: Callable

var _listener: Node3D
var _can_wake: bool = true
var _jaw: Node3D
var _gaze: Vector2 = Vector2.ZERO
var _watch: float = 0.0
var _seconds: float = 0.0
var _until_blink: float = BLINK_GAP.x
var _until_call: float = CALL_GAP.x


func _init(listener: Node3D) -> void:
	name = "Sleeper"
	_listener = listener
	scale = Vector3.ONE * SIZE
	add_child(head)
	head.name = "Head"
	_hang("head", head)
	_jaw = _hang("jaw", head)
	_jaw.position = JAW
	_jaw.rotation.x = JAW_SHUT

	for side: float in [-1.0, 1.0]:
		var lid: Node3D = _hang("lid", head)

		lid.position = EYE * Vector3(side, 1.0, 1.0)
		lid.rotation.x = SHUT
		lids.append(lid)

	for index in RINGS:
		rings.append(_hang("neck", self, _ring_size(index)))

	is_awake = was_awake() and BossLedger.is_defeated(JAILER)
	risen = 1.0 if is_awake else 0.0

	if is_awake:
		_open_lids(OPEN)


static func was_awake() -> bool:
	var file: ConfigFile = ConfigFile.new()

	return file.load(BossLedger.path) == OK and file.get_value(SECTION, KEY, false)


func _process(delta: float) -> void:
	var away: float = _listener.global_position.distance_to(global_position)

	if is_awake:
		_live(delta, away)

		return

	_watch -= delta

	if _watch <= 0.0 and away < RISES_FROM:
		_watch = WATCH_SECONDS

		if BossLedger.is_defeated(JAILER):
			rise()

			return

	if away > FORGETS:
		_can_wake = true
	elif _can_wake and not is_stirring and away < STIRS and _is_before_the_face():
		stir()


## A âncora se soltou: a água treme, a cabeça sobe, os olhos abrem de vez e ela chama.
func rise() -> void:
	var motion: Tween = create_tween()

	is_awake = true
	is_stirring = true
	_keep()
	rose.emit()
	_spray()

	for index in TREMORS:
		get_tree().create_timer(RISE_SECONDS * index / TREMORS).timeout.connect(_tremble)

	motion.tween_property(self, "risen", 1.0, RISE_SECONDS).set_trans(Tween.TRANS_SINE)
	motion.tween_method(_open_lids, SHUT, OPEN, OPEN_SECONDS)
	motion.tween_interval(1.2)
	motion.tween_callback(bellow)
	motion.tween_callback(func() -> void: is_stirring = false)


## A boca abre e o chamado sai, grave; quem o ouve responde (DrownedLink).
func bellow() -> void:
	var motion: Tween = create_tween()
	var voice: AudioStreamPlayer3D = Destruction.play_sound_at(
		CALL_SOUND, head.global_position, 90.0, self
	)

	_until_call = randf_range(CALL_GAP.x, CALL_GAP.y)
	voice.pitch_scale = CALL_PITCH
	voice.unit_size = 60.0
	motion.tween_property(_jaw, "rotation:x", JAW_OPEN, 0.9).set_trans(Tween.TRANS_SINE)
	motion.tween_interval(CALL_SECONDS - 2.6)
	motion.tween_property(_jaw, "rotation:x", JAW_SHUT, 1.7).set_trans(Tween.TRANS_SINE)
	called.emit()


## Respira, pisca, chama de vez em quando e segue alguém com a cara.
func _live(delta: float, away: float) -> void:
	var goal: Vector2 = Vector2.ZERO

	_seconds += delta

	if is_stirring:
		if risen >= 1.0:
			_pose()
		return

	if away < GAZES_FROM:
		goal = _gaze_at(_listener.global_position)
	elif mate.is_valid():
		goal = _gaze_at(mate.call())

	_gaze = _gaze.lerp(goal, 1.0 - exp(-GAZE_RATE * delta))
	_pose()
	_until_blink -= delta
	_until_call -= delta

	if _until_blink < 0.0:
		_until_blink = randf_range(BLINK_GAP.x, BLINK_GAP.y)
		_blink()

	if _until_call < 0.0 and away < RISES_FROM:
		bellow()


## Para onde virar a cara (giro, inclinação) para olhar um ponto do mundo, até onde o pescoço deixa.
func _gaze_at(point: Vector3) -> Vector2:
	var toward: Vector3 = to_local(point) - RISEN
	var flat: float = Vector2(toward.x, toward.z).length()

	return Vector2(
		clampf(atan2(toward.x, toward.z), -GAZE_YAW, GAZE_YAW),
		clampf(atan2(-toward.y, flat), GAZE_PITCH.x, GAZE_PITCH.y)
	)


func _set_risen(value: float) -> void:
	risen = value
	_pose()


## Cabeça e pescoço entre dormindo (deitados na água, como sempre) e erguidos numa curva só.
func _pose() -> void:
	var breath: float = sin(_seconds * 0.7) * BREATH * risen
	# Worm, 5–7,5 s. O arco se forma na base e a nuca sai da água
	# por último. Ao chamar, ergue a boca junto com a abertura do maxilar.
	var arch := sin(PI * risen)
	var call := smoothstep(JAW_SHUT, JAW_OPEN, _jaw.rotation.x) * risen
	var turn := Basis.from_euler(Vector3(_gaze.y * risen - 0.16 * call, _gaze.x * risen, 0))

	var up := RISEN + Vector3(0.0, breath + 0.25 * call, -0.46 * arch - 0.12 * call)

	head.transform = Transform3D(turn, Vector3.ZERO.lerp(up, risen))

	for index in rings.size():
		var share: float = (index + 0.55) / RINGS
		var laid: Vector3 = _laid_at(index)
		var raised: Transform3D = _along(share, up, turn)
		# Nenhum atraso residual nas duas poses de repouso.
		var lift := risen + 0.14 * arch * share
		var lean: Quaternion = Quaternion.IDENTITY.slerp(
			raised.basis.get_rotation_quaternion(), lift
		)

		rings[index].transform = Transform3D(Basis(lean), laid.lerp(raised.origin, lift))


static func _ring_size(index: int) -> float:
	return NECK[index].z if index < NECK.size() else lerpf(RING_SIZE.x, RING_SIZE.y, 1.0)


## Dormindo, os três primeiros anéis são os de sempre e os outros esperam dentro da ilha.
static func _laid_at(index: int) -> Vector3:
	var last: Vector3 = NECK[-1]
	var beyond: int = index - NECK.size() + 1

	if index < NECK.size():
		return Vector3(0.0, -NECK[index].y, -NECK[index].x)

	return Vector3(0.0, -last.y - 0.9 * beyond, -last.x - 0.9 * beyond)


## A curva do pescoço, da nuca (0) à ilha (1), com o anel olhando para a cabeça.
static func _along(share: float, nape: Vector3, turn: Basis) -> Transform3D:
	var from_nape: Vector3 = nape - turn.z * BEND.y
	var from_root: Vector3 = ROOT + Vector3(0.0, 0.62, 0.78) * BEND.x
	var at: Vector3 = nape.bezier_interpolate(from_nape, from_root, ROOT, share)
	var way: Vector3 = -nape.bezier_derivative(from_nape, from_root, ROOT, share)

	return Transform3D(Basis.looking_at(way, Vector3.UP, true), at)


func _open_lids(angle: float) -> void:
	for lid in lids:
		lid.rotation.x = angle


func _blink() -> void:
	var motion: Tween = create_tween()

	motion.tween_method(_open_lids, OPEN, SHUT, BLINK_SECONDS * 0.4)
	motion.tween_method(_open_lids, SHUT, OPEN, BLINK_SECONDS * 0.6)


func _tremble() -> void:
	Destruction.shake_cameras(_listener.global_position, TREMOR, self)


## A água que escorre e salta em volta dela enquanto sobe.
func _spray() -> void:
	for at in SPRAYS:
		var mist: WaterMist = WaterMist.new(SPRAY_DROP)

		# Névoa em metros: desfaz a escala dela.
		mist.scale = Vector3.ONE / SIZE * 3.0
		mist.position = at
		add_child(mist)
		get_tree().create_timer(RISE_SECONDS).timeout.connect(mist.set_emitting.bind(false))
		get_tree().create_timer(RISE_SECONDS + 4.0).timeout.connect(mist.queue_free)


func _keep() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, KEY, true)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the sleeper to %s" % BossLedger.path)


## O olho abre devagar, olha e fecha.
func stir() -> void:
	var motion: Tween = create_tween()

	is_stirring = true
	_can_wake = false
	woke.emit()

	for lid in lids:
		motion.parallel().tween_property(lid, "rotation:x", OPEN, OPEN_SECONDS).set_trans(
			Tween.TRANS_SINE
		)

	motion.tween_interval(LOOK_SECONDS)

	for index in lids.size():
		var shut: PropertyTweener

		if index > 0:
			motion.parallel()

		shut = motion.tween_property(lids[index], "rotation:x", SHUT, OPEN_SECONDS * 1.4)
		shut.set_trans(Tween.TRANS_SINE)

	motion.tween_callback(func() -> void: is_stirring = false)


func _is_before_the_face() -> bool:
	return to_local(_listener.global_position).z > 0.0


## Põe a parte e a colisão dela, no tamanho em que se vê (a física não gosta de escala): o corpo
## desfaz a escala da ilha, e a parte pode se mexer que ele vai junto.
func _hang(part: String, parent: Node3D, size: float = 1.0) -> Node3D:
	var holder: Node3D = Node3D.new()
	var shown: Node3D = (load(PARTS % part) as PackedScene).instantiate()

	shown.scale = Vector3.ONE * size
	holder.add_child(shown)
	parent.add_child(holder)

	if part == "lid":
		return holder

	for mesh: MeshInstance3D in shown.find_children("*", "MeshInstance3D", true, false):
		var body: AnimatableBody3D = AnimatableBody3D.new()
		var shape: CollisionShape3D = CollisionShape3D.new()
		var skin: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		var at: Transform3D = shown.transform * mesh.transform
		var faces: PackedVector3Array = mesh.mesh.get_faces()

		for index in faces.size():
			faces[index] = at * faces[index] * SIZE

		skin.set_faces(faces)
		shape.shape = skin
		body.sync_to_physics = false
		body.add_child(shape)
		body.scale = Vector3.ONE / SIZE
		holder.add_child(body)

	return holder
