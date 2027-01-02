class_name PlayerCombat
extends Node
## O jogador dentro da luta: apanha dos golpes do mundo (grupo world_impact de Destruction.strike,
## o mesmo caminho dos golpes dele e dos bichos), segura de frente com o escudo erguido, paga a
## corrida em estamina e, morto, volta na praça da vila com tudo cheio. Os números de vida, mana e
## estamina ficam no Vitals; aqui só as regras.
##
## The fall, as in Elden Ring and Dark Souls 3: the killing blow plays in slow motion with a toll,
## the music goes down and the creatures leave the body; it collapses in FALL_SECONDS while the
## camera swings to its side and looks down on it; from DARKEN_SECONDS the screen dims, shows the
## words of defeat on a dark band and
## is black by RESPAWN_SECONDS, when the body goes home; there the picture clears while the body
## gets up, with a line saying where. The look and sound are DefeatScreen's.

signal hurt(damage: float, from_point: Vector3)
signal blocked(damage: float)
## The fallen hero is about to stand at spot, maybe far away: the world loads the ground there.
signal waking(spot: Vector3)
signal leveled_up(level: int)
## A level point was put on a pool (or a new one came): the level panel redraws.
signal points_changed

## What became of the last blow that came: what flies in asks it, to stick, spring back or go on.
enum Answer { NONE, DODGED, DEFLECTED, HELD, HURT }

## Altura do peito, onde o golpe é medido, e raio do corpo (o golpe que encosta já pega).
const CHEST_HEIGHT: float = 1.0
const BODY_RADIUS: float = 0.4
## O cristal do carma (KarmaCrystal) flutua acima da cabeça.
const CRYSTAL_HEIGHT: float = 2.25
## Escudo de frente: arco de 160° (cosseno de 80°; em Elden Ring o escudo erguido segura o que vem
## da frente num arco largo, e com 120° o lobo e o bandido, que batem de lado, passavam todos),
## corta esta parte do dano e cobra em estamina esta parte do que segurou.
const SHIELD_COSINE: float = 0.174
const SHIELD_CUT: float = 0.8
const SHIELD_STAMINA_SHARE: float = 0.5
## Correr gasta por segundo; só conta acima desta velocidade (a corrida de verdade, não o trote).
const SPRINT_STAMINA_PER_SECOND: float = 12.0
## Em combate (pedido do dono): algum bicho com intenção de atacar o jogador o caçou nestes últimos
## segundos. Fora dele a estamina não gasta (Vitals.stamina_is_free) e a música volta ao normal;
## matar quem caçava encerra na hora.
const FIGHT_HOLD_SECONDS: float = 3.0
const SPRINT_SPEED: float = 6.0
const RESPAWN_SECONDS: float = 3.0
## The fall: the knees give and the body drops on its back, arms down (the KayKit death jumped
## half a meter with the arms spread). At FALL_PACE it is on the ground in FALL_SECONDS; its
## middle then lies FALLEN_BACK behind the feet, where the camera slides to.
const FALL_ANIMATION: StringName = &"melee/Fall_Armed"
const FALL_PACE: float = 1.2
const FALL_BLEND_SECONDS: float = 0.1
const FALL_SECONDS: float = 1.0
const FALLEN_BACK: float = 0.6
const CAMERA_SLIDE_SECONDS: float = 0.6
## The screen starts to dim this long after the blow, while the body is still going down: the
## words of defeat then stay longer inside RESPAWN_SECONDS.
const DARKEN_SECONDS: float = 0.55
## Over FALLEN_LOOK_SECONDS the camera swings FALLEN_LOOK_YAW (radians, about 70 degrees) around the
## body, rises FALLEN_LOOK_LIFT metres, comes FALLEN_LOOK_CLOSER metres nearer and looks down to
## FALLEN_LOOK_PITCH (about 34 degrees): the body seen from the side, big in the frame, reads as
## lying (from straight behind and above, far away, it read as standing).
const FALLEN_LOOK_YAW: float = 1.2
const FALLEN_LOOK_PITCH: float = -0.6
const FALLEN_LOOK_LIFT: float = 0.2
const FALLEN_LOOK_CLOSER: float = 1.6
const FALLEN_LOOK_SECONDS: float = 1.2
## The killing blow in slow motion: the world at KILL_SLOW_SCALE for KILL_SLOW_SECONDS of the real
## clock. Proposal for the owner: it makes the whole fall about 0.35 s longer on the clock (the
## game-time steps, RESPAWN_SECONDS included, stay as they were); 0 turns it off.
const KILL_SLOW_SECONDS: float = 0.5
const KILL_SLOW_SCALE: float = 0.3
## The line shown on waking, by whether home is inside a safe town.
const WOKE_IN_TOWN: String = "You wake in the town square"
const WOKE_OUTSIDE: String = "You wake where your journey began"
const WOKE_AT_GATE: String = "You wake at the edge of the last town you reached"
const WOKE_AT_KEEP: String = "You wake outside the keep gates"
const COINS_LEFT_LINE: String = "Your %d coins lie where you fell"
const ONE_COIN_LEFT_LINE: String = "Your 1 coin lies where you fell"
## Rules of the fall, as in Elden Ring (the owner's 13/12 decision: follow the references): the
## coins stay where the hero fell (CoinStain) and come back if he walks there before falling
## again; he wakes in the last safe town he walked into (Elden Ring: the last Site of Grace), and
## there is no choice to make on the way back (Elden Ring has none either).
## Getting up in town, from lying on the back to the rest pose.
const RISE_ANIMATION: StringName = &"ual2/LayToIdle"
const HIT_FLINCH_DAMAGE: float = 8.0
## A blow held on the raised shield, only from the waist up (the one that passes is of the
## PlayerStagger): ShieldPoses.HIT_BY_TWO_HAND from its guard (frame 2) through the arm driven
## back (frame 4) to the guard settled (frame 9), at 30 frames a second.
const GUARD_HIT_FROM_SECONDS: float = 2.0 / 30.0
const GUARD_HIT_SECONDS: float = 7.0 / 30.0
## Quem ganha a XP de um bicho morto pelo jogador (Creature chama earn_xp neste grupo).
const XP_GROUP: StringName = &"xp_earner"
## O nível n pede XP_PER_LEVEL × n.
const XP_PER_LEVEL: float = 100.0
## A level grows the bars and the damage by itself (HeroLevel) and gives POINTS_PER_LEVEL point,
## which the player puts on an attribute in the level panel (HeroAttributes). Claude's number,
## based on Elden Ring (one level, one point, one attribute); the owner did not pick it.
const POINTS_PER_LEVEL: int = 1
## Level 1 starts with no free points. Stop as soon as every attribute can reach its top.
const MAX_LEVEL: int = 1 + ceili(float(HeroAttributes.POINTS_TO_MAX) / POINTS_PER_LEVEL)
## Moedas de cada nível novo: COINS_PER_LEVEL × o nível, como a Mora do rank do Genshin
## (docs/review/economia_referencias.md). Entram no Inventory pelo grupo, como a caça.
const COINS_PER_LEVEL: int = 20
## Barras do jogador (docs/combate_andar1.md): quanto cabe, quanto volta por segundo e depois de
## quantos segundos sem gastar (sem apanhar, na vida).
const MAX_BY_POOL: Dictionary[Vitals.Pool, float] = {
	Vitals.Pool.HEALTH: 200.0,
	Vitals.Pool.MANA: 100.0,
	Vitals.Pool.STAMINA: 100.0,
}
const REGEN_BY_POOL: Dictionary[Vitals.Pool, float] = {
	Vitals.Pool.HEALTH: 2.0,
	Vitals.Pool.MANA: 4.0,
	Vitals.Pool.STAMINA: 30.0,
}
const REGEN_DELAY_BY_POOL: Dictionary[Vitals.Pool, float] = {
	Vitals.Pool.HEALTH: 6.0,
	Vitals.Pool.MANA: 0.0,
	Vitals.Pool.STAMINA: 0.8,
}

@export var player: PlayerController
@export var fighter: UnarmedFighter
@export var model: CharacterModel
@export var vitals: Vitals
@export var dodge: PlayerDodge
@export var stagger: PlayerStagger
@export var camera: PlayerCamera

## As cidades do andar (OpenWorld.towns); dentro de uma segura ninguém luta nem morre (pedido do
## dono): as armas se guardam, a roda de magias não abre e os bichos desistem.
var towns: Array[TownZone] = []
var is_in_town: bool = false
var level: int = 1
## Level points not put on a pool yet.
var unspent_points: int = 0
## The attribute levels the points went to (strength for blows, intelligence for spells).
var attributes: HeroAttributes = HeroAttributes.new()
var poise := 0.0
var xp: float = 0.0

## O escudo e a rolada na hora certa.
var timely: TimelyDefence = TimelyDefence.new()
## Where the hero wakes after a fall: the last safe town walked into (HeroKeeper keeps it).
var home: Transform3D
## A place that keeps those who fall inside it (the closed keep, KeepHalls.refuge): called without
## arguments, the Transform3D to wake at while the hero is in there, else null. home stays as it is.
var refuge: Callable
## Postos vencidos nesta tentativa, inclusive se sair e carregar a partida.
var keep_fallen: Dictionary = {}
## The coins left where the hero last fell (Elden Ring's runes); null once taken back or lost.
var stain: CoinStain
var answer: Answer = Answer.NONE

## Where the game began (the first town's square).
var _start: Transform3D
var _is_out: bool = false
## Quem bateu por último: se derrubar, o cristal do carma dele avermelha (KarmaCrystal).
var _last_striker: Node
## Quem caça o jogador agora e quanto tempo ainda conta (FIGHT_HOLD_SECONDS desde a última vez).
## Por identificador do nó (get_instance_id), não pelo nó: um caçador já solto da memória não
## serve de chave nem para ser apagado de um dicionário tipado (erro de script).
var _hunters: Dictionary[int, float] = {}
var _defeat: DefeatScreen = DefeatScreen.new()
var _flinch_token: int = 0


func _ready() -> void:
	home = player.global_transform
	_start = home
	vitals.max_by_pool = MAX_BY_POOL.duplicate()
	vitals.regen_by_pool = REGEN_BY_POOL.duplicate()
	vitals.regen_delay_by_pool = REGEN_DELAY_BY_POOL
	vitals.refill()
	fighter.vitals = vitals
	fighter.runner = player
	vitals.died.connect(_fall)
	# O jogador ainda está montando os filhos quando este nó fica pronto.
	_wear_crystal.call_deferred()
	_warm_shots.call_deferred()
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	add_to_group(XP_GROUP)
	leveled_up.connect(_grant_level_coins)
	timely.name = &"TimelyDefence"
	timely.combat = self
	add_child(timely)
	_defeat.name = &"DefeatScreen"
	add_child(_defeat)


## The first shot of a fight must not stall it.
func _warm_shots() -> void:
	EffectPrewarm.keep(ShotBloom.sample(), player)


func _physics_process(delta: float) -> void:
	var ground_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var is_sprinting: bool = Input.is_action_pressed(&"sprint") and ground_speed > SPRINT_SPEED

	_count_down_hunters(delta)
	vitals.stamina_is_free = not is_fighting()

	if camera != null:
		camera.is_fighting = is_fighting()
		camera.hunter_focus = nearest_hunter_position()

	_keep_in_world()
	_remember_town(_is_in_safe_town(Vector2(player.global_position.x, player.global_position.z)))

	if player.is_on_floor() and is_sprinting and player.is_input_enabled:
		vitals.spend(Vitals.Pool.STAMINA, SPRINT_STAMINA_PER_SECOND * delta)


## The player of body is down, between the killing blow and getting up: creatures leave it (and
## do not notice it again while they walk home).
static func is_fallen(body: Node) -> bool:
	if body == null:
		return false

	var combat: PlayerCombat = body.get_node_or_null(^"PlayerCombat") as PlayerCombat

	return combat != null and combat._is_out


## O jogador de body está dentro dos muros da vila, onde não se luta.
static func is_at_peace(body: Node) -> bool:
	var combat: PlayerCombat = body.get_node_or_null(^"PlayerCombat") as PlayerCombat

	return combat != null and combat.is_in_town


## hunter caça prey agora (Creature._hunt e o Boitatá chamam a cada passo); só conta para o jogador.
static func feel_hunted(prey: Node, hunter: Node) -> void:
	var combat: PlayerCombat = prey.get_node_or_null(^"PlayerCombat") as PlayerCombat

	if combat != null:
		combat.feel_fight(hunter)


func feel_fight(hunter: Node) -> void:
	_hunters[hunter.get_instance_id()] = FIGHT_HOLD_SECONDS
	vitals.stamina_is_free = false


func is_fighting() -> bool:
	return not _hunters.is_empty()


## Onde está o caçador vivo mais perto (o capim se abre entre ele e a câmera);
## Vector3.INF sem nenhum.
func nearest_hunter_position() -> Vector3:
	if _hunters.is_empty():
		return Vector3.INF

	var nearest: Vector3 = Vector3.INF
	var nearest_dist_sq: float = INF
	var origin: Vector3 = player.global_position

	for hunter_id: int in _hunters:
		var hunter: Node3D = instance_from_id(hunter_id) as Node3D

		if hunter == null or not _is_alive(hunter):
			continue

		var pos: Vector3 = hunter.global_position
		var dist_sq: float = origin.distance_squared_to(pos)

		if dist_sq < nearest_dist_sq:
			nearest_dist_sq = dist_sq
			nearest = pos

	return nearest


func _is_in_safe_town(point: Vector2) -> bool:
	for town in towns:
		if town.is_safe and town.area.has_point(point):
			return true

	return false


## O andar é limitado (WildsTerrain.WORLD_HALF_SIZE): o corpo não passa da cordilheira da borda.
func _keep_in_world() -> void:
	var here: Vector2 = Vector2(player.global_position.x, player.global_position.z)
	var inside: Vector2 = WildsTerrain.keep_inside(here)

	if inside != here:
		player.global_position = Vector3(inside.x, player.global_position.y, inside.y)


## Some quem parou de caçar há FIGHT_HOLD_SECONDS, sumiu da cena ou morreu.
func _count_down_hunters(delta: float) -> void:
	if _hunters.is_empty():
		return

	var expired: PackedInt64Array = PackedInt64Array()

	for hunter_id: int in _hunters:
		var hunter: Node = instance_from_id(hunter_id) as Node
		var left: float = _hunters[hunter_id] - delta

		_hunters[hunter_id] = left

		if left <= 0.0 or hunter == null or not _is_alive(hunter):
			expired.append(hunter_id)

	for hunter_id in expired:
		_hunters.erase(hunter_id)


static func _is_alive(hunter: Node) -> bool:
	if not is_instance_valid(hunter) or not hunter.is_inside_tree():
		return false

	var hunter_vitals: Vitals = hunter.get(&"vitals") as Vitals

	return hunter_vitals == null or not hunter_vitals.is_dead()


## Cansado não corre (trota): a estamina volta antes.
func can_sprint() -> bool:
	return not vitals.is_tired()


func earn_xp(amount: float) -> void:
	if level >= MAX_LEVEL:
		return

	xp += amount

	while level < MAX_LEVEL and xp >= xp_needed():
		xp -= xp_needed()
		set_level(level + 1)
		unspent_points = mini(unspent_points + POINTS_PER_LEVEL, attributes.points_left_to_max())
		_refill_to_maximum()
		leveled_up.emit(level)


## Sets the level; the bars' maximums follow (HeroLevel).
func set_level(new_level: int) -> void:
	new_level = clampi(new_level, 1, MAX_LEVEL)
	HeroLevel.move_bars(vitals, level, new_level)
	level = new_level

	if level == MAX_LEVEL:
		xp = 0.0


## Spends the planned points (attribute: how many) at once, as the level panel confirms them;
## false, and nothing spent, past unspent_points or an attribute's top (HeroAttributes.spend).
func spend_points(plan: Dictionary[HeroAttributes.Stat, int]) -> bool:
	var spent: int = attributes.spend(plan, unspent_points, vitals)

	unspent_points -= spent

	if spent > 0:
		points_changed.emit()

	return spent > 0


func spend_point(stat: HeroAttributes.Stat) -> bool:
	return spend_points({stat: 1})


## Subir de nível enche vida, mana e estamina até o máximo novo (Diablo e a maioria dos ARPGs).
func _refill_to_maximum() -> void:
	for pool in Vitals.Pool.values():
		vitals.restore(pool, vitals.maximum(pool) - vitals.value(pool))


static func coins_for_level(new_level: int) -> int:
	return COINS_PER_LEVEL * new_level


## Quanto do nível atual já foi (barra fina de XP).
func xp_share() -> float:
	return 1.0 if level == MAX_LEVEL else xp / xp_needed()


## XP the current level asks for in all (the next level comes at this much).
func xp_needed() -> float:
	return 0.0 if level == MAX_LEVEL else XP_PER_LEVEL * level


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var chest: Vector3 = player.global_position + Vector3.UP * CHEST_HEIGHT
	var toward_strike: Vector3 = impact.nearest_point_to(chest) - chest
	var energy: float = impact.energy_at(chest + toward_strike.limit_length(BODY_RADIUS))
	var author: Node = BlowAuthor.of(context)
	var level_scale: float = HeroLevel.blow_scale(author)
	var damage: float = Vitals.damage_from_energy(energy) * level_scale

	answer = Answer.NONE

	if _is_out or author == player or damage <= 0.0:
		return

	if dodge.is_invulnerable():
		answer = Answer.DODGED
		timely.slip(author)

		return

	if is_in_town:
		return

	if timely.faces(-impact.direction) and timely.deflects(author, impact):
		answer = Answer.DEFLECTED
		fighter.freeze.incoming(player, context, HitFreeze.Tier.BLOCK)
		feel_fight(author)

		return

	var through_shield: float = _through_shield(damage, -impact.direction, level_scale, author)
	var is_held: bool = through_shield < damage

	answer = Answer.HELD if is_held else Answer.HURT
	damage = vitals.after_defense(through_shield)
	_last_striker = author
	feel_fight(_last_striker if _last_striker != null else self)
	var tier: HitFreeze.Tier = HitFreeze.Tier.SWORD
	if is_held:
		tier = HitFreeze.Tier.BLOCK
	elif (
		impact.is_critical
		or damage >= vitals.maximum(Vitals.Pool.HEALTH) * PlayerStagger.HEAVY_HEALTH_SHARE
	):
		tier = HitFreeze.Tier.HEAVY
	elif damage < HIT_FLINCH_DAMAGE + poise:
		tier = HitFreeze.Tier.LIGHT
	fighter.freeze.incoming(player, context, tier)
	vitals.take_damage(damage)
	hurt.emit(damage, impact.origin)

	if vitals.is_dead():
		return

	if is_held:
		stagger.hold(impact.direction, author)
		_flinch()
	elif damage >= HIT_FLINCH_DAMAGE + poise:
		stagger.start(damage, impact.direction, author)
	else:
		stagger.graze(impact.direction, author)


## O escudo erguido e virado para o golpe segura SHIELD_CUT do dano, se a estamina pagar. De onde o
## golpe vem é o contrário do rumo dele, não a origem: a mordida de um bicho colado passa do peito
## e a origem cai atrás das costas. A stamina paga o golpe sem level_scale: a barra dela quase não
## cresce com o nível, e o chefe cansaria o escudo em dois golpes.
func _through_shield(
	damage: float, toward_attacker: Vector3, level_scale: float, author: Node = null
) -> float:
	var held: float = damage * SHIELD_CUT

	if not timely.faces(toward_attacker):
		return damage

	if not vitals.spend(Vitals.Pool.STAMINA, held / level_scale * SHIELD_STAMINA_SHARE):
		if player != null and player.get_parent() != null and model != null:
			BlowSounds.play(
				player.get_parent(),
				KeepSounds.pick(author, "armor_break", BlowSounds.GUARD_BROKEN),
				model.global_transform * PlayerStagger.GUARD_SPARK_SPOT,
				BlowSounds.GUARD_VOLUME_DB
			)
		return damage

	blocked.emit(held)

	return damage - held


func _grant_level_coins(new_level: int) -> void:
	get_tree().call_group(Inventory.GROUP, &"add_coins", coins_for_level(new_level))


func _wear_crystal() -> void:
	KarmaCrystal.attach(player, CRYSTAL_HEIGHT)


## The fall's steps count on the physics clock (process_in_physics), as the DefeatScreen fades do.
func _fall() -> void:
	var pitch_before: float = minf(camera.pitch(), 0.0)
	var yaw_before: float = camera.rotation.y
	var rest: Transform3D = waking_place()
	keep_fallen.clear()

	KarmaCrystal.credit_kill(_last_striker if is_instance_valid(_last_striker) else null)
	stain = CoinStain.drop_at_fall(player, stain)
	_is_out = true
	player.is_input_enabled = false
	let_go_of_the_fight()
	_hold_body_in(FALL_ANIMATION, FALL_PACE, FALL_BLEND_SECONDS)
	_mark_the_fall(true)
	camera.slide_pivot(-model.global_basis.z * FALLEN_BACK, CAMERA_SLIDE_SECONDS)
	camera.swing_to(
		FALLEN_LOOK_PITCH,
		FALLEN_LOOK_LIFT,
		FALLEN_LOOK_SECONDS,
		yaw_before + FALLEN_LOOK_YAW,
		FALLEN_LOOK_CLOSER
	)
	await get_tree().create_timer(DARKEN_SECONDS, true, true).timeout
	GearSounds.play_hero_fall(player)
	_defeat.darken()
	await get_tree().create_timer(RESPAWN_SECONDS - DARKEN_SECONDS, true, true).timeout
	var message := woke_line()
	waking.emit(rest.origin)
	player.global_transform = rest
	player.reset_physics_interpolation()
	player.velocity = Vector3.ZERO
	vitals.refill()
	_hunters.clear()
	camera.slide_pivot(Vector3.ZERO, 0.0)
	camera.swing_to(pitch_before, 0.0, 0.0, yaw_before, 0.0)
	_hold_body_in(RISE_ANIMATION, 1.0, 0.0)
	_mark_the_fall(false)
	_defeat.clear(message)
	await get_tree().create_timer(model.animation_length(RISE_ANIMATION), true, true).timeout
	model.is_held = false
	player.is_input_enabled = true
	player.replay_stance()
	_is_out = false


## Where a hero who falls now wakes: the outer doorstep of the closed keep, else home.
func waking_place() -> Transform3D:
	var inside: Variant = refuge.call() if refuge.is_valid() else null

	return inside if inside is Transform3D else home


## Where the player wakes after a fall, in one line.
func woke_line() -> String:
	var spot: Vector2 = Vector2(home.origin.x, home.origin.z)
	var place: String = WOKE_IN_TOWN if TownZone.is_in_safe_town(towns, spot) else WOKE_OUTSIDE

	if not home.origin.is_equal_approx(_start.origin):
		place = WOKE_AT_GATE

	if waking_place() != home:
		place = WOKE_AT_KEEP

	var coins: int = dropped_coins()

	if coins <= 0:
		return place

	var coins_line: String = ONE_COIN_LEFT_LINE if coins == 1 else COINS_LEFT_LINE % coins

	return "%s\n%s" % [place, coins_line]


## The coins lying where the hero last fell (0 if none).
func dropped_coins() -> int:
	return stain.coins if is_instance_valid(stain) else 0


## Like a Site of Grace in Elden Ring: stepping into a safe town makes that spot the place to wake.
func _remember_town(is_inside: bool) -> void:
	if is_inside and not is_in_town and not _is_out:
		home = player.global_transform

	is_in_town = is_inside


## The sound and the time around the fall (is_down) or the waking: at the blow a short slow motion
## and the toll, the music lowered until the player is up again.
func _mark_the_fall(is_down: bool) -> void:
	var hud: CanvasLayer = player.get_node_or_null(^"VitalsHud") as CanvasLayer

	# The bars leave the screen with the fall: only the body and the words are left.
	if hud != null:
		hud.visible = not is_down

	get_tree().call_group(Soundscape.GROUP, &"duck_for_fall", is_down)

	if not is_down:
		return

	_defeat.begin()

	if KILL_SLOW_SECONDS > 0.0:
		HitStop.stop(get_tree(), KILL_SLOW_SECONDS, 0.0, KILL_SLOW_SCALE)


## The dead hold nothing: the blow, the raised shield and the held cut button (their release comes
## while the input is off and is missed; only the sheathing of a safe town lowered the shield), the
## spell wheel and the spell being charged, the mount and the target lock (it would keep turning
## the body and the camera to the creature) all go. So does a hero sent away by the map.
func let_go_of_the_fight() -> void:
	var wheel: SpellWheel = player.get_node_or_null(^"SpellWheel") as SpellWheel
	var lock: TargetLock = player.get_node_or_null(^"TargetLock") as TargetLock

	_flinch_token += 1
	if dodge != null:
		dodge.cut_short()

	if stagger != null:
		stagger.cut_short()

	fighter.cancel()
	fighter.set_blocking(false)
	fighter.is_slash_held = false
	model.stop_upper_body()
	(player.get_node(^"SpellCaster") as SpellCaster).give_body_up()
	player.dismount()

	if wheel != null:
		wheel.release_wheel()
		wheel.cancel_cast()

	if lock != null:
		lock.release()


## The whole body plays clip and no other owner takes it back (CharacterModel.is_held) until the
## player is up again: the stance, a roll or a spell ending would stand the dead up.
func _hold_body_in(clip: StringName, pace: float, blend_seconds: float) -> void:
	model.is_held = false
	model.play_animation(clip, pace, blend_seconds)
	model.is_held = true


## The shield held the blow: the arm gives and comes back with the guard still raised, standing or
## on the move. (Only the standing guard used to; walking behind the shield, or with it in both
## hands, the body played the clip of an open hit, which pulls the buckler down: A09.)
func _flinch() -> void:
	var hands: WeaponHands = player.get_node_or_null(^"WeaponHands") as WeaponHands
	var is_two_handed: bool = hands != null and hands.hold() == WeaponPoses.Hold.SHIELD_TWO_HAND

	_flinch_token += 1
	var token: int = _flinch_token

	model.play_upper_body(
		ShieldPoses.HIT_BY_TWO_HAND[is_two_handed], 1.0, model.hit_blend, GUARD_HIT_FROM_SECONDS
	)
	if HitFreeze.is_held(player):
		await (player.get_meta(HitFreeze.HOLD) as SceneTreeTimer).timeout
		if not is_inside_tree() or token != _flinch_token:
			return
	await get_tree().create_timer(GUARD_HIT_SECONDS).timeout
	if not is_inside_tree() or token != _flinch_token:
		return

	if fighter.is_blocking():
		var still_two_handed: bool = (
			hands != null and hands.hold() == WeaponPoses.Hold.SHIELD_TWO_HAND
		)
		model.play_upper_body(
			ShieldPoses.BLOCK_BY_TWO_HAND[still_two_handed], 1.0, WeaponHands.BLOCK_BLEND_SECONDS
		)
	elif not fighter.is_attacking():
		model.stop_upper_body()
