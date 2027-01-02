class_name CreaturePen
extends Node3D
## Um cercado da vila e os bichos que moram nele: vira um lugar de bando do CreatureRings como os do
## mato (some de longe, volta depois de morto), só que os bichos não saem de area. Escrito na cena
## por tools_src/build_hub_scene.py.

const BLADE: String = "blade"

@export var species: Creature.Species = Creature.Species.COW
## Chão (x, z) em que o bicho anda, já afastado da cerca.
@export var area: Rect2
## Altura do piso do cercado: o relevo gerado embaixo da vila fica mais fundo que ele.
@export var floor_height: float = 0.0
## Onde (x, z) cada um nasce, longe das árvores e dos cochos.
@export var spots: PackedVector2Array = PackedVector2Array()

## Para onde cada um olha ao nascer (giro em graus, 0 = +z), na ordem de spots; vazio, sorteado.
@export var facings: PackedFloat32Array = PackedFloat32Array()
## A classe de cada um, na ordem de spots (as armaduras vivas: warrior, assassin, archer, mage);
## vazio, a espécie não tem classes (ArmorTactics). O goblin comum aceita archer (arco) e blade
## (cimitarra e escudo); sem classe, os dois primeiros do cercado são arqueiros (CreatureRings).
@export var roles: PackedStringArray = PackedStringArray()
## Cercados com o mesmo nome são um bando só (a sala da masmorra com mais de um posto): dividem a
## vez do golpe, não entram uns nos outros e a maga cura todos. Vazio, o bando é o do cercado.
@export var band: String = ""
## Em que pose cada um espera (LivingArmorModel.REST_CLIPS), na ordem de spots; vazio, a da guarda.
@export var poses: PackedStringArray = PackedStringArray()

## Quão fortes são as armaduras vivas daqui; null, o da espécie.
var rank: ArmorRank
## De quão longe elas veem o herói; 0, a distância da classe.
var sight: float = 0.0


## O chão dos bichos daqui (o Creature.ground deles).
func floor_at(_x: float, _z: float) -> float:
	return floor_height


## Põe creature, já da espécie daqui, no lugar index: onde nasce, para onde olha e a classe dele.
func dress(creature: Creature, index: int) -> void:
	creature.pen = area
	creature.ground = floor_at
	creature.position = Vector3(spots[index].x, creature.position.y, spots[index].y)

	if not facings.is_empty():
		creature.rotation.y = deg_to_rad(facings[index])

	if roles.is_empty():
		return

	creature.is_archer = roles[index] == ArmorTactics.ARCHER

	if species != Creature.Species.GOBLIN:
		creature.tactics = ArmorTactics.of_role(roles[index], poses[index] if poses else "")
		creature.tactics.rank = rank
		creature.tactics.far_sight = sight
