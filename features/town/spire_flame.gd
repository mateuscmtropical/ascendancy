class_name SpireFlame
extends Node3D
## A chama que o herói leva da Primeira Vela até o Pavio, na ponta da Agulha de Spirewick. Tomada
## no salão, ela anda ao lado dele; cada janela por que ele passa na subida acende atrás dele. Fora
## da escada (um pulo, uma queda, a rua) o vento a apaga e é preciso voltar. No alto, ela acende o
## Pavio, que dali em diante queima toda noite: fica guardado no arquivo do progresso
## (BossLedger.path). Referências: a tocha azul de Zelda Breath of the Wild e os faróis de Elden
## Ring, pela ideia de levar um fogo aonde ele falta. Números do Claude.

signal climbed(share: float)
signal lit
signal went_out

const SECTION: String = "spirewick"
const KEY: String = "wick"
const TAKE: String = "Take a flame"
const GIVE: String = "Light the Wick"
## Onde a vela está no salão e onde se acende o Pavio, no campanário; alcance de cada um.
const CANDLE: Vector3 = Vector3(0.0, 0.2, 0.0)
const CANDLE_REACH: float = 4.2
const BRAZIER: Vector3 = Vector3(0.0, 62.0, 0.0)
const BRAZIER_REACH: float = 2.6
const TOP: float = 62.0
const LAST_WINDOW: float = 57.5
## Largura da galeria mais a folga: além disso o herói está no ar.
const OFF_STAIR: float = 4.2
## Ao pé da Agulha ele ainda pode andar até aqui com a chama; e o tempo que o vento leva.
const GROUND_REACH: float = 34.0
const GROUND: float = 2.6
const WIND_SECONDS: float = 0.7
## Do pé do herói à chama, e a pressa com que ela o segue.
const HAND: Vector3 = Vector3(0.42, 1.55, 0.0)
const FOLLOW: float = 9.0
const COLOR: Color = Color(1.0, 0.68, 0.32)
const ENERGY: float = 2.4
const REACH: float = 9.0

var is_carried: bool = false
var is_lit: bool = false
var take: DungeonSwitch = DungeonSwitch.make(TAKE, CANDLE_REACH, 1.9)
var give: DungeonSwitch = DungeonSwitch.make(GIVE, BRAZIER_REACH, 1.7)

var _hero: Node3D
var _flame: Node3D = Node3D.new()
var _light: OmniLight3D = OmniLight3D.new()
var _wind: float = 0.0
var _clock: float = 0.0


func _init(hero: Node3D) -> void:
	name = "SpireFlame"
	_hero = hero
	is_lit = was_lit()
	take.position = CANDLE
	give.position = BRAZIER
	take.used.connect(pick_up)
	give.used.connect(light_the_wick)
	add_child(take)
	add_child(give)
	give.is_used = true
	take.is_used = is_lit
	_flame.add_child(_drop_of_fire())
	_light.light_color = COLOR
	_light.light_energy = ENERGY
	_light.omni_range = REACH
	_flame.add_child(_light)
	_flame.visible = false
	add_child(_flame)


func _process(delta: float) -> void:
	var here: Vector3

	if not is_carried:
		return

	here = to_local(_hero.global_position)
	_clock += delta
	_flame.position = _flame.position.lerp(
		here + _hero.global_basis.orthonormalized() * HAND, minf(delta * FOLLOW, 1.0)
	)
	_light.light_energy = ENERGY * (0.88 + 0.12 * sin(_clock * 11.0) * sin(_clock * 4.3))
	_wind = 0.0 if is_sheltered(here) else _wind + delta
	_flame.scale = Vector3.ONE * (1.0 - 0.7 * minf(_wind / WIND_SECONDS, 1.0))

	if _wind > WIND_SECONDS:
		blow_out()

		return

	climbed.emit(share_at(here))


## O arquivo do progresso já diz que o Pavio queima.
static func was_lit() -> bool:
	var file: ConfigFile = ConfigFile.new()

	return file.load(BossLedger.path) == OK and file.get_value(SECTION, KEY, false)


## O ponto (nos eixos da Agulha) está no salão, na escada, no campanário ou ao pé dela.
static func is_sheltered(here: Vector3) -> bool:
	var out: float = Vector2(here.x, here.z).length()

	if here.y < GROUND:
		return out < GROUND_REACH

	return out < Spirewick.radius_at(here.y) + OFF_STAIR and here.y < TOP + 6.0


## Até que janela a chama já subiu: 0 no chão, 1 na última antes do Pavio.
static func share_at(here: Vector3) -> float:
	var is_inside: bool = Vector2(here.x, here.z).length() < Spirewick.radius_at(here.y) - 1.5

	if is_inside and here.y < TOP - 1.0:
		return 0.0

	return clampf(here.y / LAST_WINDOW, 0.0, 1.0)


func pick_up() -> void:
	is_carried = true
	_wind = 0.0
	_flame.position = CANDLE + Vector3.UP * 5.5
	_flame.visible = true
	give.reset()


func blow_out() -> void:
	is_carried = false
	_flame.visible = false
	give.is_used = true
	take.reset()
	went_out.emit()


func light_the_wick() -> void:
	if not is_carried:
		return

	is_carried = false
	is_lit = true
	_flame.visible = false
	take.is_used = true
	_keep()
	lit.emit()


func _keep() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, KEY, true)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the Wick to %s" % BossLedger.path)


static func _drop_of_fire() -> MeshInstance3D:
	var drop: MeshInstance3D = MeshInstance3D.new()
	var shape: SphereMesh = SphereMesh.new()
	var fire: StandardMaterial3D = StandardMaterial3D.new()

	shape.radius = 0.055
	shape.height = 0.24
	shape.radial_segments = 10
	shape.rings = 6
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(1.0, 0.8, 0.45) * 2.6
	shape.material = fire
	drop.mesh = shape
	drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return drop
