class_name BossHazards
extends Node3D
## O que alguns golpes de chefe soltam no lugar além do acerto (BossCatalog, no golpe): "throws", o
## barril de pólvora que ele joga (PowderKeg), [segundo em que o pega, segundo em que o solta]; e
## "falls", as pedras do teto (RockFall), [segundo, quantas, segundos até a primeira, espera entre
## elas]; "spikes", a fila de gelo que sobe do chão até o herói (IceSpike), [segundo, quantos,
## segundos até o primeiro, espera entre eles]; e "stalks", a volta na névoa (BossVeil). Filho da
## luta, não do chefe: o que ele soltou segue mesmo se ele cair.

const KIT: String = "res://art/dungeons/mine_kit.glb"
const ROCK: String = "falling_rock"
const COLD_KIT: String = "res://art/dungeons/burrow_kit.glb"
const SPIKE: String = "ice_spike"
const KINDS: Array[String] = ["throws", "falls", "spikes", "stalks"]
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
var _has_thrown: bool = false
var _has_dropped: bool = false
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

	if _veil != null:
		_veil.advance(_boss.move_seconds())


func _on_move_started(move: StringName) -> void:
	_drop_keg()
	_lift_veil()
	_info = BossCatalog.of(_boss.boss_id)["moves"][move]
	_move = move if KINDS.any(func(kind: String) -> bool: return _info.has(kind)) else &""
	_has_thrown = false
	_has_dropped = false

	if _info.has("stalks"):
		_veil = BossVeil.new(_boss, _info["stalks"])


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


func _lift_veil() -> void:
	if _veil != null and is_instance_valid(_boss):
		_veil.lift()

	_veil = null


## O golpe foi cortado com o barril na mão: ele cai ali, aceso.
func _drop_keg() -> void:
	if _keg != null and is_instance_valid(_keg):
		_keg.throw_to(_keg.global_position)

	_keg = null
