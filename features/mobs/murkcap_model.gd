class_name MurkcapModel
extends Node3D
## O corpo da Murkcap (tools_src/build_murkcap.py): um talo de três elos com a cara, o chapéu de
## lâminas acesas e seis raízes que andam. Uma pele só com ossos, sem AnimationPlayer: talo e
## raízes são BoneChain, e o golpe diz para onde cada uma quer apontar. A luz das lâminas sobe no
## aviso. Montado no _init para o corpo do bicho já achar a malha (o clarão de quem apanha).

const MODEL: PackedScene = preload("res://art/creatures/murkcap/murkcap.glb")
const GLOW: String = "M_MurkGlow"
## A altura do pé do talo: em pé, agachada, no pião, fechada e caída.
const STAND: float = 0.42
const CROUCH: float = 0.26
const TOP_HEIGHT: float = 0.5
const SHUT_HEIGHT: float = 0.12
const FALLEN: float = 0.2
## A barra e o cristal ficam em cima disto.
const TOP: float = 1.65
const STALK_LINKS: int = 3
const ROOTS: int = 6
const ROOT_LINKS: int = 3
## Passadas por metro, e a mais lenta que ainda mexe as raízes.
const STRIDE: float = 0.85
const SWIFT: float = 12.0
const SWIFT_IN_BLOW: float = 24.0
const LAG: float = 0.25
const SHINE: Vector2 = Vector2(0.9, 6.0)
const SHINES_BEFORE: float = 0.5
const LIGHT_COLOR: Color = Color(1.0, 0.62, 0.22)
const LIGHT_RANGE: float = 4.5
const LIGHT_SEEN: float = 32.0
const STRUCK_SECONDS: float = 0.18
const DETAIL: float = 38.0

var _creature: Creature
var _body: Node3D = Node3D.new()
var _bones: Skeleton3D
var _stalk: BoneChain
var _roots: Array[BoneChain] = []
var _light: OmniLight3D = OmniLight3D.new()
var _shine: StandardMaterial3D
var _seconds: float = 0.0
var _phase: float = 0.0
var _speed: float = 0.0
var _high: float = STAND
## Quanto o chapéu está achatado e fechado para baixo.
var _shut: float = 0.0
var _last_spot: Vector3
var _dead: float = 0.0


func _init() -> void:
	var source: Node3D = MODEL.instantiate()

	add_child(_body)
	_body.position.y = STAND
	_body.add_child(source)
	TowerRoc.paint(source)
	_bones = source.find_children("*", "Skeleton3D", true, false)[0]
	_stalk = BoneChain.new(_bones, "stalk", STALK_LINKS, "core", Vector3.UP)

	for index in ROOTS:
		_roots.append(BoneChain.new(_bones, "root%d_" % index, ROOT_LINKS, "core", Vector3.DOWN))

	_light.light_color = LIGHT_COLOR
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = LIGHT_SEEN
	_light.position = Vector3(0.0, 0.4, 0.5)
	_body.add_child(_light)
	_wear_shine()


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_seconds = randf() * 10.0
	_last_spot = global_position
	pose(0.0)


func _process(delta: float) -> void:
	pose(delta)


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var gone: float = global_position.distance_to(_last_spot)
	var alarm: float = _alarm()

	_last_spot = global_position
	_seconds += delta
	_phase += gone * STRIDE * TAU
	_speed = lerpf(_speed, gone / maxf(delta, 0.001), minf(delta * 10.0, 1.0))

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 2.6)

	_high = lerpf(_high, _wanted_height(), minf(delta * 16.0, 1.0))
	_body.position.y = _high
	_close(delta, alarm)
	_shine.emission_energy_multiplier = lerpf(SHINE.x, SHINE.y, alarm) * (1.0 - 0.9 * _dead)
	_light.light_energy = lerpf(0.6, 2.4, alarm) * (1.0 - _dead)

	if _is_near():
		_bend(delta, alarm)


## Quanto do aviso já acendeu (0 a 1): sobe até o acerto e apaga nele.
func _alarm() -> float:
	var artist: CreatureArtist = _artist()

	if artist == null or not artist.is_striking():
		return 0.0

	return clampf(1.0 - artist.seconds_to_strike() / SHINES_BEFORE, 0.0, 1.0)


## Há quanto tempo o último acerto do golpe de agora caiu; INF antes do primeiro.
func _since() -> float:
	var artist: CreatureArtist = _artist()

	if artist == null or not artist.is_busy() or artist._done == 0:
		return INF

	return artist._clock - artist._strikes()[artist._done - 1].x


func _wanted_height() -> float:
	var high: float = (
		STAND + 0.03 * absf(sin(_phase)) * minf(_speed, 1.0) + 0.012 * sin(_seconds * 2.0)
	)

	match _move_name():
		&"stomp":
			high = CROUCH if _artist()._clock < 0.42 or _since() < 0.4 else TOP_HEIGHT
		&"hop_back":
			high = CROUCH if _artist()._clock < 0.12 else STAND
		&"top":
			high = TOP_HEIGHT
		&"puff":
			high = SHUT_HEIGHT if _artist().is_striking() else TOP_HEIGHT
		&"lob":
			high = CROUCH if _since() < STRUCK_SECONDS else STAND

	return lerpf(high, FALLEN, _dead)


## O chapéu desce até o chão no puff e murcha na morte; no acerto de cima, amassa.
func _close(delta: float, alarm: float) -> void:
	var shut: float = 0.03 * sin(_seconds * 2.0)
	var cap: int = _bones.find_bone("cap")

	match _move_name():
		&"puff":
			shut = 1.0 if _artist().is_striking() else -0.55
		&"stomp":
			shut = -0.5 if _since() < 0.25 else 0.35 * alarm
		&"butt":
			shut = -0.25 if _since() < STRUCK_SECONDS else 0.2 * alarm
		&"lob":
			shut = -0.45 if _since() < STRUCK_SECONDS else 0.4 * alarm

	_shut = lerpf(_shut, lerpf(shut, -0.7, _dead), minf(delta * 20.0, 1.0))
	_bones.set_bone_pose_scale(
		cap, Vector3(1.0 - 0.16 * _shut, 1.0 + 0.55 * _shut, 1.0 - 0.16 * _shut)
	)
	_bones.set_bone_pose_position(
		cap, _bones.get_bone_rest(cap).origin + Vector3.DOWN * 0.3 * maxf(_shut, 0.0)
	)


func _bend(delta: float, alarm: float) -> void:
	var facing: Basis = _body.global_basis.orthonormalized()
	var swift: float = SWIFT_IN_BLOW if _move_name() != &"" else SWIFT
	var stalk: PackedVector3Array = []

	for link in STALK_LINKS:
		stalk.append(_stalk_wish(float(link + 1) / STALK_LINKS, alarm))

	_stalk.follow(facing, stalk, delta, swift, LAG)

	for index in ROOTS:
		var wishes: PackedVector3Array = []

		for link in ROOT_LINKS:
			wishes.append(_root_wish(index, link, _roots[index].out, alarm))

		_roots[index].follow(facing, wishes, delta, swift, LAG)


## Para onde o talo se curva: arma para trás e desce à frente na cabeçada.
func _stalk_wish(tip: float, alarm: float) -> Vector3:
	var lean: float = 0.25 * clampf(_speed / 4.0, 0.0, 1.0) + 0.05 * sin(_seconds * 1.6)
	var side: float = 0.07 * sin(_phase) + 0.06 * sin(_seconds * 1.1)
	var struck: bool = _since() < STRUCK_SECONDS

	match _move_name():
		&"butt":
			lean = 1.15 * tip if struck else -0.75 * tip * alarm
		&"whip":
			lean = -0.2
			side = 0.4 * tip * (1.0 if _artist()._done % 2 == 1 else -1.0)
		&"top":
			lean = 0.0
			side = 0.32
		&"stomp":
			lean = 0.2 if _since() < 0.3 else -0.25 * alarm
		&"lob":
			lean = 0.55 * tip if struck else -0.6 * tip * alarm
		&"hop_back":
			lean = -0.4

	if _creature != null and _creature._stun > 0.0:
		side = sin(_seconds * 16.0) * 0.45

	if _dead > 0.0:
		side = 1.3 * _dead * tip
		lean = 0.3 * _dead

	return Vector3(sin(side), cos(side) * cos(lean), sin(lean))


## Uma aranha de seis patas: sai para fora, dobra o joelho e pisa. Andando, três vão e três ficam.
func _root_wish(index: int, link: int, out: Vector3, alarm: float) -> Vector3:
	var step: float = _phase + (PI if index % 2 == 0 else 0.0)
	var go: float = clampf(_speed / 2.0, 0.0, 1.0)
	var reach: Vector3 = Vector3.BACK * sin(step) * 0.75 * go
	var lift: float = maxf(cos(step), 0.0) * 0.8 * go
	var wish: Vector3 = [
		out + Vector3.UP * (0.3 + lift) + reach * 0.6,
		out * 0.75 + Vector3.DOWN * (0.8 - lift * 0.5) + reach,
		out * 0.12 + Vector3.DOWN + reach * 0.4
	][link]

	if _dead > 0.0:
		return wish.lerp(out + Vector3.UP * (0.25 - 0.3 * link), _dead)

	match _move_name():
		&"whip" when out.z > -0.2:
			# As da frente viram braços: sobem de lado e cortam à frente.
			wish = out * 0.7 + Vector3.UP * (1.0 - 0.45 * link) + Vector3.FORWARD * 0.3 * link

			if _since() < 0.22:
				wish = Vector3.BACK * 1.2 + out * 0.35 + Vector3.UP * (0.15 - 0.15 * link)
		&"top":
			wish = out * 0.35 + Vector3.DOWN
		&"stomp" when _artist()._clock > 0.42 and _since() == INF:
			wish = out + Vector3.DOWN * (0.3 + 0.4 * link)
		&"puff" when _artist().is_striking():
			wish = out * (0.7 - 0.3 * link) + Vector3.UP * (0.3 - 0.45 * link)
		&"lob":
			wish += out * 0.25 * alarm

	return wish


func _is_near() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null

	return camera == null or camera.global_position.distance_to(global_position) < DETAIL


func _artist() -> CreatureArtist:
	return _creature._artist if _creature != null else null


func _move_name() -> StringName:
	return _artist().current() if _artist() != null else &""


## Cada uma acende por si: o brilho dela é só dela.
func _wear_shine() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var look: StandardMaterial3D = mesh.mesh.surface_get_material(surface)

			if look.resource_name == GLOW:
				_shine = look.duplicate()
				mesh.set_surface_override_material(surface, _shine)
