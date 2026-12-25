class_name GloamwingModel
extends Node3D
## O corpo da Gloamwing, a mariposa de caverna (tools_src/build_gloamwing.py): quatro asas que
## batem, o peito com a cabeça, a barriga com a lanterna e seis pernas de gancho. Sem
## AnimationPlayer: o voo, o mergulho e o arranhão são conta em cima do relógio do golpe
## (CreatureArtist); o salto e o giro são do ArtBody. Os brilhos acendem no aviso: é por eles que se
## lê o golpe no escuro. Montado no _init para o corpo do bicho já achar as malhas (o clarão de
## quem apanha).

const MODEL: PackedScene = preload("res://art/creatures/gloamwing/gloamwing.glb")
const GLOW: String = "M_GloamGlow"
## A altura do peito em guarda, no mergulho e caída.
const HOVER: float = 1.3
const LOW: float = 0.95
const FALLEN: float = 0.16
const BOB: float = 0.12
## A barra e o cristal ficam em cima disto.
const TOP: float = 1.75
## Batidas por segundo: pousada no ar, correndo e no aviso.
const BEATS: Vector3 = Vector3(5.0, 7.5, 11.0)
const BEAT_ANGLE: float = 0.75
const WING_ROOT: Vector3 = Vector3(0.09, 0.05, 0.02)
const HIND_ROOT: Vector3 = Vector3(0.08, 0.02, -0.1)
const LEGS: int = 6
## Brilho parado, no auge do aviso, e quanto antes do acerto ele sobe.
const SHINE: Vector2 = Vector2(1.1, 5.5)
const SHINES_BEFORE: float = 0.42
const LIGHT_COLOR: Color = Color(0.35, 0.95, 0.85)
const LIGHT_RANGE: float = 4.5
const LIGHT_SEEN: float = 32.0
## Inclinada para a frente (rad): em voo, no mergulho, e para trás antes dele.
const LEAN: float = 0.22
const DIVE: float = 0.7
const COCK: float = -0.45

static var _meshes: Dictionary[StringName, Mesh] = {}

var _creature: Creature
var _body: Node3D = Node3D.new()
var _wings: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _belly: MeshInstance3D
var _light: OmniLight3D = OmniLight3D.new()
var _shine: StandardMaterial3D
var _phase: float = 0.0
var _seconds: float = 0.0
var _high: float = HOVER
var _lean: float = LEAN
var _last_spot: Vector3
var _dead: float = 0.0


func _init() -> void:
	add_child(_body)
	_body.position.y = HOVER
	_put(&"chest", _body, Vector3.ZERO)
	_belly = _put(&"belly", _body, Vector3(0.0, 0.0, -0.12))

	for side in [1.0, -1.0]:
		for piece: StringName in [&"fore_wing", &"hind_wing"]:
			var root: Vector3 = WING_ROOT if piece == &"fore_wing" else HIND_ROOT
			var joint: Node3D = Node3D.new()

			joint.position = root * Vector3(side, 1.0, 1.0)
			_body.add_child(joint)
			_put(piece, joint, Vector3.ZERO).scale = Vector3(side, 1.0, 1.0)
			_wings.append(joint)

	for index in LEGS:
		var side: float = 1.0 if index < 3 else -1.0
		var joint: Node3D = Node3D.new()

		joint.position = Vector3(0.07 * side, -0.08, 0.14 - 0.1 * (index % 3))
		_body.add_child(joint)
		_put(&"leg", joint, Vector3.ZERO).scale = Vector3(side, 1.0, 1.0)
		_legs.append(joint)

	_light.light_color = LIGHT_COLOR
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = LIGHT_SEEN
	_light.position = Vector3(0.0, 0.2, 0.3)
	_body.add_child(_light)
	_wear_shine()


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_seconds = randf() * 10.0
	_phase = randf() * TAU
	_last_spot = global_position
	pose(0.0)


func _process(delta: float) -> void:
	pose(delta)


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var speed: float = global_position.distance_to(_last_spot) / maxf(delta, 0.001)
	var alarm: float = _alarm()
	var beats: float = lerpf(BEATS.x, BEATS.y, clampf(speed / 4.0, 0.0, 1.0))
	var is_loose: bool = _creature != null and _creature._stun > 0.0

	_last_spot = global_position
	_seconds += delta

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 2.6)

	_phase += delta * TAU * lerpf(beats, BEATS.z, alarm) * (1.0 - _dead)
	_float(delta, speed, is_loose)
	_beat(alarm, is_loose)
	_grab()
	_shine.emission_energy_multiplier = lerpf(SHINE.x, SHINE.y, alarm) * (1.0 - 0.8 * _dead)
	_light.light_energy = lerpf(0.7, 2.6, alarm) * (1.0 - _dead)


## Quanto do aviso já acendeu (0 a 1): sobe até o acerto e apaga nele.
func _alarm() -> float:
	var artist: CreatureArtist = _artist()

	if artist == null or not artist.is_striking():
		return 0.0

	return clampf(1.0 - artist.seconds_to_strike() / SHINES_BEFORE, 0.0, 1.0)


## A altura e a inclinação: paira, mergulha no acerto do bote, encolhe quando apanha, cai morta.
func _float(delta: float, speed: float, is_loose: bool) -> void:
	var high: float = HOVER + sin(_seconds * 2.3) * BOB + sin(_phase) * 0.03
	var lean: float = LEAN * clampf(speed / 4.0, 0.2, 1.0)
	var swift: float = 6.0

	match _move_name():
		&"swoop":
			var left: float = _artist().seconds_to_strike()

			swift = 16.0
			high = LOW if left < 0.3 else HOVER + 0.35
			lean = DIVE if left < 0.3 else COCK
		&"plummet":
			swift = 14.0
			lean = DIVE if _artist().seconds_to_strike() < 0.35 else COCK
			high = LOW * 0.7 if _artist().seconds_to_strike() == INF else HOVER
		&"rake":
			lean = -0.5
			high = LOW + 0.2
		&"wing_clap":
			lean = -0.35

	if is_loose:
		high = LOW * 0.75
		lean = sin(_seconds * 15.0) * 0.3

	if _dead > 0.0:
		high = lerpf(high, FALLEN, _dead * _dead)
		lean = 0.0

	_high = lerpf(_high, high, minf(delta * swift, 1.0))
	_lean = lerpf(_lean, lean, minf(delta * swift, 1.0))
	_body.position.y = _high
	_body.rotation = Vector3(_lean, 0.0, sin(_seconds * 1.7) * 0.08 * (1.0 - _dead))


## As asas: a de trás segue a da frente com atraso; no aviso do bater de asas, abrem-se todas.
func _beat(alarm: float, is_loose: bool) -> void:
	for index in 4:
		var side: float = 1.0 if index < 2 else -1.0
		var is_hind: bool = index % 2 == 1
		var angle: float = sin(_phase - (0.7 if is_hind else 0.0)) * BEAT_ANGLE + 0.18
		var sweep: float = 0.0

		match _move_name():
			&"wing_clap":
				# Junta em cima e desce tudo no acerto.
				angle = lerpf(angle, 1.35, alarm) if _artist().is_striking() else -0.7
				sweep = -0.3 * alarm
			&"swoop":
				sweep = 0.55 * alarm
				angle = lerpf(angle, 0.35, alarm)
			&"spiral":
				angle = 0.05

		if is_loose:
			angle *= 0.4

		angle = lerpf(angle, 0.05 if is_hind else 0.12, _dead)
		_wings[index].basis = Basis(Vector3.UP, sweep * side) * Basis(Vector3.BACK, angle * side)

	_belly.rotation.x = 0.12 * sin(_phase * 0.5) - _lean * 0.4


## As pernas pendem; no arranhão, vão uma a uma à frente.
func _grab() -> void:
	var is_raking: bool = _move_name() == &"rake"

	for index in LEGS:
		var side: float = 1.0 if index < 3 else -1.0
		var reach: float = 0.15 * sin(_seconds * 3.0 + index)

		if is_raking:
			reach = -1.0 + 0.7 * sin(_artist()._clock * TAU / 0.22 + index * PI)

		_legs[index].rotation = Vector3(reach, 0.0, side * 0.5 * _dead)


func _artist() -> CreatureArtist:
	return _creature._artist if _creature != null else null


func _move_name() -> StringName:
	return _artist().current() if _artist() != null else &""


## Cada uma acende por si: o brilho dela é só dela.
func _wear_shine() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var look: StandardMaterial3D = mesh.mesh.surface_get_material(surface)

			if look.resource_name != GLOW:
				continue

			if _shine == null:
				_shine = look.duplicate()

			mesh.set_surface_override_material(surface, _shine)


static func _put(piece: StringName, parent: Node3D, spot: Vector3) -> MeshInstance3D:
	var shown: MeshInstance3D = MeshInstance3D.new()

	if _meshes.is_empty():
		var source: Node = MODEL.instantiate()

		TowerRoc.paint(source)

		for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			_meshes[StringName(mesh.name)] = mesh.mesh

		source.free()

	shown.mesh = _meshes[piece]
	shown.position = spot
	parent.add_child(shown)

	return shown
