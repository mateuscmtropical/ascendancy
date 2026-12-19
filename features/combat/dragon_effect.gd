class_name DragonEffect
extends Node3D
## O dragão da magia inteiro na tela, posto no chão do alvo: o círculo gigante no céu e o do chão
## com a área que ele vai acertar, o portal, o corpo (DragonTube) correndo pelo DragonPath e o
## estouro no fim. Anda no relógio do DragonClock e avisa landed quando a cara bate no chão; só
## visual, o estrago é de quem chama. O nó some quando o estouro acaba.

signal landed

const PATH_SHADER: Shader = preload("res://art/shaders/dragon_body.gdshader")
const EXPLOSION_SCENE: PackedScene = preload("res://features/destruction/explosion_effect.tscn")
## Números do Claude, dono não escolheu: 1,6 vez o desenho dele. O círculo do céu tem o raio do
## estouro (DragonSpell.BLAST_RADIUS), o mesmo do chão.
const CIRCLE_RADIUS: float = 30.0
const PORTAL_RADIUS: float = 4.65
const PORTAL_BELOW: float = 0.5
const GROUND_LIFT: float = 0.25
const CIRCLE_BEACON: float = 0.45
const CLOSE_FLARE: float = 0.7
const CLOSE_FLARE_SECONDS: float = 0.5
const GROUND_FADE_SECONDS: float = 0.12
## Energia do estouro só para a vista (ExplosionEffect): bola de fogo do tamanho da área.
const VISUAL_ENERGY: float = 1265.0
## Uma luz parada no alvo que sobe com a descida: mexer uma luz larga custa vários ms por passo.
const LIGHT_COLOR: Color = Color(1.0, 0.74, 0.3)
const LIGHT_ENERGY: float = 9.0
const LIGHT_RANGE: float = 55.0
const LIGHT_HEIGHT: float = 9.0
## A sombra do dragão chegando, pintada no chão (a do sol só vai até 60 m).
const SHADOW_RADIUS: float = 11.0
const SHADOW_DEPTH: float = 40.0
const SHADOW_STRENGTH: float = 0.75
## O corpo se desfaz com folga dos dois lados, por causa da frente rasgada.
const BURN_MARGIN: float = 12.0
const NOT_BURNT: float = -100.0

var path: DragonPath
var seconds: float = 0.0

var _material: ShaderMaterial = ShaderMaterial.new()
var _turned: Node3D = Node3D.new()
var _body: DragonTube = DragonTube.new()
var _sky: Node3D
var _portal: Node3D
var _ground: Node3D
var _light: OmniLight3D = OmniLight3D.new()
var _shadow: Decal = Decal.new()
var _explosion: ExplosionEffect


func _init(dragon_path: DragonPath) -> void:
	path = dragon_path


func _ready() -> void:
	var portal_height: float = path.position_at(0.0).y

	_material.shader = PATH_SHADER
	_material.set_shader_parameter(&"path_texture", path.texture)
	_material.set_shader_parameter(&"path_step", path.step)
	_material.set_shader_parameter(&"path_length", path.length)
	_material.set_shader_parameter(&"jaw_hinge", DragonTube.jaw_hinge())
	add_child(_turned)
	_turned.add_child(_body)
	_body.build(_material, path.bounds())
	_sky = _add_circle(MagicCircles.Kind.SEAL, CIRCLE_RADIUS, portal_height)
	_portal = _add_circle(MagicCircles.Kind.SUN, PORTAL_RADIUS, portal_height - PORTAL_BELOW)
	_ground = _add_circle(MagicCircles.Kind.SEAL, CIRCLE_RADIUS, GROUND_LIFT)
	_add_light()
	_add_shadow()
	_show_at(0.0)
	set_process(false)


func _process(delta: float) -> void:
	var was_flying: bool = not has_landed()

	seconds += delta
	_show_at(seconds)

	if was_flying and has_landed():
		_land()


## Começa agora, virado yaw radianos (z do caminho para quem conjura).
func start(yaw: float) -> void:
	_turned.rotation.y = yaw
	# Pronto antes do golpe: partícula que nasce no estouro espera a thread de desenho.
	_explosion = EXPLOSION_SCENE.instantiate()
	_explosion.tree_exited.connect(queue_free)
	add_child(_explosion)
	set_process(true)


func has_landed() -> bool:
	return seconds >= DragonClock.IMPACT_AT


## O corpo já se desfez; sobra o estouro.
func is_dragon_gone() -> bool:
	return seconds >= DragonClock.GONE_AT


## O focinho, no mundo. A cabeça é dura: vai inteira pela nuca (DragonTube.HEAD_METRES atrás).
func snout_point() -> Vector3:
	var nape: float = DragonClock.head_distance(seconds, path.length) - DragonTube.HEAD_METRES

	return _turned.to_global(
		path.position_at(nape) + path.forward_at(nape) * DragonTube.HEAD_METRES
	)


## Onde o portal se abre, no mundo.
func portal_point() -> Vector3:
	return _turned.to_global(path.position_at(0.0))


## O capim em volta do estouro (ExplosionEffect.burn_grass).
func burn_grass(span: Vector2, keep_clear_of: Vector3, clearance: float) -> void:
	if is_instance_valid(_explosion):
		_explosion.burn_grass(span, keep_clear_of, clearance)


func _land() -> void:
	_light.visible = false
	_shadow.visible = false
	_explosion.play_blast(VISUAL_ENERGY)
	landed.emit()


## A cena inteira no segundo now.
func _show_at(now: float) -> void:
	var drawn: float = DragonClock.share(now, DragonClock.CIRCLE_FROM, DragonClock.CIRCLE_TO)
	var open: float = DragonClock.share(now, DragonClock.PORTAL_FROM, DragonClock.EXIT_FROM)
	var left: float = 1.0 - DragonClock.share(now, DragonClock.IMPACT_AT, DragonClock.GONE_AT)
	var falling: float = DragonClock.share(now, DragonClock.HOLD_AT, DragonClock.IMPACT_AT)
	var ground_end: float = DragonClock.IMPACT_AT + GROUND_FADE_SECONDS

	_show_circle(_sky, drawn, left, _flare_since(now - DragonClock.CIRCLE_TO))
	_show_circle(_portal, open, left, _flare_since(now - DragonClock.EXIT_FROM))
	_show_circle(
		_ground, drawn, 1.0 - DragonClock.share(now, DragonClock.IMPACT_AT, ground_end), 0.0
	)
	_body.visible = now >= DragonClock.EXIT_FROM and left > 0.0
	_material.set_shader_parameter(&"mouth_open", DragonClock.mouth_open(now))
	_material.set_shader_parameter(&"head_distance", DragonClock.head_distance(now, path.length))
	_material.set_shader_parameter(
		&"burnt_distance",
		(
			lerpf(_body.body_metres + BURN_MARGIN, -BURN_MARGIN, left)
			if now > DragonClock.IMPACT_AT
			else NOT_BURNT
		)
	)

	if not has_landed():
		_light.light_energy = LIGHT_ENERGY * falling
		_shadow.modulate.a = SHADOW_STRENGTH * falling
		_shadow.visible = falling > 0.0


static func _flare_since(since: float) -> float:
	return (
		CLOSE_FLARE * clampf(1.0 - since / CLOSE_FLARE_SECONDS, 0.0, 1.0) if since >= 0.0 else 0.0
	)


func _show_circle(circle: Node3D, drawn: float, fade: float, flare: float) -> void:
	circle.visible = drawn > 0.0 and fade > 0.0

	for layer: MeshInstance3D in circle.get_children():
		layer.set_instance_shader_parameter(&"progress", drawn)
		layer.set_instance_shader_parameter(&"charge", drawn)
		layer.set_instance_shader_parameter(&"fade", fade)
		layer.set_instance_shader_parameter(&"flare", flare)
		layer.set_instance_shader_parameter(&"beacon", CIRCLE_BEACON * drawn)


## Um círculo mágico de radius metros a height do alvo, com as três camadas em relevo.
func _add_circle(kind: MagicCircles.Kind, radius: float, height: float) -> Node3D:
	var circle: Node3D = Node3D.new()
	var plane: PlaneMesh = PlaneMesh.new()

	circle.position.y = height
	circle.scale = Vector3.ONE * radius
	_turned.add_child(circle)

	for index in MagicCircleStack.LAYER_LIFTS.size():
		var layer: MeshInstance3D = MeshInstance3D.new()

		layer.mesh = plane
		layer.material_override = MagicCircles.material_of(kind)
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.position.y = MagicCircleStack.LAYER_LIFTS[index]
		circle.add_child(layer)
		layer.set_instance_shader_parameter(&"layer", float(index))

	return circle


func _add_light() -> void:
	_light.light_color = LIGHT_COLOR
	_light.light_energy = 0.0
	_light.omni_range = LIGHT_RANGE
	_light.position.y = LIGHT_HEIGHT
	add_child(_light)


func _add_shadow() -> void:
	var gradient: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()

	gradient.offsets = [0.0, 0.55, 1.0]
	gradient.colors = [Color.BLACK, Color(0.0, 0.0, 0.0, 0.8), Color(0.0, 0.0, 0.0, 0.0)]
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_shadow.texture_albedo = texture
	_shadow.size = Vector3(SHADOW_RADIUS * 2.0, SHADOW_DEPTH, SHADOW_RADIUS * 2.0)
	add_child(_shadow)
