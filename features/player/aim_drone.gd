class_name AimDrone
extends Camera3D
## A vista de cima em que quem joga escolhe onde a magia de área (AreaSpell: a explosão e o dragão)
## cai: carregou, a câmera sai do ombro e
## voa para o alto, em diagonal sobre o alvo; o mouse e as teclas de andar levam o alvo pelo mapa e
## ela o segue. Um anel no chão mostra até onde dá para ir e uma barra conta o tempo até a mira
## travar (ChargeCircles.AIM_CIRCLES). Travou, soltou ou desistiu: volta ao ombro, já olhando para o
## alvo. Ouve-se sempre de onde o corpo está. O jeito de cada magia está nas tabelas *_LOOK.

const PITCH: float = -0.9
const METERS_PER_PIXEL: float = 0.2
const METERS_PER_SECOND: float = 90.0
## Quão depressa a vista alcança o alvo (fração que falta, por segundo, na base e).
const FOLLOW_SPEED: float = 7.0
const PROBE_HEIGHT: float = 400.0
const GROUND_CLEARANCE: float = 25.0
const OUT_SECONDS: float = 0.8
const LOCKED_BACK_SECONDS: float = 1.1
## Solta ou apagada antes de travar, a vista volta a tempo do estrondo.
const BACK_SECONDS: float = ExplosionSpell.HUSH_SECONDS
const DOWN_SECONDS: float = 0.8
const BACK_PITCH_MAX: float = 0.12
const BACK_LIFT: float = 1.6
## Cada magia: raio do anel do alvo, distância da câmera a ele, altura para onde ela olha lá de cima
## (o alvo fica um pouco abaixo do meio da tela: os círculos sobem dele), quanto tempo segurando
## ela espera para subir, se mostra a barra dos círculos e, de volta ao ombro, para que altura acima
## do alvo olha e até quanto para cima. held_up_seconds: solta, a câmera do ombro sobe acima do
## capim e se vira para o céu por esse tempo, mesmo num toque que nem abriu a vista de cima.
const EXPLOSION_LOOK: Dictionary[StringName, Variant] = {
	&"target_radius": 64.0,
	&"distance": 190.0,
	&"look_height": 22.0,
	&"wait_seconds": 0.0,
	&"has_bar": true,
	&"back_look_height": 38.0,
	&"back_pitch": BACK_PITCH_MAX,
	&"held_up_seconds": 0.0,
}
## Números do Claude, dono não escolheu: os círculos do dragão estão a 100 m de altura.
const DRAGON_LOOK: Dictionary[StringName, Variant] = {
	&"target_radius": DragonSpell.BLAST_RADIUS,
	&"distance": 165.0,
	&"look_height": 8.0,
	&"wait_seconds": 0.0,
	&"has_bar": false,
	&"back_look_height": 100.0,
	&"back_pitch": 0.44,
	&"held_up_seconds": DragonClock.GONE_AT + 1.0,
}
## Num salão fechado (AreaSpell.room) a vista sobe até debaixo da abóbada e não passa das paredes,
## a ROOM_MARGIN delas, e o alvo anda ROOM_PACE do que anda no mapa aberto.
const ROOM_LOOK: Dictionary[StringName, Variant] = {
	&"target_radius": 8.0,
	&"distance": 17.0,
	&"look_height": 2.0,
	&"wait_seconds": 0.0,
	&"has_bar": true,
	&"back_look_height": 3.0,
	&"back_pitch": 0.0,
	&"held_up_seconds": 0.0,
}
const ROOM_MARGIN: Vector3 = Vector3(2.0, 3.5, 2.0)
const ROOM_PACE: float = 0.1
const ROOM_LINE_METERS: float = 0.3
const ROOM_RING_HEIGHT: float = 6.0
## Anéis pintados no chão: o limite do alcance e o lugar do alvo (do tamanho do primeiro círculo).
const RANGE_COLOR: Color = Color(0.45, 0.75, 1.0)
const TARGET_COLOR: Color = Color(1.0, 0.45, 0.15)
const RING_ENERGY: float = 3.0
const RING_HEIGHT: float = 400.0
const RING_TEXTURE_SIZE: int = 1024
const RANGE_LINE_METERS: float = 2.0
const TARGET_LINE_METERS: float = 1.6
const BAR_SIZE: Vector2 = Vector2(460.0, 12.0)
const BAR_TOP: float = 56.0
const BAR_GAP: float = 4.0
const BAR_BACK: Color = Color(0.06, 0.05, 0.1, 0.6)
const BAR_COLOR: Color = Color(1.0, 0.72, 0.35)
const BAR_EDGE: float = 2.0

@export var explosion_spell: ExplosionSpell
@export var dragon_spell: DragonSpell
@export var player_camera: PlayerCamera

var _spell: AreaSpell
var _look: Dictionary[StringName, Variant] = EXPLOSION_LOOK
var _yaw: float = 0.0
var _focus: Vector3
## 0 no ombro, 1 lá em cima.
var _share: float = 0.0
var _is_out: bool = false
var _flight_seconds: float = OUT_SECONDS
var _ears: AudioListener3D = AudioListener3D.new()
## Os anéis de cada magia: até onde ela vai e o lugar do alvo.
var _range_by_spell: Dictionary[AreaSpell, Decal] = {}
var _mark_by_spell: Dictionary[AreaSpell, Decal] = {}
var _room_mark: Decal = _ring(ROOM_LOOK.target_radius, ROOM_LINE_METERS, TARGET_COLOR)
var _look_tween: Tween
## Quantas cargas já começaram: a câmera segura pela anterior não mexe mais.
var _charge_count: int = 0
## Para onde a vista voltou a olhar; diferente disso, quem joga mexeu o mouse.
var _held_pitch: float = 0.0
## Quanto ela ergueu a câmera do ombro; outro valor lá, a montaria ou a queda mexeram depois.
var _held_lift: float = 0.0
var _layer: CanvasLayer = CanvasLayer.new()
var _bar: Control = Control.new()


func _ready() -> void:
	top_level = true
	set_process(false)
	_build_bar()
	_room_mark.size.y = ROOM_RING_HEIGHT
	add_child(_room_mark)
	player_camera.lens().add_child(_ears)
	_listen_to(explosion_spell, EXPLOSION_LOOK)
	_listen_to(dragon_spell, DRAGON_LOOK)


func _process(delta: float) -> void:
	var lens: Camera3D = player_camera.lens()

	_share = move_toward(_share, 1.0 if _is_out else 0.0, delta / _flight_seconds)

	if _is_out:
		_steer(delta)

	global_transform = lens.global_transform.interpolate_with(
		view_of(_focus), smoothstep(0.0, 1.0, _share)
	)
	_bar.modulate.a = _share
	_bar.queue_redraw()

	if _share <= 0.0:
		_land()


## O mouse andou motion (pixels): o alvo anda igual na tela.
func drag(motion: Vector2) -> void:
	_spell.move_aim(_on_map(motion * METERS_PER_PIXEL * _pace()))


## De onde a vista de cima olha para focus, acima de qualquer morro que esteja ali; num salão, de
## dentro dele.
func view_of(focus: Vector3) -> Transform3D:
	var look: Vector3 = focus + Vector3.UP * _look.look_height
	var spot: Vector3 = look + Basis.from_euler(Vector3(PITCH, _yaw, 0.0)).z * _look.distance

	if _is_indoors():
		spot = spot.clamp(_spell.room.position + ROOM_MARGIN, _spell.room.end - ROOM_MARGIN)

		return Transform3D(Basis.looking_at(look - spot), spot)

	var ground: Vector3 = Destruction.ground_under(spot, PROBE_HEIGHT, self)

	if ground.is_finite():
		spot.y = maxf(spot.y, ground.y + GROUND_CLEARANCE)

	return Transform3D(Basis.looking_at(look - spot), spot)


func _steer(delta: float) -> void:
	var keys: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var reached: float = 1.0 - exp(-FOLLOW_SPEED * delta)

	_spell.move_aim(_on_map(keys * METERS_PER_SECOND * _pace() * delta))
	_focus = _focus.lerp(_spell.target_now(), reached)
	_mark().global_position = _spell.target_now()


func _is_indoors() -> bool:
	return _spell != null and _spell.is_indoors()


func _pace() -> float:
	return ROOM_PACE if _is_indoors() else 1.0


## O anel do lugar do alvo que vale agora.
func _mark() -> Decal:
	return _room_mark if _is_indoors() else _mark_by_spell[_spell]


## Um passo na tela (x para a direita, y para baixo) em metros no mapa (x, z).
func _on_map(step: Vector2) -> Vector2:
	return step.rotated(-_yaw)


func _listen_to(spell: AreaSpell, look: Dictionary[StringName, Variant]) -> void:
	_range_by_spell[spell] = _ring(spell.farthest_cast(), RANGE_LINE_METERS, RANGE_COLOR)
	_mark_by_spell[spell] = _ring(look.target_radius, TARGET_LINE_METERS, TARGET_COLOR)
	add_child(_range_by_spell[spell])
	add_child(_mark_by_spell[spell])
	spell.charge_started.connect(_on_charge_started.bind(spell, look))
	spell.aim_locked.connect(_go_back.bind(LOCKED_BACK_SECONDS, BACK_LIFT))
	spell.released.connect(_on_released.unbind(1))
	spell.fizzled.connect(_on_fizzled)


func _on_charge_started(spell: AreaSpell, look: Dictionary[StringName, Variant]) -> void:
	_spell = spell
	_look = ROOM_LOOK if spell.is_indoors() else look
	_charge_count += 1

	if _look.wait_seconds > 0.0:
		await get_tree().create_timer(_look.wait_seconds, false).timeout

	if spell == _spell and spell.is_charging and not _is_out:
		_take_off()


func _take_off() -> void:
	var lens: Camera3D = player_camera.lens()

	_yaw = player_camera.global_rotation.y
	_focus = _spell.target_now()
	_is_out = true
	_flight_seconds = OUT_SECONDS
	far = lens.far
	near = lens.near
	fov = lens.fov
	global_transform = lens.global_transform
	_range_by_spell[_spell].global_position = _spell.global_position
	_mark().global_position = _focus
	# No salão o limite são as paredes.
	_range_by_spell[_spell].visible = not _is_indoors()
	_mark().visible = true
	_layer.visible = _look.has_bar
	_ears.make_current()
	make_current()
	set_process(true)


## Soltou: o céu em cima do alvo é o que interessa até a magia cair (held_up_seconds).
func _on_released() -> void:
	if _look.held_up_seconds <= 0.0:
		_finish()

		return

	var charge: int = _charge_count

	if _is_out:
		_go_back(BACK_SECONDS, BACK_LIFT)
	else:
		_held_lift = player_camera.rise(BACK_LIFT)
		_held_pitch = _look.back_pitch
		_turn_look(_look.back_pitch, BACK_SECONDS)

	await get_tree().create_timer(_look.held_up_seconds, false).timeout

	# Outra magia, a montaria ou a queda já mexeram na câmera: ela é deles.
	if charge != _charge_count or not _is_lift_mine():
		return

	player_camera.rise(0.0)
	_lower_look()


## Desistiu, ou a magia foi chamada de volta no ar.
func _on_fizzled() -> void:
	# Trocando de andar, o jogador inteiro está saindo da cena.
	if not (is_inside_tree() and player_camera.is_inside_tree()):
		return

	_finish()
	_lower_look()


## Baixa sem olhar para cima, senão a câmera desce para dentro do capim; quem já mexeu o mouse fica
## olhando para onde quis.
func _lower_look() -> void:
	var is_turning: bool = _look_tween != null and _look_tween.is_running()

	if is_turning or is_equal_approx(_camera_pitch(), _held_pitch):
		_turn_look(0.0, DOWN_SECONDS, 0.0)


func _camera_pitch() -> float:
	return player_camera.get_look_basis().get_euler().x


## Leva a câmera do ombro a pitch radianos para cima, em seconds, virando para o alvo (yaw_step 0:
## sem girar para os lados).
func _turn_look(pitch: float, seconds: float, yaw_step: float = TAU) -> void:
	if _look_tween != null:
		_look_tween.kill()

	_look_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_look_tween.tween_method(_look_at_pitch.bind(yaw_step), _camera_pitch(), pitch, seconds)


func _look_at_pitch(pitch: float, yaw_step: float) -> void:
	player_camera.look_toward(_back_point(), pitch, pitch, yaw_step)


## A vista volta ao ombro.
func _finish() -> void:
	if _is_out:
		_go_back(BACK_SECONDS, 0.0)
	elif _is_lift_mine():
		player_camera.rise(0.0)


func _is_lift_mine() -> bool:
	return is_equal_approx(player_camera.lift_goal, _held_lift)


func _go_back(seconds: float, lift: float) -> void:
	_is_out = false
	_flight_seconds = seconds
	_range_by_spell[_spell].visible = false
	_mark_by_spell[_spell].visible = false
	_room_mark.visible = false
	player_camera.look_toward(_back_point(), _look.back_pitch)
	_held_pitch = _camera_pitch()
	_held_lift = player_camera.rise(lift)


func _back_point() -> Vector3:
	return _spell.target_now() + Vector3.UP * _look.back_look_height


func _land() -> void:
	set_process(false)
	_layer.visible = false
	_ears.clear_current()

	if current:
		player_camera.make_current()


func _build_bar() -> void:
	_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	_layer.layer = 5
	_layer.visible = false
	_layer.add_child(_bar)
	add_child(_layer)


## Um trecho da barra por círculo até a mira travar, do tamanho do tempo dele.
func _draw_bar() -> void:
	var corner: Vector2 = Vector2((_bar.size.x - BAR_SIZE.x) / 2.0, BAR_TOP)
	var frame: Rect2 = Rect2(corner, BAR_SIZE).grow(BAR_EDGE)
	var lock_seconds: float = ChargeCircles.closes_at(ChargeCircles.AIM_CIRCLES - 1)
	var scale_x: float = BAR_SIZE.x / lock_seconds

	_bar.draw_rect(frame, BAR_BACK)

	for index in ChargeCircles.AIM_CIRCLES:
		var starts: float = ChargeCircles.closes_at(index - 1) if index > 0 else 0.0
		var width: float = (ChargeCircles.closes_at(index) - starts) * scale_x - BAR_GAP
		var drawn: float = ChargeCircles.drawn_share(explosion_spell.charge_seconds, index)
		var left: Vector2 = corner + Vector2(starts * scale_x, 0.0)

		_bar.draw_rect(Rect2(left, Vector2(width * drawn, BAR_SIZE.y)), BAR_COLOR)


## Um anel de radius metros pintado no que estiver embaixo (chão, pedra, copa).
static func _ring(radius: float, line_meters: float, color: Color) -> Decal:
	var gradient: Gradient = Gradient.new()
	var texture: GradientTexture2D = GradientTexture2D.new()
	var decal: Decal = Decal.new()
	var line: float = line_meters / radius

	# A emissão do Decal não olha o alfa: fora do anel é preto.
	gradient.offsets = [0.0, 1.0 - line * 2.0, 1.0 - line, 1.0]
	gradient.colors = [Color(0, 0, 0, 0), Color(0, 0, 0, 0), color, Color(0, 0, 0, 0)]
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = RING_TEXTURE_SIZE
	texture.height = RING_TEXTURE_SIZE
	decal.texture_albedo = texture
	decal.texture_emission = texture
	decal.emission_energy = RING_ENERGY
	decal.size = Vector3(radius * 2.0, RING_HEIGHT, radius * 2.0)
	decal.top_level = true
	decal.visible = false

	return decal
