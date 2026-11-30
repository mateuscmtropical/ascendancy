class_name MulaSounds
extends AnimalSounds
## Sons da Mula sem cabeça: o grito que sai do toco em chamas, cascos de ferradura (pedra ou terra,
## pelo piso embaixo da pata), as correntes partidas batendo no passo, o fogo do corpo crepitando o
## tempo todo (some com a mula morta) e o jato do turbo.

const CRY: AudioStream = preload("res://art/audio/creatures/mula_cry.tres")
const CHAINS: AudioStream = preload("res://art/audio/creatures/mula_chains.tres")
const TURBO: AudioStream = preload("res://art/audio/creatures/mula_turbo.wav")
const FIRE: AudioStream = preload("res://art/audio/fire_loop.wav")
const HOOVES_ON_STONE: AudioStream = preload("res://art/audio/creatures/hoof_stone.tres")
const HOOVES_ON_DIRT: AudioStream = preload("res://art/audio/creatures/hoof_dirt.tres")
const HOOVES_BY_SURFACE: Dictionary[GroundSurface.Kind, AudioStream] = {
	GroundSurface.Kind.STONE: HOOVES_ON_STONE,
	GroundSurface.Kind.WOOD: HOOVES_ON_STONE,
	GroundSurface.Kind.GRASS: HOOVES_ON_DIRT,
	GroundSurface.Kind.DIRT: HOOVES_ON_DIRT,
}
## Uma pisada em cada tantas sacode as correntes.
const CHAIN_CHANCE: float = 0.3
const CHAINS_VOLUME_DB: float = -14.0
const FIRE_VOLUME_DB: float = -16.0
const TURBO_VOLUME_DB: float = 0.0
## O raio procura o chão de um pouco acima da pata até um pouco abaixo dela.
const GROUND_PROBE_RISE: float = 0.5
const GROUND_PROBE_DEPTH: float = 1.0
const WORLD_LAYER_MASK: int = 1

var _chain_player: AudioStreamPlayer3D
var _fire_player: AudioStreamPlayer3D
var _turbo_player: AudioStreamPlayer3D
var _ground_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _init() -> void:
	calls = CRY
	call_gap_seconds = Vector2(25.0, 60.0)
	calls_volume_db = -2.0
	steps = HOOVES_ON_STONE
	steps_volume_db = -8.0
	voice_pitch = 1.0


func _ready() -> void:
	super._ready()
	_chain_player = _add_player(CHAINS, CHAINS_VOLUME_DB, STEP_BUS)
	_fire_player = _add_player(FIRE, FIRE_VOLUME_DB, STEP_BUS)
	_turbo_player = _add_player(TURBO, TURBO_VOLUME_DB, STEP_BUS)
	_ground_query.collision_mask = WORLD_LAYER_MASK


func _physics_process(delta: float) -> void:
	var is_near: bool = is_heard()

	super._physics_process(delta)

	if _fire_player.playing != is_near:
		_fire_player.playing = is_near


## A pata tocou o chão em hoof_position: casco pelo piso embaixo dela e, às vezes, as correntes.
func hoof_down(hoof_position: Vector3) -> void:
	var ground: Object

	if not is_heard():
		return

	ground = _ground_under(hoof_position)
	set_steps(HOOVES_BY_SURFACE[GroundSurface.of(ground)])
	step()

	if randf() < CHAIN_CHANCE:
		_chain_player.play()


func play_turbo() -> void:
	if is_heard():
		_turbo_player.play()


## Quanto do fogo está aceso (0 apagado, 1 vivo): o crepitar acompanha.
func set_burn(burn: float) -> void:
	_fire_player.volume_db = FIRE_VOLUME_DB + linear_to_db(maxf(burn, 0.001))
	calls = CRY if burn > 0.5 else null


func _ground_under(hoof_position: Vector3) -> Object:
	var hit: Dictionary

	_ground_query.from = hoof_position + Vector3.UP * GROUND_PROBE_RISE
	_ground_query.to = hoof_position + Vector3.DOWN * GROUND_PROBE_DEPTH
	hit = get_world_3d().direct_space_state.intersect_ray(_ground_query)

	return hit.get("collider")
