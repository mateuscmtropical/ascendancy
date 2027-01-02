class_name CreatureStride
extends RefCounted
## A passada do bicho de luta segue a velocidade real: os clipes Walk e Run de cada espécie são
## gravados no lugar para uma velocidade só (a do pé de apoio indo para trás), e o corpo andando
## mais devagar ou mais depressa que ela patinava no chão (o goblin "deslizando em pé" da
## auditoria A11/A13, a fuga ferida a 60% da corrida). O clipe toca na razão entre a velocidade no
## chão e a dele, no tamanho em que o modelo foi posto.
## O slime pequeno fica de fora: o pulo da caça segue o relógio do Creature (SLIME_HOPS_PER_SECOND).

## Velocidade do pé de apoio de cada clipe no tamanho original do modelo, em m/s, pelo nome do
## arquivo do modelo vestido (CreatureBody.model_path_for: o goblin de tanguinha sem modelo próprio
## veste o goblin): a dos geradores (WALK_SPEED/RUN_SPEED de tools_src/build_<espécie>.py) e, no
## bandido, a dos clipes da UAL que as pernas dele usam (PlayerController.ANIMATION_SPEED_BY_STANCE:
## 1,03 e 6,20).
const CLIP_SPEED_BY_MODEL: Dictionary[String, Dictionary] = {
	"boar": {&"Walk": 1.0, &"Run": 6.5},
	"wolf": {&"Walk": 1.4, &"Trot": 3.1, &"Run": 7.5},
	"wolf_grey": {&"Walk": 1.4, &"Trot": 3.1, &"Run": 7.5},
	"goblin": {&"Walk": 1.3, &"Run": 5.0},
	"goblin_ragged": {&"Walk": 1.4, &"Run": 5.2},
	"slime":
	{
		&"Walk": SlimeClips.WALK_SPEED,
		&"Run": SlimeClips.RUN_SPEED,
		&"Guard_Walk": SlimeClips.WALK_SPEED
	},
	"cow": {&"WalkSlow": 0.7},
	"horse": {&"WalkSlow": 0.65, &"Run": 5.2},
	"horse_harness": {&"WalkSlow": 0.65, &"Run": 5.2},
	"pig": {&"Walk": 0.6},
	"zebra": {&"WalkSlow": 0.58, &"Run": 4.7},
	# O armature do chefe tem 94% da profundidade do esqueleto (build_boss_knight.SLIM).
	"knight_model": {&"Walk": 1.3 * 0.94, &"Run": 5.3454 * 0.94, &"March": 1.4 * 0.94},
	"bandit_model": {&"Walk": 1.03, &"Run": 6.2, &"Guard_Walk": 1.03, &"Guard_Run": 6.2},
	"bandit_chief_model": {&"Walk": 1.03, &"Run": 6.2, &"Guard_Walk": 1.03, &"Guard_Run": 6.2},
}
## O passo não fica mais lento nem mais rápido que isto: arrancando, perto do parado, o clipe
## quase congelado lia como travado. Número do Claude, dono não escolheu.
const SCALE_RANGE: Vector2 = Vector2(0.5, 1.6)
## Vaca e porco não têm clipe de corrida: fogem no passo do andar, bem mais depressa. O cavalo da
## carroça só tem o passo lento do pasto, e a carroça anda a mais do dobro dele.
const TROT_MAX_BY_MODEL: Dictionary[String, float] = {"cow": 5.0, "pig": 5.0, "horse_harness": 2.5}

## Virado até TURNED.x (rad) do caminho ele anda a toda; de TURNED.y em diante, só a TURNING_SHARE
## da velocidade: primeiro o corpo vira, depois corre. Andando já de costas, ele deslizava.
const TURNED: Vector2 = Vector2(0.45, 1.4)
const TURNING_SHARE: float = 0.12
## Parado e empurrado pelos outros a mais que isto (m/s), ele sai andando; por menos, um esbarrão
## não troca o clipe. A velocidade do empurrão entra aos poucos (por segundo).
const SHOVED_SPEED: float = 0.4
const SHOVE_FOLLOW: float = 12.0


## A parte da velocidade que o corpo virado para front pode dar para o lado de way.
static func turned_share(front: Vector3, way: Vector3) -> float:
	if way.is_zero_approx():
		return 1.0

	return lerpf(1.0, TURNING_SHARE, smoothstep(TURNED.x, TURNED.y, front.angle_to(way)))


## Um passo de creature para direction a speed (m/s). is_facing: vira para onde anda e só ganha
## velocidade já virado (de lado em volta do jogador, não: aí o quadril vira, StrideTurn). Quem tem
## peso (ArmorDrive) chega à velocidade aos poucos.
static func move(
	creature: Creature, direction: Vector3, speed: float, delta: float, is_facing: bool
) -> void:
	var way: Vector3 = direction.normalized()
	var ahead: Vector3 = creature.global_position + way
	var drive: ArmorDrive = creature.drive
	var asked: Vector3 = way * speed * delta
	var step: Vector3
	var is_free: bool

	if creature.is_water.is_valid() and creature.is_water.call(ahead.x, ahead.z):
		creature._wander_target = creature.global_position

		return

	if drive != null:
		asked = drive.toward(way * speed * _legs_share(creature, way, is_facing), delta)

	step = CreatureShape.slide_past_walls(creature, asked)
	var destination := CreatureHerd.keep_in_pen(creature.global_position + step, creature.pen)
	step = destination - creature.global_position

	if is_facing:
		# Compare os destinos. Longe da origem, subtrair a posição arredonda o passo
		# de arrancada e a armadura de costas nunca vira para ganhar velocidade.
		is_free = (
			step.is_zero_approx()
			or (drive != null and destination == creature.global_position + asked)
		)
		creature._face(direction if is_free else step, delta)

	if drive != null:
		drive.took(step, asked, delta)
	else:
		step *= _legs_share(creature, step, is_facing)

	if step.is_zero_approx():
		creature._wander_target = creature.global_position

		return

	creature.global_position += step
	creature._ground_speed = step.length() / delta


## A parte da velocidade que o corpo, ou o quadril, já pode dar para way.
static func _legs_share(creature: Creature, way: Vector3, is_facing: bool) -> float:
	if is_facing:
		return turned_share(creature.global_basis.z, way)

	return CreatureFeet.settled_share(creature._artist._feet)


## A velocidade que as pernas mostram: a do chão de verdade desde stood, com o que os outros o
## empurraram.
static func pace_of(creature: Creature, stood: Vector3, delta: float) -> float:
	var speed: float = creature._flat(creature.global_position - stood).length() / delta

	creature._shoved = lerpf(creature._shoved, speed, 1.0 - exp(-SHOVE_FOLLOW * delta))

	if creature._ground_speed > 0.0:
		return speed

	return creature._shoved if creature._shoved > SHOVED_SPEED else 0.0


## O clipe do passo de body a ground_speed (m/s), no ritmo do chão; is_wary: em guarda. O golpe e o
## tranco tocam até o fim deles.
static func show_step(
	body: CreatureBody, ground_speed: float, walk_speed: float, is_wary: bool
) -> void:
	var player: AnimationPlayer = body._animation_player
	var size: float = body._model_scale * body.scale.x
	var clip: StringName

	if player == null:
		return

	if body._is_busy and not CreatureFlinch.gives_way(player, ground_speed):
		return

	body._is_busy = false

	if body._gait != null:
		body._gait.pace(ground_speed / size)

		return

	if body._species == Creature.Species.WOLF:
		clip = wolf_gait(ground_speed, size)
	else:
		clip = CreatureBodyTables.gait_clip(player, ground_speed, walk_speed, is_wary)

	player.speed_scale = (
		body._stride_way * playback_speed(body._model_name, clip, ground_speed, size)
	)

	if player.current_animation != clip and player.has_animation(clip):
		player.play(clip, CreatureBody.BLEND_SECONDS)


## Ritmo do clipe para o corpo a ground_speed (m/s) com o modelo model_name em model_scale do
## tamanho original; 1 para clipe sem velocidade conhecida (Idle, slime pequeno, cápsula).
static func playback_speed(
	model_name: String, clip: StringName, ground_speed: float, model_scale: float
) -> float:
	var clip_speeds: Dictionary = CLIP_SPEED_BY_MODEL.get(model_name, {})
	var clip_speed: float = clip_speeds.get(clip, 0.0) * model_scale

	if clip_speed <= 0.0:
		return 1.0

	if model_name == "wolf" or model_name == "wolf_grey" or model_name == "knight_model":
		return ground_speed / clip_speed

	return clampf(
		ground_speed / clip_speed, SCALE_RANGE.x, TROT_MAX_BY_MODEL.get(model_name, SCALE_RANGE.y)
	)


## A alfa é maior e percorre mais chão por passada. Escolha pelo ritmo no tamanho do modelo.
static func wolf_gait(speed: float, size: float) -> StringName:
	var pace: float = speed / size

	if speed <= CreatureBody.STILL_SPEED:
		return &"Idle"
	if pace < 2.1:
		return &"Walk"
	if pace < 4.4:
		return &"Trot"

	return &"Run"
