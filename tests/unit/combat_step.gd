class_name CombatStep
extends RefCounted
## Os duelos simulados em laços síncronos não devolvem o controle à SceneTree entre passos.
## Avança o relógio local pelo mesmo intervalo que a física, sem pular a pausa no contato.


static func tick(enemy: Creature, delta: float) -> void:
	enemy._physics_process(delta)
	advance_hold(enemy, delta)
	if enemy.group.is_empty() or enemy.group.back() == enemy:
		advance_hold(enemy.prey, delta)


## Passa delta do relógio da pausa de contato de body, se ele está parado nela.
static func advance_hold(body: Node, delta: float) -> void:
	if not HitFreeze.is_held(body):
		return
	var timer: SceneTreeTimer = body.get_meta(HitFreeze.HOLD)
	timer.time_left -= delta
	if timer.time_left <= 0.0:
		timer.timeout.emit()
