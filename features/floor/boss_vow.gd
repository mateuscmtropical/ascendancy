class_name BossVow
extends RefCounted
## A troca de fase de um chefe (Boss): na parte da vida que o BossCatalog marca ele jura de novo, o
## chão estoura em volta e a arma acende. Separado do Boss para o arquivo dele caber no limite.


## A vida mudou: a fase troca seja qual for o golpe que a tirou.
static func watch_health(boss: Boss) -> void:
	var is_over: bool = (boss.vitals as BossVitals).is_phase_over(boss.boss_id, boss.phase)

	if boss.is_fighting() and is_over:
		start(boss)


static func start(boss: Boss) -> void:
	var body: BossBody = boss._boss_body()

	boss.phase += 1
	(boss.vitals as BossVitals).is_warded = BossCatalog.has_stacked_bar(boss.boss_id)
	boss._vow = boss._info.get("vows", {}).get(boss.phase, {})
	boss._has_blasted = boss._vow.get("is_quiet", false)
	boss._poise = boss._full_poise()
	body.cut(false)
	body.hop(0.0)
	boss._enter(Boss.State.VOW)
	body.perform(boss._vow.get("clip", Boss.VOW_CLIP), Boss.VOW_BLAST.x)
	boss._voice.sound(CreatureVoice.Phase.WINDUP)

	if not boss._has_blasted:
		WarnRing.lay(boss.get_parent(), boss.global_position, Boss.VOW_BLAST.z, Boss.VOW_BLAST.x)

	boss.phase_changed.emit(boss.phase)


static func swear(_delta: float, boss: Boss) -> void:
	if not boss._has_blasted and boss._clock >= Boss.VOW_BLAST.x:
		boss._has_blasted = true
		boss._boss_body().kindle()
		boss._voice.cue(&"roar")
		boss._land(Boss.VOW_BLAST, true)

	if boss._clock >= boss._vow.get("seconds", Boss.VOW_SECONDS):
		finish(boss)


## Jurado, ele volta a lutar, e pelo golpe com que abre esta fase (opens no BossCatalog), se ele
## alcança o herói.
static func finish(boss: Boss) -> void:
	var first: StringName = boss._info.get("opens", {}).get(boss.phase, &"")

	(boss.vitals as BossVitals).is_warded = false
	(boss.vitals as BossVitals).hold(boss.boss_id, boss.phase)
	boss._weapon = boss._info.get("arms", {}).get(boss.phase, &"")
	boss._boss_body().arm(boss._weapon)
	boss._boss_body().settle()
	boss._enter(Boss.State.CHASE)

	if boss._in_reach(boss._distance_to_prey()).has(first):
		boss._start_move(first)
