class_name HeronTrails
extends Node3D
## Os três caminhos da garça de lanterna no andar 1 (andar1_completo.md §10): pela margem
## do Grande Lago a partir do trapiche, pelo riacho ao norte da vila do oeste e pelo riacho que
## acaba na lagoa a noroeste da vila inicial. Medidos no relevo da semente do andar: água rasa em
## cada parada, menos de 45 m entre elas. Lugares: números do Claude, o dono não escolheu.

const ROUTES: Dictionary[String, Array] = {
	"lake":
	[
		Vector2(143.6, 3333.5),
		Vector2(107.5, 3335.4),
		Vector2(72.0, 3339.2),
		Vector2(37.7, 3344.5),
		Vector2(2.3, 3351.8),
		Vector2(-32.3, 3360.5),
		Vector2(-66.9, 3370.9),
		Vector2(-100.6, 3382.8),
		Vector2(-132.7, 3396.0),
		Vector2(-172.1, 3397.9),
	],
	"west":
	[
		Vector2(-2618.7, 1266.7),
		Vector2(-2642.0, 1249.7),
		Vector2(-2665.1, 1228.3),
		Vector2(-2681.5, 1203.9),
		Vector2(-2705.2, 1175.5),
		Vector2(-2706.8, 1144.0),
		Vector2(-2713.7, 1114.3),
		Vector2(-2731.7, 1084.1),
		Vector2(-2731.1, 1052.6),
		Vector2(-2737.0, 1020.7),
		Vector2(-2811.2, 969.9),
		Vector2(-2824.4, 973.9),
	],
	"home":
	[
		Vector2(-789.4, -158.3),
		Vector2(-790.2, -189.5),
		Vector2(-760.7, -204.3),
		Vector2(-733.4, -224.1),
		Vector2(-700.1, -228.8),
		Vector2(-669.8, -231.3),
		Vector2(-634.3, -229.9),
		Vector2(-602.1, -239.3),
		Vector2(-565.8, -309.1),
		Vector2(-569.2, -315.5),
	],
}
const LOOT: Dictionary[String, Dictionary] = {
	"lake": {&"chain_iron": 2, &"mana_crystal": 3},
	"west": {&"chain_iron": 2, &"health_potion": 3},
	"home": {&"health_potion": 2, &"mana_crystal": 2},
}
const COINS: int = 220

var guides: Array[HeronGuide] = []


func _init(ground: Callable, day_night: DayNightCycle, who: Node3D) -> void:
	name = "HeronTrails"

	for key in ROUTES:
		var route: PackedVector2Array = PackedVector2Array(ROUTES[key])

		guides.append(HeronGuide.new(key, route, ground, day_night, who))
		add_child(guides[-1])
