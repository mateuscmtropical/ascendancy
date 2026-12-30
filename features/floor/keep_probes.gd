class_name KeepProbes
extends RefCounted
## O reflexo de dentro dos salões da masmorra: uma ReflectionProbe por salão fechado, tirada uma vez
## (o fogo e a pedra dali não mudam), para metal e piso molhado refletirem a sala e não o céu. A luz
## de ambiente continua a da penumbra (GloomZone). Lista e números do Claude, o dono não escolheu.

## Salão -> pé-direito em andares.
const HALLS: Dictionary[String, int] = {
	"Arena": 4,
	"Short hall": 1,
	"Low corridor": 1,
	"Champion hall": 1,
	"Lower hall": 1,
	"Lift hall": 2,
	"Ore vault": 1,
	"Shed cellar": 1,
	"Cistern": 1,
	"Barrack": 1,
	"Store shed": 1,
	"Armourer house": 1,
	"Garrison house": 1,
	"Long cabin": 1,
	"Feast hall": 1,
	"Guard house": 1,
}
## Olhos de quem anda, onde a imagem é tirada, e o quanto cada uma passa da parede.
const EYES: float = 1.7
const MARGIN: float = 0.3
const BLEND: float = 1.0


static func add_to(keep: DungeonKeep) -> void:
	for title in HALLS:
		var room: Dictionary = keep.plan.room_named(title)

		if not room.is_empty():
			keep.regions[room["region"]].add_child(_probe(room, HALLS[title]), true)


static func _probe(room: Dictionary, storeys: int) -> ReflectionProbe:
	var probe: ReflectionProbe = ReflectionProbe.new()
	var ground: Rect2 = Rect2(room["at"][0])
	var height: float = storeys * KeepPlan.LEVEL

	for part: Rect2i in room["at"]:
		ground = ground.merge(Rect2(part))

	ground = Rect2(ground.position * KeepPlan.TILE, ground.size * KeepPlan.TILE)
	probe.name = "Reflection"
	probe.size = Vector3(ground.size.x, height, ground.size.y) + Vector3.ONE * MARGIN * 2.0
	probe.position = Vector3(
		ground.get_center().x, room["level"] * KeepPlan.LEVEL + height * 0.5, ground.get_center().y
	)
	probe.origin_offset = Vector3.UP * (EYES - height * 0.5)
	probe.box_projection = true
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = GloomZone.AMBIENT_COLOR
	probe.ambient_color_energy = GloomZone.AMBIENT_ENERGY
	probe.blend_distance = BLEND
	probe.update_mode = ReflectionProbe.UPDATE_ONCE

	return probe
