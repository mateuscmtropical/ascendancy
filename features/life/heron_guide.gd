class_name HeronGuide
extends Node3D
## A garça de lanterna que mostra um segredo: de noite ela espera numa água, com a bolsa acesa.
## Quem chega devagar a vê voar baixo até a parada seguinte, e assim até onde alguém enterrou um
## baú; quem corre perto dela a espanta, e ela recomeça do início mais tarde. Achado o baú, fica no
## arquivo do progresso (BossLedger.path) e ela não volta. Referências: as Seelies de Genshin
## Impact (seguir uma luz que espera) e os coelhos brilhantes de Zelda Breath of the Wild (chegar
## sem assustar). Números do Claude.

signal spooked
signal found

enum State { AWAY, WAITING, FLYING, SHOWING }

const SECTION: String = "herons"
const MODELS: String = "res://art/lake/%s.gltf"
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
const GLOW_AT: Vector3 = Vector3(0.0, 0.95, 0.42)
const GLOW_COLOR: Color = Color(1.0, 0.82, 0.5)
const GLOW: Vector2 = Vector2(3.4, 13.0)
## O halo da bolsa, que a distingue de longe das garças comuns e dos vaga-lumes: tamanho e tinta.
const HALO: float = 1.7
const HALO_COLOR: Color = Color(1.0, 0.78, 0.42, 0.85)
const LEGS: float = 0.38
const DARK_ENOUGH: float = 0.5
## Só pensa com o herói a menos disto.
const NEARBY: float = 260.0
const SEEN: float = 230.0
## Ela o deixa chegar até aqui; a mais de CALM m/s (a corrida é 5,2, o passo 1,6) ou perto demais,
## se espanta.
const TRUSTS: float = 13.0
const TOO_CLOSE: float = 2.5
const CALM: float = 3.2
## Quanto ela o olha antes de ir, e o ritmo e a altura do voo.
const LOOK_SECONDS: float = 1.3
const FLIGHT_SPEED: float = 8.0
const FLIGHT_LIFT: float = 3.2
const FLEES_TO: Vector3 = Vector3(0.0, 30.0, 70.0)
const FLEE_SECONDS: float = 5.0
## Espantada, volta depois disto, e só com ele longe do começo.
const SULKS: float = 45.0
const FORGIVES: float = 22.0
const FLAP: Vector2 = Vector2(0.35, 8.0)
const RISE_SECONDS: float = 2.6
const BURIED: float = 1.3

var state: State = State.AWAY
var stage: int = 0
var chest: DungeonChest

var _key: String
var _route: PackedVector3Array = PackedVector3Array()
var _day_night: DayNightCycle
var _listener: Node3D
var _bird: Node3D = Node3D.new()
var _standing: Node3D
var _flying: Node3D
var _light: OmniLight3D
var _was_at: Vector3
var _pace: float = 0.0
var _looked: float = 0.0
var _sulk: float = 0.0
var _clock: float = 0.0
var _is_found: bool = false


## route: as paradas no mundo (x, z), a última onde está o baú; ground: (x, z) -> altura do chão.
func _init(
	key: String, route: PackedVector2Array, ground: Callable, day_night: DayNightCycle, who: Node3D
) -> void:
	name = "HeronGuide_%s" % key
	_key = key
	_day_night = day_night
	_listener = who
	_was_at = who.global_position if who.is_inside_tree() else who.position
	_is_found = was_found(key)

	for spot in route:
		_route.append(Vector3(spot.x, ground.call(spot.x, spot.y), spot.y))

	_standing = BuiltPiece.raise(MODELS, "heron", true, SEEN)
	_flying = BuiltPiece.raise(MODELS, "heron_flying", false, SEEN)
	_light = BuiltPiece.lamp(GLOW_AT, GLOW_COLOR, GLOW.x, GLOW.y)
	_light.distance_fade_begin = SEEN
	_bird.add_child(_standing)
	_bird.add_child(_flying)
	_bird.add_child(_light)
	_bird.add_child(_halo())
	_bird.visible = false
	add_child(_bird)


static func _halo() -> MeshInstance3D:
	var halo: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	var dot: GradientTexture2D = GradientTexture2D.new()
	var shades: Gradient = Gradient.new()

	shades.offsets = PackedFloat32Array([0.0, 0.12, 0.4, 1.0])
	shades.colors = PackedColorArray(
		[Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)]
	)
	dot.gradient = shades
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.albedo_texture = dot
	paint.albedo_color = HALO_COLOR
	quad.size = Vector2.ONE * HALO
	quad.material = paint
	halo.name = "Halo"
	halo.mesh = quad
	halo.position = GLOW_AT
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.visibility_range_end = SEEN

	return halo


static func was_found(key: String) -> bool:
	var file: ConfigFile = ConfigFile.new()

	return file.load(BossLedger.path) == OK and file.get_value(SECTION, key, false)


func _process(delta: float) -> void:
	var at: Vector3 = _listener.global_position

	_pace = lerpf(_pace, at.distance_to(_was_at) / maxf(delta, 0.001), minf(delta * 5.0, 1.0))
	_was_at = at
	_sulk = maxf(_sulk - delta, 0.0)

	if _is_found or _flat(at, _route[stage]) > NEARBY:
		return

	_clock += delta

	match state:
		State.AWAY:
			_wait_for_night(at)
		State.WAITING:
			_watch(at, delta)
		State.FLYING:
			_flying.scale.y = 1.0 + FLAP.x * sin(_clock * FLAP.y)


func start() -> void:
	stage = 0
	_looked = 0.0
	_bird.visible = true
	_land()


func _wait_for_night(at: Vector3) -> void:
	if _is_night() and _sulk <= 0.0 and _flat(at, _route[0]) > FORGIVES:
		start()


func _watch(at: Vector3, delta: float) -> void:
	var away: float = _flat(at, _route[stage])

	if not _is_night() and away > TRUSTS:
		state = State.AWAY
		_bird.visible = false

		return

	_light.light_energy = GLOW.x * (0.85 + 0.15 * sin(_clock * 2.3))
	_standing.rotation.y = 0.3 * sin(_clock * 0.5) * sin(_clock * 0.31)

	if away > TRUSTS:
		_looked = 0.0

		return

	if away < TOO_CLOSE or _pace > CALM:
		_flee()

		return

	_looked += delta

	if _looked < LOOK_SECONDS:
		return

	if stage == _route.size() - 1:
		_show_the_place()
	else:
		_fly_on()


func _land() -> void:
	var ahead: Vector3 = _route[mini(stage + 1, _route.size() - 1)] - _route[stage]

	state = State.WAITING
	_looked = 0.0
	_standing.visible = true
	_flying.visible = false
	_bird.position = _route[stage] + Vector3.UP * LEGS

	if stage < _route.size() - 1:
		_bird.rotation.y = atan2(ahead.x, ahead.z)


func _fly_on() -> void:
	var from: Vector3 = _bird.position
	var goal: Vector3
	var hop: Tween = create_tween()

	stage += 1
	goal = _route[stage] + Vector3.UP * LEGS
	_take_wing(goal - from)
	hop.tween_method(_glide.bind(from, goal), 0.0, 1.0, from.distance_to(goal) / FLIGHT_SPEED)
	hop.tween_callback(_land)


func _glide(share: float, from: Vector3, goal: Vector3) -> void:
	var lift: float = sin(PI * share) * FLIGHT_LIFT

	_bird.position = from.lerp(goal, smoothstep(0.0, 1.0, share)) + Vector3.UP * lift


func _flee() -> void:
	var from: Vector3 = _bird.position
	var flight: Tween = create_tween()

	_take_wing(from - _listener.global_position)
	(
		flight
		. tween_property(_bird, "position", from + _bird.basis * FLEES_TO, FLEE_SECONDS)
		. set_trans(Tween.TRANS_SINE)
		. set_ease(Tween.EASE_IN)
	)
	flight.tween_callback(_go_home)
	spooked.emit()


func _go_home() -> void:
	stage = 0
	state = State.AWAY
	_sulk = SULKS
	_bird.visible = false


func _take_wing(toward: Vector3) -> void:
	state = State.FLYING
	_standing.visible = false
	_flying.visible = true
	_bird.rotation.y = atan2(toward.x, toward.z)


## Ela fica olhando para o chão: o baú sobe da terra ao lado dela.
func _show_the_place() -> void:
	var back: Vector3 = (_route[-1] - _route[-2]) * Vector3(1.0, 0.0, 1.0)
	var spot: Vector3 = _route[-1] + back.normalized() * 1.7
	var loot: Dictionary[StringName, int] = {}

	state = State.SHOWING
	_standing.rotation.y = 0.0
	_bird.rotation.y = atan2(back.x, back.z)
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	loot.assign(HeronTrails.LOOT[_key])
	chest.loot = loot
	chest.coins = HeronTrails.COINS
	chest.position = spot + Vector3.DOWN * BURIED
	chest.rotation.y = atan2(-back.x, -back.z)
	chest.opened.connect(_on_opened)
	add_child(chest)
	FallDust.burst(self, spot, 1.0)
	create_tween().tween_property(chest, "position", spot, RISE_SECONDS).set_trans(Tween.TRANS_SINE)


func _on_opened() -> void:
	var file: ConfigFile = ConfigFile.new()

	_is_found = true
	file.load(BossLedger.path)
	file.set_value(SECTION, _key, true)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the heron to %s" % BossLedger.path)

	_flee()
	found.emit()


func _is_night() -> bool:
	return _day_night != null and _day_night.lamp_amount() > DARK_ENOUGH


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
