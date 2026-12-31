class_name Dungeon
extends Node3D
## O lugar de um chefe montado no mundo a partir da planta dele (DungeonCatalog): as peças do kit, a
## colisão num corpo só, as chamas, a grade do atalho com a alavanca, o baú e os postos de guarda.
## É uma cena à parte dos pedaços do mundo, para o marco se ver de longe. O encaixe com a luta
## (BossFight): `boss_id`, `arena_center()`, `arena_radius` e o sinal `arena_entered`; no mundo, os
## nós ArenaCenter (o meio da arena) e ArenaFogDoor (o vão da porta dela, +z para dentro). O que só
## alguns lugares têm (lava, estátuas, mais baús e grades) é do DungeonExtras.

signal arena_entered

## Miudeza some de longe; o que faz a silhueta, nunca.
const SMALL_RANGE: float = 90.0
const FLOOR_RANGE: float = 220.0
const FADE: float = 12.0
const SMALL_PIECES: Array[String] = [
	"bones",
	"candles",
	"torch",
	"rubble_s",
	"weapon_rack",
	"stakes",
	"brazier",
	"campfire",
	"lever",
	"lever_arm",
	"chest",
	"chest_lid",
	"tomb",
	"tomb_open",
	"beams",
	"banner_short",
	"tuft_a",
	"tuft_b",
	"tuft_c",
	"ivy_b",
	"anvil",
	"ore_pile",
]
const PLAYER_LAYER: int = 2
## A entrada da arena conta um passo para dentro das portas, com folga de altura para cima.
const ARENA_STEP_IN: float = 1.0
const ARENA_HEIGHT: float = 8.0
## O piso fica um dedo acima do chão do mundo, para os dois não brigarem de longe.
const LIFT: float = 0.06
const TRUNK_RADIUS: float = 0.6
const TRUNK_HEIGHT: float = 4.0

var boss_id: StringName
var arena_radius: float = 0.0
var gate: DungeonGate
var chest: DungeonChest

var _plan: GDScript
var _kit: DungeonKit
var _body: StaticBody3D = StaticBody3D.new()


## O lugar do chefe id no ponto `place` do mundo, com o zero da planta na altura do chão de lá.
## plan: outra planta no lugar da do catálogo (testes de planta nova), sempre aberta.
static func make(place: WildsPlace, plan: GDScript = null) -> Dungeon:
	var listed: Dictionary = DungeonCatalog.BY_BOSS[place.boss_id]
	var layout: GDScript = plan if plan != null else listed["plan"]
	var is_closed: bool = plan == null and listed.get("closed", false)
	var dungeon: Dungeon = SealedKeep.new() if is_closed else _kind_of(layout)
	var origin: Vector2 = DungeonCatalog.origin_of(place.boss_id, place.center)

	dungeon.boss_id = place.boss_id
	dungeon.name = String(place.boss_id).to_pascal_case()
	dungeon.position = Vector3(origin.x, place.levels[0] + LIFT, origin.y)
	dungeon._plan = layout
	dungeon.arena_radius = layout.ARENA_RADIUS
	dungeon._build()

	return dungeon


static func _kind_of(layout: GDScript) -> Dungeon:
	if layout == ArmorKeepPlan:
		return KeepDungeon.new()

	return CaveDungeon.new() if layout.get_script_constant_map().has("CAVE") else Dungeon.new()


## O meio da arena no mundo.
func arena_center() -> Vector3:
	return transform * _plan.ARENA_CENTER


## A sala da luta no mundo: aqui, sem saber das paredes, o círculo em volta do meio.
func room() -> BossRoom:
	return BossRoom.round_of(arena_center(), arena_radius)


## Põe o chefe do lugar à espera no meio da arena (chame com o lugar já na cena).
func station_boss(hero: Node3D) -> BossFight:
	var fight: BossFight = BossFight.new()

	fight.name = "BossFight"
	fight.room = room()
	add_child(fight)
	fight.setup(boss_id, arena_center(), arena_radius, hero)

	return fight


## A masmorra que tem luz própria (KeepDungeon) recebe aqui o céu; as outras seguem o dia.
func follow_sky(_day_night: DayNightCycle) -> void:
	pass


## Os postos de guarda, em metros do mundo: dê ao CreatureRings antes do sorteio dos bandos.
func guard_pens() -> Array[CreaturePen]:
	var pens: Array[CreaturePen] = []

	pens.assign(_plan.GUARDS.map(_pen_of))

	return pens


func _build() -> void:
	var constants: Dictionary = _plan.get_script_constant_map()

	_kit = DungeonKit.of_all([_plan.KIT] + constants.get("MORE_KITS", []))
	_body.name = "Solid"
	add_child(_body)

	for piece: Array in _plan.pieces():
		_place(piece[0], Transform3D(Basis(Vector3.UP, deg_to_rad(piece[2])), piece[1]))

	for tree: Array in _plan.TREES:
		_plant(tree)

	add_child(DungeonFlames.make(_plan.pieces(), _plan.FLAME_BY_PIECE))
	_add_arena()
	_mark("ArenaCenter", _plan.ARENA_CENTER)
	_mark("ArenaFogDoor", _plan.FOG_DOOR_SPOT)
	gate = DungeonGate.make(_kit, _plan.GATE_SPOT, _plan.LEVER_SPOT, _plan.GATE_RISE)
	gate.turn_bars(constants.get("GATE_TURN", 0.0))
	add_child(gate)
	chest = DungeonChest.make(_kit)
	chest.position = _plan.CHEST_SPOT
	chest.rotation_degrees.y = _plan.CHEST_TURN
	add_child(chest)
	DungeonExtras.dress(self, _kit, constants)


func _place(piece: String, where: Transform3D) -> void:
	var shown: MeshInstance3D = MeshInstance3D.new()

	shown.mesh = _kit.mesh_of(piece)
	shown.transform = where
	shown.visibility_range_end = _range_of(piece)
	shown.visibility_range_end_margin = FADE if shown.visibility_range_end > 0.0 else 0.0

	if _is_floor(piece):
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	add_child(shown)

	for solid: Array in _kit.shapes_of(piece):
		var holder: int = _body.create_shape_owner(_body)

		_body.shape_owner_set_transform(holder, where * (solid[1] as Transform3D))
		_body.shape_owner_add_shape(holder, solid[0])


func _plant(tree: Array) -> void:
	var shown: Node3D = (load(tree[0]) as PackedScene).instantiate()
	var trunk: CylinderShape3D = CylinderShape3D.new()
	var holder: int = _body.create_shape_owner(_body)

	shown.position = tree[1]
	shown.rotation_degrees.y = tree[2]
	shown.scale = Vector3.ONE * tree[3]
	add_child(shown)
	trunk.radius = TRUNK_RADIUS * tree[3]
	trunk.height = TRUNK_HEIGHT
	_body.shape_owner_set_transform(
		holder, Transform3D(Basis.IDENTITY, tree[1] + Vector3.UP * TRUNK_HEIGHT * 0.5)
	)
	_body.shape_owner_add_shape(holder, trunk)


func _range_of(piece: String) -> float:
	if _is_floor(piece):
		return FLOOR_RANGE

	return SMALL_RANGE if piece in SMALL_PIECES else 0.0


func _is_floor(piece: String) -> bool:
	return piece.begins_with("floor_") or piece.begins_with("hall_floor")


func _add_arena() -> void:
	var arena: Area3D = Area3D.new()
	var solid: CollisionPolygon3D = CollisionPolygon3D.new()

	solid.polygon = _arena_outline()
	solid.depth = ARENA_HEIGHT
	solid.rotation.x = PI * 0.5
	arena.name = "Arena"
	arena.collision_layer = 0
	arena.collision_mask = PLAYER_LAYER
	arena.position.y = _plan.ARENA_CENTER.y + ARENA_HEIGHT * 0.5
	arena.add_child(solid)
	arena.body_entered.connect(func(_hero: Node3D) -> void: arena_entered.emit())
	add_child(arena)


## O piso da sala um passo para dentro, em (x, z) da planta.
func _arena_outline() -> PackedVector2Array:
	var to_plan: Transform3D = transform.affine_inverse()
	var found: PackedVector2Array = PackedVector2Array()

	for corner in room().inner(ARENA_STEP_IN):
		var spot: Vector3 = to_plan * Vector3(corner.x, 0.0, corner.y)

		found.append(Vector2(spot.x, spot.z))

	return found


func _mark(called: String, spot: Vector3) -> void:
	var marker: Marker3D = Marker3D.new()

	marker.name = called
	marker.position = spot
	add_child(marker)


func _pen_of(post: Dictionary) -> CreaturePen:
	var pen: CreaturePen = CreaturePen.new()
	var corner: Vector2 = Vector2(position.x, position.z)
	var spots: PackedVector2Array = PackedVector2Array(post["spots"])

	pen.species = post.get("species", Creature.Species.BANDIT)
	pen.area = post["area"]
	pen.area.position += corner
	pen.floor_height = position.y + post["floor"]
	pen.spots = Transform2D(0.0, corner) * spots
	pen.facings = PackedFloat32Array(post.get("facings", []))
	pen.roles = PackedStringArray(post.get("roles", []))
	pen.name = "Guards"
	add_child(pen, true)

	return pen
