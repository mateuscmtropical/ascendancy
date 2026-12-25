class_name ArchesFinds
extends Node3D
## O que espera quem sobe nos Arcos Longos: um baú em cada fim de caminho (o alto do farol, a coroa
## da torre da queda, a nascente e a ponta do ramal), três bandidos que fizeram do farol o seu
## posto e os Linkmites que roem os canos velhos da nascente. Números do Claude.

const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
## Na torre: ângulo (graus, contra o relógio), raio e altura do piso da coroa.
const BEACON_CHEST: Vector3 = Vector3(215.0, 4.9, 15.0)
const FALL_CHEST: Vector3 = Vector3(190.0, 2.7, 6.0)
const SPRING_CHEST: Vector2 = Vector2(9.5, 7.5)
## Do fim do ramal para trás.
const BRANCH_CHEST: float = 2.4
const BANDITS: Array[Vector2] = [Vector2(110.0, 2.9), Vector2(180.0, 3.0), Vector2(262.0, 2.9)]
const BANDIT_ROAM: float = 3.0
const MITES: Array[Vector2] = [Vector2(-6.0, 9.0), Vector2(7.0, -9.5), Vector2(4.0, 12.0)]
const MITE_ROAM: Vector2 = Vector2(9.0, 15.0)

var chests: Array[DungeonChest] = []


func _init(beacon: Node3D, fall: Node3D) -> void:
	var branch: LongArches.Line = LongArches.line_of("branch")
	var last: Transform3D = ArchesSection.stand(branch, branch.piers.size() - 1, true)
	var back: Vector3 = (branch.piers[-2] - branch.piers[-1]).normalized()
	var spring: Vector3 = Vector3(
		ArchesView.SPRING.x + SPRING_CHEST.x,
		ArchesGround.CUT_FLOOR,
		ArchesView.SPRING.y + SPRING_CHEST.y
	)

	name = "ArchesFinds"
	_hide(_on_tower(beacon, BEACON_CHEST), beacon.position, {&"health_potion": 3}, 160)
	_hide(
		_on_tower(fall, FALL_CHEST), fall.position, {&"anel_corredor": 1, &"mana_crystal": 2}, 260
	)
	_hide(
		spring,
		Vector3(ArchesView.SPRING.x, 0.0, ArchesView.SPRING.y),
		{&"mana_potion": 2, &"mana_crystal": 1},
		80
	)
	_hide(
		last.origin + back * BRANCH_CHEST,
		last.origin + back * 20.0,
		{&"stamina_potion": 3, &"mana_crystal": 1},
		140
	)


## Os bandos daqui, para CreatureRings. walked: o chão com as crateras.
static func pens(beacon: Node3D, walked: Callable) -> Array[CreaturePen]:
	var post: CreaturePen = CreaturePen.new()
	var mites: SpringMites = SpringMites.new(walked)
	var middle: Vector2 = Vector2(beacon.position.x, beacon.position.z)

	post.name = "BeaconBandits"
	post.species = Creature.Species.BANDIT
	post.area = Rect2(middle - Vector2.ONE * BANDIT_ROAM, Vector2.ONE * BANDIT_ROAM * 2.0)
	post.floor_height = beacon.position.y + BEACON_CHEST.z

	for bandit in BANDITS:
		var spot: Vector3 = _on_tower(beacon, Vector3(bandit.x, bandit.y, BEACON_CHEST.z))

		post.spots.append(Vector2(spot.x, spot.z).clamp(post.area.position, post.area.end))

	return [post, mites]


static func _on_tower(tower: Node3D, at: Vector3) -> Vector3:
	var angle: float = deg_to_rad(at.x)

	return tower.transform * Vector3(cos(angle) * at.y, at.z, -sin(angle) * at.y)


## A frente do baú é o +z dele: fica virada para quem chega.
func _hide(at: Vector3, toward: Vector3, loot: Dictionary[StringName, int], coins: int) -> void:
	var chest: DungeonChest = DungeonChest.make(DungeonKit.of(CHEST_KIT))

	chest.loot = loot
	chest.coins = coins
	chest.position = at
	chest.rotation.y = atan2(toward.x - at.x, toward.z - at.z)
	chests.append(chest)
	add_child(chest)


## Os Linkmites da nascente: andam no chão da clareira.
class SpringMites:
	extends CreaturePen

	var _ground: Callable

	func _init(ground: Callable) -> void:
		name = "SpringMites"
		_ground = ground
		species = Creature.Species.LINKMITE
		area = Rect2(ArchesView.SPRING - MITE_ROAM, MITE_ROAM * 2.0)

		for offset in MITES:
			spots.append(ArchesView.SPRING + offset)
			roles.append(LinkmiteTactics.ROLE)

	func floor_at(x: float, z: float) -> float:
		return _ground.call(x, z)
