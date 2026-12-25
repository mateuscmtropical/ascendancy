class_name ShelltickModel
extends Node3D
## O corpo do Shelltick: casco, saco de sangue, cabeça e oito pernas de duas partes
## (tools_src/build_shelltick.py) que o código move. No teto fica de cabeça para baixo e só as
## pernas mexem; cai girando; nas costas do herói fica em pé, agarrado; o saco cresce com o sangue
## e brilha quando está cheio. Quem manda é a ShelltickTactics. Sem AnimationPlayer: a pose é conta.

const MODEL: PackedScene = preload("res://art/creatures/shelltick/shelltick.glb")
const TALL: float = 0.3
const LEGS: int = 8
## Do meio da casca até a junta da perna, e para onde cada uma aponta (graus, da frente para trás).
const HIP: Vector2 = Vector2(0.27, 0.3)
const SPREAD: Array[float] = [-52.0, -18.0, 16.0, 50.0]
const KNEE: Vector3 = Vector3(0.3, 0.1, 0.0)
const STRIDE: float = 9.0
const SWELLS: float = 1.1
## Cheio, o saco sobe por cima da casca e para trás, em vez de atravessar o chão.
const SAC_LIFT: float = 0.24
const SAC_BACK: float = 0.2
const GLOW: Color = Color(1.0, 0.16, 0.08)
const ON_BACK: Vector3 = Vector3(0.0, 1.12, 0.02)

static var _meshes: Dictionary[StringName, Mesh] = {}

var _creature: Creature
var _tactics: ShelltickTactics
var _body: Node3D = Node3D.new()
var _sac: MeshInstance3D
var _head: MeshInstance3D
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _seconds: float = 0.0
var _last_spot: Vector3
var _dead: float = 0.0
var _swell: float = 0.0
var _skin: StandardMaterial3D


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	add_child(_body)
	_add(&"shell", _body, Vector3(0.0, 0.03, 0.0))
	_sac = _add(&"sac", _body, Vector3(0.0, 0.0, -0.08))
	_head = _add(&"head", _body, Vector3(0.0, -0.01, 0.42))
	_skin = (_sac.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
	_skin.emission = GLOW
	_sac.material_override = _skin

	for index in LEGS:
		var side: float = 1.0 if index < 4 else -1.0
		var joint: Node3D = Node3D.new()
		var knee: Node3D = Node3D.new()

		joint.position = Vector3(HIP.x * side, 0.0, -HIP.y * (index % 4 - 1.5) * 0.62)
		_body.add_child(joint)
		_add(&"thigh", joint, Vector3.ZERO)
		knee.position = KNEE
		joint.add_child(knee)
		_add(&"shin", knee, Vector3.ZERO)
		_thighs.append(joint)
		_shins.append(knee)

	_last_spot = global_position
	_pose(0.0)


func _process(delta: float) -> void:
	if _creature != null and _tactics == null:
		_tactics = _creature.tactics as ShelltickTactics

	if _tactics != null and _tactics.perch < 0.0:
		_tactics.find_perch(_creature)

	_pose(delta)


func _pose(delta: float) -> void:
	var moved: float = global_position.distance_to(_last_spot) / maxf(delta, 0.001)
	var step: ShelltickTactics.Step = _step()
	var is_loose: bool = _creature != null and _creature._stun > 0.0
	var wanted: float = _tactics.blood if _tactics != null else 0.0

	_last_spot = global_position
	_seconds += delta * (0.6 + minf(moved, 6.0) * 0.55)
	_swell = lerpf(_swell, wanted, minf(delta * 4.0, 1.0))

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 3.0)

	_place(step, is_loose)
	_sac.scale = Vector3(1.0 + _swell * 0.5, 1.0 + _swell * SWELLS, 1.0 + _swell * 0.6)
	_sac.position = Vector3(0.0, -0.02 + _swell * SAC_LIFT, -0.08 - _swell * SAC_BACK)
	_skin.emission_enabled = _swell > 0.05
	_skin.emission_energy_multiplier = _swell * (0.3 + 0.18 * sin(_seconds * 7.0))
	_head.rotation.x = (
		0.12 * sin(_seconds * 5.0) + (0.5 if step == ShelltickTactics.Step.LATCH else 0.0)
	)

	for index in LEGS:
		_bend(index, step, is_loose)


## Onde o corpo está: no teto, caindo, no chão, saltando ou nas costas dele.
func _place(step: ShelltickTactics.Step, is_loose: bool) -> void:
	var high: float = maxf(_tactics.perch, TALL) if _tactics != null else TALL
	var share: float = _tactics.progress() if _tactics != null else 0.0

	_body.transform = Transform3D(Basis.IDENTITY, Vector3.UP * TALL)

	match step:
		ShelltickTactics.Step.HANG:
			var sway: Basis = Basis(Vector3.BACK, sin(_seconds * 1.3) * 0.05)

			_body.transform = Transform3D(_hanging() * sway, _hung_at(high))
		ShelltickTactics.Step.DROP:
			# Solta-se devagar (o estalo) e cai de uma vez.
			var fallen: float = pow(clampf((share - 0.25) / 0.75, 0.0, 1.0), 2.0)

			_body.transform = Transform3D(
				Basis(_hanging().get_rotation_quaternion().slerp(Quaternion.IDENTITY, fallen)),
				(_hung_at(high) + Vector3.DOWN * minf(share, 0.25) * 0.8).lerp(
					Vector3.UP * TALL, fallen
				)
			)
		ShelltickTactics.Step.CROUCH:
			_body.position.y = TALL * 0.6
			_body.rotation.x = -0.22
		ShelltickTactics.Step.LEAP:
			_body.position.y = TALL + sin(share * PI) * 0.75
			_body.rotation.x = -0.5 + share * 0.7
		ShelltickTactics.Step.LATCH:
			_body.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), ON_BACK)
			_body.position.y += sin(_seconds * 9.0) * 0.015

	if is_loose or _dead > 0.0:
		_body.transform = Transform3D(
			Basis(Vector3.BACK, PI + sin(_seconds * 8.0) * 0.12 * (1.0 - _dead)),
			Vector3.UP * TALL * 0.8
		)


## De cabeça para baixo, colado na pedra como ela estiver virada.
func _hanging() -> Basis:
	var upside_down: Basis = Basis(Vector3.BACK, PI)

	if _tactics == null:
		return upside_down

	return Basis(Quaternion(Vector3.DOWN, _tactics.hold.normalized())) * upside_down


func _hung_at(high: float) -> Vector3:
	return Vector3.UP * high + (_tactics.hold if _tactics != null else Vector3.DOWN) * TALL * 0.7


## Duas fileiras que andam em contratempo; agarrado ou no teto, fecham como garras.
func _bend(index: int, step: ShelltickTactics.Step, is_loose: bool) -> void:
	var side: float = 1.0 if index < 4 else -1.0
	var phase: float = _seconds * STRIDE + (index % 4) * PI + (0.0 if side > 0.0 else PI)
	var lift: float = maxf(sin(phase), 0.0) * 0.45
	var swing: float = cos(phase) * 0.3
	var fold: float = 0.0
	var turn: float = deg_to_rad(SPREAD[index % 4]) * side

	if step == ShelltickTactics.Step.HANG or step == ShelltickTactics.Step.LATCH:
		lift = 0.04 * sin(_seconds * 2.0 + index)
		swing = 0.0
		fold = 0.35 if step == ShelltickTactics.Step.LATCH else -0.15
	elif step in [ShelltickTactics.Step.DROP, ShelltickTactics.Step.LEAP]:
		lift = 0.7
		swing = 0.2 * sin(_seconds * 20.0 + index)
		fold = -0.5
	elif is_loose or _dead > 0.0:
		lift = lerpf(0.5 + 0.25 * sin(_seconds * 12.0 + index * 2.0), -0.9, _dead)
		fold = lerpf(0.0, 1.1, _dead)

	_thighs[index].basis = (
		Basis(Vector3.UP, (0.0 if side > 0.0 else PI) + turn + swing) * Basis(Vector3.BACK, lift)
	)
	_shins[index].basis = Basis(Vector3.BACK, -fold - lift * 0.5)


func _step() -> ShelltickTactics.Step:
	return _tactics.step if _tactics != null else ShelltickTactics.Step.WALK


func _add(piece: StringName, parent: Node3D, spot: Vector3) -> MeshInstance3D:
	var shown: MeshInstance3D = MeshInstance3D.new()

	if _meshes.is_empty():
		var scene: Node = MODEL.instantiate()

		TowerRoc.paint(scene)

		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[StringName(part.name)] = part.mesh

		scene.free()

	shown.mesh = _meshes[piece]
	shown.position = spot
	parent.add_child(shown)

	return shown
