class_name WaterWorld
extends Node3D
## A água de um andar do mundo aberto, num módulo só (OpenWorld cria um): o estilo do andar
## (WaterStyle), as batidas que viram anéis no shader (WaterHits), respingo (WaterSplashes), o que
## boia (WaterFloaters), o jogador no raso (WaterWading), a cratera que enche (WaterCraterRefill) e
## o choque das explosões. Tudo é cosmético em cada cliente. Nada aqui anda por quadro em função do
## tamanho dos rios: o que a água desenha o shader faz, e a física só olha perto de quem joga.

const WATER_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_water.tres")
const SUNLIGHT_REFRESH_SECONDS: float = 0.5
## Explosão com a água mais perto que isto (m) além do raio dela ainda a sacode.
const SHOCK_EXTRA_REACH: float = 40.0
const SHOCK_BASE_STRENGTH: float = 1.5
const SHOCK_LOUDNESS_STRENGTH: float = 2.5
## Acima disto a explosão levanta uma coluna d'água em vez de só um anel.
const COLUMN_STRENGTH: float = 3.0

var rivers: WildsRivers
var day_night: DayNightCycle
var style: WaterStyle

var hits: WaterHits = WaterHits.new()
var splashes: WaterSplashes = WaterSplashes.new()
var floaters: WaterFloaters = WaterFloaters.new()
var wading: WaterWading = WaterWading.new()
var refill: WaterCraterRefill = WaterCraterRefill.new()

var _clock: float = 0.0
var _seconds_until_sunlight: float = 0.0


func _init() -> void:
	splashes.name = "Splashes"
	floaters.water = self
	wading.water = self
	refill.water = self
	add_child(splashes)
	add_child(floaters)
	add_child(wading)
	add_child(refill)


## world_rivers: os rios do andar; focus: quem a água acompanha (o jogador); ground: altura do chão
## com as crateras (Callable de Vector3 a float); spell: a magia de explosão, para o choque.
func open(
	world_rivers: WildsRivers,
	floor_index: int,
	focus: Node3D,
	ground: Callable,
	spell: ExplosionSpell
) -> void:
	rivers = world_rivers
	style = WaterStyles.for_floor(floor_index)
	style.apply_to(WATER_MATERIAL)
	hits.clear()
	_push_hits()
	floaters.focus = focus
	wading.player = focus as PlayerController
	refill.ground = ground

	if spell != null:
		spell.blasted.connect(shock_at)


func _process(delta: float) -> void:
	_clock += delta
	_seconds_until_sunlight -= delta
	WATER_MATERIAL.set_shader_parameter(&"water_clock", _clock)

	if hits.expire(_clock):
		_push_hits()

	if _seconds_until_sunlight <= 0.0 and day_night != null:
		_seconds_until_sunlight = SUNLIGHT_REFRESH_SECONDS
		WATER_MATERIAL.set_shader_parameter(&"sunlight", day_night.sunlight)


func _exit_tree() -> void:
	hits.clear()
	_push_hits()


## Nível da água sobre o ponto (WildsRivers.NO_WATER onde não há).
func level_at(point: Vector3) -> float:
	return rivers.water_level(Vector2(point.x, point.z))


func clock() -> float:
	return _clock


## Algo bateu na água em spot (a superfície): anel, respingo e som. strength de 0 a
## WaterHits.MAX_STRENGTH.
func splash_at(spot: Vector3, strength: float) -> void:
	hits.add(Vector2(spot.x, spot.z), _clock, strength)
	_push_hits()
	splashes.splash(spot, strength)


## A explosão (impact) caiu perto de água: um anel de choque enorme na água mais perto e, forte,
## uma coluna d'água. A água dentro da cratera some como antes (WildsCraterWater).
func shock_at(impact: Impact) -> void:
	var near: Array[Vector4] = WaterVoices.nearest_water(rivers, impact.origin, 1)
	var loudness: float = Destruction.loudness_of(impact.energy)
	var strength: float = SHOCK_BASE_STRENGTH + SHOCK_LOUDNESS_STRENGTH * loudness
	var spot: Vector3
	var gap: float

	if near.is_empty():
		return

	spot = Vector3(near[0].x, near[0].y, near[0].z)
	gap = Vector2(spot.x - impact.origin.x, spot.z - impact.origin.z).length()

	if gap > impact.radius + SHOCK_EXTRA_REACH:
		return

	splash_at(spot, strength)
	splashes.blast_effects(spot, strength >= COLUMN_STRENGTH, impact.energy)


func _push_hits() -> void:
	WATER_MATERIAL.set_shader_parameter(&"ripple_hits", hits.padded())
	WATER_MATERIAL.set_shader_parameter(&"ripple_hit_count", hits.count())
