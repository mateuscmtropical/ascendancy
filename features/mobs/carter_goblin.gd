class_name CarterGoblin
extends Creature
## O goblin carroceiro: puxa a carroça roubada pelo varal (RoadGetaway o leva) e atropela quem fica
## na frente. Solto do varal, cambaleia e briga como goblin. Números do Claude, dono não escolheu.

const SIZE: float = 1.3
## O tranco da parada brusca: a abertura de quem quebrou a roda.
const STOP_STUN_SECONDS: float = 1.6
const RAM_REACH: float = 1.3
const RAM_PACE: float = 3.0
const RAM_ENERGY: float = 26.0
const RAM_PAUSE: float = 1.5

var is_in_shafts: bool = true
## Metros por segundo com que a carroça anda agora.
var pace: float = 0.0

var _ram_wait: float = 0.0


func _init() -> void:
	super()
	species = Creature.Species.GOBLIN
	size = SIZE


func _physics_process(delta: float) -> void:
	if not is_in_shafts:
		super(delta)

		return

	_ram_wait = maxf(_ram_wait - delta, 0.0)
	_body.follow(
		delta,
		vitals.share(Vitals.Pool.HEALTH),
		pace,
		CreatureStats.SPEED_BY_SPECIES[species].x,
		false
	)

	if pace >= RAM_PACE and _ram_wait <= 0.0 and _is_in_the_way():
		_ram_wait = RAM_PAUSE
		_voice.sound(CreatureVoice.Phase.STRIKE)
		Destruction.strike(
			Impact.new(
				global_position + global_basis.z * 0.6 + Vector3.UP * 0.9,
				global_basis.z,
				RAM_REACH,
				RAM_ENERGY
			),
			self
		)


## Larga o varal: cambaleia e vai atrás de `hero`.
func let_go(hero: Node3D) -> void:
	is_in_shafts = false
	home = global_position
	prey = hero
	alert()
	_stagger(false, STOP_STUN_SECONDS)


func _is_in_the_way() -> bool:
	var to_prey: Vector3

	if prey == null or PlayerCombat.is_fallen(prey):
		return false

	to_prey = prey.global_position - global_position

	return to_prey.length() < RAM_REACH and to_prey.dot(global_basis.z) > 0.0
