class_name WildsFloraDamage
extends RefCounted
## O estrago guardado das plantas do mundo gerado (WildsBreakables), por planta (pedaço, chave de
## chunk.flora, índice), e como ele aparece na cena: a planta sai do MultiMesh (ou fica amassada),
## o resto parado (toco, tronco preto, metade em pé) entra e o tronco ou a pedra para de barrar
## quem anda. Vive com o mundo: o pedaço que volta à cena recebe tudo de novo (show).

var streamer: WildsStreamer
## Altura do chão de agora embaixo de um ponto do mundo (WildsScars); vazio onde nada o cava.
var ground_height: Callable
## Pedaço -> Vector2i(chave, índice da planta) -> WildsBreakables.Damage.
var by_chunk: Dictionary[Vector2i, Dictionary] = {}
## Pedaço -> Vector2i(chave, índice) -> Transform3D (no pedaço) da árvore deitada (FELLED).
var lying_by_chunk: Dictionary[Vector2i, Dictionary] = {}
## Pedaço -> Vector2i(chave, índice) -> WildsTreeCut da árvore que a lâmina partiu (CUT).
var cuts_by_chunk: Dictionary[Vector2i, Dictionary] = {}

var _shows_by_damage: Dictionary[WildsBreakables.Damage, Callable] = {
	WildsBreakables.Damage.STUMP: _show_stump,
	WildsBreakables.Damage.CHARRED: _show_charred,
	WildsBreakables.Damage.CUT: _show_cut,
	WildsBreakables.Damage.GONE: _show_gone,
	WildsBreakables.Damage.FELLED: _show_gone,
}


## Estrago guardado do pedaço (Vector2i(chave, índice) -> Damage).
func of(coords: Vector2i) -> Dictionary:
	return by_chunk.get(coords, {})


## O estrago da planta, ou -1 se ela está inteira.
func at(content: WildsChunkContent, key: int, index: int) -> int:
	return of(content.chunk().coords).get(Vector2i(key, index), -1)


func clear() -> void:
	by_chunk.clear()
	lying_by_chunk.clear()
	cuts_by_chunk.clear()


## Guarda o estrago e mostra (sem peça solta: quem chama joga as que quebraram).
func note(content: WildsChunkContent, key: int, index: int, damage: WildsBreakables.Damage) -> void:
	by_chunk.get_or_add(content.chunk().coords, {})[Vector2i(key, index)] = damage
	show(content, key, index, damage)


## Põe o estrago na cena: a planta sai do MultiMesh (ou fica amassada), o resto parado entra e o
## tronco ou a pedra para de barrar quem anda se não sobrou nada em pé.
func show(content: WildsChunkContent, key: int, index: int, damage: WildsBreakables.Damage) -> void:
	var placed: Transform3D = content.base_transform(key, index)
	var plant: Vector2i = Vector2i(key, index)
	var coords: Vector2i = content.chunk().coords
	var world: Vector3 = content.chunk().origin() + placed.origin
	var shift: float = 0.0

	if placed.basis == WildsChunkContent.NOTHING.basis:
		return

	if ground_height.is_valid():
		shift = ground_height.call(world) - streamer.height_at(world.x, world.z)

	if _shows_by_damage.has(damage):
		_shows_by_damage[damage].call(content, plant, placed)

	content.remnants.shift_plant(plant, shift)
	placed = (
		lying_by_chunk[coords][plant]
		if damage == WildsBreakables.Damage.FELLED
		else left_standing(damage, placed)
	)
	content.set_base(key, index, placed, shift)


## Como a planta fica no MultiMesh: amassada, ou fora dele (o resto parado é outro nó).
static func left_standing(damage: WildsBreakables.Damage, placed: Transform3D) -> Transform3D:
	return (
		WildsFloraBreaker.flattened(placed)
		if damage == WildsBreakables.Damage.FLAT
		else WildsChunkContent.NOTHING
	)


func _show_stump(content: WildsChunkContent, plant: Vector2i, placed: Transform3D) -> void:
	var stump: Mesh = WildsFloraBreaker.stump(WildsFlora.kind_of(plant.x))

	content.remnants.add(plant, stump, placed * WildsFloraBreaker.stump_offset())


func _show_charred(content: WildsChunkContent, plant: Vector2i, placed: Transform3D) -> void:
	var bark: Mesh = WildsFloraBreaker.bark(WildsFlora.kind_of(plant.x))

	content.remnants.add(plant, bark, placed, true)


func _show_cut(content: WildsChunkContent, plant: Vector2i, placed: Transform3D) -> void:
	cuts_by_chunk[content.chunk().coords][plant].stand_in(content, plant, placed)


## Sem nada em pé, o tronco ou a pedra para de barrar quem anda.
func _show_gone(content: WildsChunkContent, _plant: Vector2i, placed: Transform3D) -> void:
	content.remove_obstacle_at(Vector2(placed.origin.x, placed.origin.z))
