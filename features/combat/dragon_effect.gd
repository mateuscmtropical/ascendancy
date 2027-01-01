class_name DragonEffect
extends Node3D
## O dragão da magia inteiro na tela, posto no chão do alvo. Na conjuração (gather) os círculos do
## céu se desenham um depois do outro, com a área no chão; solto (start), o portal abre, o corpo
## (DragonBody) corre pelo DragonPath e o estouro vem no fim. O voo anda no relógio do DragonClock e
## avisa landed quando a cara bate no chão; só visual, o estrago é de quem chama. O nó some quando o
## estouro acaba.

signal landed

## Pelo caminho: a cena da explosão chega até aqui pelas classes que ela cita, e carregada no meio
## dessa volta (preload) vinha vazia quando quem abria a roda era outra classe, como ArchesWater.
const EXPLOSION_SCENE: String = "res://features/destruction/explosion_effect.tscn"
## Números do Claude, dono não escolheu ("o círculo tem que ser mais alto", 19/12). Tudo que voa
## é maior que o modelo este tanto, e o portal fica a 100 m do chão.
const FLIGHT_SCALE: float = 1.25
## Os círculos do céu, na ordem em que a conjuração os desenha: tipo, raio e quanto acima do portal
## (metros do modelo). Os menores ficam por dentro e por cima do grande: o dragão sai e ataca livre.
const SKY_CIRCLES: Array[Array] = [
	[MagicCircles.Kind.SEAL, 36.0, 0.0],
	[MagicCircles.Kind.GRAVITY, 23.0, 6.0],
	[MagicCircles.Kind.LIGHTNING, 13.0, 11.0],
]
## O do chão tem o raio do estouro.
const CIRCLE_RADIUS: float = DragonSpell.BLAST_RADIUS
const PORTAL_RADIUS: float = 4.65
const PORTAL_SECONDS: float = 0.3
## O portal fecha enquanto estes metros passam depois do rabo.
const PORTAL_CLOSE_METERS: float = 25.0
## Desistindo, os círculos se apagam neste tempo.
const FIZZLE_SECONDS: float = 0.5
const CIRCLE_BEACON: float = 0.2
## Pouco: o clarão dos círculos (magic_circle.gdshader) leva tudo ao branco, e este é dourado.
const CLOSE_FLARE: float = 0.12
## O círculo da área pintado no chão e no capim (tools_src/build_ground_circle.py): desenhado no ar
## ele ficava por baixo da relva. Alto o bastante para o relevo da área e não mais, que pintaria as
## copas.
const GROUND_PICTURE: Texture2D = preload("res://art/vfx/circles/seal_ground.png")
const GROUND_DEPTH: float = 8.0
const GROUND_ENERGY: float = 2.2
const GROUND_TURNS_PER_SECOND: float = 0.05
const GROUND_START_SHARE: float = 0.4
## De longe o chão se vê quase de perfil: a beira da área sobe numa parede baixa de luz, acima do
## capim, que some para cima (metade da altura fica enterrada, para o relevo).
const RIM_HEIGHT: float = 9.0
const RIM_COLOR: Color = Color(1.0, 0.68, 0.14)
## Os círculos dele são de ouro: menos luz que os da explosão, que a tela estoura em branco.
const CIRCLE_ENERGY: float = 1.15
const CIRCLE_HOT_COLOR: Color = Color(1.0, 0.72, 0.2)
## A poeira da cara batendo (FallDust), do tamanho de um bicho desta altura.
const TOUCH_DUST: float = 11.0
## O pilar do estouro dele é de ouro; o da explosão segue como é.
const PILLAR_COLOR: Color = Color(1.0, 0.6, 0.1)
const CLOSE_FLARE_SECONDS: float = 0.5
const GROUND_FADE_SECONDS: float = 0.12
## Energia do estouro só para a vista (ExplosionEffect): bola de fogo do tamanho da área.
const VISUAL_ENERGY: float = 1600.0
## Ele ilumina o lugar: uma luz parada no alto do alvo, que acende com ele saindo do portal (até
## LIGHT_OUT_SHARE) e cresce na descida: mexer uma luz larga custa vários ms por passo.
const LIGHT_COLOR: Color = Color(1.0, 0.74, 0.3)
const LIGHT_ENERGY: float = 14.0
const LIGHT_CAST_SHARE: float = 0.25
const LIGHT_OUT_SHARE: float = 0.6
const LIGHT_RANGE: float = 95.0
const LIGHT_HEIGHT: float = 20.0
## A sombra do dragão chegando, pintada no chão (a do sol só vai até 60 m).
const SHADOW_RADIUS: float = 14.0
const SHADOW_DEPTH: float = 40.0
const SHADOW_STRENGTH: float = 0.75
## Depois da batida o corpo se desfaz este tanto abaixo do chão (a cratera se abre em volta dele).
const BURN_DEPTH: float = 8.0
## Os círculos do céu se apagam com o rabo já saindo.
const SKY_FADE_SECONDS: float = 0.3
const NOT_BURNT: float = -100.0

var path: DragonPath
var seconds: float = 0.0

var _turned: Node3D = Node3D.new()
var _body: DragonBody = DragonBody.new()
## Quanto da conjuração já foi (0 a 1).
var _cast: float = 0.0
var _sky: Array[Node3D] = []
var _portal: Node3D
var _ground: Decal = Decal.new()
var _rim: MeshInstance3D = MeshInstance3D.new()
var _rim_material: StandardMaterial3D = StandardMaterial3D.new()
var _light: OmniLight3D = OmniLight3D.new()
var _shadow: Decal = Decal.new()
var _explosion: ExplosionEffect


func _init(dragon_path: DragonPath) -> void:
	path = dragon_path


func _ready() -> void:
	var portal_height: float = path.position_at(0.0).y

	add_child(_turned)
	_turned.scale = Vector3.ONE * FLIGHT_SCALE
	_turned.add_child(_body)
	_body.build(path)
	for circle in SKY_CIRCLES:
		_sky.append(_add_circle(circle[0], circle[1], portal_height + circle[2]))

	_portal = _add_circle(MagicCircles.Kind.SUN, PORTAL_RADIUS, portal_height)
	_add_ground_circle()
	_add_light()
	_add_shadow()
	_show_at(0.0)
	set_process(false)


func _process(delta: float) -> void:
	var was_flying: bool = not has_landed()
	var was_above: bool = seconds < DragonClock.TOUCH_AT

	seconds += delta
	_show_at(seconds)

	if was_above and seconds >= DragonClock.TOUCH_AT:
		_raise_dust()

	if was_flying and has_landed():
		_land()


## A conjuração em share (0 a 1), com o caminho virado yaw radianos (z para quem conjura).
func gather(share: float, yaw: float) -> void:
	_turned.rotation.y = yaw
	_cast = share
	_show_at(0.0)


## Desistiu: os círculos se desfazem e o nó some.
func fizzle() -> void:
	var fading: Tween = create_tween()

	fading.tween_method(gather.bind(_turned.rotation.y), _cast, 0.0, FIZZLE_SECONDS)
	fading.tween_callback(queue_free)


## Solto: o dragão sai agora.
func start() -> void:
	_cast = 1.0
	# Pronto antes do golpe: partícula que nasce no estouro espera a thread de desenho.
	_explosion = (load(EXPLOSION_SCENE) as PackedScene).instantiate()
	_explosion.tree_exited.connect(queue_free)
	add_child(_explosion)
	_explosion.tint_pillar(PILLAR_COLOR)
	set_process(true)


func has_landed() -> bool:
	return seconds >= DragonClock.IMPACT_AT


## O corpo já entrou inteiro; sobra o estouro.
func is_dragon_gone() -> bool:
	return seconds >= DragonClock.GONE_AT


## O focinho, no mundo. A cabeça é dura: vai inteira pela nuca (DragonBody.HEAD_METRES atrás).
func snout_point() -> Vector3:
	var nape: float = DragonClock.head_distance(seconds, path.length) - DragonBody.HEAD_METRES

	return _turned.to_global(
		path.position_at(nape) + path.forward_at(nape) * DragonBody.HEAD_METRES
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


func _raise_dust() -> void:
	var dust: FallDust = FallDust.burst(self, global_position, TOUCH_DUST)

	# Fora do que o círculo do chão pinta.
	for puff: VisualInstance3D in dust.get_children():
		puff.layers = CharacterModel.BODY_LAYER


## A cena inteira no segundo now do voo (0 na conjuração).
func _show_at(now: float) -> void:
	var opening_end: float = DragonClock.PORTAL_FROM + PORTAL_SECONDS
	var open: float = DragonClock.share(now, DragonClock.PORTAL_FROM, opening_end)
	var sky_end: float = DragonClock.GONE_AT - SKY_FADE_SECONDS
	var left: float = 1.0 - DragonClock.share(now, sky_end, DragonClock.GONE_AT)
	var falling: float = DragonClock.share(now, DragonClock.HOLD_AT, DragonClock.TOUCH_AT)
	var out: float = DragonClock.share(now, DragonClock.EXIT_FROM, DragonClock.HOLD_AT)
	var snout: float = DragonClock.head_distance(now, path.length)
	var tail: float = snout - _body.body_metres

	for index in _sky.size():
		var closed_at: float = float(index + 1) / _sky.size()
		var drawn: float = DragonClock.share(_cast, float(index) / _sky.size(), closed_at)
		var since: float = (_cast - closed_at) * DragonSpell.CAST_SECONDS + now

		_show_circle(_sky[index], drawn, left, _flare_since(since))

	_show_circle(
		_portal,
		open,
		1.0 - DragonClock.share(tail, 0.0, PORTAL_CLOSE_METERS),
		_flare_since(now - opening_end)
	)
	_show_ground_circle(now, _cast)
	_body.visible = now >= DragonClock.EXIT_FROM and now < DragonClock.GONE_AT
	_body.paint(&"mouth_open", DragonClock.mouth_open(now))
	_body.paint(&"head_distance", snout)
	_body.paint(
		&"burnt_distance",
		snout - path.length - BURN_DEPTH if now > DragonClock.IMPACT_AT else NOT_BURNT
	)

	if not has_landed():
		_light.light_energy = (
			LIGHT_ENERGY
			* lerpf(lerpf(LIGHT_CAST_SHARE * _cast, LIGHT_OUT_SHARE, out), 1.0, falling)
		)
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


## A área do golpe: abre com o círculo do céu, gira devagar e some no estouro.
func _show_ground_circle(now: float, drawn: float) -> void:
	var end: float = DragonClock.IMPACT_AT + GROUND_FADE_SECONDS
	var grown: float = lerpf(GROUND_START_SHARE, 1.0, 1.0 - (1.0 - drawn) ** 3.0)

	_ground.visible = drawn > 0.0 and now < end
	_ground.modulate.a = drawn * (1.0 - DragonClock.share(now, DragonClock.IMPACT_AT, end))
	_ground.emission_energy = GROUND_ENERGY * _ground.modulate.a
	_ground.size = Vector3(CIRCLE_RADIUS * 2.0 * grown, GROUND_DEPTH, CIRCLE_RADIUS * 2.0 * grown)
	_ground.rotation.y = now * GROUND_TURNS_PER_SECOND * TAU
	_rim.visible = _ground.visible
	_rim.scale = Vector3(CIRCLE_RADIUS * grown, RIM_HEIGHT, CIRCLE_RADIUS * grown)
	_rim_material.albedo_color = Color(RIM_COLOR, _ground.modulate.a)


func _add_ground_circle() -> void:
	_ground.texture_albedo = GROUND_PICTURE
	_ground.texture_emission = GROUND_PICTURE
	_ground.upper_fade = 0.1
	_ground.lower_fade = 0.1
	_ground.cull_mask = 1
	add_child(_ground)
	_add_rim()


func _add_rim() -> void:
	var wall: CylinderMesh = CylinderMesh.new()
	var gradient: Gradient = Gradient.new()
	var fading: GradientTexture2D = GradientTexture2D.new()

	gradient.offsets = [0.0, 1.0]
	gradient.colors = [Color(1.0, 1.0, 1.0, 0.0), Color.WHITE]
	fading.gradient = gradient
	fading.fill_from = Vector2.ZERO
	# O lado do cilindro usa só a metade de cima da imagem.
	fading.fill_to = Vector2(0.0, 0.5)
	wall.top_radius = 1.0
	wall.bottom_radius = 1.0
	wall.height = 1.0
	wall.cap_top = false
	wall.cap_bottom = false
	_rim_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rim_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rim_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rim_material.albedo_texture = fading
	_rim_material.texture_repeat = false
	wall.material = _rim_material
	_rim.mesh = wall
	_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rim)


## Um círculo mágico de radius metros a height do alvo, com as três camadas em relevo.
func _add_circle(kind: MagicCircles.Kind, radius: float, height: float) -> Node3D:
	var circle: Node3D = Node3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	var ink: ShaderMaterial = MagicCircles.material_of(kind).duplicate()

	ink.set_shader_parameter(&"energy", CIRCLE_ENERGY)
	ink.set_shader_parameter(&"hot_color", CIRCLE_HOT_COLOR)
	circle.position.y = height
	circle.scale = Vector3.ONE * radius
	_turned.add_child(circle)

	for index in MagicCircleStack.LAYER_LIFTS.size():
		var layer: MeshInstance3D = MeshInstance3D.new()

		layer.mesh = plane
		layer.material_override = ink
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
	# Só o chão: no dragão ela lavava a cara bem na hora da batida.
	_light.light_cull_mask = 1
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
	_shadow.cull_mask = 1
	add_child(_shadow)
