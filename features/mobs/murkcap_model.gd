class_name MurkcapModel
extends ArtModel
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
## No arremesso: o pulinho de cada esporo, e quanto tempo ele leva para a cabeçada.
const LOB_HOP: float = 0.3
const LOB_SECONDS: float = 0.13
const TRAIL: Color = Color(1.0, 0.76, 0.42, 0.5)
## Onde o rastro se segura: na borda do chapéu (raio) e na ponta das duas raízes da frente.
const RIM: Vector2 = Vector2(0.5, 0.7)
const ARM_ROOTS: Array[int] = [0, 5]
const ROOT_LONG: float = 0.27

var _body: Node3D = Node3D.new()
var _bones: Skeleton3D
var _stalk: BoneChain
var _roots: Array[BoneChain] = []
var _seconds: float = 0.0
var _phase: float = 0.0
var _speed: float = 0.0
var _high: float = STAND
## Quanto o chapéu está achatado e fechado para baixo.
var _shut: float = 0.0
## O corpo no golpe: guinada, tombo e quanto vai à frente (metros).
var _heave: Vector3 = Vector3.ZERO
var _trail_bases: Array[Node3D] = []
var _trail_tips: Array[Node3D] = []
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

	for side: float in [-1.0, 1.0]:
		_trail_bases.append(_rim_mark(Vector3(side * RIM.x, 0.0, 0.2)))
		_trail_tips.append(_rim_mark(Vector3(side * RIM.y, 0.0, 0.2)))

	for index in ARM_ROOTS:
		_trail_bases.append(_roots[index].mark(ROOT_LINKS - 1, 0.0))
		_trail_tips.append(_roots[index].mark(ROOT_LINKS - 1, ROOT_LONG))

	_carry_light(_body, Vector3(0.0, 0.4, 0.5), LIGHT_COLOR, LIGHT_RANGE)
	_shine = _own_look(GLOW)


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_seconds = randf() * 10.0
	_last_spot = global_position
	pose(0.0)


func top() -> float:
	return TOP


## De onde sai o esporo: o alto do chapéu, que o joga como uma catapulta.
func muzzle() -> Vector3:
	return (
		_bones.global_transform * _bones.get_bone_global_pose(_bones.find_bone("cap")).origin
		+ _stalk.ways[STALK_LINKS - 1] * 0.55
	)


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var gone: float = global_position.distance_to(_last_spot)
	var alarm: float = _alarm(SHINES_BEFORE)

	_last_spot = global_position
	_seconds += delta
	_phase += gone * STRIDE * TAU
	_speed = lerpf(_speed, gone / maxf(delta, 0.001), minf(delta * 10.0, 1.0))

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 2.6)

	_track_move(delta)
	_high = lerpf(_high, _wanted_height(), minf(delta * 16.0, 1.0))
	_heave = _heave.lerp(_wanted_heave(), minf(delta * lerpf(14.0, 34.0, _strike), 1.0))
	_apply_body(
		_body,
		Vector3(0.0, _high, _heave.z),
		Basis.from_euler(Vector3(0.0, _heave.x, _heave.y)),
		delta
	)
	_close(delta, alarm)
	_shine.emission_energy_multiplier = lerpf(SHINE.x, SHINE.y, alarm) * (1.0 - 0.9 * _dead)
	_light.light_energy = lerpf(0.6, 2.4, alarm) * (1.0 - _dead)

	if _is_near():
		_bend(delta, alarm)

	_update_ribbons()


## Guinada, tombo (rad) e avanço (m) do pé do talo: o golpe sai de um lado e volta do outro.
func _wanted_heave() -> Vector3:
	var heave: Vector3 = Vector3.ZERO

	if _dead > 0.0 or (_creature != null and _creature._stun > 0.0):
		return heave

	match _move_name():
		&"butt":
			heave = Vector3(0.35 * _arc, -0.12 * _arc, 0.14 * _swing)
		&"whip":
			heave = Vector3(0.6 * _arc, 0.1 * _arc, 0.08 * _swing)
		&"top":
			heave = Vector3(0.0, 0.16 * _hit_side * (_strike - 0.5 * _coil), 0.0)
		&"stomp":
			heave = Vector3(0.0, 0.12 * _base_side * _coil, 0.1 * _swing)
		&"hop_back":
			heave = Vector3(0.0, 0.25 * _base_side * sin(_move_progress * PI), 0.0)

	return heave


func _wanted_height() -> float:
	var high: float = (
		STAND + 0.03 * absf(sin(_phase)) * minf(_speed, 1.0) + 0.012 * sin(_seconds * 2.0)
	)

	match _move_name():
		&"stomp":
			# A raiz já empurra enquanto a borda do chapéu ainda fecha.
			high = stomp_height(_artist()._clock, _artist()._strikes()[0].x)
		&"hop_back":
			high = CROUCH if _artist()._clock < 0.12 else STAND
		&"butt":
			high = STAND - 0.1 * _coil + 0.06 * _strike
		&"whip":
			high = STAND + 0.08 * _coil - 0.08 * _strike
		&"top":
			high = TOP_HEIGHT + 0.05 * _hit_height * _strike
		&"puff":
			high = SHUT_HEIGHT if _artist().is_striking() else TOP_HEIGHT
		&"lob":
			high = (
				STAND + LOB_HOP
				if _fires(LOB_SECONDS)
				else lerpf(STAND, CROUCH * 0.75, _alarm(SHINES_BEFORE))
			)

	return lerpf(high, FALLEN, _dead)


## O chapéu desce até o chão no puff e murcha na morte; no acerto de cima, amassa.
func _close(delta: float, alarm: float) -> void:
	var shut: float = 0.03 * sin(_seconds * 2.0)
	var cap: int = _bones.find_bone("cap")

	match _move_name():
		&"puff":
			shut = 1.0 if _artist().is_striking() else -0.55
		&"stomp":
			# Slime, 3,5–5,5 s. A borda espalha no contato e volta
			# depois do talo. A segunda oscilação já é bem menor.
			var age := _since()
			shut = 0.35 * alarm
			if age < 0.65:
				shut = -0.62 * exp(-age * 5.8) * cos(age * 17.0)
		&"butt":
			shut = 0.3 * _coil - 0.35 * _strike
		&"top":
			shut = 0.25 * _coil - 0.4 * _strike
		&"lob":
			shut = -0.7 if _fires(LOB_SECONDS) else 0.65 * alarm

	_shut = lerpf(_shut, lerpf(shut, -0.7, _dead), minf(delta * 20.0, 1.0))
	_bones.set_bone_pose_scale(
		cap, Vector3(1.0 - 0.16 * _shut, 1.0 + 0.55 * _shut, 1.0 - 0.16 * _shut)
	)
	_bones.set_bone_pose_position(
		cap, _bones.get_bone_rest(cap).origin + Vector3.DOWN * 0.3 * maxf(_shut, 0.0)
	)


func _bend(delta: float, alarm: float) -> void:
	var facing: Basis = _body.global_basis.orthonormalized()
	# As raízes pisam pelo bicho, não pelo talo: a guinada do golpe não as arrasta.
	var firm: Basis = _body.basis.orthonormalized().inverse()
	var swift: float = SWIFT

	if _move_name() != &"":
		swift = lerpf(SWIFT_IN_BLOW, SWIFT_IN_BLOW * 1.6, _strike)

	var stalk: PackedVector3Array = []

	for link in STALK_LINKS:
		stalk.append(_stalk_wish(float(link + 1) / STALK_LINKS, alarm))

	_stalk.follow(facing, stalk, delta, swift, LAG)

	for index in ROOTS:
		var wishes: PackedVector3Array = []

		for link in ROOT_LINKS:
			wishes.append(firm * _root_wish(index, link, _roots[index].out, alarm))

		_roots[index].ground = _floor()
		_roots[index].follow(facing, wishes, delta, swift, LAG)


## Para onde o talo se curva: arma para trás e desce à frente na cabeçada.
func _stalk_wish(tip: float, alarm: float) -> Vector3:
	var lean: float = 0.25 * clampf(_speed / 4.0, 0.0, 1.0) + 0.05 * sin(_seconds * 1.6)
	var side: float = 0.07 * sin(_phase) + 0.06 * sin(_seconds * 1.1)

	match _move_name():
		&"butt":
			# De um ombro para o outro lado do chão, e a segunda pelo lado de lá.
			lean = (-0.85 * _coil + 1.2 * _strike + 0.15 * _through) * tip
			side = 0.5 * _arc * tip
		&"whip":
			# O talo vai contra as raízes que cortam.
			lean = (-0.3 * _coil + 0.35 * _strike) * tip
			side = -0.45 * _arc * tip
		&"top":
			lean = 0.0
			side = 0.32 + 0.12 * _hit_height * _strike
		&"stomp":
			lean = (-0.45 * _coil + 0.4 * _strike) * tip
			if _since() < 0.65:
				var lag := maxf(0.0, _since() - tip * 0.09)
				lean -= 0.36 * tip * sin(lag * 16.0) * exp(-lag * 5.0)
		&"lob":
			lean = 1.05 * tip if _fires(LOB_SECONDS) else -1.05 * tip * alarm
			# Arma um pouco de lado, cada vez de um.
			side = 0.35 * tip * alarm * (1.0 if _artist()._done % 2 == 0 else -1.0)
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
			var back: Vector3 = out * 0.7 + Vector3(0.0, 1.0 - 0.45 * link, -0.35 * link)
			var ahead: Vector3 = Vector3.BACK * 1.25 + out * 0.3

			back.x -= 0.4 * _hit_side
			ahead += Vector3(0.8 * _arc, 0.15 - 0.15 * link + 0.2 * _hit_height, 0.0)
			wish += (back - wish) * _coil + (ahead - wish) * _strike
		&"top":
			wish = out * (1.1 - 0.2 * link) + Vector3.DOWN * 0.8
		&"stomp" when _artist()._clock > 0.42 and _since() == INF:
			wish = out + Vector3.DOWN * (0.3 + 0.4 * link)
		&"puff" when _artist().is_striking():
			wish = out * (0.7 - 0.3 * link) + Vector3.UP * (0.3 - 0.45 * link)
		&"lob":
			# As raízes se abrem na mola e apontam para baixo no pulo.
			wish += out * 0.45 * alarm

			if _fires(LOB_SECONDS):
				wish = out * 0.45 + Vector3.DOWN * (0.5 + 0.4 * link)

	return wish


func _update_ribbons() -> void:
	var cuts: bool = _move_cutting and _dead <= 0.0
	var move: StringName = _move_name()
	var is_cap: bool = move == &"butt" or move == &"top"

	for slot in _trail_bases.size():
		var is_mine: bool = is_cap if slot < 2 else move == &"whip"

		_drive_ribbon(slot, cuts and is_mine, _trail_bases[slot], _trail_tips[slot], TRAIL)


func _rim_mark(spot: Vector3) -> Node3D:
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	var point: Node3D = Node3D.new()
	var bone: int = _bones.find_bone("cap")

	holder.bone_idx = bone
	_bones.add_child(holder)
	holder.add_child(point)
	point.position = _bones.get_bone_global_rest(bone).basis.orthonormalized().inverse() * spot

	return point


static func stomp_height(clock: float, hit: float) -> float:
	var lift := smoothstep(0.32, 0.57, clock)
	var drop := smoothstep(hit - 0.18, hit, clock)
	var height := lerpf(CROUCH, TOP_HEIGHT, lift * (1.0 - drop))
	return lerpf(height, STAND, smoothstep(0.08, 0.52, clock - hit))
