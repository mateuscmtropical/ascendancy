class_name BossEntrance
extends RefCounted
## How a boss comes to the fight (Boss): he rises, for as long as his clip takes (rise_seconds in
## the BossCatalog), and who has a `march` walks the whole way to the hero, in no hurry, before the
## first blow (owner, 2027-01-01, of Aldric: "fazer o Aldric ir andando é melhor ao jogador entrar
## na sala. Da mais imponência"). The march ends when the hero is near, hurts him or drinks: from
## there on he fights as always.

## The health he had when he set out.
var _had: float = 0.0


static func seconds_of(boss: Boss) -> float:
	return boss._info.get("rise_seconds", Boss.RISE_SECONDS)


func rise(delta: float, boss: Boss) -> void:
	boss._track(delta if boss._clock >= boss._info.get("rise_turns", 0.0) else 0.0)

	if boss._clock < seconds_of(boss):
		return

	if not boss._info.has("march"):
		boss._enter(Boss.State.CHASE)

		return

	_had = boss.vitals.value(Vitals.Pool.HEALTH)
	boss._boss_body().settle()
	boss._boss_body().is_marching = true
	boss._enter(Boss.State.MARCH)


## march in the BossCatalog: how fast he walks (m/s) and how near (m) the hero may come.
func march(delta: float, boss: Boss) -> void:
	var way: Vector3 = boss._flat(boss.prey.global_position - boss.global_position)
	var plan: Vector2 = boss._info["march"]
	var is_hurt: bool = boss.vitals.value(Vitals.Pool.HEALTH) < _had

	if is_hurt or boss._wants_punish or way.length() < plan.y:
		boss._enter(Boss.State.CHASE)

		return

	boss._move_along(way, plan.x, delta)
