class_name CreatureBlows
extends RefCounted
## Quanto de um golpe chega ao corpo do bicho (Creature). O corte chega em trechos (CleaveSpell),
## cada um com o golpe inteiro em Impact.whole: do mesmo golpe o bicho leva só o dano do trecho mais
## forte, não a soma dos trechos que o alcançam. O broquel (bandido) segura o golpe de mão que vem
## de frente enquanto ele não está atacando nem aberto depois do ataque; magia passa por cima.

## Parte do golpe que passa pelo broquel.
const GUARD_SHARE_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BANDIT: 0.25,
	Creature.Species.LIVING_ARMOR: 0.3,
	Creature.Species.LINKMITE: 0.15,
}
## O broquel cobre a frente até 60° para cada lado (cosseno do ângulo).
const GUARD_COVER_COS: float = 0.5
## O broquel segura até aqui: o golpe leve de mão (até 75). O forte passa de 100 e magia passa
## sempre (Impact.is_spell).
const GUARD_MAX_ENERGY: float = 100.0

## O golpe de mão do jogador que encosta no bicho tira pelo menos isto do dano cheio dele: como nos
## Souls, o mesmo golpe no mesmo alvo tira sempre quase o mesmo, e nunca zero (antes ia de 0 a 59
## conforme o ponto do corpo em que a borda do golpe pegava).
const HAND_BLOW_FLOOR_SHARE: float = 0.7

## A postura de quem não leva tranco de golpe comum (relatório de 2026-12-09, A12: o slime grande
## "não reage a nenhum dos 9 golpes"): HITS_TO_BREAK golpes seguidos, cada um a até
## POISE_CHAIN_SECONDS do anterior, quebram a postura e ele fica POISE_BREAK_SECONDS atordoado. Os
## trechos de um corte contam como um golpe só; golpe segurado no broquel não conta. Decidido pelo
## Claude com o aval do dono de 15/12 ("pode assumir as respostas"): 4 golpes e 0,4 s são da
## proposta da auditoria; os 2,5 s entre golpes são número do Claude, dono não escolheu.
const HITS_TO_BREAK: Dictionary[Creature.Species, int] = {
	Creature.Species.SLIME_BRUTE: 4,
	Creature.Species.LIVING_ARMOR: 3,
	Creature.Species.BANDIT_CHIEF: 4,
}
const POISE_CHAIN_SECONDS: float = 2.5
const POISE_BREAK_SECONDS: float = 0.4
## Força necessária do herói (estritamente acima disto -> 18+, ou seja, mais de 7 pontos acima da
## base HeroAttributes.START_LEVEL = 10) para atordoar a armadura cavaleiro (dono, 31/12).
const KNIGHT_STUN_STRENGTH: int = HeroAttributes.START_LEVEL + 7
## Força mínima do herói (>= 25) para atordoar o chefe Aldric (boss_2) em qualquer fase (dono,
## 31/12: "Entao o Aldic so pode ser atordoado com nível 25 de força pra cima").
const ALDRIC_ID: StringName = &"boss_2"
const ALDRIC_STUN_STRENGTH: int = 25

## O último golpe que acertou (o corte inteiro, para os trechos dele) e o dano que ele já deu.
## The held blow that is taking the last of him: it opens him, any other only kills him.
var _fatal_blade: BlackFireHit
var _blow: Impact
var _blow_damage: float = 0.0
var _is_new_blow: bool = false
var _poise_hits: int = 0
var _last_poise_hit: float = -INF


## Entrega XP, espólio e contagem de missão quando o jogador mata o bicho.
static func credit_kill(
	creature: Creature, striker: Node, loot_seed: int, was_burned: bool
) -> void:
	var tree: SceneTree = creature.get_tree()
	var xp: float = CreatureStats.XP_BY_SPECIES[creature.species]
	var rank: ArmorRank = ArmorRank.held_by(creature)

	if not (striker is PlayerController):
		return

	tree.call_group(PlayerCombat.XP_GROUP, &"earn_xp", xp if rank == null else xp * rank.worth)
	var role := creature.tactics.role if creature.tactics is ArmorTactics else ""
	tree.call_group(Inventory.GROUP, &"pick_up_loot", creature.species, loot_seed, was_burned, role)
	tree.call_group(QuestLog.GROUP, &"count_kill", creature.species, creature)


## Javali chegou no corte da fuga (FLEE_SHARE) sem estar fugindo ainda?
static func is_breaking_boar(creature: Creature) -> bool:
	return (
		creature.species == Creature.Species.BOAR
		and creature.mood() != Creature.Mood.FLEE
		and creature.vitals.share(Vitals.Pool.HEALTH) <= Creature.FLEE_SHARE
	)


## Dano de impact com a energia energy que chegou ao corpo; context é quem bateu (o jogador, no
## golpe de mão; a magia, nas magias, que continuam caindo com a distância).
## The player's hand blows grow with strength and the spells with intelligence
## (HeroAttributes.damage_scale), and both with the level (HeroLevel).
static func damage_of(impact: Impact, energy: float, context: Node) -> float:
	var is_hand_blow: bool = context is PlayerController
	var floor_energy: float = impact.energy * HAND_BLOW_FLOOR_SHARE if is_hand_blow else 0.0
	var damage: float = Vitals.damage_from_energy(
		maxf(energy, floor_energy) if energy > 0.0 else 0.0, impact.damage_room
	)

	return (
		damage
		* (TimelyDefence.scale_of(context) if is_hand_blow else 1.0)
		* hero_scale(
			BlowAuthor.of(context),
			HeroAttributes.Stat.STRENGTH if is_hand_blow else HeroAttributes.Stat.INTELLIGENCE
		)
	)


## What the level and stat make of a blow of author; 1.0 when that is not the hero (another
## creature, or nobody). The bag shows the weapons' damage with it too (ItemStats).
static func hero_scale(author: Node, stat: HeroAttributes.Stat) -> float:
	var combat: PlayerCombat = null

	if author is PlayerController:
		combat = author.get_node_or_null(^"PlayerCombat") as PlayerCombat

	if combat == null:
		return 1.0

	return combat.attributes.damage_scale(stat) * HeroLevel.damage_scale(combat.level)


## O broquel de creature está de frente para o golpe e erguido (fora do aviso e da abertura). Um
## golpe leve de herói forte (damage, já com nível e força) também passa por cima dele. Na armadura
## viva quem diz é a guarda dela.
static func is_guarded(creature: Creature, impact: Impact, damage: float = 0.0) -> bool:
	var guard: ArmorGuard = ArmorGuard.held_by(creature)
	var is_busy: bool = creature.is_winding_up() or creature.is_recovering()
	var toward_front: float = -impact.direction.dot(creature.global_basis.z)

	if guard != null:
		return guard.hold_of(impact) != ArmorGuard.Hold.NONE

	if not GUARD_SHARE_BY_SPECIES.has(creature.species) or is_busy:
		return false

	if creature.tactics != null and not creature.tactics.has_shield():
		return false

	if impact.is_spell or maxf(impact.energy, damage) > GUARD_MAX_ENERGY:
		return false

	return toward_front >= GUARD_COVER_COS


## Dano que passa: o que este golpe ainda não deu e, segurado, só a parte do broquel.
func damage_through(creature: Creature, impact: Impact, damage: float, is_blocked: bool) -> float:
	var blow: Impact = impact.whole if impact.whole != null else impact
	var taken: float = _blow_damage if blow == _blow else 0.0
	var guard: ArmorGuard = ArmorGuard.held_by(creature)
	var share: float = GUARD_SHARE_BY_SPECIES.get(creature.species, 1.0) if is_blocked else 1.0

	if guard != null and is_blocked:
		share = guard.share_of(impact)

	_is_new_blow = blow != _blow
	_blow = blow
	_blow_damage = maxf(taken, damage)

	return (damage - taken) * share


## Armadura cavaleiro: guerreiro de espada e escudo (sem tática também conta como guerreiro).
static func is_knight_armor(creature: Creature) -> bool:
	return (
		creature.species == Creature.Species.LIVING_ARMOR
		and (creature.tactics == null or creature.tactics.role == ArmorTactics.WARRIOR)
	)


## O herói só atordoa a armadura cavaleiro com Força acima de KNIGHT_STUN_STRENGTH; causas fora do
## herói (ex.: sino da caverna) continuam atordoando.
static func can_stun_knight(author: Node) -> bool:
	if not (author is PlayerController):
		return true

	var combat: PlayerCombat = author.get_node_or_null(^"PlayerCombat") as PlayerCombat

	return (
		combat == null
		or combat.attributes.level_of(HeroAttributes.Stat.STRENGTH) > KNIGHT_STUN_STRENGTH
	)


## Aldric (boss_2) só pode ser atordoado pelo herói com Força >= 25, em qualquer fase: golpe,
## magia, defesa na hora e carga que cai (sem autor, Boss pergunta pelo herói que ele enfrenta).
## Outros chefes e o que vem de quem não é o herói continuam atordoando normalmente.
static func can_stun_boss(boss_id: StringName, author: Node) -> bool:
	if boss_id != ALDRIC_ID or not (author is PlayerController):
		return true

	var combat: PlayerCombat = author.get_node_or_null(^"PlayerCombat") as PlayerCombat

	return (
		combat == null
		or combat.attributes.level_of(HeroAttributes.Stat.STRENGTH) >= ALDRIC_STUN_STRENGTH
	)


## Morto ou armadura cavaleiro diante de herói sem Força suficiente não atordoa.
static func resists_stun(creature: Creature, author: Node = null) -> bool:
	return creature.vitals.is_dead() or (is_knight_armor(creature) and not can_stun_knight(author))


## O herói defendeu na hora o golpe do cavaleiro e a Força dele não basta para atordoá-lo: quem
## sente é a guarda.
static func rattle(creature: Creature, author: Node) -> void:
	var guard: ArmorGuard = ArmorGuard.held_by(creature)

	if guard != null and not creature.vitals.is_dead() and resists_stun(creature, author):
		guard.rattle()


## A guarda da armadura viva sente o golpe de mão, uma vez por golpe.
func press_guard(creature: Creature, impact: Impact, author: Node, point: Vector3) -> void:
	var guard: ArmorGuard = ArmorGuard.held_by(creature)

	if guard != null and _is_new_blow and not impact.is_spell and not creature.vitals.is_dead():
		guard.take(impact, author, point)


## O atordoamento que passa por cima da imunidade, para o golpe que acabou de passar por
## damage_through em seconds (o relógio do bicho): o do javali quebrado (is_breaking) ou o da
## postura quebrada; 0 se nenhum.
func forced_stun(creature: Creature, seconds: float, is_breaking: bool, is_blocked: bool) -> float:
	var needed: int = HITS_TO_BREAK.get(creature.species, 0)

	if is_breaking:
		return Creature.BREAK_STUN_SECONDS

	if needed <= 0 or is_blocked or not _is_new_blow or ArmorGuard.keeps_turn(creature):
		return 0.0

	if is_knight_armor(creature) and not can_stun_knight(creature._last_striker):
		return 0.0

	_poise_hits = _poise_hits + 1 if seconds - _last_poise_hit <= POISE_CHAIN_SECONDS else 1
	_last_poise_hit = seconds

	if _poise_hits < needed:
		return 0.0

	_poise_hits = 0

	return POISE_BREAK_SECONDS


## The cut only belongs to the hit that dealt the killing damage. The death signal
## is synchronous. A later burn, fall or hit must never inherit this plane.
func wound(
	creature: Creature, damage: float, impact: Impact, context: Node3D, is_blocked: bool
) -> void:
	var push: Vector3 = impact.direction.slide(Vector3.UP).normalized()
	var body: CreatureBody = creature._body
	var blade: BlackFireHit = impact as BlackFireHit

	creature._last_striker = BlowAuthor.of(context)
	creature._was_burned = (
		blade != null or context is Fireball or GroundBlast.radius_of(impact, context) > 0.0
	)

	CreatureVanish.blacken(body, blade != null)

	if blade != null and blade.stroke != BlackFireHit.Stroke.SWING:
		_fatal_blade = blade

	body.show_hit(is_blocked, BlowMark.of(creature, impact, context))
	creature.global_position += body.slid(push * CreatureBody.TUNING.push_of(damage), is_blocked)
	creature.vitals.take_damage(damage)
	_fatal_blade = null
	if damage > 0.0 and not is_blocked and not creature.vitals.is_dead():
		KeepSounds.hurt(creature)


## The black fire on it hurts without reapplying stagger, knockback or the hit pause.
func burn(creature: Creature, author: Node, damage: float) -> void:
	creature._last_striker = author
	creature._was_burned = true
	CreatureVanish.blacken(creature._body, true)
	creature.vitals.take_damage(damage)


func show_death(creature: Creature, pick: int, burned: bool) -> void:
	var wound: BlackWound = BlackWound.of(creature)
	var is_run_through: bool = (
		_fatal_blade != null and _fatal_blade.stroke == BlackFireHit.Stroke.THRUST
	)

	# With the hole of the thrust still open in him he dies of it, whatever took the last of him.
	if is_run_through or (wound != null and wound.kind == BlackWound.Kind.HOLE):
		BlackWound.consume(
			creature, _fatal_blade if is_run_through else null, pick, creature.queue_free
		)

		return

	if wound != null:
		wound.close()

	if _fatal_blade == null:
		creature._body.die(pick, creature.queue_free, burned)
	else:
		EmberSplit.play(
			creature._body,
			_fatal_blade.through(creature),
			creature.queue_free,
			creature.body_size(),
			_fatal_blade.direction
		)
