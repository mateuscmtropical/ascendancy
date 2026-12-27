class_name HoarskullModel
extends ArtModel
## O corpo da Hoarskull (tools_src/build_hoarskull.py): a caveira de um lobo e vinte e dois cacos de
## gelo soltos no ar. Sem osso nem animação: cada caco tem um lugar em cada formação (coroa e
## braços em guarda; espada, anel, lança, leque, estilhaço no golpe) e voa até ele. Os olhos e o
## gelo acendem no aviso. Montado no _init para o corpo do bicho já achar as malhas.

const MODEL: PackedScene = preload("res://art/creatures/hoarskull/hoarskull.glb")
const GLOW: String = "M_HoarGlow"
const ICE: String = "M_HoarIce"
const HOVER: float = 1.35
const FALLEN: float = 0.14
## A barra e o cristal ficam em cima disto.
const TOP: float = 2.1
const LONGS: int = 6
const MIDS: int = 8
const CHIPS: int = 8
const SKULL_SPOT: Vector3 = Vector3(0.0, 0.12, 0.12)
## A caveira é maior que a de um lobo, e o focinho, mais curto.
const SKULL_SIZE: Vector3 = Vector3(1.5, 1.45, 1.12)
const JAW_SPOT: Vector3 = Vector3(0.0, 0.05, -0.08)
## Rapidez dos cacos: em guarda, no golpe e no estilhaço.
const SWIFT: Vector3 = Vector3(7.0, 24.0, 34.0)
const SHINE: Vector2 = Vector2(1.6, 8.0)
const ICE_SHINE: Vector2 = Vector2(0.35, 1.7)
const SHINES_BEFORE: float = 0.5
const LIGHT_COLOR: Color = Color(0.45, 0.8, 1.0)
const LIGHT_RANGE: float = 5.0
## Quanto tempo o corte leva, em volta do acerto, e quanto ela fica nua depois do estilhaço.
const CUT_SECONDS: float = 0.17
const BARE_SECONDS: float = 1.0
const SHATTER_REACH: float = 2.8
## De que lado a espada vem em cada um dos três cortes, e a mão dela.
const CUT_FROM: Array[Vector3] = [Vector3(1.0, 0.35, -0.5), Vector3(-1.0, 0.2, -0.5)]
const HAND: Vector3 = Vector3(0.25, -0.12, 0.3)
## Na saraivada: quanto o corpo ainda vai com o caco que saiu, o tranco dela, e de onde o próximo
## parte, armado e solto (à frente do focinho).
const SHOT_SECONDS: float = 0.1
const KICK: float = 0.34
const LOADED: Vector3 = Vector3(0.0, 0.55, -0.35)
const AIMED: Vector3 = Vector3(0.0, 0.3, 0.55)

static var _meshes: Dictionary[StringName, Mesh] = {}

var _body: Node3D = Node3D.new()
var _skull: MeshInstance3D
var _jaw: MeshInstance3D
var _shards: Array[MeshInstance3D] = []
var _cold: StandardMaterial3D
var _seconds: float = 0.0
var _high: float = HOVER
var _lean: float = 0.0
var _turn: float = 0.0
## O tranco de cada caco que sai: o corpo vai para trás (metros).
var _kick: float = 0.0
var _last_spot: Vector3
var _last_move: StringName = &""
var _dead: float = 0.0


func _init() -> void:
	add_child(_body)
	_body.position.y = HOVER
	_skull = _put(&"skull", _body, SKULL_SPOT)
	_skull.scale = SKULL_SIZE
	_jaw = _put(&"jaw", _skull, JAW_SPOT)

	for index in LONGS + MIDS + CHIPS:
		var kind: StringName = &"shard_long"

		if index >= LONGS:
			kind = &"shard_mid" if index < LONGS + MIDS else &"shard_chip"

		_shards.append(_put(kind, _body, Vector3.ZERO))

	_carry_light(_body, Vector3(0.0, 0.2, 0.6), LIGHT_COLOR, LIGHT_RANGE)
	_shine = _own_look(GLOW)
	_cold = _own_look(ICE)


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_seconds = randf() * 10.0
	_last_spot = global_position

	for index in _shards.size():
		_shards[index].transform = _place(index)


## O que ela atira (ArtStrike).
func missile() -> Mesh:
	return _meshes[&"shard_long"]


## De onde sai o caco: o que acabou de voar.
func muzzle() -> Vector3:
	return _shards[clampi(_artist()._done - 1, 0, LONGS - 1)].global_position


## Os cacos estão longe: ela está nua.
func is_bare() -> bool:
	return _move_name() == &"shatter" and _since() < BARE_SECONDS


func top() -> float:
	return TOP


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var speed: float = global_position.distance_to(_last_spot) / maxf(delta, 0.001)
	var alarm: float = _alarm(SHINES_BEFORE)

	_last_spot = global_position
	_seconds += delta
	_turn += delta * (13.0 if _move_name() == &"halo" else 0.9)

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 2.4)

	_warn_of_the_burst()
	_float(delta, speed, alarm)
	_shine.emission_energy_multiplier = lerpf(SHINE.x, SHINE.y, alarm) * (1.0 - _dead)
	_cold.emission_energy_multiplier = lerpf(ICE_SHINE.x, ICE_SHINE.y, alarm) * (1.0 - _dead)
	_light.light_energy = lerpf(0.7, 2.8, alarm) * (1.0 - _dead)

	if _is_near():
		_fly(delta)


func _left() -> float:
	return _artist().seconds_to_strike()


func _warn_of_the_burst() -> void:
	var move: StringName = _move_name()

	if move == &"shatter" and _last_move != move and is_inside_tree():
		WarnRing.lay(
			_creature.get_parent(),
			_creature.global_position,
			SHATTER_REACH * _creature.size,
			_left()
		)

	_last_move = move


## A caveira: boia, abaixa para investir, treme antes de estilhaçar, cai quando morre.
func _float(delta: float, speed: float, alarm: float) -> void:
	var high: float = HOVER + 0.07 * sin(_seconds * 1.9)
	var lean: float = 0.3 * clampf(speed / 4.0, 0.0, 1.0)
	var shake: float = 0.0
	var kick: float = 0.0
	var haste: float = 1.0

	match _move_name():
		&"lance":
			lean = 0.35 if _left() < 0.3 else -0.35
			high = HOVER - 0.2 if _left() < 0.3 else HOVER
		&"cleave":
			lean = 0.25 if _since() < CUT_SECONDS else -0.15
		&"thorns":
			# Empina com as garras no alto e desce com o corpo todo.
			haste = 1.9
			high = HOVER - 0.45 if _since() < 0.5 else HOVER + 0.5
			lean = 0.6 if _since() < 0.5 else -0.65
			kick = -0.3 if _since() < 0.5 else 0.25
		&"shatter":
			shake = 0.02 * alarm
			lean = -0.6 if is_bare() else 0.2
		&"volley":
			# Um bote de cabeça por caco, e o tranco dele.
			haste = 2.0
			high = HOVER + 0.2
			lean = 0.5 if _fires(SHOT_SECONDS) else -0.45 * alarm
			kick = KICK if _fires(SHOT_SECONDS) else -0.15 * alarm
		&"drift":
			lean = -0.4

	if _creature != null and _creature._stun > 0.0:
		lean = sin(_seconds * 16.0) * 0.4

	if _dead > 0.0:
		high = lerpf(high, FALLEN, _dead * _dead)
		lean = 0.2

	_high = lerpf(_high, high, minf(delta * 9.0 * haste, 1.0))
	_lean = lerpf(_lean, lean, minf(delta * 11.0 * haste, 1.0))
	_kick = lerpf(_kick, kick, minf(delta * 11.0 * haste, 1.0))
	_body.position = Vector3(0.0, _high, -_kick)
	_skull.position = SKULL_SPOT + Vector3(sin(_seconds * 71.0), cos(_seconds * 83.0), 0.0) * shake
	_skull.basis = (
		Basis
		. from_euler(Vector3(_lean, 0.0, 0.1 * sin(_seconds * 1.3) + _dead * 1.1))
		. scaled_local(SKULL_SIZE)
	)
	_jaw.rotation.x = lerpf(0.08 + 0.05 * sin(_seconds * 2.2), 0.7, maxf(alarm, _dead * 0.6))


func _fly(delta: float) -> void:
	var swift: float = SWIFT.x

	if _move_name() != &"":
		swift = SWIFT.z if is_bare() and _since() < 0.2 else SWIFT.y

	for index in _shards.size():
		var shard: MeshInstance3D = _shards[index]
		var place: Transform3D = _place(index)
		var pull: float = 1.0 - exp(-delta * swift * (1.0 - 0.025 * index))

		shard.position = shard.position.lerp(place.origin, pull)
		shard.quaternion = (
			shard.quaternion.slerp(place.basis.get_rotation_quaternion(), pull).normalized()
		)
		shard.scale = shard.scale.lerp(Vector3.ONE * _size_of(index), pull)


## O caco que já voou no herói some, e volta a crescer depois do golpe.
func _size_of(index: int) -> float:
	return 0.02 if _move_name() == &"volley" and index < _artist()._done else 1.0


## O lugar deste caco na formação de agora, no corpo dela (+Z é a frente; o caco aponta para +Y).
func _place(index: int) -> Transform3D:
	var place: Transform3D = _in_guard(index)

	if _dead > 0.0:
		return _strewn(index, 0.5 + 0.09 * index, -_high + 0.06)

	match _move_name():
		&"cleave":
			place = _in_blade(index)
		&"halo":
			place = _in_halo(index)
		&"lance":
			place = _in_lance(index)
		&"volley" when index < LONGS:
			place = _in_fan(index)
		&"volley" when index < LONGS + MIDS:
			place = _in_wing(index)
		&"thorns" when index < LONGS + MIDS and _since() < 0.7:
			place = _in_ground(index)
		&"thorns" when index < LONGS + MIDS and _left() < INF:
			place = _in_claw(index)
		&"shatter":
			place = (
				_strewn(index, SHATTER_REACH * (0.6 + 0.4 * fmod(index * 0.37, 1.0)), -0.7)
				if is_bare()
				else _clenched(index)
			)

	return place


## Coroa de cacos compridos atrás da caveira, dois braços, e um rabo de lascas até o chão.
func _in_guard(index: int) -> Transform3D:
	var loose: float = 1.45 if _creature != null and _creature._stun > 0.0 else 1.0
	var bob: float = 0.03 * sin(_seconds * 2.3 + index * 1.7)

	if index < LONGS:
		var angle: float = lerpf(-1.35, 1.35, index / (LONGS - 1.0))
		var way: Vector3 = Vector3(sin(angle), cos(angle) * 0.9, -0.35)

		return _at(way * (0.52 + bob) * loose + Vector3(0.0, 0.05, -0.12), way)

	if index < LONGS + MIDS:
		var side: float = 1.0 if index % 2 == 0 else -1.0
		var down: float = floorf((index - LONGS) * 0.5) / 3.0
		var spot: Vector3 = Vector3(
			side * (0.46 + 0.14 * sin(down * PI)), 0.02 - down * 0.72 + bob, 0.02 + down * 0.38
		)

		return _at(spot * Vector3(loose, 1.0, loose), Vector3(side * 0.12, -1.0, 0.45))

	var share: float = (index - LONGS - MIDS) / (CHIPS - 1.0)
	var around: float = _turn * 2.0 + share * 5.0
	var wide: float = lerpf(0.26, 0.07, share) * loose

	return _at(
		Vector3(sin(around) * wide, -0.28 - share * 0.85 + bob, cos(around) * wide - 0.05),
		Vector3(cos(around) * 0.5, -1.0, -sin(around) * 0.5)
	)


## Todos em linha: a espada. Os dois primeiros cortes cruzam, o terceiro cai de cima.
func _in_blade(index: int) -> Transform3D:
	var way: Vector3 = _blade_way()
	var flat: Vector3 = way.cross(Vector3.UP).normalized()
	var along: float = 0.3 + index * 0.115
	var off: float = (0.07 if index % 2 == 0 else -0.07) * (1.0 - index / 26.0)

	if index < LONGS:
		along = 0.75 + index * 0.3
		off *= 0.5

	return _at(HAND + way * along + flat * off, way)


func _blade_way() -> Vector3:
	var artist: CreatureArtist = _artist()
	var cut: int = artist._done if artist.is_striking() else artist._done - 1
	var share: float

	# Logo depois do acerto, ela ainda termina aquele corte.
	if _since() < CUT_SECONDS:
		cut = artist._done - 1
		share = 0.5 + 0.5 * _since() / CUT_SECONDS
	else:
		share = clampf(0.5 - 0.5 * _left() / CUT_SECONDS, 0.0, 0.5) if artist.is_striking() else 1.0

	if cut >= 2:
		return Vector3(0.05, 1.0, -0.55).slerp(Vector3(0.0, -0.35, 1.0).normalized(), share)

	var from: Vector3 = CUT_FROM[cut]

	return (
		Vector3(
			lerpf(from.x, -from.x, share), lerpf(from.y, -0.1, share), sin(share * PI) * 1.5 - 0.35
		)
		. normalized()
	)


func _in_halo(index: int) -> Transform3D:
	var ring: int = 0 if index < LONGS else (1 if index < LONGS + MIDS else 2)
	var angle: float = _turn + TAU * index / [LONGS, MIDS, CHIPS][ring]
	var wide: float = [1.75, 1.25, 0.8][ring] * (0.35 if _since() == INF and _left() > 0.3 else 1.0)
	var out: Vector3 = Vector3(sin(angle), 0.0, cos(angle))

	return _at(
		out * wide + Vector3.DOWN * (0.3 + 0.1 * ring),
		Vector3(out.z, 0.12 * sin(angle * 2.0), -out.x) + out * 0.35
	)


## Ponta de lança: os compridos à frente, o resto em cauda.
func _in_lance(index: int) -> Transform3D:
	var angle: float = _seconds * 9.0 + index * 2.4
	var back: float = 0.0 if index < LONGS else (index - LONGS) * 0.11
	var wide: float = 0.1 if index < LONGS else 0.16 + back * 0.12
	var ahead: float = 0.85 - 0.12 * index if index < LONGS else 0.2 - back

	if _left() > 0.3 and _since() == INF:
		ahead -= 0.45

	return _at(Vector3(sin(angle) * wide, cos(angle) * wide - 0.15, ahead + 0.15), Vector3.BACK)


## O leque aberto atrás da cabeça; o caco da vez desce para o meio, recua e sai com a cabeçada.
func _in_fan(index: int) -> Transform3D:
	var angle: float = lerpf(-1.25, 1.25, index / (LONGS - 1.0))
	var out: Vector3 = Vector3(sin(angle), cos(angle) * 0.85 + 0.15, 0.0)
	var loaded: float = _alarm(0.2) if _since() < INF else _alarm(0.45)

	if index == _artist()._done and _left() < INF:
		return _at(
			LOADED.lerp(AIMED, smoothstep(0.75, 1.0, loaded)),
			out.slerp(Vector3(0.0, -0.1, 1.0).normalized(), minf(loaded * 2.0, 1.0))
		)

	return _at(out * 0.95 + Vector3(0.0, 0.1, -0.25), out * 0.6 + Vector3.BACK * 0.5)


## Os braços abertos para trás como asas, e à frente em cada tiro.
func _in_wing(index: int) -> Transform3D:
	var side: float = 1.0 if index % 2 == 0 else -1.0
	var down: float = floorf((index - LONGS) * 0.5) / 3.0

	if _fires(SHOT_SECONDS):
		return _at(
			Vector3(side * (0.5 - 0.12 * down), -0.05 - 0.2 * down, 0.2 + 0.7 * down),
			Vector3(side * -0.15, -0.2, 1.0)
		)

	return _at(
		Vector3(side * (0.5 + 0.5 * down), 0.1 + 0.3 * sin(down * PI), -0.1 - 0.5 * down),
		Vector3(side * 0.7, 0.1 - 0.5 * down, -0.7)
	)


## Duas garras no alto, antes de cravar.
func _in_claw(index: int) -> Transform3D:
	var side: float = 1.0 if index % 2 == 0 else -1.0
	var along: float = floorf(index * 0.5) / ((LONGS + MIDS) * 0.5 - 1.0)
	var shake: float = 0.02 * sin(_seconds * 50.0 + index) * _alarm(0.3)

	return _at(
		Vector3(side * (0.45 + 0.35 * sin(along * PI)) + shake, 0.15 + along * 0.95, along * 0.45),
		Vector3(side * 0.5 * cos(along * PI), 1.0 - along * 0.7, 0.25 + along * 0.8)
	)


func _in_ground(index: int) -> Transform3D:
	var angle: float = lerpf(-0.9, 0.9, fmod(index * 0.37, 1.0))
	var far: float = 0.65 + 0.3 * fmod(index * 0.61, 1.0)

	return _at(
		Vector3(sin(angle) * far, -_high + 0.25, cos(angle) * far),
		Vector3(-sin(angle) * 0.3, -1.0, 0.35)
	)


## Apertados na caveira, tremendo, antes de estilhaçar.
func _clenched(index: int) -> Transform3D:
	var angle: float = index * 2.399
	var up: float = 1.0 - 2.0 * (index + 0.5) / _shards.size()
	var way: Vector3 = Vector3(
		sin(angle) * sqrt(1.0 - up * up), up, cos(angle) * sqrt(1.0 - up * up)
	)
	var tremble: float = 1.0 + 0.12 * sin(_seconds * 60.0 + index) * _alarm(SHINES_BEFORE)

	return _at(way * lerpf(0.55, 0.4, _alarm(SHINES_BEFORE)) * tremble, way)


## Espalhados em volta, a esta distância e altura.
func _strewn(index: int, far: float, high: float) -> Transform3D:
	var angle: float = index * 2.399
	var way: Vector3 = Vector3(sin(angle), 0.0, cos(angle))

	return _at(way * far + Vector3.UP * high, way + Vector3.UP * 0.15)


static func _at(spot: Vector3, way: Vector3) -> Transform3D:
	var up: Vector3 = way.normalized()

	return Transform3D(
		Basis(Quaternion(Vector3.UP, up) if up.y > -0.999 else Quaternion(Vector3.RIGHT, PI)), spot
	)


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
