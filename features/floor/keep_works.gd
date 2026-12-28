class_name KeepWorks
extends RefCounted
## O que funciona no castelo de Aldric além das grades e do elevador, lido da planta
## (armor_keep.json, escrito por tools_src/keep_plan/veste_juramento.py): as armadilhas ("traps":
## [trecho, tipo, [x, y, z], giro, ajuste]), as pedras que se leem ("words": [trecho, [x, y, z],
## texto, altura]) e o segredo dos três fogos ("oath": túmulo e fogos, OathVow).

const KIT: String = "res://art/dungeons/oath_kit.glb"

var blades: Array[SwingingBlade] = []
var bolts: Array[BoltTrap] = []
var spikes: Array[SpikeBed] = []
var stones: Array[CarvedStone] = []
var vow: OathVow


static func raise_in(keep: DungeonKeep, kit: DungeonKit) -> KeepWorks:
	var works: KeepWorks = KeepWorks.new()
	var data: Dictionary = keep.plan.data

	data.get("traps", []).map(works._set_trap.bind(keep, kit))
	data.get("words", []).map(works._cut_words.bind(keep))
	works._swear(data.get("oath", {}), keep, kit)

	return works


func _set_trap(listed: Array, keep: DungeonKeep, kit: DungeonKit) -> void:
	var trap: Node3D

	if not keep.regions.has(listed[0]):
		return

	match listed[1]:
		"blade":
			trap = SwingingBlade.make(kit, listed[4])
			blades.append(trap)
		"bolts":
			trap = BoltTrap.make(kit, listed[4])
			bolts.append(trap)
		"spikes":
			trap = SpikeBed.make(kit, listed[4])
			spikes.append(trap)

	trap.position = _spot(listed[2])
	trap.rotation_degrees.y = listed[3]
	keep.regions[listed[0]].add_child(trap, true)


func _cut_words(listed: Array, keep: DungeonKeep) -> void:
	if not keep.regions.has(listed[0]):
		return

	var stone: CarvedStone = CarvedStone.new(listed[2], listed[3], listed[4])

	stone.position = _spot(listed[1])
	keep.regions[listed[0]].add_child(stone, true)
	stones.append(stone)


func _swear(oath: Dictionary, keep: DungeonKeep, kit: DungeonKit) -> void:
	if oath.is_empty() or not keep.regions.has(oath["region"]):
		return

	vow = OathVow.make(
		kit,
		Transform3D(Basis(Vector3.UP, deg_to_rad(oath["turn"])), _spot(oath["tomb"])),
		oath["fires"].map(_spot)
	)
	keep.regions[oath["region"]].add_child(vow)
	keep.chests.append(vow.chest)


static func _spot(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2])
