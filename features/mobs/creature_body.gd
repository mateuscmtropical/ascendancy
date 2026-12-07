class_name CreatureBody
extends Node3D
## O corpo do bicho de luta (Creature): o modelo da espécie (art/creatures/<espécie>/<espécie>.glb,
## virado para +Z, pés na origem, clipes Idle, Walk, Run, Attack, Hit, Death e, no goblin, Shoot),
## a cena de MODEL_PATH_BY_SPECIES (o bandido, com Block) ou, enquanto não há modelo, uma cápsula
## na cor da espécie (deitada nos de quatro patas) com um focinho mostrando a frente. Em cima, a
## barra de vida (aparece por BAR_SECONDS depois de apanhar); no golpe, o branco; no aviso do
## ataque, o clipe Attack (a cápsula recua e treme); na morte, Death (a cápsula achata).

const MODEL_PATH: String = "res://art/creatures/%s/%s.glb"
const NAME_BY_SPECIES: Dictionary[Creature.Species, String] = {
	Creature.Species.BOAR: "boar",
	Creature.Species.SLIME: "slime",
	Creature.Species.WOLF: "wolf",
	Creature.Species.GOBLIN: "goblin",
	Creature.Species.BANDIT: "bandit",
}
## Corpo montado em cena própria em vez do glb da espécie.
const MODEL_PATH_BY_SPECIES: Dictionary[Creature.Species, String] = {
	Creature.Species.BANDIT: "res://features/mobs/bandit_model.tscn",
}
const COLOR_BY_SPECIES: Dictionary[Creature.Species, Color] = {
	Creature.Species.BOAR: Color(0.45, 0.28, 0.16),
	Creature.Species.SLIME: Color(0.35, 0.85, 0.3),
	Creature.Species.WOLF: Color(0.5, 0.52, 0.58),
	Creature.Species.GOBLIN: Color(0.55, 0.62, 0.2),
	Creature.Species.BANDIT: Color(0.45, 0.2, 0.18),
}
const ARCHER_COLOR: Color = Color(0.4, 0.5, 0.15)
const IDLE_CLIP: StringName = &"Idle"
const WALK_CLIP: StringName = &"Walk"
const RUN_CLIP: StringName = &"Run"
const ATTACK_CLIP: StringName = &"Attack"
const HIT_CLIP: StringName = &"Hit"
const DEATH_CLIP: StringName = &"Death"
const SHOOT_CLIP: StringName = &"Shoot"
const BLOCK_CLIP: StringName = &"Block"
## Passo: acima de RUN_SHARE x o passeio, corrida; abaixo de STILL_SPEED, parado.
const RUN_SHARE: float = 1.6
const STILL_SPEED: float = 0.1
const BLEND_SECONDS: float = 0.15
const FLASH_SECONDS: float = 0.12
const FLASH_COLOR: Color = Color(1.0, 1.0, 1.0, 0.6)
const BAR_SECONDS: float = 6.0
const BAR_SIZE: Vector2 = Vector2(1.0, 0.12)
const BAR_ABOVE: float = 0.5
const SHAKE_DEPTH: float = 0.15
const SHAKE_RATE: float = 40.0
const DEATH_SECONDS: float = 1.2
const DEATH_SCALE: Vector3 = Vector3(1.3, 0.1, 1.3)
## O corpo morto fica no chão este tempo antes de sumir (com modelo, depois do clipe Death).
const CORPSE_SECONDS: float = 2.0
const BAR_SHADER: Shader = preload("res://features/mobs/creature_bar.gdshader")

static var _bar_material: ShaderMaterial
static var _flash_material: StandardMaterial3D

var _color: Color
var _flash_seconds: float = 0.0
var _bar_seconds: float = 0.0
var _windup_seconds: float = 0.0
var _seconds: float = 0.0
var _capsule: MeshInstance3D = MeshInstance3D.new()
var _material: StandardMaterial3D = StandardMaterial3D.new()
var _bar: MeshInstance3D = MeshInstance3D.new()
var _model: Node3D
var _animation_player: AnimationPlayer
var _meshes: Array[GeometryInstance3D] = []
## Clipe de uma vez (Attack, Hit, Shoot) tocando: o passo não troca por cima dele.
var _is_busy: bool = false
var _is_flash_shown: bool = false
## A vida que a barra mostra (-1 = nenhuma ainda).
var _shown_fill: float = -1.0
var _draw_requests: int = 0


func build(species: Creature.Species, is_archer: bool) -> void:
	var glb_path: String = MODEL_PATH % [NAME_BY_SPECIES[species], NAME_BY_SPECIES[species]]
	var path: String = MODEL_PATH_BY_SPECIES.get(species, glb_path)
	var top: float = _build_model(load(path)) if ResourceLoader.exists(path) else 0.0

	if _model == null:
		top = _build_capsule(species, is_archer)
	else:
		_capsule.visible = false
		add_child(_capsule)

	_build_bar(top)


func has_model() -> bool:
	return _model != null


## Apanhou: o branco e o clipe Hit; segurado no broquel (is_blocked), o clipe Block e sem branco.
func show_hit(is_blocked: bool = false) -> void:
	_flash_seconds = 0.0 if is_blocked else FLASH_SECONDS
	_bar_seconds = BAR_SECONDS

	if _windup_seconds <= 0.0:
		_play_once(BLOCK_CLIP if is_blocked else HIT_CLIP)


## Aviso do golpe por seconds: o clipe Attack (a antecipação dele é o aviso) ou a cápsula tremendo.
func wind_up(seconds: float) -> void:
	_windup_seconds = seconds
	_play_once(ATTACK_CLIP)


func shoot() -> void:
	_play_once(SHOOT_CLIP)


## Cada quadro: o passo pela velocidade no chão, o branco do golpe, a barra e o tremor da cápsula.
## Cor, contorno branco, barra e tremor só vão à placa quando mudam: cada um é um pedido ao
## servidor de desenho, e com o bando inteiro vivo eram centenas por quadro sem nada mudar.
func follow(delta: float, health_share: float, ground_speed: float, walk_speed: float) -> void:
	var is_flashing: bool = _flash_seconds > 0.0
	var is_shaking: bool = _windup_seconds > 0.0

	_seconds += delta
	_flash_seconds = maxf(_flash_seconds - delta, 0.0)
	_bar_seconds = maxf(_bar_seconds - delta, 0.0)
	_windup_seconds = maxf(_windup_seconds - delta, 0.0)
	_bar.visible = _bar_seconds > 0.0
	_show_fill(health_share)
	_show_flash(is_flashing)
	_pace(ground_speed, walk_speed)

	if is_shaking or _capsule.position.z != 0.0:
		_capsule.position.z = (
			-SHAKE_DEPTH * absf(sin(_seconds * SHAKE_RATE)) * signf(_windup_seconds)
		)


## Quantos pedidos de cor, contorno e barra o corpo já mandou ao servidor de desenho (testes).
func draw_requests() -> int:
	return _draw_requests


## Cai (clipe Death ou cápsula achatando), fica um pouco no chão e chama done.
func fall(done: Callable) -> void:
	var tween: Tween = create_tween()
	var has_death_clip: bool = (
		_animation_player != null and _animation_player.has_animation(DEATH_CLIP)
	)
	var death_seconds: float = (
		_animation_player.get_animation(DEATH_CLIP).length if has_death_clip else DEATH_SECONDS
	)

	_bar.visible = false
	_is_busy = true

	if has_death_clip:
		_animation_player.play(DEATH_CLIP, BLEND_SECONDS)
	else:
		tween.tween_property(self, "scale", DEATH_SCALE, DEATH_SECONDS)

	tween.tween_interval(death_seconds + CORPSE_SECONDS)
	tween.tween_callback(done)


func _pace(ground_speed: float, walk_speed: float) -> void:
	var clip: StringName = IDLE_CLIP

	if _animation_player == null or _is_busy:
		return

	if ground_speed > walk_speed * RUN_SHARE:
		clip = RUN_CLIP
	elif ground_speed > STILL_SPEED:
		clip = WALK_CLIP

	if _animation_player.current_animation != clip and _animation_player.has_animation(clip):
		_animation_player.play(clip, BLEND_SECONDS)


func _play_once(clip: StringName) -> void:
	if _animation_player == null or not _animation_player.has_animation(clip):
		return

	_is_busy = true
	_animation_player.play(clip, BLEND_SECONDS)


func _on_clip_finished(_clip: StringName) -> void:
	_is_busy = false


func _show_fill(health_share: float) -> void:
	if not _bar.visible or is_equal_approx(health_share, _shown_fill):
		return

	_shown_fill = health_share
	_draw_requests += 1
	_bar.set_instance_shader_parameter(&"fill", health_share)


func _show_flash(is_flashing: bool) -> void:
	var overlay: Material = _flash_material if is_flashing else null

	if is_flashing == _is_flash_shown:
		return

	_is_flash_shown = is_flashing
	_draw_requests += 1
	_material.albedo_color = Color.WHITE if is_flashing else _color

	for mesh in _meshes:
		mesh.material_overlay = overlay


## Põe o modelo da espécie e devolve a altura dele (para a barra).
func _build_model(scene: PackedScene) -> float:
	var top: float = 0.0

	_model = scene.instantiate()
	add_child(_model)
	_animation_player = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer

	if _animation_player != null:
		_animation_player.animation_finished.connect(_on_clip_finished)

	for mesh: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
		_meshes.append(mesh)
		top = maxf(top, (mesh.transform * mesh.get_aabb()).end.y)

	if _flash_material == null:
		_flash_material = StandardMaterial3D.new()
		_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_material.albedo_color = FLASH_COLOR

	return top


func _build_capsule(species: Creature.Species, is_archer: bool) -> float:
	var size: Vector2 = Creature.BODY_BY_SPECIES[species]
	var is_lying: bool = species in CreatureShape.LYING_SPECIES
	var capsule: CapsuleMesh = CapsuleMesh.new()
	var nose: MeshInstance3D = MeshInstance3D.new()
	var nose_mesh: BoxMesh = BoxMesh.new()
	var top: float = size.x * 2.0 if is_lying else size.y

	_color = ARCHER_COLOR if is_archer else COLOR_BY_SPECIES[species]
	_material.albedo_color = _color
	capsule.radius = size.x
	capsule.height = maxf(size.y, size.x * 2.0)
	capsule.material = _material
	_capsule.mesh = capsule
	_capsule.rotation.x = PI * 0.5 if is_lying else 0.0
	_capsule.position.y = size.x if is_lying else size.y * 0.5
	nose_mesh.size = Vector3.ONE * size.x * 0.5
	nose_mesh.material = _material
	nose.mesh = nose_mesh
	nose.position = Vector3(0.0, top * 0.7, size.y * 0.5 if is_lying else size.x)
	add_child(nose)
	add_child(_capsule)

	return top


func _build_bar(top: float) -> void:
	var quad: QuadMesh = QuadMesh.new()

	if _bar_material == null:
		_bar_material = ShaderMaterial.new()
		_bar_material.shader = BAR_SHADER

	quad.size = BAR_SIZE
	quad.material = _bar_material
	_bar.mesh = quad
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.position.y = top + BAR_ABOVE
	_bar.visible = false
	add_child(_bar)
