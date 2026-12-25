class_name HandCharge
extends Node3D
## O poder juntando no corpo de quem conjura, como nos jogos de referência (a bola acesa na ponta
## do cajado): enquanto uma magia carrega, uma HandGlow na cor do elemento cresce em cada mão que
## segura o poder (explosão vermelho-laranja nas duas mãos erguidas, corte azul-claro na mão que
## corta, bola de fogo: luz e faíscas em volta da própria bola), a luz acende o corpo e, perto da
## carga cheia, um círculo de runas se abre no chão sob os pés. No instante em que a magia sai
## (FIRE_SECONDS de cada uma) tudo estoura; desistindo, apaga na hora.
## Ouve os sinais das magias e lê charge_ratio(); as magias não sabem que isto existe.

const RING_START: float = 0.6
## O círculo do chão: diâmetro (m) e quanto tempo leva para apagar depois do disparo.
const RING_SIZE: float = 2.6
const RING_FADE_SECONDS: float = 0.5
const RING_LIFT: float = 0.05
## Cada magia: mãos que acendem (vazio = em volta do ponto onde a própria magia segura o poder,
## hand_point), gradiente e cor do elemento, o círculo que se abre nos pés, se mostra a bola e
## quanto depois de soltar a magia sai.
const EXPLOSION_LOOK: Dictionary[StringName, Variant] = {
	&"hands": [&"hand_l", &"hand_r"],
	&"ramp": preload("res://art/vfx/charge_ramp_explosion.tres"),
	&"color": Color(1.0, 0.28, 0.1),
	&"circle": MagicCircles.Kind.FIRE,
	&"orb": true,
	&"fire_seconds": SpellCaster.PUSH_SECONDS,
}
const CLEAVE_LOOK: Dictionary[StringName, Variant] = {
	&"hands": [&"hand_l"],
	&"ramp": preload("res://art/vfx/charge_ramp_cleave.tres"),
	&"color": Color(0.6, 0.85, 1.0),
	&"circle": MagicCircles.Kind.AIR,
	&"orb": true,
	&"fire_seconds": CleaveSpell.SWEEP_SECONDS,
}
const FIREBALL_LOOK: Dictionary[StringName, Variant] = {
	&"hands": [],
	&"ramp": preload("res://art/vfx/flipbooks/fire_ramp.tres"),
	&"color": Color(1.0, 0.55, 0.15),
	&"circle": MagicCircles.Kind.FIRE,
	&"orb": false,
	&"fire_seconds": FireballSpell.THROW_SECONDS,
}
const DRAGON_LOOK: Dictionary[StringName, Variant] = {
	&"hands": [&"hand_l", &"hand_r"],
	&"ramp": preload("res://art/vfx/charge_ramp_dragon.tres"),
	&"color": Color(0.91, 0.72, 0.29),
	&"circle": MagicCircles.Kind.SEAL,
	&"orb": true,
	&"fire_seconds": SpellCaster.PUSH_SECONDS,
}
const GLOW_SCENE: PackedScene = preload("res://features/player/hand_glow.tscn")

@export var model: CharacterModel
@export var explosion_spell: ExplosionSpell
@export var cleave_spell: CleaveSpell
@export var fireball_spell: FireballSpell
@export var dragon_spell: DragonSpell

var _spell: Node
var _look: Dictionary[StringName, Variant] = EXPLOSION_LOOK
var _glows: Array[HandGlow] = []
var _ring_fade: float = 0.0
var _is_charging: bool = false

@onready var _ring: MeshInstance3D = $Ring
@onready var _ring_layers: Array[MeshInstance3D] = [$Ring, $Ring/Star]


func _ready() -> void:
	for side in 2:
		var glow: HandGlow = GLOW_SCENE.instantiate()

		add_child(glow)
		_glows.append(glow)

	_ring.visible = false
	set_process(false)
	_warm_glow()
	model.posed.connect(_follow_hands)
	_listen_to(explosion_spell, EXPLOSION_LOOK)
	_listen_to(cleave_spell, CLEAVE_LOOK)
	_listen_to(fireball_spell, FIREBALL_LOOK)
	_listen_to(dragon_spell, DRAGON_LOOK)


func _process(delta: float) -> void:
	var ratio: float = _spell.charge_ratio() if _spell != null else 0.0

	if _is_charging:
		for glow in _glows:
			glow.set_charge(ratio)

		_show_ring(smoothstep(RING_START, 1.0, ratio), 0.0)
	elif _ring.visible:
		_ring_fade = maxf(_ring_fade - delta / RING_FADE_SECONDS, 0.0)
		_show_ring(_ring_fade, 1.0 - _ring_fade)

		if not _ring.visible:
			set_process(false)
	else:
		set_process(false)


func is_glowing() -> bool:
	return _glows.any(func(glow: HandGlow) -> bool: return glow.is_lit())


## A bola é top_level: o aquecimento a poria debaixo da origem do mundo, longe da câmera; vai
## debaixo de quem conjura.
func _warm_glow() -> void:
	var warming: Node3D = EffectPrewarm.warm(GLOW_SCENE, self)

	warming.global_position = global_position + Vector3.DOWN * EffectPrewarm.DEPTH


func _listen_to(spell: Node, look: Dictionary[StringName, Variant]) -> void:
	spell.charge_started.connect(_on_charge_started.bind(spell, look))
	spell.released.connect(_on_released.bind(spell))
	spell.fizzled.connect(_on_fizzled.bind(spell))


func _on_charge_started(spell: Node, look: Dictionary[StringName, Variant]) -> void:
	var lit_count: int = maxi(look.hands.size(), 1)

	_spell = spell
	_look = look
	_is_charging = true
	_ring.visible = true
	set_process(true)
	_draw_ring(look.circle, look.color)

	for index in _glows.size():
		_glows[index].set_element(look.ramp, look.color, look.orb)
		_glows[index].clear()

		if index < lit_count:
			_glows[index].ignite()

	_follow_hands()


func _on_released(_energy: float, spell: Node) -> void:
	if spell != _spell or not _is_charging:
		return

	_is_charging = false
	_ring_fade = 1.0
	await get_tree().create_timer(_look.fire_seconds, false).timeout

	if spell != _spell or _is_charging:
		return

	for glow in _glows:
		if glow.is_awake():
			glow.discharge()


func _on_fizzled(spell: Node) -> void:
	if spell != _spell:
		return

	_is_charging = false
	_ring.visible = false
	set_process(false)

	for glow in _glows:
		glow.clear()


## As bolas acesas vão onde as mãos estão depois de todas as camadas de animação
## (BoneAttachment3D do CharacterModel); a que descansa fica onde está. O círculo fica nos pés.
func _follow_hands() -> void:
	var hands: Array = _look.hands

	if hands.is_empty() and _glows[0].is_awake():
		_glows[0].global_position = _spell.hand_point()

	for index in hands.size():
		if _glows[index].is_awake():
			_glows[index].global_position = model.hand_point(hands[index])

	_ring.global_position = model.global_position + Vector3.UP * RING_LIFT


func _show_ring(progress: float, flare: float) -> void:
	_ring.visible = progress > 0.0
	_ring.scale = Vector3.ONE * RING_SIZE * lerpf(0.7, 1.0, progress)
	for layer in _ring_layers:
		layer.set_instance_shader_parameter(&"progress", progress)
		layer.set_instance_shader_parameter(&"fade", progress)
		layer.set_instance_shader_parameter(&"charge", progress)
		layer.set_instance_shader_parameter(&"flare", flare)


func _draw_ring(circle: MagicCircles.Kind, color: Color) -> void:
	var material: ShaderMaterial = _ring.mesh.surface_get_material(0) as ShaderMaterial

	material.set_shader_parameter(&"mask", MagicCircles.MASKS[circle])
	material.set_shader_parameter(&"line_color", color)
	material.set_shader_parameter(&"halo_color", color.darkened(0.5))
	material.set_shader_parameter(&"hot_color", color.lerp(Color.WHITE, 0.6))
