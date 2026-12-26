class_name TowerRoc
extends Node3D
## A Tower Roc, a ave gigante das elo-torres: não é para matar. Dorme de noite no ninho, de dia dá
## voltas largas e volta; quem sobe à torre ela avisa com um grito, e só luta com quem mexe no
## ninho ou bate nela (RocQuarrel). Carne crua três vezes (RocTrust) e ela passa a deixar o herói se
## segurar na pata e o leva à torre seguinte. Referências: Avion (Shadow of the Colossus), o grifo
## de Dragon's Dogma 2. Corpo e poses em tools_src/build_roc.py e roc_pose.py. Números do Claude, o
## dono não escolheu.

signal landed(tower: int)

enum State { ROOST, LEAVE, FLY, LAND, WARN, EAT, BOW, QUARREL }

const BODY: PackedScene = preload("res://art/creatures/roc/roc.glb")
const LOOPS: Array[StringName] = [&"Perch", &"Sleep", &"Fly", &"Glide", &"Carry", &"Dive"]
const PACE: float = 25.0
const SLOWEST: float = 6.0
const EASE_METRES: float = 70.0
## Dentro do clipe TakeOff: quando os pés deixam o ninho; e a duração dos dois.
const LIFTS_OFF: float = 1.05
const TAKE_OFF: float = 1.6
const LANDING: float = 2.0
const TOUCHES_DOWN: float = 1.05
const ROOST_SECONDS: Vector2 = Vector2(45.0, 90.0)
## Quem chega perto do ninho a mantém em casa, e a que distância ela grita.
const STAYS_FOR: float = 70.0
const WARN_AGAIN: float = 9.0
const PATROL: Vector2 = Vector2(150.0, 34.0)
## Do pé dela pendurado até os pés de quem se segura.
const HANGS: float = 2.0
const CLAW: Vector3 = Vector3(0.86, 0.0, 0.1)
const TURN: float = 1.8
## A caça que ela traz de uma volta em cada duas, a que parte da volta ela a pega, e onde a larga.
const PREY: PackedScene = preload("res://art/town/farm/animals/pig.gltf")
const CATCHES_AT: float = 0.55
const LEFT_AT: Vector3 = Vector3(0.3, 0.35, 2.5)
const EAT_SECONDS: float = 3.0
const SOUNDS: Dictionary[StringName, Array] = {
	&"cry": ["res://art/audio/creatures/boitata_roar.tres", 8.0, 1.75],
	&"call": ["res://art/audio/creatures/mula_cry.tres", 4.0, 1.5],
	&"wing": ["res://art/audio/swing_kick.tres", 6.0, 0.32],
	&"thud": ["res://art/audio/knight/knight_slam.tres", 0.0, 0.9],
	&"peck": ["res://art/audio/creatures/creature_wolf_strike.tres", 4.0, 0.6],
}

var towers: Array[RocTower] = []
var home: int = 1
var state: State = State.ROOST
var rider: PlayerController
var quarrel: RocQuarrel

var _hero: PlayerController
var _is_night: Callable
var _clock: float = 0.0
var _stays: float = 20.0
var _route: RocRoute
var _prey: Node3D
var _hunts: bool = true
var _goal: int = 1
var _next: State = State.ROOST
var _warned: float = -INF
var _seconds: float = 0.0
var _beat: float = 0.0
var _player: AnimationPlayer
var _voices: Dictionary[StringName, AudioStreamPlayer3D] = {}
var _solid: CollisionShape3D = CollisionShape3D.new()


## is_night: sem argumentos, diz se é hora de dormir.
func _init(places: Array[RocTower], hero: PlayerController, is_night: Callable) -> void:
	name = "TowerRoc"
	towers = places
	_hero = hero
	_is_night = is_night
	quarrel = RocQuarrel.new(self, hero)


func _ready() -> void:
	var body: Node3D = BODY.instantiate()
	var wall: AnimatableBody3D = AnimatableBody3D.new()
	var shape: CapsuleShape3D = CapsuleShape3D.new()

	add_child(body)
	_player = body.find_children("*", "AnimationPlayer", true, false)[0]

	paint(body)

	for clip in LOOPS:
		_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR

	shape.radius = 1.0
	shape.height = 4.6
	_solid.shape = shape
	_solid.position = Vector3(0.0, 2.3, 0.0)
	wall.sync_to_physics = false
	wall.add_child(_solid)
	add_child(wall)
	add_to_group(Destruction.WORLD_IMPACT_GROUP)

	for what in SOUNDS:
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

		voice.stream = load(SOUNDS[what][0])
		voice.volume_db = SOUNDS[what][1]
		voice.pitch_scale = SOUNDS[what][2]
		voice.unit_size = 26.0
		voice.max_distance = 420.0
		voice.position = Vector3(0.0, 4.0, 1.5)
		add_child(voice)
		_voices[what] = voice

	global_position = towers[home].nest()
	play(&"Perch")


## A cor do corpo está nos vértices, e o importador não liga isso na primeira superfície.
static func paint(body: Node) -> void:
	for piece: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for surface in piece.mesh.get_surface_count():
			var look: BaseMaterial3D = piece.mesh.surface_get_material(surface)

			look.vertex_color_use_as_albedo = true


func _physics_process(delta: float) -> void:
	if HitFreeze.is_held(self):
		return
	_seconds += delta
	_clock += delta
	_solid.disabled = state in [State.LEAVE, State.FLY, State.LAND]

	match state:
		State.ROOST:
			_roost(delta)
		State.LEAVE:
			_leave(delta)
		State.FLY:
			_fly(delta)
		State.LAND:
			_land(delta)
		State.QUARREL:
			quarrel.advance(delta)
		_:
			_face(_hero.global_position, delta)

			if _clock > _player.current_animation_length - 0.05 or not _player.is_playing():
				enter(State.ROOST)

	if rider != null:
		_hold_rider()


func enter(next: State) -> void:
	state = next
	_clock = 0.0

	match next:
		State.ROOST:
			if _prey != null:
				_prey.queue_free()
				_prey = null

			_stays = randf_range(ROOST_SECONDS.x, ROOST_SECONDS.y)
			play(&"Sleep" if _is_night.call() else &"Perch", 0.6)
		State.LEAVE:
			play(&"TakeOff", 0.25)
		State.LAND:
			play(&"Land", 0.3)
		State.WARN:
			_warned = _seconds
			play(&"Threat", 0.2)
			sound(&"cry", 0.6)
		State.EAT:
			play(&"Eat", 0.3)
		State.BOW:
			play(&"Bow", 0.4)
			sound(&"call", 0.2)


func play(clip: StringName, blend: float = 0.35, pace: float = 1.0) -> void:
	if _player.current_animation != clip:
		_player.play(clip, blend, pace)


func sound(what: StringName, after: float = 0.0) -> void:
	if after > 0.0:
		await get_tree().create_timer(after, false, true).timeout

	if is_inside_tree():
		_voices[what].play()


## Parada num ninho, acordada ou não, sem nada a fazer.
func is_home() -> bool:
	return state in [State.ROOST, State.WARN, State.BOW]


func tower() -> RocTower:
	return towers[home]


## Leva quem se segurou à torre seguinte.
func carry(who: PlayerController) -> void:
	rider = who
	who.set_physics_process(false)
	who.velocity = Vector3.ZERO
	(who.get_node(^"CharacterModel") as CharacterModel).play_animation(&"combat/Jump_Air")
	fly_to((home + 1) % towers.size())


## Voa até o ninho goal; se é o dela mesma, dá uma volta antes.
func fly_to(goal: int) -> void:
	var from: Vector3 = tower().nest()

	_goal = goal

	if goal == home:
		_hunts = not _hunts
		_route = RocRoute.new(RocRoute.round_trip(from, PATROL.x, PATROL.y, randi()))
	else:
		_route = RocRoute.new(RocRoute.across(from, towers[goal].nest(), PATROL.y))

	enter(State.LEAVE)


## Outra rota já no ar (RocQuarrel).
func follow(points: Array[Vector3]) -> void:
	_route = RocRoute.new(points)


func route() -> RocRoute:
	return _route


## A briga acabou: vai para o ninho goal, de onde quer que esteja.
func quit_quarrel(goal: int) -> void:
	var nest: Vector3 = towers[goal].nest()
	var way: Vector3 = ((nest - global_position) * Vector3(1, 0, 1)).limit_length(1.0)

	_goal = goal

	if global_position.distance_to(tower().nest()) < 1.0 and goal == home:
		enter(State.ROOST)

		return

	follow(RocRoute.across(global_position - way * 0.1, nest, PATROL.y * 0.7))
	enter(State.LEAVE)


func eat() -> void:
	enter(State.EAT)
	RocTrust.feed()


func pose_player() -> AnimationPlayer:
	return _player


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var chest: Vector3 = global_position + Vector3.UP * 3.0
	var reach: float = impact.length + impact.half_width + impact.radius + 2.6
	var damage: float

	if context == self or not BlowAuthor.of(context) is PlayerController or rider != null:
		return

	if chest.distance_to(impact.origin) > reach:
		return

	damage = CreatureBlows.damage_of(impact, impact.energy, context)

	if damage <= 0.0:
		return

	var weight: CombatFeel.Weight = BlowContact.touch(
		get_parent(),
		impact,
		context,
		chest.lerp(impact.origin, 0.4),
		BlowSounds.Matter.FLESH,
		false
	)
	if context is PlayerController:
		var fighter: UnarmedFighter = context._fighter
		fighter.freeze.victim(self, HitFreeze.tier_of(fighter, weight))
	quarrel.hurt(damage)


func _roost(delta: float) -> void:
	var away: float = _hero.global_position.distance_to(global_position)
	var is_with_her: bool = tower().has_on_top(_hero)

	if is_with_her:
		_face(_hero.global_position, delta)
		play(&"Perch")

	if RocTrust.is_friend():
		_come_to_friend()
	elif is_with_her and _seconds - _warned > WARN_AGAIN:
		enter(State.WARN)

	if state == State.ROOST and away > STAYS_FOR and _clock > _stays and not _is_night.call():
		fly_to(home)


## O amigo está no alto de outra torre: ela vem buscá-lo.
func _come_to_friend() -> void:
	for index in towers.size():
		if index != home and _clock > 2.0 and towers[index].has_on_top(_hero):
			fly_to(index)

			return


func _leave(delta: float) -> void:
	_face(_route.spot(30.0), delta * 1.5)

	if _clock < LIFTS_OFF:
		return

	if _clock - delta < LIFTS_OFF:
		_wing(true)

	_route.travelled += lerpf(2.0, 13.0, (_clock - LIFTS_OFF) / (TAKE_OFF - LIFTS_OFF)) * delta
	global_position = global_position.lerp(_route.spot(), minf(delta * 9.0, 1.0))

	if _clock > TAKE_OFF:
		enter(State.FLY)


func _fly(delta: float) -> void:
	var way: Transform3D = _route.frame()

	advance_route(delta)

	if _goal == home and _hunts and _prey == null and rider == null:
		if _route.travelled > _route.length() * CATCHES_AT:
			_catch()

	if rider != null and _route.left() < 30.0:
		_set_down(delta)

		return

	global_transform = global_transform.interpolate_with(way, minf(delta * 5.0, 1.0))

	if _route.is_over():
		enter(State.LAND)


## Anda pela rota, mais devagar perto do fim, batendo asa quando sobe ou freia.
func advance_route(delta: float, pace: float = PACE) -> void:
	var share: float = clampf(_route.left() / EASE_METRES, 0.0, 1.0)
	var started: float = clampf(_route.travelled / EASE_METRES + 0.35, 0.0, 1.0)
	var speed: float = lerpf(SLOWEST, pace, minf(sqrt(share), started))
	var is_working: bool = _route.climb() > 0.03 or share < 0.7 or started < 1.0

	_route.travelled = minf(_route.travelled + speed * delta, _route.length())

	if rider != null or _prey != null:
		play(&"Carry", 0.5)
	else:
		play(&"Fly" if is_working or fmod(_clock, 9.0) < 3.0 else &"Glide", 0.6)

	_beat += delta

	if _player.current_animation != &"Glide" and _beat > _player.current_animation_length:
		_beat = 0.0
		_wing(false)


func _catch() -> void:
	_prey = PREY.instantiate()
	_prey.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), CLAW + Vector3.DOWN * 0.7)
	add_child(_prey)


## Antes do ninho ela passa rente ao passeio e solta quem trouxe em pé nele.
func _set_down(delta: float) -> void:
	var spot: Vector3 = towers[_goal].drop_spot()
	var wanted: Vector3 = spot + Vector3.UP * (HANGS + 0.15) - global_basis * CLAW

	global_position = global_position.move_toward(wanted, 9.0 * delta)
	_level(delta)

	if global_position.distance_to(wanted) < 0.12:
		let_go(spot)
		enter(State.LAND)


func let_go(spot: Vector3) -> void:
	var left: PlayerController = rider

	rider = null

	if left != null:
		left.global_position = spot + Vector3.UP * 0.1
		left.velocity = Vector3.ZERO
		left.set_physics_process(true)


func _land(delta: float) -> void:
	var nest: Vector3 = towers[_goal].nest()
	var left: float = maxf(TOUCHES_DOWN - _clock, 0.0)

	_level(delta)

	if left > 0.0:
		global_position = global_position.lerp(nest, minf(delta / left, 1.0))
	else:
		global_position = nest

	if _clock >= TOUCHES_DOWN and _clock - delta < TOUCHES_DOWN:
		FallDust.burst(get_parent(), nest, 3.0)
		sound(&"thud")

		if _prey != null:
			_prey.position = LEFT_AT

	if _clock > LANDING:
		home = _goal
		enter(State.ROOST if _prey == null else State.EAT)
		landed.emit(home)


## De pé outra vez, no rumo em que vinha.
func _level(delta: float) -> void:
	var ahead: Vector3 = global_basis.z * Vector3(1, 0, 1)
	var upright: Basis = Basis.looking_at(ahead.normalized(), Vector3.UP, true)

	global_basis = global_basis.slerp(upright, minf(delta * 4.0, 1.0)).orthonormalized()


func _face(spot: Vector3, delta: float) -> void:
	var way: Vector3 = spot - global_position

	if Vector2(way.x, way.z).length() < 1.2 or state == State.ROOST and _is_night.call():
		return

	rotation = Vector3(0.0, rotate_toward(rotation.y, atan2(way.x, way.z), TURN * delta), 0.0)


func face(spot: Vector3, delta: float) -> void:
	_face(spot, delta)


func _wing(is_strong: bool) -> void:
	_voices[&"wing"].pitch_scale = SOUNDS[&"wing"][2] * randf_range(0.92, 1.08)
	_voices[&"wing"].volume_db = SOUNDS[&"wing"][1] + (4.0 if is_strong else 0.0)
	_voices[&"wing"].play()


func _hold_rider() -> void:
	var claw: Vector3 = global_transform * CLAW
	var ahead: Vector3 = global_basis.z

	rider.global_position = claw + Vector3.DOWN * HANGS
	rider.velocity = Vector3.ZERO
	(rider.get_node(^"CharacterModel") as Node3D).rotation.y = atan2(ahead.x, ahead.z)
