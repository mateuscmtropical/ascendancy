class_name DelvemawModel
extends Node3D
## O corpo da Delvemaw, o verme do pomar (tools_src/build_delvemaw.py): uma corrente de dez ossos
## em pé num buraco, com a boca de quatro pétalas. Andando, ela está debaixo da terra e só se vê o
## monte; parada ou no golpe, sai. Cada golpe é uma curva do corpo (a inclinação de cada elo, de
## em pé a deitado para a frente) que a BoneChain persegue. A garganta acende no aviso. Montado no
## _init para o corpo do bicho já achar as malhas (o clarão de quem apanha).

const MODEL: PackedScene = preload("res://art/creatures/delvemaw/delvemaw.glb")
const GLOW: String = "M_DelveGlow"
const LINKS: int = 10
const PETALS: int = 4
## A barra e o cristal ficam em cima disto.
const TOP: float = 2.15
## Onde fica o rabo, do chão: enterrada, em guarda, no bote, despencada e no alto.
const BURIED: float = -3.9
const ROOT_GUARD: float = -0.95
const ROOT_LUNGE: float = -0.75
const ROOT_SLAM: float = -0.5
const ROOT_TALL: float = -0.45
## Metros por segundo que ela sobe e desce no buraco.
const RISES: float = 17.0
const SINKS: float = 13.0
## Mais fundo que isto, só o monte aparece.
const HIDDEN: float = -2.6
## A curva do corpo: a inclinação de cada elo (rad), de 0 (em pé) a PI/2 (deitado à frente).
const GUARD: Array[float] = [0.0, 0.0, -0.1, -0.35, -0.5, -0.3, 0.15, 0.7, 1.2, 1.55]
const COCK: Array[float] = [0.0, -0.1, -0.35, -0.65, -0.9, -0.95, -0.5, 0.2, 0.9, 1.35]
const LUNGE: Array[float] = [0.0, 0.1, 0.4, 0.95, 1.3, 1.45, 1.5, 1.55, 1.57, 1.6]
const REAR: Array[float] = [0.0, 0.0, -0.05, -0.12, -0.25, -0.35, -0.4, -0.35, -0.2, 0.1]
const SLAM: Array[float] = [0.05, 0.5, 1.1, 1.45, 1.58, 1.62, 1.62, 1.6, 1.62, 1.75]
const SWEEP: Array[float] = [0.25, 0.8, 1.2, 1.4, 1.5, 1.52, 1.54, 1.55, 1.55, 1.55]
const TALL: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const LIMP: Array[float] = [0.4, 1.0, 1.4, 1.55, 1.6, 1.6, 1.58, 1.57, 1.57, 1.57]
const SWIFT: float = 11.0
const SWIFT_IN_BLOW: float = 26.0
const LAG: float = 0.1
## Quanto tempo depois do acerto o corpo ainda está esticado nele.
const LUNGE_SECONDS: float = 0.17
const STUCK_SECONDS: float = 1.0
const ERUPT_SECONDS: float = 0.45
## A varrida: de um lado ao outro, neste tempo em volta do acerto.
const SWEEP_TURN: float = 2.1
const SWEEP_SECONDS: float = 0.3
const OPEN: Vector2 = Vector2(0.14, 1.05)
const SHINE: Vector2 = Vector2(1.2, 6.5)
const SHINES_BEFORE: float = 0.45
const LIGHT_COLOR: Color = Color(1.0, 0.55, 0.2)
const LIGHT_RANGE: float = 4.0
const LIGHT_SEEN: float = 32.0
const ERUPT_RADIUS: float = 1.75
## Quanto antes do estouro o anel aparece: ela já parou de correr.
const WARNS_BEFORE: float = 0.48
const MOVES_FROM: float = 0.5

var _creature: Creature
var _body: Node3D = Node3D.new()
var _bones: Skeleton3D
var _chain: BoneChain
var _mound: MeshInstance3D
var _rim: MeshInstance3D
var _light: OmniLight3D = OmniLight3D.new()
var _shine: StandardMaterial3D
var _hinges: PackedVector3Array = []
var _seconds: float = 0.0
var _root: float = BURIED
var _open: float = 0.0
var _speed: float = 0.0
var _last_spot: Vector3
var _is_warned: bool = false
var _dead: float = 0.0


func _init() -> void:
	var source: Node3D = MODEL.instantiate()

	add_child(_body)
	_body.position.y = BURIED
	_body.add_child(source)
	TowerRoc.paint(source)
	_bones = source.find_children("*", "Skeleton3D", true, false)[0]
	_chain = BoneChain.new(_bones, "seg", LINKS, "core", Vector3.UP)

	for index in PETALS:
		_hinges.append(_hinge(index))

	# O monte e a borda do buraco ficam no chão; o corpo é que sobe e desce.
	_mound = source.find_child("mound", true, false)
	_rim = source.find_child("rim", true, false)

	for piece: MeshInstance3D in [_mound, _rim]:
		piece.owner = null
		piece.reparent(self, false)

	_light.light_color = LIGHT_COLOR
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = LIGHT_SEEN
	_light.position = Vector3(0.0, 1.6, 0.8)
	add_child(_light)
	_wear_shine()


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_seconds = randf() * 10.0
	_last_spot = global_position
	pose(0.0)


func _process(delta: float) -> void:
	pose(delta)


## Debaixo da terra, só com o monte de fora.
func is_buried() -> bool:
	return _root < HIDDEN


## Despencou e a cabeça está presa.
func is_stuck() -> bool:
	return _move_name() == &"flail" and _since() < STUCK_SECONDS


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var alarm: float = _alarm()
	var goal: float = _wanted_root()
	var was_buried: bool = is_buried()

	_speed = lerpf(
		_speed,
		global_position.distance_to(_last_spot) / maxf(delta, 0.001),
		minf(delta * 12.0, 1.0)
	)
	_last_spot = global_position
	_seconds += delta

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 2.4)

	_root = move_toward(_root, goal, delta * (RISES if goal > _root else SINKS))
	_body.position.y = _root

	if was_buried != is_buried() and is_inside_tree() and delta > 0.0:
		FallDust.burst(_world(), global_position, 0.9)

	_warn_of_the_burst()
	_show_earth(delta)
	_bend(delta, alarm)
	_gape(delta, alarm)
	_shine.emission_energy_multiplier = lerpf(SHINE.x, SHINE.y, alarm) * (1.0 - 0.85 * _dead)
	_light.light_energy = 0.0 if is_buried() else lerpf(0.4, 2.4, alarm) * (1.0 - _dead)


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


## Onde o rabo quer estar: embaixo quando anda, foge ou espera; fora, no golpe e em guarda.
func _wanted_root() -> float:
	var move: StringName = _move_name()
	var root: float = ROOT_GUARD

	if _dead > 0.0 or _creature == null or _creature._stun > 0.0:
		return ROOT_LUNGE

	match move:
		&"":
			if _creature.mood() != Creature.Mood.HUNT or _speed > MOVES_FROM:
				root = BURIED
		&"erupt":
			root = BURIED if _artist().seconds_to_strike() < INF else ROOT_TALL
		&"delve":
			root = BURIED
		&"snap":
			root = ROOT_LUNGE
		&"flail":
			root = ROOT_SLAM
		&"gyre":
			root = ROOT_TALL

	return root


## O anel onde ela vai estourar, quando a corrida por baixo acaba.
func _warn_of_the_burst() -> void:
	if _move_name() != &"erupt":
		_is_warned = false

		return

	var left: float = _artist().seconds_to_strike()

	if _is_warned or left > WARNS_BEFORE or not is_inside_tree():
		return

	_is_warned = true
	WarnRing.lay(_world(), global_position, ERUPT_RADIUS * _creature.size, left)


## O monte incha enquanto ela cava; a borda do buraco fica enquanto está fora.
func _show_earth(delta: float) -> void:
	var under: float = 1.0 if is_buried() and _dead <= 0.0 else 0.0
	var swell: float = clampf(0.45 + _speed * 0.25, 0.0, 1.15) * under
	var grown: float = move_toward(_mound.scale.x, maxf(swell, 0.01), delta * 5.0)
	var tremble: float = 1.0 + 0.09 * sin(_seconds * 31.0) * clampf(_speed, 0.0, 1.0)

	_mound.scale = Vector3(grown, grown * tremble, grown)
	_mound.visible = grown > 0.05
	grown = move_toward(_rim.scale.x, maxf(1.0 - under, 0.01), delta * 7.0)
	_rim.scale = Vector3.ONE * grown
	_rim.visible = grown > 0.05


## A curva de agora, elo a elo.
func _bend(delta: float, alarm: float) -> void:
	var curve: Array[float] = _curve()
	var turn: float = _sweep_turn()
	var is_gyring: bool = _move_name() == &"gyre"
	var wishes: PackedVector3Array = []

	for link in LINKS:
		var tip: float = float(link) / (LINKS - 1)
		var pitch: float = curve[link] + 0.06 * sin(_seconds * 2.1 - link * 0.6)
		var side: float = turn * (0.35 + 0.65 * tip) + 0.1 * sin(_seconds * 1.3 - link * 0.5) * tip

		if is_gyring:
			# Uma broca: a volta anda pelo corpo.
			pitch = 0.55 * smoothstep(0.0, 0.3, tip) * (1.0 + 0.6 * alarm)
			side = link * 0.75 - _artist()._clock * 17.0

		if _creature != null and _creature._stun > 0.0:
			side += sin(_seconds * 17.0 - link) * 0.35

		wishes.append(Vector3(sin(side) * sin(pitch), cos(pitch), cos(side) * sin(pitch)))

	_chain.follow(
		global_basis.orthonormalized(),
		wishes,
		delta,
		SWIFT_IN_BLOW if _move_name() != &"" else SWIFT,
		LAG
	)


func _curve() -> Array[float]:
	var since: float = _since()
	var curve: Array[float] = GUARD

	if _dead > 0.0:
		return LIMP

	if is_buried():
		return TALL

	match _move_name():
		&"erupt":
			curve = TALL if since < ERUPT_SECONDS or since == INF else GUARD
		&"snap":
			curve = LUNGE if since < LUNGE_SECONDS else COCK
		&"flail":
			curve = SLAM if since < STUCK_SECONDS else (REAR if since == INF else GUARD)
		&"scythe":
			curve = SWEEP if absf(_from_strike()) < SWEEP_SECONDS else GUARD
		&"spew":
			curve = LUNGE if since < 0.1 else COCK
		&"delve":
			curve = TALL

	return curve


## A varrida: arma de um lado e passa para o outro em volta do acerto.
func _sweep_turn() -> float:
	if _move_name() != &"scythe" or _from_strike() > SWEEP_SECONDS * 2.0:
		return 0.0

	return lerpf(
		-SWEEP_TURN,
		SWEEP_TURN,
		smoothstep(-SWEEP_SECONDS * 0.6, SWEEP_SECONDS * 0.6, _from_strike())
	)


## Segundos desde o acerto único do golpe (negativo antes dele).
func _from_strike() -> float:
	return _since() if _since() < INF else -_artist().seconds_to_strike()


## As quatro pétalas: respiram em guarda, abrem no aviso, fecham de estalo no acerto.
func _gape(delta: float, alarm: float) -> void:
	var open: float = OPEN.x + 0.07 * sin(_seconds * 2.7)
	var core: Skeleton3D = _bones

	match _move_name():
		&"erupt":
			open = OPEN.y if _since() < ERUPT_SECONDS or alarm > 0.0 else open
		&"spew":
			open = OPEN.y if _since() < 0.12 else OPEN.y * 0.5 * alarm
		&"":
			pass
		_:
			open = lerpf(OPEN.x, OPEN.y, alarm)

	if _dead > 0.0:
		open = OPEN.y * 0.6

	_open = lerpf(_open, open, minf(delta * 22.0, 1.0))

	for index in PETALS:
		var bone: int = core.find_bone("petal%d" % index)

		core.set_bone_pose_rotation(
			bone,
			(
				Quaternion(_hinges[index], _open)
				* core.get_bone_rest(bone).basis.get_rotation_quaternion()
			)
		)


## O eixo em que a pétala abre para fora, visto do elo da cabeça.
func _hinge(index: int) -> Vector3:
	var bone: int = _bones.find_bone("petal%d" % index)
	var root: Vector3 = _bones.get_bone_global_rest(bone).origin
	var outward: Vector3 = Vector3(root.x, 0.0, root.z).normalized()
	var head: Basis = _bones.get_bone_global_rest(_bones.get_bone_parent(bone)).basis

	return (head.orthonormalized().inverse() * Vector3.UP.cross(outward)).normalized()


func _world() -> Node:
	return _creature.get_parent() if _creature != null else get_parent()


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
