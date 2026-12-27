class_name CartHorse
extends Creature
## The horse that pulls a Carriage: a Creature like every other horse (life, bar, name, lock, blows,
## loot, XP, death), asked by the owner on 20/12, only it goes where the shafts go. Struck, it bolts
## with the cart for a while, like the wagon horses of Red Dead Redemption 2; dead, the cart stops
## where it is (Carriage). Numbers of Claude, the owner did not choose them.

const BOLT_SECONDS: float = 6.0
const BOLT_SPEED_SHARE: float = 2.5

## Where it stands, in the space of the cart.
var hitch: Vector3
## Ground speed (m/s) of the cart, for the gait.
var cart_speed: float = 0.0

var _bolt_seconds: float = 0.0


## model: the horse wearing the harness.
func _init(model: String = "", hitched_at: Vector3 = Vector3.ZERO) -> void:
	_body.free()
	_body = HarnessedBody.new()
	species = Species.HORSE
	hitch = hitched_at
	position = hitched_at
	_body.model_path = model


func _physics_process(delta: float) -> void:
	_bolt_seconds = maxf(_bolt_seconds - delta, 0.0)
	(
		_body
		. follow(
			delta,
			vitals.share(Vitals.Pool.HEALTH),
			cart_speed,
			# In the shafts it walks at the pace of the cart, faster than at grass; it runs only bolting.
			cart_speed if _bolt_seconds <= 0.0 else CreatureStats.SPEED_BY_SPECIES[species].x
		)
	)


## How much faster than its walk it pulls now.
func haste() -> float:
	return BOLT_SPEED_SHARE if _bolt_seconds > 0.0 else 1.0


func alert() -> void:
	_bolt_seconds = BOLT_SECONDS


## The shafts hold the horse: a blow rocks it but does not push it (BossBody does the same).
class HarnessedBody:
	extends CreatureBody

	func slid(push: Vector3, _is_held: bool = false) -> Vector3:
		_flinch((get_parent() as Node3D).global_basis.inverse() * push)

		return Vector3.ZERO
