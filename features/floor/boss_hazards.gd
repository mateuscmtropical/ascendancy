class_name BossHazards
extends Node3D
## O que alguns golpes de chefe soltam no lugar além do acerto (BossCatalog, no golpe): "throws", o
## barril de pólvora que ele joga (PowderKeg), [segundo em que o pega, segundo em que o solta]; e
## "falls", as pedras do teto (RockFall), [segundo, quantas, segundos até a primeira, espera entre
## elas]; "spikes", a fila de gelo que sobe do chão até o herói (IceSpike), [segundo, quantos,
## segundos até o primeiro, espera entre eles]; "stalks", a volta na névoa (BossVeil); "waves", os
## segundos em que um baque dentro de uma poça levanta uma onda (WaveRing; em qualquer lugar com
## "waves_anywhere"); e "spits", o lodo cuspido (BogGlob), [segundo, quantos, segundos no ar,
## espera entre eles]; "hurls", a arma atirada que volta (HurledBlade), [segundo em que a solta,
## segundos da ida, da volta, dano]; "pulls", a água que puxa o herói para ele, [do segundo, ao
## segundo, metros por segundo]; "lashes", os puxões da corrente (ChainLash), [segundo do primeiro
## aviso, quantos, espera entre eles, segundos de cada aviso]; "dives", o chefe de lodo que corre
## por baixo do herói (BogDive), [do segundo, ao segundo, metros por segundo]; "wave_tint", a
## cor da onda fora da água (poeira). Do cavaleiro renegado: "crescents", os cortes que saem da
## lâmina (KnightCrescent), [segundo, inclinação em radianos]; "rift", a fenda de onde sobem colunas
## de luz até o herói (KnightRift), como "spikes"; a onda dele é de luz ("is_light"); e "storm", o
## que ele faz na tempestade além de cortar (KnightStorm). Filho da luta, não do chefe: o que ele
## soltou segue mesmo se ele cair.

const KIT: String = "res://art/dungeons/mine_kit.glb"
const ROCK: String = "falling_rock"
const COLD_KIT: String = "res://art/dungeons/burrow_kit.glb"
const SPIKE: String = "ice_spike"
const MIRE_KIT: String = "res://art/dungeons/mire_kit.glb"
const GLOB: String = "bog_glob"
const KINDS: Array[String] = [
	"throws",
	"falls",
	"spikes",
	"stalks",
	"waves",
	"spits",
	"hurls",
	"pulls",
	"lashes",
	"dives",
	"crescents",
	"rift",
	"storm",
]
## What each cut and each column of light of the knight takes. Number of Claude, the owner chose
## none.
const LIGHT_ENERGY: float = 40.0
## De que altura do corpo o lodo sai, em parte dela, e o quanto os outros abrem em volta do herói.
const MOUTH_SHARE: float = 0.75
const MOUTH_AHEAD: float = 0.16
const SPIT_SPREAD: float = 3.4
const PULL_RING_SECONDS: float = 0.28
const PULL_NEAREST: float = 2.0
## Joga onde o herói vai estar, por esta parte do passo dele.
const LEAD_SHARE: float = 0.5
const LEAD_MOST: float = 2.5
## As pedras caem em volta do herói, a primeira em cima dele.
const FALL_SPREAD: float = 4.6

var fight: BossFight

var _boss: Boss
var _move: StringName = &""
var _info: Dictionary = {}
var _keg: PowderKeg
var _veil: BossVeil
var _dive: BogDive
var _storm: KnightStorm
var _has_thrown: bool = false
var _has_dropped: bool = false
var _waves_done: int = 0
var _spat: int = 0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func watch(boss: Boss) -> void:
	_boss = boss
	_drop_keg()
	_lift_veil()
	boss.move_started.connect(_on_move_started)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_boss) or _move == &"":
		return

	if _boss.current_move() != _move:
		_drop_keg()
		_lift_veil()
		_move = &""

		return

	if _info.has("throws"):
		_throw(_info["throws"])

	if _info.has("falls") and not _has_dropped and _boss.move_seconds() >= _info["falls"].x:
		_has_dropped = true
		_bring_down(_info["falls"])

	if _info.has("spikes") and not _has_dropped and _boss.move_seconds() >= _info["spikes"].x:
		_has_dropped = true
		_freeze_ground(_info["spikes"])

	_raise_waves(_info.get("waves", []))
	_throw_cuts(_info.get("crescents", []))

	if _info.has("rift") and not _has_dropped and _boss.move_seconds() >= _info["rift"].x:
		_has_dropped = true
		KnightRift.open(self, _boss, _info["rift"], _light_energy(), _light_color())

	if _info.has("spits"):
		_spit(_info["spits"])

	if _info.has("hurls") and not _has_thrown and _boss.move_seconds() >= _info["hurls"].x:
		_has_thrown = true
		HurledBlade.hurl(self, _boss, _spot_ahead(), _info["hurls"])

	if _info.has("pulls"):
		_pull(_info["pulls"])

	if _info.has("lashes"):
		_haul(_info["lashes"])

	if _dive != null:
		_dive.advance(_boss.move_seconds(), get_physics_process_delta_time())

	if _veil != null:
		_veil.advance(_boss.move_seconds())

	if _storm != null:
		_storm.advance(_boss.move_seconds())


func _on_move_started(move: StringName) -> void:
	_drop_keg()
	_lift_veil()
	_info = BossCatalog.of(_boss.boss_id)["moves"][move]
	_move = move if KINDS.any(func(kind: String) -> bool: return _info.has(kind)) else &""
	_has_thrown = false
	_has_dropped = false
	_waves_done = 0
	_spat = 0

	if _info.has("stalks"):
		_veil = BossVeil.new(_boss, _info["stalks"], _info.get("is_smoke", false))

	if _info.has("dives"):
		_dive = BogDive.new(_boss, _info)

	if _info.has("storm"):
		_storm = KnightStorm.new(_boss, self, _info["storm"], _light_color())


func _throw(when: Vector2) -> void:
	var clock: float = _boss.move_seconds()

	if _has_thrown or clock < when.x:
		return

	if _keg == null:
		_keg = PowderKeg.make(DungeonKit.of(KIT), true)
		_keg.ground = _boss.ground
		add_child(_keg)
		_keg.hold()

	_keg.global_position = _boss.free_hand()

	if clock >= when.y:
		_has_thrown = true
		_keg.throw_to(_spot_ahead())
		_keg = null


## Onde o herói vai estar quando o barril cair, com metade da certeza.
func _spot_ahead() -> Vector3:
	var hero: Node3D = _boss.prey
	var speed: Vector3 = Vector3.ZERO

	if hero is CharacterBody3D:
		speed = (hero as CharacterBody3D).velocity * Vector3(1, 0, 1)

	return (
		hero.global_position
		+ (speed * PowderKeg.FLIGHT_SECONDS * LEAD_SHARE).limit_length(LEAD_MOST)
	)


func _bring_down(falls: Vector4) -> void:
	var mesh: Mesh = DungeonKit.of(KIT).mesh_of(ROCK)
	var middle: Vector3 = _boss.prey.global_position

	for index in int(falls.y):
		var way: float = _random.randf() * TAU
		var away: float = 0.0 if index == 0 else _random.randf_range(1.8, FALL_SPREAD)
		var spot: Vector3 = middle + Vector3(sin(way), 0.0, cos(way)) * away
		var height: float = _boss.ground.call(spot.x, spot.z)

		if not is_nan(height):
			RockFall.drop(
				self, mesh, Vector3(spot.x, height, spot.z), falls.z + falls.w * index, _boss
			)


func _freeze_ground(spikes: Vector4) -> void:
	IceSpike.line(self, DungeonKit.of(COLD_KIT).mesh_of(SPIKE), spikes, _boss)


func _raise_waves(beats: Array) -> void:
	var spot: Vector3 = _boss.global_position

	if _waves_done >= beats.size() or _boss.move_seconds() < beats[_waves_done]:
		return

	_waves_done += 1

	if _info.get("waves_anywhere", false) or is_in_pool(spot):
		var wave: WaveRing = WaveRing.spread(self, spot, _boss, _boss.prey)

		wave.tint(_info.get("wave_tint", Color.BLACK))

		if _info.get("is_light", false):
			wave.shine(_light_color())


## The cuts that leave the blade, each at its own second.
func _throw_cuts(cuts: Array) -> void:
	if _spat < cuts.size() and _boss.move_seconds() >= cuts[_spat].x:
		KnightCrescent.throw(self, _boss, cuts[_spat].y, _light_energy(), _light_color())
		_spat += 1


## In the berserk his light hurts more, as his blows do.
func _light_energy() -> float:
	var strike: Vector4 = Vector4(0.0, LIGHT_ENERGY, 0.0, 0.0)

	return BossStrike.angered(strike, BossCatalog.rage_of(_boss.boss_id, _boss.phase)).y


func _light_color() -> Color:
	var is_raging: bool = not BossCatalog.rage_of(_boss.boss_id, _boss.phase).is_empty()

	return KnightModel.FURY_COLOR if is_raging else KnightWake.MARK_COLOR


## A água corre para ele e leva o herói junto, mais fraca longe dele; rolar ou correr vence.
func _pull(pulls: Vector3) -> void:
	var clock: float = _boss.move_seconds()
	var hero: CharacterBody3D = _boss.prey as CharacterBody3D
	var away: Vector3

	if clock < pulls.x or clock > pulls.y or hero == null or PlayerCombat.is_fallen(hero):
		return

	if clock >= pulls.x + _waves_done * PULL_RING_SECONDS:
		_waves_done += 1
		WaveRing.draw_in(self, _boss.global_position)

	away = (_boss.global_position - hero.global_position) * Vector3(1, 0, 1)

	if away.length() > PULL_NEAREST and away.length() < WaveRing.REACH + 2.0:
		hero.move_and_collide(away.normalized() * pulls.z * get_physics_process_delta_time())


## Dentro de uma poça do lugar (WaterPool).
static func is_in_pool(spot: Vector3) -> bool:
	return WaterPool.placed.any(
		func(pool: WaterPool) -> bool:
			var away: Vector3 = spot - pool.global_position

			return Vector2(away.x, away.z).length() <= pool.radius and absf(away.y) < 1.5
	)


## O primeiro onde o herói vai estar, os outros em volta.
func _spit(spits: Vector4) -> void:
	if _spat >= int(spits.y) or _boss.move_seconds() < spits.x + spits.w * _spat:
		return

	var target: Vector3 = _spot_ahead()
	var from: Vector3 = _mouth()

	if _spat > 0:
		var way: float = _random.randf() * TAU

		target += Vector3(sin(way), 0.0, cos(way)) * SPIT_SPREAD

	_spat += 1
	target.y = _boss.ground.call(target.x, target.z)

	if not is_nan(target.y):
		BogGlob.spit(self, DungeonKit.of(MIRE_KIT).mesh_of(GLOB), from, target, spits.z, _boss)


## A boca do corpo como ele está agora; sem esqueleto, a altura dela.
func _mouth() -> Vector3:
	var ahead: Vector3 = _boss.global_basis.z.normalized()
	var plain: Vector3 = _boss.global_position + Vector3.UP * _boss.body_size().y * MOUTH_SHARE

	for skeleton: Skeleton3D in _boss._body.find_children("*", "Skeleton3D", true, false):
		var head: int = skeleton.find_bone("head")

		if head >= 0:
			return (
				(skeleton.global_transform * skeleton.get_bone_global_pose(head)).origin
				+ ahead * MOUTH_AHEAD * _boss.body_size().y
			)

	return plain


## A corrente sai da âncora do lugar; sem ela (a arena de teste), da beira da arena atrás dele.
func _haul(lashes: Vector4) -> void:
	if _spat >= int(lashes.y) or _boss.move_seconds() < lashes.x + lashes.z * _spat:
		return

	var anchor: Node3D = get_tree().get_first_node_in_group(KingAnchor.GROUP) as Node3D
	var from: Vector3 = _boss.global_position

	if _boss.room != null:
		from = _boss.room.middle + Vector3.BACK * _boss.room.reach(Vector2.DOWN)

	_spat += 1
	ChainLash.draw(self, anchor.global_position if anchor != null else from, lashes.w, _boss)


func _lift_veil() -> void:
	if _veil != null and is_instance_valid(_boss):
		_veil.lift()

	if _dive != null and is_instance_valid(_boss):
		_dive.surface()

	if _storm != null and is_instance_valid(_boss):
		_storm.lift()

	_veil = null
	_dive = null
	_storm = null


## O golpe foi cortado com o barril na mão: ele cai ali, aceso.
func _drop_keg() -> void:
	if _keg != null and is_instance_valid(_keg):
		_keg.throw_to(_keg.global_position)

	_keg = null
