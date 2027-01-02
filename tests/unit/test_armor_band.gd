extends GutTest
## As armaduras de lâmina juntas (ArmorBand; itens 45 e 46 do dono, 01/01): "as armaduras de ataque
## estão fugindo, elas deveriam atacar juntas: se tem 3, juntar o grupo pra atacar"; e os assassinos
## "não dão folga: 1 ataca, recua, na mesma hora que recuou o outro ataca". Antes uma só atacava por
## vez e as outras andavam para trás, a 5 ou 6 m, sempre que o herói avançava. As que atiram também
## se revezam: cada uma atirando quando queria, três arqueiras cobriam o herói de virotes enquanto
## as lâminas batiam nele. Lutas inteiras simuladas aqui mesmo, com o herói parado, andando para
## longe ou indo para cima delas; a prova de que dá para esquivar das três é a do duelo
## (test_armor_duel).

enum Hero { STANDS, WALKS_AWAY, ADVANCES }

const ARMOR: Creature.Species = Creature.Species.LIVING_ARMOR
const WARRIOR: String = ArmorTactics.WARRIOR
const ASSASSIN: String = ArmorTactics.ASSASSIN
const ARCHER: String = ArmorTactics.ARCHER
const MAGE: String = ArmorTactics.MAGE
const STEP: float = 1.0 / 60.0
const SECONDS: float = 30.0
## Até aqui (s) elas ainda estão chegando.
const ARRIVES: float = 3.0
## O que ele precisa (s) para chegar e dar dois golpes, e o quanto elas o deixam em paz, no máximo.
const HIS_TURN: float = 1.2
const LONGEST_LULL: float = 3.5
## A que passo (m/s) ele anda para longe e avança, e de que distância (m) bate.
const WALK: float = 3.0
const ADVANCE: float = 4.0
const SWORD: float = 1.3

var _prey: Node3D
var _band: Array[Creature] = []
var _seconds: float = 0.0
## Cada acerto delas: quando (x) e de quem (y).
var _blows: Array[Vector2] = []
## Por armadura, depois de chegarem: o mais longe dele que esteve sem golpear (m), e quanto andou
## para trás, somado (m).
var _farthest: Array[float] = []
var _backed: Array[float] = []
## Quantas estavam dentro a cada passo, depois de chegarem; e os golpes que saíram.
var _inside: Array[int] = []
## Quantas vezes cada uma entrou.
var _entries: Array[int] = []
var _moves: Dictionary[StringName, bool] = {}


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


## Nem esperando a vez, nem estudando-o depois da cadeia: nenhuma se afasta.
func test_three_warriors_press_him_and_none_walks_away() -> void:
	for hero: Hero in [Hero.STANDS, Hero.ADVANCES]:
		_fight([WARRIOR, WARRIOR, WARRIOR], hero)
		assert_gt(_counts().min(), 6, "all three strike: %s" % [_counts()])
		assert_lt(_farthest.max(), 3.3, "always at his side: %s" % [_farthest])

	_fight([WARRIOR, WARRIOR, WARRIOR], Hero.WALKS_AWAY)
	assert_gt(_counts().min(), 6, "and they go after him: %s" % [_counts()])
	assert_lt(_backed.max(), 0.05, "without a step back: %s" % [_backed])


func test_warriors_go_in_together_and_then_it_is_his_turn() -> void:
	for hero: Hero in Hero.values():
		var assaults: Array

		_fight([WARRIOR, WARRIOR, WARRIOR], hero)
		assaults = _spans(false).map(func(span: Vector2) -> float: return span.x)
		assert_gt(assaults.min(), 1.0, "never one alone: %s" % [assaults])
		assert_true(assaults.has(3.0), "and all three when they can: %s" % [assaults])
		assert_gt(_lulls().min(), HIS_TURN, "time to strike them: %s" % [_lulls()])
		assert_lt(_lulls().max(), LONGEST_LULL, "but not for long: %s" % [_lulls()])


## Um rolamento dá conta de cada golpe: eles não caem no mesmo instante, e quase nunca dois a fio.
func test_the_blows_of_an_assault_come_one_after_the_other() -> void:
	for roles: Array in [[WARRIOR, WARRIOR, WARRIOR], [WARRIOR, WARRIOR, ASSASSIN]]:
		for hero: Hero in Hero.values():
			_fight(roles, hero)
			assert_gt(_gaps().min(), 0.05, "%s %s" % [roles, Hero.find_key(hero)])
			assert_lt(_gaps().filter(_is_short).size(), 3, "%s %s" % [roles, Hero.find_key(hero)])


## Uma golpeia e sai, e no instante em que salta para fora a outra já entrou; nunca duas juntas. O
## que sobra entre elas é o fim do último golpe, com ela ainda diante dele.
func test_assassins_take_turns_and_give_him_no_break() -> void:
	for roles: Array in [[ASSASSIN, ASSASSIN], [ASSASSIN, ASSASSIN, ASSASSIN]]:
		for hero: Hero in [Hero.STANDS, Hero.ADVANCES]:
			_fight(roles, hero)
			assert_eq(_inside.max(), 1, "one at a time")
			assert_lt(_lulls().max(), 0.4, "and always one: %s" % [_lulls()])
			assert_lt(_gaps().max(), 1.6, "blow after blow: %s" % [_gaps()])
			assert_lt(_entries.max() - _entries.min(), 3, "each in her turn: %s" % [_entries])
			assert_lt(_farthest.max(), 4.8, "who waits stays near: %s" % [_farthest])


func test_assassins_keep_their_turns_after_a_hero_who_walks_away() -> void:
	_fight([ASSASSIN, ASSASSIN, ASSASSIN], Hero.WALKS_AWAY)
	assert_eq(_inside.max(), 1)
	assert_lt(_lulls().max(), 0.8, str(_lulls()))
	assert_gt(_counts().min(), 10, str(_counts()))


## Sozinha não há com quem revezar: ela não sai de perto, e é ali que se bate nela.
func test_a_lone_assassin_stays_on_him_and_leaves_him_his_turn() -> void:
	for hero: Hero in Hero.values():
		_fight([ASSASSIN], hero)
		assert_false(_moves.has(ArmorStalk.AWAY), "no leaping away")
		assert_gt(_lulls().min(), HIS_TURN, str(_lulls()))
		assert_lt(_lulls().max(), LONGEST_LULL, str(_lulls()))

		if hero != Hero.WALKS_AWAY:
			assert_lt(_farthest.max(), 3.3, str(_farthest))


## A assassina que está só com guerreiros entra nas investidas deles.
func test_a_lone_assassin_goes_in_with_the_warriors() -> void:
	_fight([WARRIOR, WARRIOR, ASSASSIN], Hero.STANDS)
	assert_false(_moves.has(ArmorStalk.AWAY))
	assert_gt(_counts().min(), 6, str(_counts()))
	assert_eq(_inside.max(), 3)


## Uma atira e, só depois da folga, a outra: nenhuma fica sem a vez dela, e o herói tem sempre um
## tiro de cada vez para ver chegar.
func test_who_shoots_takes_turns_too() -> void:
	for role: String in [ARCHER, MAGE]:
		for hero: Hero in [Hero.STANDS, Hero.WALKS_AWAY]:
			_fight([role, role, role], hero)
			assert_eq(_inside.max(), 1, "%s, one at a time" % role)
			assert_gt(_gaps().min(), ArmorBand.SHOTS_APART, "%s: %s" % [role, _gaps()])
			assert_gt(_counts().min(), 2, "%s, each in her turn: %s" % [role, _counts()])
			assert_gt(_blows.size(), 12, "%s, and no truce: %s" % [role, _counts()])


## Com um guerreiro em cima dele o tiro vem de longe em longe, e um só.
func test_who_shoots_holds_back_while_a_blade_is_on_him() -> void:
	for role: String in [ARCHER, MAGE]:
		var shots: Array

		_fight([WARRIOR, role, role], Hero.STANDS)
		shots = _blows.filter(func(blow: Vector2) -> bool: return blow.x > ARRIVES and blow.y > 0.0)
		assert_gt(shots.size(), 5, "%s still shoots" % role)
		assert_gt(
			(
				range(1, shots.size())
				. map(func(index: int) -> float: return shots[index].x - shots[index - 1].x)
				. min()
			),
			ArmorBand.COVER_APART,
			"%s, one shot at a time" % role
		)


func _counts() -> Array:
	return range(_band.size()).map(
		func(index: int) -> int:
			return _blows.filter(func(blow: Vector2) -> bool: return blow.y == index).size()
	)


## Os trechos seguidos com alguém dentro ou, is_calm, com ninguém: o máximo de dentro (x) e quanto
## durou (y, s). O primeiro e o último podem estar cortados, e não contam.
func _spans(is_calm: bool) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	var is_open: bool = false

	for inside in _inside:
		if (inside == 0) != is_calm:
			is_open = false

			continue

		if not is_open:
			spans.append(Vector2.ZERO)
			is_open = true

		spans[-1] = Vector2(maxf(spans[-1].x, inside), spans[-1].y + STEP)

	return spans.slice(1, -1)


## Quanto (s) dura cada vez em que nenhuma está dentro.
func _lulls() -> Array:
	return _spans(true).map(func(span: Vector2) -> float: return span.y)


## Quanto (s) há entre um acerto e o seguinte, quando são de armaduras diferentes.
func _gaps() -> Array:
	return (
		range(1, _blows.size())
		. filter(func(index: int) -> bool: return _blows[index].y != _blows[index - 1].y)
		. map(func(index: int) -> float: return _blows[index].x - _blows[index - 1].x)
	)


## SECONDS de luta de um bando desses com o herói hero, anotada acima.
func _fight(roles: Array, hero: Hero) -> void:
	_raise(roles)

	while _seconds < SECONDS:
		_seconds += STEP
		_lead(hero)
		_advance_band()

	for armor in _band:
		armor.free()


func _raise(roles: Array) -> void:
	_band.clear()
	_blows.clear()
	_inside.clear()
	_moves.clear()
	_farthest.assign(roles.map(func(_role: String) -> float: return 0.0))
	_backed.assign(_farthest)
	_entries.assign(_farthest)
	_seconds = 0.0
	_prey.global_position = Vector3.ZERO

	for index in roles.size():
		_band.append(
			_spawn(roles[index], Vector3.BACK.rotated(Vector3.UP, index * 0.9) * 8.0, index)
		)

	for armor in _band:
		armor.group = _band
		armor.alert()


## O passo dele: sempre de frente para a mais perto.
func _lead(hero: Hero) -> void:
	var ways: Array = _band.map(
		func(armor: Creature) -> Vector3:
			return (armor.global_position - _prey.global_position).slide(Vector3.UP)
	)
	var way: Vector3 = ways.reduce(
		func(one: Vector3, other: Vector3) -> Vector3:
			return one if one.length() <= other.length() else other
	)

	match hero:
		Hero.WALKS_AWAY:
			_prey.global_position += Vector3.BACK.rotated(Vector3.UP, _seconds * 0.4) * WALK * STEP
		Hero.ADVANCES when way.length() > SWORD:
			_prey.global_position += way.normalized() * ADVANCE * STEP

	_prey.look_at(_prey.global_position + way, Vector3.UP, true)


func _is_short(gap: float) -> bool:
	return gap < 0.15


func _advance_band() -> void:
	var inside: int = 0

	for index in _band.size():
		var armor: Creature = _band[index]
		var out: Vector3 = (armor.global_position - _prey.global_position).slide(Vector3.UP)
		var struck_at: float = armor._artist.struck_at
		var entered: int = armor.tactics.entered
		var was_busy: bool = armor._artist.is_busy()
		var stood: Vector3 = armor.global_position

		armor._physics_process(STEP)
		inside += int(armor._artist.holds_turn())
		_entries[index] += int(armor.tactics.entered != entered)
		_moves[armor._artist.current()] = true

		if armor._artist.struck_at != struck_at:
			_blows.append(Vector2(_seconds, index))

		if _seconds > ARRIVES and not was_busy and not armor._artist.is_busy():
			_farthest[index] = maxf(_farthest[index], out.length())
			_backed[index] += maxf((armor.global_position - stood).dot(out.normalized()), 0.0)

	if _seconds > ARRIVES:
		_inside.append(inside)


func _spawn(role: String, spot: Vector3, dice: int) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = ARMOR
	creature.tactics = ArmorTactics.of_role(role)
	creature.tactics.rank = ArmorRank.of(ArmorRank.Grade.SWORN)
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = spot
	creature.seed_random(dice + 3)
	add_child(creature)
	creature.set_physics_process(false)

	return creature
