class_name KeepDungeon
extends Dungeon
## A masmorra das armaduras vivas no mundo (chefe boss_2): o DungeonKeep girado meia volta, os
## postos das armaduras com a classe e a pose de cada uma, o chefe à espera sentado no trono e a
## penumbra própria do lugar (GloomZone): lá dentro é sempre noite nublada, a qualquer hora.

const SITTING: AnimationLibrary = preload("res://art/animations/ual1.glb")
## O chefe sentado: à frente do meio do trono e o quanto o assento o ergue (o mesmo da foto).
const SEAT: Vector3 = Vector3(0.0, 0.23, 0.86)
## Do trono ele se levanta (o clipe de sair da cadeira) e aos RISE_FROM segundos entra no clipe de
## levantar dele, já de pé; o vão entre um e outro é a emenda. Números do Claude.
const RISE_FROM: float = 1.45
const VALUE_BY_TRACK: Dictionary[Animation.TrackType, StringName] = {
	Animation.TYPE_POSITION_3D: &"position_track_interpolate",
	Animation.TYPE_ROTATION_3D: &"rotation_track_interpolate",
	Animation.TYPE_SCALE_3D: &"scale_track_interpolate",
}
## Até onde a armadura anda antes da borda do piso dela.
const PEN_MARGIN: float = 0.8
const GUARD_LIFT: float = 0.02
## A penumbra passa das paredes isto, para já ter caído quando se chega ao portão.
const GLOOM_MARGIN: float = 10.0
const GLOOM_HEIGHT: Vector2 = Vector2(-6.0, 44.0)
const LYING_ROOM: String = "Bone loop"
## O cômodo da luta, na planta, e até onde a névoa sobe no vão dele.
const ARENA_ROOM: String = "Arena"
const DOOR_HEIGHT: float = 6.0

var keep: DungeonKeep
var gloom: GloomZone = GloomZone.new()

var _armor_pens: Array[CreaturePen] = []


func arena_center() -> Vector3:
	return transform * ArmorKeepPlan.ARENA_CENTER


## O salão do trono inteiro, da porta ao fundo, fechado em cada divisa por onde se passa.
func room() -> BossRoom:
	var hall: Dictionary = keep.plan.room_named(ARENA_ROOM)
	var walls: Rect2 = Rect2(hall["at"][0])
	var found: BossRoom = BossRoom.new()
	var tile: float = KeepPlan.TILE

	found.middle = arena_center()
	found.ceiling = INF

	for corner: Vector2 in [
		walls.position,
		Vector2(walls.end.x, walls.position.y),
		walls.end,
		Vector2(walls.position.x, walls.end.y),
	]:
		found.outline.append(_to_world(corner * tile))

	for edge in keep.plan.exits_of(hall):
		if not keep.plan.open_edges.has(edge):
			continue

		var middle: Vector2 = Vector2(edge.x + 1, edge.z + 1) * 0.5 * tile
		var aside: Vector2 = (Vector2.UP if edge.x % 2 != 0 else Vector2.RIGHT) * tile * 0.5

		found.add_door(
			_to_world(middle - aside), _to_world(middle + aside), found.middle.y, DOOR_HEIGHT
		)

	return found


## De (x, z) da planta para (x, z) do mundo.
func _to_world(spot: Vector2) -> Vector2:
	var found: Vector3 = transform * Vector3(spot.x, 0.0, spot.y)

	return Vector2(found.x, found.z)


func station_boss(hero: Node3D) -> BossFight:
	var fight: BossFight = BossFight.new()

	fight.name = "BossFight"
	fight.ground = _arena_ground
	fight.room = room()
	fight.placed.connect(_seat)
	add_child(fight)
	fight.setup(boss_id, arena_center(), arena_radius, hero)
	ArmorSoul.warm(hero)
	ArmorStrikes.warm(hero)
	BossTriumph.warm(hero)

	return fight


func guard_pens() -> Array[CreaturePen]:
	return _armor_pens


## Quem acende e apaga o céu do jogo; sem ele a masmorra segue o dia.
func follow_sky(day_night: DayNightCycle) -> void:
	gloom.day_night = day_night


func _build() -> void:
	var walls: Rect2 = ArmorKeepPlan.turned(ArmorKeepPlan.OUTLINE).grow(GLOOM_MARGIN)

	LivingArmorModel.prepare_role_shells()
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
	pen.band = "%s of %s" % [room["name"], name]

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
	seat(boss, (keep.regions["H"].get_node(^"Throne") as Node3D).global_transform)


## Senta boss no trono (keep_throne) posto em throne, no mundo.
static func seat(boss: Boss, throne: Transform3D) -> void:
	var player: AnimationPlayer = boss.find_child("AnimationPlayer", true, false)

	boss.global_transform = throne.orthonormalized().translated_local(SEAT)

	if player == null:
		return

	_swap_clip(player, Boss.WAITING_CLIP, SITTING.get_animation(&"Sitting_Idle"))
	_swap_clip(player, Boss.RISE_CLIP, _rise_from_seat(player.get_animation(Boss.RISE_CLIP)))
	player.play(Boss.WAITING_CLIP)


static func _swap_clip(player: AnimationPlayer, title: StringName, clip: Animation) -> void:
	var library: AnimationLibrary = player.get_animation_library(&"")

	library.remove_animation(title)
	library.add_animation(title, clip)


## O clipe de levantar do chefe supõe que ele espera ajoelhado: sentado, o corpo pulava de uma pose
## para a outra. O começo dele dá lugar ao de quem sai da cadeira.
static func _rise_from_seat(rise: Animation) -> Animation:
	var seated: Animation = rise.duplicate()

	range(seated.get_track_count()).map(_graft.bind(seated, SITTING.get_animation(&"Sitting_Exit")))

	return seated


static func _graft(track: int, rise: Animation, leaving: Animation) -> void:
	var kind: Animation.TrackType = rise.track_get_type(track)
	var source: int = leaving.find_track(rise.track_get_path(track), kind)
	var joint: Variant

	if source < 0 or not VALUE_BY_TRACK.has(kind):
		return

	joint = rise.call(VALUE_BY_TRACK[kind], track, RISE_FROM)

	while rise.track_get_key_count(track) > 0 and rise.track_get_key_time(track, 0) <= RISE_FROM:
		rise.track_remove_key(track, 0)

	rise.track_insert_key(track, RISE_FROM, joint)

	for key in leaving.track_get_key_count(source):
		rise.track_insert_key(
			track, leaving.track_get_key_time(source, key), leaving.track_get_key_value(source, key)
		)


## O chão da arena em (x, z) do mundo, com os degraus do trono.
func _arena_ground(x: float, z: float) -> float:
	return position.y + ArmorKeepPlan.arena_floor(position.x - x, position.z - z)
