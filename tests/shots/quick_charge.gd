class_name QuickCharge
extends RefCounted
## Começa a carga da explosão já adiantada, para os vídeos montados quando ela enchia em SECONDS.

const SECONDS: float = 2.5


static func begin(spell: Node) -> void:
	var skipped: float = ExplosionSpell.FULL_CHARGE_SECONDS - SECONDS

	spell.begin_charge()

	if spell is ExplosionSpell:
		spell.charge_seconds = skipped
		spell._effect._charge_tween.custom_step(skipped)
