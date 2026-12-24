class_name ChainLash
extends Node3D
## Um puxão da corrente da âncora (o rei goblin, chain_haul): a faixa no chão mostra por onde os
## elos passam debaixo da pedra, da âncora até além do herói; na hora dela eles saltam para fora,
## um atrás do outro, e afundam de novo. Quem saiu da faixa, rolou por dentro ou está no ar não
## apanha. Referência: as raízes da Árvore Áurea em Elden Ring, que avisam no chão a linha de onde
## saem. Números do Claude.

const GROUP: StringName = &"chain_lashes"
const KIT: String = "res://art/dungeons/citadel_kit.glb"
const LINK: String = "chain_link"
const STRIP: Shader = preload("res://art/shaders/warn_strip.gdshader")
const RATTLE: AudioStream = preload("res://art/audio/creatures/mula_chains.tres")
const CRACK: AudioStream = preload("res://art/audio/knight/knight_slam.tres")
const ENERGY: float = 30.0
## Meia largura do estrago, e quanto o pé precisa subir para passar por cima.
const HALF_WIDTH: float = 0.95
const CLEARED_HEIGHT: float = 0.75
## Metros além do herói, e o comprimento de um elo na fila.
const PAST: float = 5.0
const LINK_STEP: float = 0.92
## Quanto os elos levam para correr a faixa, ficar à mostra e afundar.
const RUN_SECONDS: float = 0.14
const SHOWN_SECONDS: float = 0.4
const SINK_SECONDS: float = 0.35
const BURIED: float = -0.7
const RISEN: float = 0.55
const DUST_EVERY: float = 3.2
const LIFT: float = 0.08
const LOUD: float = 90.0

var author: Creature
var prey: Node3D

var _length: float = 1.0
var _wait: float = 1.0
var _clock: float = 0.0
var _has_snapped: bool = false
var _strip: MeshInstance3D = MeshInstance3D.new()
var _links: MultiMeshInstance3D = MultiMeshInstance3D.new()


## seconds: quanto falta para os elos saltarem. from é onde a corrente está presa.
static func draw(world: Node, from: Vector3, seconds: float, boss: Boss) -> ChainLash:
	var lash: ChainLash = ChainLash.new()
	var target: Vector3 = boss.prey.global_position
	var way: Vector3 = (target - from) * Vector3(1, 0, 1)
	var height: float = boss.ground.call(target.x, target.z)

	lash.author = boss
	lash.prey = boss.prey
	lash._wait = seconds
	lash._length = way.length() + PAST
	lash.top_level = true
	lash.position = Vector3(from.x, target.y if is_nan(height) else height, from.z)
	lash.rotation.y = atan2(way.x, way.z)
	lash._lay_strip()
	lash._string_links()
	world.add_child(lash)
	Destruction.play_sound_at(RATTLE, target, LOUD, lash)

	return lash


func _ready() -> void:
	add_to_group(GROUP)


func _physics_process(delta: float) -> void:
	_clock += delta
	_strip.set_instance_shader_parameter(&"progress", clampf(_clock / _wait, 0.0, 1.0))

	if not _has_snapped and _clock >= _wait:
		_snap()

	if _has_snapped:
		_move_links(_clock - _wait)

	if _clock > _wait + RUN_SECONDS + SHOWN_SECONDS + SINK_SECONDS:
		queue_free()


## Quanto falta para pegar quem está em spot; INF fora da faixa ou depois dela.
func seconds_to_hit(spot: Vector3) -> float:
	return _wait - _clock if not _has_snapped and is_on_line(spot) else INF


## A faixa passa por cima deste ponto.
func is_on_line(spot: Vector3) -> bool:
	var local: Vector3 = to_local(spot)

	return absf(local.x) <= HALF_WIDTH and local.z >= 0.0 and local.z <= _length


func _snap() -> void:
	var spot: Vector3 = prey.global_position

	_has_snapped = true
	_strip.visible = false
	_links.visible = true
	Destruction.play_sound_at(CRACK, to_global(Vector3(0, 0, _length * 0.7)), LOUD, self)
	Destruction.shake_cameras(spot, LOUD * 0.5, self)

	for step in int(_length / DUST_EVERY):
		FallDust.burst(get_parent(), to_global(Vector3(0, 0, (step + 0.5) * DUST_EVERY)), 1.3)

	get_tree().call_group(BossGuards.GROUP, &"feel_line", self)

	if (
		not is_on_line(spot)
		or spot.y - global_position.y > CLEARED_HEIGHT
		or PlayerCombat.is_fallen(prey)
	):
		return

	Destruction.strike(
		Impact.new(
			spot + Vector3.UP * BossStrike.STRIKE_HEIGHT,
			(global_basis.z + Vector3.UP * 0.4).normalized(),
			BossStrike.HIT_RADIUS,
			ENERGY
		),
		author if is_instance_valid(author) else self
	)


func _lay_strip() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = STRIP
	look.set_shader_parameter(&"length", _length)
	plane.size = Vector2(HALF_WIDTH * 2.0, _length)
	plane.material = look
	_strip.mesh = plane
	_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strip.position = Vector3(0.0, LIFT, _length * 0.5)
	add_child(_strip)


func _string_links() -> void:
	var row: MultiMesh = MultiMesh.new()

	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = DungeonKit.of(KIT).mesh_of(LINK)
	row.instance_count = int(_length / LINK_STEP)
	_links.multimesh = row
	_links.visible = false
	add_child(_links)
	_move_links(0.0)


## Cada elo salta quando o puxão chega nele, passa um pouco da altura, assenta e afunda.
func _move_links(seconds: float) -> void:
	var row: MultiMesh = _links.multimesh

	for index in row.instance_count:
		var share: float = (index + 0.5) / row.instance_count
		var since: float = seconds - RUN_SECONDS * share
		var up: float = clampf(since / 0.07, 0.0, 1.0) * (1.0 + 0.35 * exp(-since * 9.0))
		var down: float = smoothstep(
			0.0, 1.0, (seconds - RUN_SECONDS - SHOWN_SECONDS) / SINK_SECONDS
		)
		var height: float = lerpf(BURIED, RISEN, up * (1.0 - down))
		var turn: Basis = Basis(Vector3.BACK, PI * 0.5 * (index % 2) + 0.5 * sin(index * 2.7))

		row.set_instance_transform(
			index, Transform3D(turn, Vector3(0.0, height, (index + 0.5) * LINK_STEP))
		)
