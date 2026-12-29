class_name BossGuards
extends Node3D
## Os guardas do chefe (BossCatalog "guards": quantos em cada fase, "guard_species"): nascem na
## beira da arena quando a luta começa e de novo quando ele jura a segunda fase, como os sentinelas
## do Illfang (SAO, andar 1); o slime grande se parte em slimes comuns. Somem quando a luta acaba.
## Um golpe de cada vez: com o do chefe a caminho, ou o de outro guarda, eles esperam. Quem apanha
## de dois lados ao mesmo tempo não tem o que ler (a regra dos grupos de Ghost of Tsushima e DMC).
## O chefe desastrado (clumsy no BossCatalog) acerta os próprios guardas: trazê-los para a frente do
## golpe dele é o jeito esperto de se livrar deles.

const GROUP: StringName = &"boss_guards"
## Onde nascem, espalhados em volta do chefe: a isto do caminho até a parede, e nunca mais longe
## que RING_METRES, que numa sala comprida eles chegavam depois da luta.
const RING_SHARE: float = 0.55
const RING_METRES: float = 8.8
## Com o acerto do chefe a menos disto, guarda não começa golpe. Número do Claude.
const BOSS_FIRST_SECONDS: float = 1.3
const WAIT_SECONDS: float = 0.3
## O golpe do chefe no próprio guarda: a parte da vida cheia, o tempo tonto e o empurrão (m).
## Números do Claude.
const FRIENDLY_SHARE: float = 0.4
## O guarda liga no máximo dois golpes: a cadeia longa é do chefe.
const STRING: int = 2
## E bate com esta parte da força: quem decide a luta é o chefe.
const POWER_SHARE: float = 0.4
const FRIENDLY_DAZE: float = 1.2
const FRIENDLY_PUSH: float = 1.6

var boss: Boss:
	set(value):
		boss = value

		if boss != null and BossCatalog.of(boss.boss_id).get("clumsy", false):
			boss.landed.connect(_on_landed)

var _members: Array[Creature] = []


func _ready() -> void:
	add_to_group(GROUP)


func _physics_process(_delta: float) -> void:
	var is_boss_striking: bool = (
		is_instance_valid(boss) and boss.seconds_to_strike() < BOSS_FIRST_SECONDS
	)
	var guards: Array[Creature] = members()
	var is_one_striking: bool = guards.any(
		func(guard: Creature) -> bool: return guard.is_winding_up()
	)

	if not is_boss_striking and not is_one_striking:
		return

	for guard in guards:
		if not guard.is_winding_up():
			guard._recover = maxf(guard._recover, WAIT_SECONDS)


## Os guardas da fase phase do chefe id, já caçando prey.
func call_in(id: StringName, phase: int, room: BossRoom, prey: Node3D, ground: Callable) -> void:
	var info: Dictionary = BossCatalog.of(id)
	var count: int = info.get("guards", {}).get(phase, 0)

	for index in count:
		_add(info.get("guard_species", info["species"]), TAU * (index + 0.5) / count, room)

	for guard in _members.slice(_members.size() - count):
		guard.prey = prey
		guard.ground = ground
		guard.alert()


func dismiss() -> void:
	for guard in _members.filter(is_instance_valid):
		guard.queue_free()

	_members.clear()


func members() -> Array[Creature]:
	return _members.filter(is_instance_valid)


## A corrente que o rei puxa salta por baixo deles também.
func feel_line(lash: ChainLash) -> void:
	for guard in members():
		if lash.is_on_line(guard.global_position) and not guard.vitals.is_dead():
			_knock(guard, lash.global_basis.x)


func _on_landed(strike: Vector4) -> void:
	for guard in members():
		var offset: Vector3 = guard.global_position - boss.global_position
		var push: Vector3 = Vector3(offset.x, 0.0, offset.z)
		var is_in_arc: bool = (
			strike.w >= 360.0 or boss.global_basis.z.angle_to(push) <= deg_to_rad(strike.w * 0.5)
		)

		if push.length() > strike.z or not is_in_arc or guard.vitals.is_dead():
			continue

		_knock(guard, push.normalized())


func _knock(guard: Creature, push: Vector3) -> void:
	var chest: Vector3 = guard.global_position + Vector3.UP * guard.body_size().y * 0.6

	HitSparks.burst(self, chest, push, false)
	guard.global_position += guard._body.slid(push * FRIENDLY_PUSH)
	guard._stagger(false, FRIENDLY_DAZE)
	guard.vitals.take_damage(guard.vitals.maximum(Vitals.Pool.HEALTH) * FRIENDLY_SHARE)


func _add(species: Creature.Species, angle: float, room: BossRoom) -> void:
	var guard: Creature = Creature.new()
	var way: Vector3 = Vector3(sin(angle), 0.0, cos(angle))
	var metres: float = minf(room.reach(Vector2(way.x, way.z)) * RING_SHARE, RING_METRES)

	guard.species = species
	guard.position = to_local(room.middle + way * metres)
	guard.group = _members
	_members.append(guard)
	add_child(guard)
	guard._artist.longest = STRING
	guard._artist.share = POWER_SHARE
