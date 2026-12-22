class_name KeepDungeon
extends Dungeon
## A masmorra das armaduras vivas no mundo (chefe boss_2): o DungeonKeep girado meia volta, os
## postos das armaduras com a classe e a pose de cada uma, o chefe à espera sentado no trono e a
## penumbra própria do lugar (GloomZone): lá dentro é sempre noite nublada, a qualquer hora.

const SITTING: AnimationLibrary = preload("res://art/animations/ual1.glb")
## O chefe sentado: à frente do meio do trono e o quanto o assento o ergue (o mesmo da foto).
const SEAT: Vector3 = Vector3(0.0, 0.23, 0.86)
## Até onde a armadura anda antes da borda do piso dela.
const PEN_MARGIN: float = 0.8
const GUARD_LIFT: float = 0.02
## A penumbra passa das paredes isto, para já ter caído quando se chega ao portão.
const GLOOM_MARGIN: float = 10.0
const GLOOM_HEIGHT: Vector2 = Vector2(-6.0, 44.0)
const LYING_ROOM: String = "Bone loop"

var keep: DungeonKeep
var gloom: GloomZone = GloomZone.new()

var _armor_pens: Array[CreaturePen] = []


func arena_center() -> Vector3:
	return to_global(ArmorKeepPlan.ARENA_CENTER)


func station_boss(hero: Node3D) -> BossFight:
	var fight: BossFight = BossFight.new()

	fight.name = "BossFight"
	fight.ground = _arena_ground
	fight.placed.connect(_seat)
	add_child(fight)
	fight.setup(boss_id, arena_center(), arena_radius, hero)

	return fight


func guard_pens() -> Array[CreaturePen]:
	return _armor_pens


## Quem acende e apaga o céu do jogo; sem ele a masmorra segue o dia.
func follow_sky(day_night: DayNightCycle) -> void:
	gloom.day_night = day_night


func _build() -> void:
	var walls: Rect2 = ArmorKeepPlan.turned(ArmorKeepPlan.OUTLINE).grow(GLOOM_MARGIN)

	rotation.y = PI
	keep = DungeonKeep.make()
	add_child(keep)
	gate = keep.gates[0]
	chest = keep.chests[0]
	gloom.box = AABB(
		Vector3(walls.position.x, GLOOM_HEIGHT.x, walls.position.y),
		Vector3(walls.size.x, GLOOM_HEIGHT.y - GLOOM_HEIGHT.x, walls.size.y)
	)
	add_child(gloom)
	_add_arena()
	_mark("ArenaCenter", ArmorKeepPlan.ARENA_CENTER)
	_mark("ArenaFogDoor", ArmorKeepPlan.FOG_DOOR_SPOT)
	keep.plan.data["posts"].map(_add_post)


## Um posto vira um cercado por pedaço reto de piso: a armadura anda por altura (CreaturePen), e
## não pode sair do andar dela.
func _add_post(post: Dictionary) -> void:
	var room: Dictionary = keep.plan.room_named(post["room"])
	var waiting: Array = post["who"].duplicate()

	while not waiting.is_empty():
		var area: Rect2i = keep.plan.widest_floor(room, waiting)
		var mine: Array = waiting.filter(
			func(who: Array) -> bool: return area.has_point(Vector2i(who[0][0], who[0][1]))
		)

		waiting = waiting.filter(func(who: Array) -> bool: return who not in mine)
		_armor_pens.append(_pen_for(room, area, mine))


func _pen_for(room: Dictionary, area: Rect2i, guards: Array) -> CreaturePen:
	var pen: CreaturePen = CreaturePen.new()
	var tile: float = KeepPlan.TILE
	var floor_area: Rect2 = Rect2(Vector2(area.position) * tile, Vector2(area.size) * tile)

	pen.species = Creature.Species.LIVING_ARMOR
	pen.area = ArmorKeepPlan.turned(floor_area.grow(-PEN_MARGIN))
	pen.area.position += Vector2(position.x, position.z)
	pen.floor_height = position.y + room["level"] * KeepPlan.LEVEL + GUARD_LIFT
	pen.name = "Armors"

	for who: Array in guards:
		var spot: Vector3 = KeepPlan.spot_of(KeepPlan.to_cell(who[0], room["level"]))

		pen.spots.append(Vector2(position.x - spot.x, position.z - spot.z))
		pen.facings.append(rad_to_deg(atan2(-who[2][0], -who[2][1])))
		pen.roles.append(who[1])
		pen.poses.append(who[3] if who.size() > 3 else "")

	add_child(pen, true)

	return pen


## O chefe à espera, sentado no trono de frente para a porta; levanta-se com o clipe dele.
func _seat(boss: Boss) -> void:
	var throne: Node3D = keep.regions["H"].get_node(^"Throne")
	var player: AnimationPlayer = boss.find_child("AnimationPlayer", true, false)

	boss.global_transform = throne.global_transform.orthonormalized().translated_local(SEAT)

	if player == null:
		return

	player.get_animation_library(&"").remove_animation(Boss.WAITING_CLIP)
	player.get_animation_library(&"").add_animation(
		Boss.WAITING_CLIP, SITTING.get_animation(&"Sitting_Idle")
	)
	player.play(Boss.WAITING_CLIP)


## O chão da arena em (x, z) do mundo, com os degraus do trono.
func _arena_ground(x: float, z: float) -> float:
	return position.y + ArmorKeepPlan.arena_floor(position.x - x, position.z - z)
