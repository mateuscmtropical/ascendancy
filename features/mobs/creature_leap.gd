class_name CreatureLeap
extends RefCounted
## O bote com salto (relatório de 2026-12-09, A15: "não se distingue a hora do bote"; no Elden
## Ring o lobo salta na garganta). No fim do aviso o lobo sai do chão, chega ao alto no instante
## em que o golpe sai e cai em cima do jogador. Mexe só no nó que carrega o modelo (o tranco mexe
## no modelo, o deslize no CreatureBody). Só desenho: o aviso e o golpe saem na mesma hora de
## antes.

## Altura e avanço do salto (m) de quem salta.
const LEAP_BY_SPECIES: Dictionary[Creature.Species, Vector2] = {
	Creature.Species.WOLF: Vector2(1.0, 0.35),
}
## Sai do chão este tempo antes do golpe (antes disso, o agachar do clipe Attack) e cai neste.
const RISE_SECONDS: float = 0.22
const FALL_SECONDS: float = 0.2
const SETTLE_SECONDS: float = 0.25
## Focinho para cima na subida e para baixo na queda (rad).
const RISE_PITCH: float = -0.4
const FALL_PITCH: float = 0.3
## Atordoado no ar, cai neste tempo.
const DROP_SECONDS: float = 0.12


## O salto de species num aviso de windup segundos, em lift; larga o de antes (previous).
static func play(lift: Node3D, previous: Tween, windup: float, species: Creature.Species) -> Tween:
	var leap: Vector2 = LEAP_BY_SPECIES.get(species, Vector2.ZERO)
	var top: Vector3 = Vector3(0.0, leap.x, leap.y)
	var landing: Vector3 = Vector3(0.0, 0.0, leap.y)
	var tween: Tween

	if leap == Vector2.ZERO or not lift.is_inside_tree():
		return previous

	if previous != null:
		previous.kill()

	tween = lift.create_tween().set_trans(Tween.TRANS_QUAD)
	tween.tween_interval(maxf(windup - RISE_SECONDS, 0.0))
	tween.tween_property(lift, "position", top, RISE_SECONDS).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(lift, "rotation:x", RISE_PITCH, RISE_SECONDS * 0.5)
	tween.tween_property(lift, "position", landing, FALL_SECONDS).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(lift, "rotation:x", FALL_PITCH, FALL_SECONDS)
	tween.tween_property(lift, "transform", Transform3D.IDENTITY, SETTLE_SECONDS)

	return tween


## Perdeu o golpe no meio (atordoado): cai onde está.
static func drop(lift: Node3D, previous: Tween) -> Tween:
	var tween: Tween

	if previous == null or not previous.is_valid():
		return previous

	previous.kill()
	tween = lift.create_tween()
	tween.tween_property(lift, "transform", Transform3D.IDENTITY, DROP_SECONDS)

	return tween
