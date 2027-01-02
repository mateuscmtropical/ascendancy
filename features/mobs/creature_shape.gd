class_name CreatureShape
extends RefCounted
## O corpo do bicho no espaço: a cápsula de CreatureStats.BODY_BY_SPECIES (deitada ao longo da
## frente nos de quatro patas, em pé nos outros). Diz onde um golpe chega nela, quanto o bicho sai
## de dentro dos outros do bando e do jogador e como o passo dele contorna parede, cerca e pedra.

const LYING_SPECIES: Array[Creature.Species] = [
	Creature.Species.BOAR,
	Creature.Species.WOLF,
	Creature.Species.COW,
	Creature.Species.HORSE,
	Creature.Species.PIG,
	Creature.Species.ZEBRA,
]
## Ninguém entra no outro: o bando se afasta até as cápsulas só encostarem, e ninguém entra no
## jogador (raio do corpo dele). Sem isso o bando todo se empilhava num ponto dentro do jogador,
## batia no mesmo instante e um corte só acertava todos.
const PREY_RADIUS: float = 0.4
## Nenhum corpo de bicho tem raio maior que este (m), no maior tamanho sorteado (testes).
const WIDEST: float = 1.5
## Do centro do bicho ao do jogador nunca fica menos que isto: mais perto, o bicho some dentro do
## boneco e não se vê o golpe de nenhum dos dois.
const MIN_PREY_GAP: float = 0.8
## O que barra o passo: o mundo (paredes, cercas, pedras) e as peças quebráveis ainda presas.
## Desnível a partir do qual o jogador está noutro andar, se ele também for maior que a distância.
const OUT_OF_REACH: float = 8.0
const WALL_MASK: int = Destruction.WORLD_LAYER | Destruction.BREAKABLE_LAYER
## A altura (m) do banco e do degrau de túmulo que uma armadura contorna.
const KNEE: float = 0.45
## O corpo dela contra o que roça: esta parte do raio, a esta altura (m), e no máximo quanto (m) ela
## se afasta em cada passo de física, para sair andando e não num pulo.
const SHOULDERS: float = 0.9
const HIP: float = 0.6
const LEAVES: float = 0.05
## Superfície mais deitada que isto (normal.y acima) é chão de subir, não parede: a altura do bicho
## segue o chão por Creature.ground.
const WALKABLE_NORMAL_Y: float = 0.6
## Cercas e muros baixos (RoadsideRun): quem caça ou foge os salta, em vez de parar atrás deles.
const LOW_FENCE: StringName = &"low_fence"
const VAULT_HEIGHT: float = 1.35
const VAULT_SECONDS: Vector2 = Vector2(0.4, 0.9)
## Do chão antes da cerca ao chão depois dela, além do corpo (m).
const VAULT_ROOM: float = 0.9
const _VAULT: StringName = &"vault"
## De frente para a pedra não sobra passo de lado e o bicho parava ali para sempre. Quem tem pressa
## escolhe um lado e o segue por este tempo; vale quando menos que HEAD_ON do passo é de lado. A
## caminho de casa não: a do Lockjaw é dentro do baú, e ele rodeava o próprio baú sem entrar.
const GOES_ROUND: Array[Creature.Mood] = [Creature.Mood.HUNT, Creature.Mood.FLEE]
const ROUND_SECONDS: float = 1.1
const HEAD_ON: float = 0.45
## Quem nesse tempo não saiu disto (m) tem o lado fechado por uma companheira, e tenta o outro: três
## arqueiras chegavam juntas à ave do museu, cada uma ia para cima da vizinha e ali ficavam.
const STUCK: float = 0.3
const _ROUND: StringName = &"round"

static var _wall_probe: PhysicsRayQueryParameters3D
static var _body_probe: PhysicsShapeQueryParameters3D
static var _point_toward_calls: int = 0


## O bicho que veste este corpo (Creature > CreatureBody > elevação > modelo), se houver.
static func creature_above(part: Node) -> Creature:
	var above: Node = part.get_parent()

	while above != null and not above is Creature:
		above = above.get_parent()

	return above as Creature


## Uma esfera de raio radius varrida de from a to encosta na cápsula do bicho? {position (na pele
## dele), normal, collider} ou vazio (FireballPath: o bicho não tem corpo de física).
static func swept_hit(creature: Creature, from: Vector3, to: Vector3, radius: float) -> Dictionary:
	var size: Vector2 = creature.body_size()
	# Um candidato longe não precisa do par de pontos mais próximos. A margem é
	# conservadora; para quadrúpedes usa a projeção real do eixo girado/escalado.
	var lying: bool = creature.species in LYING_SPECIES
	var transform: Transform3D = creature.global_transform
	var half_axis: float = maxf(size.y * 0.5 - size.x, 0.0)
	var offset: Vector3 = (transform.basis.z if lying else Vector3.UP) * half_axis
	var here: Vector3 = transform.origin
	var reach: float = size.x + radius + 1.0
	var reach_x: float = reach + absf(offset.x)
	var reach_z: float = reach + absf(offset.z)
	if (
		here.x < minf(from.x, to.x) - reach_x
		or here.x > maxf(from.x, to.x) + reach_x
		or here.z < minf(from.z, to.z) - reach_z
		or here.z > maxf(from.z, to.z) + reach_z
	):
		return {}

	var center: Vector3 = _capsule_center(creature, here, size, lying)
	var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
		center - offset, center + offset, from, to
	)
	var outward: Vector3 = closest[1] - closest[0]

	if outward.length() > size.x + radius:
		return {}

	outward = outward.normalized() if not outward.is_zero_approx() else (from - to).normalized()

	return {"position": closest[0] + outward * size.x, "normal": outward, "collider": creature}


## A que altura (m) do chão dele o bicho é acertado e mirado: só o chefe num voo sai do chão de
## verdade (BossBody.aloft), nos outros saltos só o desenho sobe.
static func aloft(body: CreatureBody) -> float:
	return (body as BossBody).aloft if body is BossBody else 0.0


## As duas pontas do eixo da cápsula (deitada ao longo da frente nos de quatro patas).
static func _axis(creature: Creature, size: Vector2) -> PackedVector3Array:
	var is_lying: bool = creature.species in LYING_SPECIES
	var axis: Vector3 = creature.global_basis.z if is_lying else Vector3.UP
	var center: Vector3 = _capsule_center(creature, creature.global_position, size, is_lying)
	var half_axis: float = maxf(size.y * 0.5 - size.x, 0.0)

	return PackedVector3Array([center - axis * half_axis, center + axis * half_axis])


## O projétil e o golpe de perto encontram a mesma cápsula, inclusive no voo de Aldric.
static func _capsule_center(
	creature: Creature, here: Vector3, size: Vector2, lying: bool
) -> Vector3:
	var lift: float = size.y * 0.5
	if lying:
		var belly: float = CreatureStats.BELLY_BY_SPECIES.get(creature.species, 0.0) * creature.size
		lift = maxf(belly, size.x)

	return here + Vector3.UP * (lift + aloft(creature._body))


## Quantas vezes point_toward mediu a cápsula de um bicho (testes).
static func point_toward_calls() -> int:
	return _point_toward_calls


## Corte barato pela distância antes de medir a cápsula: nunca deixa de fora quem o golpe alcança.
static func is_within_impact_reach(creature: Creature, impact: Impact) -> bool:
	var size: Vector2 = creature.body_size()
	var belly: float = CreatureStats.BELLY_BY_SPECIES.get(creature.species, 0.0) * creature.size
	var body_reach: float = size.x + size.y + belly + aloft(creature._body)
	var reach: float = impact.length + impact.half_width + impact.radius + body_reach

	return creature.global_position.distance_squared_to(impact.origin) <= reach * reach


## Altura de chão que o bicho ocupa neste instante (com o pulo do slime na caça).
static func ground_y_for(creature: Creature, height: float, seconds: float) -> float:
	height += _vault_lift(creature, seconds)

	if creature.species == Creature.Species.SLIME and creature.mood() == Creature.Mood.HUNT:
		return (
			height
			+ absf(sin(seconds * Creature.SLIME_HOPS_PER_SECOND * PI)) * Creature.SLIME_HOP_HEIGHT
		)

	return height


## Ponto da cápsula mais perto da linha do golpe: é ali que a energia dele chega.
static func point_toward(creature: Creature, impact: Impact) -> Vector3:
	var size: Vector2 = creature.body_size()
	var axis: PackedVector3Array = _axis(creature, size)
	var impact_end: Vector3 = impact.origin + impact.direction * impact.length
	var closest: PackedVector3Array

	_point_toward_calls += 1
	closest = Geometry3D.get_closest_points_between_segments(
		axis[0], axis[1], impact.origin, impact_end
	)

	return closest[0] + (closest[1] - closest[0]).limit_length(size.x)


## Quanto o bicho anda (no chão) para sair de dentro dos vivos do bando (cada um sai metade) e de
## dentro do jogador (sai tudo), sem entrar na parede que houver do outro lado.
static func push_apart(creature: Creature, group: Array[Creature], prey: Node3D) -> Vector3:
	var body_size: Vector2 = creature.body_size()
	var size: float = body_size.x
	var far_axis: float = size + WIDEST
	var push: Vector3 = Vector3.ZERO
	var here: Vector3 = creature.global_position

	for member in group:
		if not is_instance_valid(member) or member == creature:
			continue

		var there: Vector3 = member.global_position

		# Longe demais para se tocarem, sem medir o corpo de cada um.
		if absf(there.x - here.x) > far_axis or absf(there.z - here.z) > far_axis:
			continue

		if not member.vitals.is_dead():
			push += _out_of(creature, here - there, size + member.body_size().x) * 0.5

	if prey != null:
		push += _out_of(
			creature, here - prey.global_position, _prey_gap_with_size(creature, body_size)
		)

	if _is_armor(creature) and creature.mood() == Creature.Mood.HUNT:
		push += _clear_of_solids(creature)

	return short_of_walls(creature, push)


## Metros até o jogador, no plano. Bem acima ou abaixo (no alto de um arco, no pé de uma torre) ele
## não conta: o bicho o caçava andando em círculos por baixo.
static func distance_to_prey(creature: Creature) -> float:
	var way: Vector3 = creature.prey.global_position - creature.global_position
	var distance: float = Vector2(way.x, way.z).length()

	return INF if absf(way.y) > maxf(OUT_OF_REACH, distance) else distance


## A menor distância do centro do bicho ao do jogador: o corpo dele (ao comprido nos de quatro
## patas, que ficam de frente para a presa) mais o do jogador, ou o do bicho que ele caça.
static func prey_gap(creature: Creature) -> float:
	return _prey_gap_with_size(creature, creature.body_size())


static func _prey_gap_with_size(creature: Creature, size: Vector2) -> float:
	var front: float = _front_with_size(creature, size)
	var other: Creature = creature.prey as Creature

	if other != null:
		return front + other.body_size().x

	return maxf(front + PREY_RADIUS, MIN_PREY_GAP)


## O passo que o bicho consegue dar: inteiro se nada barra; contra uma parede, só o que corre ao
## longo dela; num canto, nenhum. Sem isso o bicho, que anda pelo chão por altura, atravessava
## parede, cerca e pedra.
static func slide_past_walls(creature: Creature, step: Vector3) -> Vector3:
	var wall: Dictionary = _wall_ahead(creature, step)
	var normal: Vector3
	var along: Vector3

	if wall.is_empty() or _vaults(creature, wall.collider as Node):
		return step

	normal = Vector3(wall.normal.x, 0.0, wall.normal.z).normalized()
	along = step - normal * minf(step.dot(normal), 0.0)

	if creature.mood() in GOES_ROUND:
		along = _way_round(creature, step, normal, along)

	if along.length_squared() < 0.000001:
		return Vector3.ZERO

	if not _wall_ahead(creature, along).is_empty():
		_turn_round(creature)

		return Vector3.ZERO

	return along


## O quanto cabe de push (um golpe, uma explosão, um vizinho): até o corpo encostar na parede que
## houver no caminho, e dali só o que corre ao longo dela. Sem isto a explosão do herói deixava a
## armadura dentro do pedestal de uma estátua, e de dentro do sólido nada mais a segurava.
static func short_of_walls(creature: Creature, push: Vector3) -> Vector3:
	var wall: Dictionary
	var free: Vector3
	var along: Vector3

	if push.is_zero_approx():
		return push

	wall = _wall_ahead(creature, push)

	if wall.is_empty():
		return push

	free = push.normalized() * maxf(_away(creature, wall) - _front_of(creature), 0.0)
	along = free + (push - free).slide(wall.normal.slide(Vector3.UP).normalized())

	return along if _wall_ahead(creature, along).is_empty() else free


## Quanto a armadura sai de lado do que o corpo dela roça. O raio do passo só olha para onde ela
## vai: rente a um túmulo ou a uma estátua, metade dela entrava na pedra.
static func _clear_of_solids(creature: Creature) -> Vector3:
	var wide: float = creature.body_size().x * SHOULDERS
	var from: Vector3 = creature.global_position + Vector3.UP * HIP
	var touch: Dictionary

	if _body_probe == null:
		_body_probe = PhysicsShapeQueryParameters3D.new()
		_body_probe.shape = SphereShape3D.new()
		_body_probe.collision_mask = WALL_MASK

	(_body_probe.shape as SphereShape3D).radius = wide
	_body_probe.transform.origin = from
	touch = creature.get_world_3d().direct_space_state.get_rest_info(_body_probe)

	if touch.is_empty() or touch.normal.y > WALKABLE_NORMAL_Y:
		return Vector3.ZERO

	return (
		touch.normal.slide(Vector3.UP).normalized()
		* clampf(wide - (from - touch.point).dot(touch.normal), 0.0, LEAVES)
	)


static func _is_armor(creature: Creature) -> bool:
	return creature.species == Creature.Species.LIVING_ARMOR


## Passeando ou só alerta, não salta cerca; os outros têm aonde chegar.
static func _is_rushing(creature: Creature) -> bool:
	return not creature.mood() in [Creature.Mood.WANDER, Creature.Mood.NOTICE]


## O passo rente ao obstáculo: along, o que sobra de step, ou, quase de frente, o passo inteiro para
## o lado escolhido.
static func _way_round(
	creature: Creature, step: Vector3, normal: Vector3, along: Vector3
) -> Vector3:
	var aside: Vector3 = Vector3(-normal.z, 0.0, normal.x)
	var lean: float = step.dot(aside) / maxf(step.length(), 0.0001)
	var choice: Vector4 = _choice_of(creature)
	var side: float = choice.y

	if creature._seconds >= choice.x:
		if absf(lean) >= HEAD_ON:
			return along

		if _is_held(creature, choice):
			side = -side
		elif absf(lean) > 0.02:
			side = signf(lean)
		else:
			side = float(creature.get_instance_id() % 2) * 2.0 - 1.0

		_choose(creature, side)

	return aside * side * step.length()


## O lado escolhido também está fechado: tenta o outro.
static func _turn_round(creature: Creature) -> void:
	var choice: Vector4 = _choice_of(creature)

	if creature._seconds < choice.x:
		_choose(creature, -choice.y)


## Até quando vale a última escolha, o lado dela e de onde ela foi feita (x e z).
static func _choice_of(creature: Creature) -> Vector4:
	return creature.get_meta(_ROUND, Vector4(-INF, 1.0, INF, INF))


static func _choose(creature: Creature, side: float) -> void:
	var spot: Vector3 = creature.global_position

	creature.set_meta(_ROUND, Vector4(creature._seconds + ROUND_SECONDS, side, spot.x, spot.z))


static func _is_held(creature: Creature, choice: Vector4) -> bool:
	var spot: Vector2 = Vector2(creature.global_position.x, creature.global_position.z)

	return (
		creature._seconds - choice.x < ROUND_SECONDS
		and spot.distance_to(Vector2(choice.z, choice.w)) < STUCK
	)


## Se ele salta `what`: só cerca baixa, e só na caça, na fuga ou a caminho de casa. Passeando, ele a
## contorna. O salto dura o que ele leva para passar o corpo por cima, na velocidade dele.
static func _vaults(creature: Creature, what: Node) -> bool:
	var speed: float = CreatureStats.SPEED_BY_SPECIES[creature.species].y

	if what == null or not what.is_in_group(LOW_FENCE) or not _is_rushing(creature):
		return false

	if _vault_lift(creature, creature._seconds) <= 0.0:
		var room: float = 2.0 * creature.body_size().x + VAULT_ROOM
		var lasts: float = clampf(room / maxf(speed, 0.1), VAULT_SECONDS.x, VAULT_SECONDS.y)

		creature.set_meta(_VAULT, Vector2(creature._seconds, lasts))

	return true


static func _vault_lift(creature: Creature, seconds: float) -> float:
	var vault: Vector2 = creature.get_meta(_VAULT, Vector2(-INF, 1.0))
	var share: float = (seconds - vault.x) / vault.y

	return VAULT_HEIGHT * sin(PI * share) if share >= 0.0 and share < 1.0 else 0.0


## A parede que o passo alcança, ou vazio: à altura do meio do corpo e, para a armadura, à do joelho
## também. Ela luta no meio de túmulos, bancos e pedestais: o raio do peito passava por cima deles,
## e ela os atravessava com as pernas.
static func _wall_ahead(creature: Creature, step: Vector3) -> Dictionary:
	var size: Vector2 = creature.body_size()
	var lift: float = size.x if creature.species in LYING_SPECIES else size.y * 0.5
	var high: Dictionary = _wall_at(creature, step, lift)
	var low: Dictionary

	if not _is_armor(creature):
		return high

	low = _wall_at(creature, step, KNEE)

	if low.is_empty() or high.is_empty():
		return high if low.is_empty() else low

	return high if _away(creature, high) <= _away(creature, low) else low


## O raio sai de dentro do corpo, a lift do chão, e vai até a frente dele mais o passo. Chão
## inclinado de subir não conta.
static func _wall_at(creature: Creature, step: Vector3, lift: float) -> Dictionary:
	var from: Vector3 = creature.global_position + Vector3.UP * lift
	var space: PhysicsDirectSpaceState3D = creature.get_world_3d().direct_space_state
	var hit: Dictionary

	if _wall_probe == null:
		_wall_probe = PhysicsRayQueryParameters3D.new()
		_wall_probe.collision_mask = WALL_MASK

	_wall_probe.from = from
	_wall_probe.to = from + step.normalized() * (_front_of(creature) + step.length())
	hit = space.intersect_ray(_wall_probe)

	if hit.is_empty() or hit.normal.y > WALKABLE_NORMAL_Y:
		return {}

	return hit


## Do meio do corpo, no plano, até onde o raio bateu.
static func _away(creature: Creature, hit: Dictionary) -> float:
	return (hit.position - creature.global_position).slide(Vector3.UP).length()


## Do meio do corpo à frente dele: metade do comprimento nos de quatro patas, o raio nos outros.
static func _front_of(creature: Creature) -> float:
	return _front_with_size(creature, creature.body_size())


static func _front_with_size(creature: Creature, size: Vector2) -> float:
	return size.y * 0.5 if creature.species in LYING_SPECIES else size.x


## Quanto sair de perto de point para ficar a distance dele (zero se já está); no mesmo ponto, sai
## para um lado que depende de quem é (dois empilhados não saem juntos para o mesmo lado).
static func _out_of(creature: Creature, offset: Vector3, distance: float) -> Vector3:
	var away: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var overlap: float = distance - away.length()

	if overlap <= 0.0:
		return Vector3.ZERO

	if away.length_squared() < 0.0001:
		var side: float = float(creature.get_instance_id() % 628) / 100.0

		away = Vector3(sin(side), 0.0, cos(side))

	return away.normalized() * overlap
