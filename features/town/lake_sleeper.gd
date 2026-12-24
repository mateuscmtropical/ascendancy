class_name LakeSleeper
extends Node3D
## A companheira da Old Barrow. A ilha do Grande Lago é o casco dela: dorme há séculos debaixo do
## elo caído, com a cabeça para fora da água na ponta noroeste, onde de longe parece uma rocha.
## Quem passa perto da cara dela vê um olho abrir, olhar e fechar. É a cabeça da Old Barrow
## (tools_src/build_old_barrow.py) no tamanho da ilha. Referência: a tartaruga que era uma ilha, em
## Zelda Majora's Mask. Números do Claude.

signal woke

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

var lids: Array[Node3D] = []
var is_stirring: bool = false

var _listener: Node3D
var _can_wake: bool = true


func _init(listener: Node3D) -> void:
	name = "Sleeper"
	_listener = listener
	scale = Vector3.ONE * SIZE
	_hang("head", Transform3D.IDENTITY)
	_hang("jaw", Transform3D(Basis(Vector3.RIGHT, 0.05), JAW))

	for side: float in [-1.0, 1.0]:
		var lid: Node3D = _hang("lid", Transform3D(Basis.IDENTITY, EYE * Vector3(side, 1.0, 1.0)))

		lid.rotation.x = SHUT
		lids.append(lid)

	for ring in NECK:
		_hang(
			"neck",
			Transform3D(Basis.from_scale(Vector3.ONE * ring.z), Vector3(0, -ring.y, -ring.x))
		)


func _process(_delta: float) -> void:
	var away: float = _listener.global_position.distance_to(global_position)

	if away > FORGETS:
		_can_wake = true
	elif _can_wake and not is_stirring and away < STIRS and _is_before_the_face():
		stir()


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


## Põe a parte e a colisão dela, no tamanho em que se vê (a física não gosta de escala).
func _hang(part: String, where: Transform3D) -> Node3D:
	var shown: Node3D = (load(PARTS % part) as PackedScene).instantiate()

	shown.transform = where
	add_child(shown)

	if part == "lid":
		return shown

	for mesh: MeshInstance3D in shown.find_children("*", "MeshInstance3D", true, false):
		var body: StaticBody3D = StaticBody3D.new()
		var shape: CollisionShape3D = CollisionShape3D.new()
		var skin: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		var at: Transform3D = where * mesh.transform
		var faces: PackedVector3Array = mesh.mesh.get_faces()

		for index in faces.size():
			faces[index] = at * faces[index] * SIZE

		skin.set_faces(faces)
		shape.shape = skin
		body.add_child(shape)
		body.scale = Vector3.ONE / SIZE
		add_child(body)

	return shown
