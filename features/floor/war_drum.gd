class_name WarDrum
extends Node3D
## O tambor de guerra da cidadela: com a luta começada, um goblin de espada larga o herói e corre
## para ele. Três batidas e saem mais goblins das tocas em volta, um por vez. Quem bate no goblin a
## caminho, ou no meio das batidas, cala o tambor; depois de um tempo outro tenta. Os que saem das
## tocas são de uma vez só, até o herói ir longe. Referência: as trompas e os sinos de alarme dos
## acampamentos do Elden Ring e do Breath of the Wild, em que calar o vigia é a primeira escolha.
## Só o que se vê e se ouve avisa: não há texto. Números do Claude, o dono não escolheu.

signal beaten(count: int)
signal called(goblins: Array[Creature])
signal silenced

const DRUMMERS: Array[Creature.Species] = [Creature.Species.GOBLIN_RAGGED, Creature.Species.GOBLIN]
const CALLED: Creature.Species = Creature.Species.GOBLIN_RAGGED
const BEATS: int = 3
## Entre uma batida e a outra, e quando, no gesto, a mão chega ao couro.
const BEAT_SECONDS: float = 0.85
const HIT_SECONDS: float = 0.4
const REACH: float = 0.3
const GESTURE: StringName = &"arts/rip_up"
## Quem está mais perto do herói que isto fica e luta.
const FREE_DISTANCE: float = 3.5
## O herói tem de estar a esta distância do tambor para alguém pensar nele.
const HEARD: float = 45.0
## Calado, ninguém tenta de novo antes disto.
const HUSH_SECONDS: float = 9.0
const DOOR_SECONDS: float = 0.5
## O herói longe assim, tudo volta ao começo (CreatureRings.SLEEP_DISTANCE).
const FORGET: float = 150.0
const LOOK_SECONDS: float = 0.25
const DUST_HEIGHT: float = 1.3
## O couro do lado de quem bate, na peça war_drum: o meio dele, a inclinação, o raio, e o quanto e
## por quanto tempo treme com a batida.
const SKIN_HEIGHT: float = 1.75
const SKIN_REACH: float = 0.62
const SKIN_TILT: float = 78.0
const SKIN_RADIUS: float = 1.04
const SHIVER: float = 0.11
const SHIVER_SECONDS: float = 0.5
const SHIVER_RATE: float = 58.0
const BOOM: AudioStream = preload("res://art/audio/war_drum.wav")
## A última batida é mais funda: é a que chama.
const PITCHES: Array[float] = [1.0, 1.06, 0.86]

var prey: Node3D
## O chão do lugar, como nos cercados: (x, z) -> altura no mundo.
var ground: Callable
## Onde o goblin para, no mundo, e o chão de onde ele e os chamados não saem.
var stand: Vector3
var area: Rect2
## As portas das tocas, no mundo.
var doors: PackedVector2Array
var drummer: Creature

var _row: Dictionary
var _beats: int = 0
var _clock: float = 0.0
var _hush: float = 0.0
var _look: float = 0.0
var _health: float = 0.0
var _is_spent: bool = false
var _called: Array[Creature] = []
var _shiver: float = 0.0
var _skin: MeshInstance3D = MeshInstance3D.new()
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


## row (a planta, em metros dela): drum, stand, area, doors; floor_at: o chão do lugar.
static func make(row: Dictionary, floor_at: Callable) -> WarDrum:
	var drum: WarDrum = WarDrum.new()

	drum.name = "WarDrum"
	drum.ground = floor_at
	drum._row = row

	return drum


## O lugar só tem posição no mundo depois de montado: as contas são feitas ao entrar nele.
func _ready() -> void:
	var corner: Vector3 = (get_parent() as Node3D).global_position
	var flat: Vector2 = Vector2(corner.x, corner.z)

	stand = _on_floor(flat + _row["stand"])
	area = Rect2(_row["area"].position + flat, _row["area"].size)
	doors = Transform2D(0.0, flat) * PackedVector2Array(_row["doors"])
	global_position = _on_floor(flat + _row["drum"])
	_voice.stream = BOOM
	_voice.unit_size = 14.0
	_voice.max_distance = 130.0
	_voice.position.y = 1.7
	_voice.bus = &"Effects" if AudioServer.get_bus_index(&"Effects") >= 0 else &"Master"
	add_child(_voice)
	_stretch_skin()
	add_to_group(Destruction.RESTORABLE_GROUP)


func _physics_process(delta: float) -> void:
	_hush = maxf(_hush - delta, 0.0)
	_shiver_skin(delta)

	if drummer != null:
		_watch_drummer()

		return

	_look -= delta

	if _look > 0.0 or not is_instance_valid(prey):
		return

	_look = LOOK_SECONDS

	var distance: float = global_position.distance_to(prey.global_position)

	if distance > FORGET:
		restore()
	elif distance <= HEARD and not _is_spent and _hush <= 0.0:
		_send_one()


## Tudo como antes de o herói chegar; os chamados somem.
func restore() -> void:
	_let_go()
	_is_spent = false
	_hush = 0.0

	for goblin in _called.filter(is_instance_valid):
		goblin.queue_free()

	_called.clear()


func is_spent() -> bool:
	return _is_spent


## O goblin livre mais perto do tambor, com a luta já começada na área dele.
func _send_one() -> void:
	var nearest: Creature = null
	var least: float = INF

	for node in get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		var goblin: Creature = node as Creature

		if goblin == null or not _can_go(goblin):
			continue

		var distance: float = goblin.global_position.distance_to(stand)

		if distance < least:
			nearest = goblin
			least = distance

	if nearest != null:
		_send(nearest)


func _can_go(goblin: Creature) -> bool:
	return (
		goblin.species in DRUMMERS
		and not goblin.is_archer
		and goblin.mood() == Creature.Mood.HUNT
		and not goblin.vitals.is_dead()
		and not goblin.is_winding_up()
		and area.has_point(Vector2(goblin.global_position.x, goblin.global_position.z))
		and goblin.global_position.distance_to(prey.global_position) >= FREE_DISTANCE
	)


func _send(goblin: Creature) -> void:
	drummer = goblin
	_beats = 0
	_clock = 0.0
	_health = goblin.vitals.value(Vitals.Pool.HEALTH)
	goblin.go_on_errand(_run_to_drum)


## Quem apanha larga o recado e volta à luta.
func _watch_drummer() -> void:
	var is_gone: bool = not is_instance_valid(drummer) or drummer.vitals.is_dead()

	if is_gone or PlayerCombat.is_fallen(prey) or _is_drummer_hurt():
		_hush = HUSH_SECONDS
		_let_go()
		silenced.emit()


func _is_drummer_hurt() -> bool:
	return drummer.vitals.value(Vitals.Pool.HEALTH) < _health


func _let_go() -> void:
	if is_instance_valid(drummer):
		drummer.end_errand()

	drummer = null


## O passo do goblin mandado (Creature.Mood.ERRAND).
func _run_to_drum(delta: float) -> void:
	var way: Vector3 = drummer._flat(stand - drummer.global_position)

	PlayerCombat.feel_hunted(prey, drummer)

	if way.length() > REACH:
		drummer._move_along(way, CreatureStats.SPEED_BY_SPECIES[drummer.species].y, delta)

		return

	drummer._face(drummer._flat(global_position - drummer.global_position), delta)

	if _clock <= 0.0:
		drummer._body._play_once(GESTURE)

	var is_hitting: bool = _clock < HIT_SECONDS and _clock + delta >= HIT_SECONDS

	_clock += delta

	if _clock >= BEAT_SECONDS:
		_clock = 0.0

	if is_hitting:
		_beat()


func _beat() -> void:
	_voice.pitch_scale = PITCHES[_beats]
	_voice.play()
	_shiver = SHIVER_SECONDS
	FallDust.burst(get_parent(), global_position, DUST_HEIGHT)
	_beats += 1
	beaten.emit(_beats)

	if _beats < BEATS:
		return

	_is_spent = true
	_let_go()
	_empty_the_huts()


## Um couro por cima do da peça, só para se ver a batida.
func _stretch_skin() -> void:
	var disc: CylinderMesh = CylinderMesh.new()
	var way: Vector3 = stand - global_position

	disc.top_radius = SKIN_RADIUS
	disc.bottom_radius = SKIN_RADIUS
	disc.height = 0.02
	disc.radial_segments = 20
	disc.material = DungeonSurfaces.of("canvas")
	_skin.mesh = disc
	_skin.rotation = Vector3(deg_to_rad(SKIN_TILT), atan2(way.x, way.z), 0.0)
	add_child(_skin)
	_shiver_skin(0.0)


func _shiver_skin(delta: float) -> void:
	var left: float = _shiver / SHIVER_SECONDS

	_shiver = maxf(_shiver - delta, 0.0)
	_skin.position = (
		Vector3.UP * SKIN_HEIGHT
		+ _skin.basis.y * (SKIN_REACH + SHIVER * left * left * cos(_shiver * SHIVER_RATE))
	)


func _empty_the_huts() -> void:
	for door in doors:
		await get_tree().create_timer(DOOR_SECONDS, true, true).timeout

		# O herói já foi embora, ou o mundo foi restaurado.
		if not is_inside_tree() or not _is_spent:
			return

		_called.append(_call_from(door))

	called.emit(_called)


func _call_from(door: Vector2) -> Creature:
	var goblin: Creature = Creature.new()

	goblin.species = CALLED
	goblin.prey = prey
	goblin.ground = ground
	goblin.pen = area
	goblin.group = _called
	add_child(goblin)
	goblin.global_position = _on_floor(door)
	goblin.home = goblin.global_position
	goblin.alert()

	return goblin


## No terreiro, fora da caverna, o chão é o do lugar (0).
func _on_floor(spot: Vector2) -> Vector3:
	var height: float = ground.call(spot.x, spot.y)

	return Vector3(
		spot.x, (get_parent() as Node3D).global_position.y if is_nan(height) else height, spot.y
	)
