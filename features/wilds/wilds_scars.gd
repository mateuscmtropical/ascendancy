class_name WildsScars
extends Node3D
## Deixa o mundo gerado ser cavado e queimado como o campo de ruínas da cidade. Fica no grupo
## `blast_ground` com a mesma cara de um BlastGround para a magia (dig_crater, scorch,
## keep_clear_of): onde a explosão cai, abre um chão de cratera (WildsScar) do tamanho do estrago e
## do fogo daquela energia, no lugar do chão dos pedaços, e passa a cratera e o queimado para ele.
## O chão dos pedaços some ali por furos no material compartilhado (cutout_rects de
## wilds_ground.gdshader) e a colisão dele afunda por baixo; pedaço que volta à cena recebe tudo de
## novo. Explosão que encosta num chão de cratera junta os dois num maior (com o estrago e o fogo
## de antes); chão sarado sai, e no máximo MAX_SCARS ficam vivos (falta lugar, sai o mais quieto).
## A grama alta (grass) lê o estrago de cada chão. Encostado na pegada de uma cena fixa (cidade,
## lavouras e campo de ruínas do hub, footprint_rects da WildsClearing) não abre chão de cratera.

## Quanto o chão de cratera passa do alcance do fogo da explosão: o fogo que se espalha morre
## antes de chegar na borda.
const FIRE_MARGIN: float = 8.0
const MAX_SIDE: float = 128.0
const MAX_SCARS: int = 6
## Tamanho do vetor cutout_rects em wilds_ground.gdshader.
const SHADER_CUTOUTS: int = 8
## O furo no chão dos pedaços fica um tico para dentro do chão de cratera: sem fresta na emenda.
const CUTOUT_INSET: float = 0.05
## Quanto a colisão dos pedaços afunda debaixo de um chão de cratera (abaixo de qualquer cratera).
const COLLISION_DROP: float = 12.0
const CELL: float = WildsChunk.CELL
const GROUND_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_ground.tres")

@export var streamer: WildsStreamer
## Grama alta do mundo gerado (null sem ela).
var grass: WildsGrass
## Detalhe miúdo próximo ao jogador (null sem ele).
var clutter: WildsNearClutter

## Quem fica de fora do queimado e do fogo (a conjuradora) e a folga em volta, como no BlastGround.
var keep_clear_of: Node3D
var keep_clear_radius: float = 0.0

var _scars: Array[WildsScar] = []
var _views: Dictionary[Vector2i, WildsChunkView] = {}
## Alturas da colisão de cada pedaço como ele veio, antes de afundar debaixo de algum chão.
var _original_collision: Dictionary[Vector2i, PackedFloat32Array] = {}


func _ready() -> void:
	add_to_group(&"blast_ground")
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(_on_chunk_unloaded)
	_update_cutouts()


func _exit_tree() -> void:
	GROUND_MATERIAL.set_shader_parameter(&"cutout_count", 0)


## Quadrado (cantos na grade de 2 m dos pedaços) que cobre a cratera, o queimado e o fogo de uma
## explosão com bola de fogo de raio fireball (ExplosionEffect.blast_radius_of) em center.
static func area_for(center: Vector3, fireball: float) -> Rect2:
	var reach: float = fireball * ExplosionSpell.FIRE_SHARE + FIRE_MARGIN
	var first: Vector2 = (Vector2(center.x, center.z) - Vector2.ONE * reach) / CELL
	var last: Vector2 = (Vector2(center.x, center.z) + Vector2.ONE * reach) / CELL
	var corner: Vector2 = first.floor() * CELL
	var size: Vector2 = last.ceil() * CELL - corner

	return Rect2(corner, Vector2.ONE * maxf(size.x, size.y))


## A explosão cava aqui: acha ou abre o chão de cratera do tamanho dela e cava nele.
func dig_crater(world_center: Vector3, radius: float, depth: float) -> void:
	var scar: WildsScar = _scar_for(world_center, radius / ExplosionSpell.CRATER_SHARE)

	if scar == null:
		return

	_pass_keep_clear(scar)
	scar.ground.dig_crater(world_center, radius, depth)
	scar.conform_flora_soon()


func scorch(world_center: Vector3, radius: float, amount: float) -> void:
	var scar: WildsScar = _scar_at(world_center)

	if scar == null:
		return

	_pass_keep_clear(scar)
	scar.ground.scorch(world_center, radius, amount)
	scar.conform_flora_soon()


func scars() -> Array[WildsScar]:
	return _scars


## Os furos que o chão dos pedaços tem agora (x mínimo, z mínimo, x máximo, z máximo).
func cutouts() -> PackedVector4Array:
	var rects: PackedVector4Array = PackedVector4Array()

	for scar in _scars:
		var inner: Rect2 = scar.rect.grow(-CUTOUT_INSET)

		rects.append(Vector4(inner.position.x, inner.position.y, inner.end.x, inner.end.y))

	return rects


## Chão de cratera que já cobre a explosão inteira, um novo juntando os que ela encosta, ou null
## (sem chão dos pedaços embaixo, ou um chão fixo como o do campo de ruínas já cuida dali).
func _scar_for(center: Vector3, fireball: float) -> WildsScar:
	var needed: Rect2 = area_for(center, fireball)
	var touched: Array[WildsScar] = _scars_touching(needed)
	var merged: Rect2 = _square_around(touched, needed)
	var scar: WildsScar

	if _is_fixed_ground_at(center):
		return null

	if touched.size() == 1 and touched[0].rect.encloses(_ignition_area(center, fireball)):
		return touched[0]

	if merged.size.x > MAX_SIDE or _touches_fixed_scene(merged):
		return _scar_at(center)

	scar = WildsScar.create(merged, _views)

	if scar == null:
		return _scar_at(center)

	# ponytail: o quadrado juntado pode pegar só parte de um terceiro chão; o estrago dele fora
	# do quadrado se perde. Raro (explosões fortes coladas); resolver crescendo até fechar.
	_open_scar(scar, _scars_touching(merged))

	return scar


## Onde a explosão acende o fogo (sem a folga para ele se espalhar): cabendo num chão que já
## existe, a explosão usa esse chão.
func _ignition_area(center: Vector3, fireball: float) -> Rect2:
	var reach: float = fireball * ExplosionSpell.FIRE_SHARE

	return Rect2(center.x - reach, center.z - reach, reach * 2.0, reach * 2.0)


## Quadrado que contém needed e os chões que ele encosta (e os que o quadrado maior encostar).
func _square_around(touched: Array[WildsScar], needed: Rect2) -> Rect2:
	var bounds: Rect2 = needed

	for scar in touched:
		bounds = bounds.merge(scar.rect)

	return Rect2(bounds.position, Vector2.ONE * maxf(bounds.size.x, bounds.size.y))


func _open_scar(scar: WildsScar, replaced: Array[WildsScar]) -> void:
	add_child(scar)

	for old in replaced:
		scar.ground.adopt_damage(old.ground)
		scar.fire.adopt_fire(old.fire)
		_close_scar(old)

	_scars.append(scar)

	if grass:
		grass.lay_on_ground(scar.rect, scar.ground)

	if clutter:
		clutter.exclude_scar(scar.rect)

	scar.last_damage_msec = Time.get_ticks_msec()
	scar.healed.connect(_close_scar, CONNECT_DEFERRED)
	_make_room(scar)
	_update_cutouts()
	_sink_collision_under(scar.rect)

	for coords in _chunks_under(scar.rect):
		scar.track_flora(_views[coords])


## Tira o chão de cratera (sarou, foi juntado num maior ou cedeu o lugar): as plantas, a colisão
## e o chão dos pedaços voltam.
func _close_scar(scar: WildsScar) -> void:
	_scars.erase(scar)

	if grass:
		grass.lift_off_ground(scar.rect)

	if clutter:
		clutter.restore_scar(scar.rect)

	scar.restore_flora()
	scar.fire.restore()
	remove_child(scar)
	scar.queue_free()
	_update_cutouts()
	_sink_collision_under(scar.rect)


## Passou do teto: sai o chão que levou estrago há mais tempo (nunca o que acabou de abrir).
func _make_room(opened: WildsScar) -> void:
	var quietest: WildsScar = _scars[0]

	if _scars.size() <= MAX_SCARS:
		return

	for scar in _scars:
		if scar != opened and scar.last_damage_msec < quietest.last_damage_msec:
			quietest = scar

	_close_scar(quietest)


func _scars_touching(area: Rect2) -> Array[WildsScar]:
	var touching: Array[WildsScar] = []

	for scar in _scars:
		if scar.rect.intersects(area):
			touching.append(scar)

	return touching


func _scar_at(world_point: Vector3) -> WildsScar:
	for scar in _scars:
		if scar.rect.has_point(Vector2(world_point.x, world_point.z)):
			return scar

	return null


func _touches_fixed_scene(area: Rect2) -> bool:
	var clearing: WildsClearing = streamer.terrain.clearing

	for footprint in clearing.footprint_rects if clearing else []:
		if footprint.intersects(area):
			return true

	return false


func _is_fixed_ground_at(world_point: Vector3) -> bool:
	for ground in get_tree().get_nodes_in_group(&"blast_ground"):
		if ground is BlastGround and ground.covers(world_point):
			return true

	return false


func _pass_keep_clear(scar: WildsScar) -> void:
	scar.ground.keep_clear_of = keep_clear_of
	scar.ground.keep_clear_radius = keep_clear_radius
	scar.fire.keep_clear_of = keep_clear_of
	scar.fire.keep_clear_radius = keep_clear_radius


func _update_cutouts() -> void:
	var rects: PackedVector4Array = cutouts()

	GROUND_MATERIAL.set_shader_parameter(&"cutout_count", rects.size())
	rects.resize(SHADER_CUTOUTS)
	GROUND_MATERIAL.set_shader_parameter(&"cutout_rects", rects)


## Refaz a colisão dos pedaços carregados que area toca: a original, afundada debaixo de cada
## chão de cratera vivo.
func _sink_collision_under(area: Rect2) -> void:
	for coords in _chunks_under(area):
		_resink_chunk(_views[coords])


func _resink_chunk(view: WildsChunkView) -> void:
	var coords: Vector2i = view.chunk.coords

	if not _original_collision.has(coords):
		_original_collision[coords] = view.chunk.collision_heights.duplicate()

	view.chunk.collision_heights = _original_collision[coords].duplicate()

	for scar in _scars:
		_sink_samples(view.chunk, scar.rect)

	view.refresh_collision()


## Afunda as amostras da colisão do pedaço que ficam por dentro de area (a fileira da borda fica,
## igual à borda do chão de cratera).
func _sink_samples(chunk: WildsChunk, area: Rect2) -> void:
	var samples: int = WildsChunk.COLLISION_SAMPLES
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE
	var first: Vector2i = Vector2i((area.position - corner).floor()).clampi(0, samples - 1)
	var last: Vector2i = Vector2i((area.end - corner).ceil()).clampi(0, samples - 1)
	var span: Vector2i = last - first + Vector2i.ONE

	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		var sample: Vector2i = first + Vector2i(offset % span.x, offset / span.x)
		var world: Vector2 = corner + Vector2(sample)
		var is_inside: bool = (
			world.x > area.position.x
			and world.y > area.position.y
			and world.x < area.end.x
			and world.y < area.end.y
		)

		if is_inside:
			chunk.collision_heights[sample.y * samples + sample.x] -= COLLISION_DROP


func _chunks_under(area: Rect2) -> Array[Vector2i]:
	var under: Array[Vector2i] = []

	for coords in _views:
		if _views[coords].chunk.area().intersects(area):
			under.append(coords)

	return under


func _on_chunk_loaded(chunk: WildsChunk, view: WildsChunkView) -> void:
	var touching: Array[WildsScar] = _scars_touching(chunk.area())

	_views[chunk.coords] = view
	_original_collision.erase(chunk.coords)

	if touching.is_empty():
		return

	_resink_chunk(view)

	for scar in touching:
		scar.track_flora(view)


func _on_chunk_unloaded(coords: Vector2i) -> void:
	_views.erase(coords)
	_original_collision.erase(coords)

	for scar in _scars:
		scar.forget_flora(coords)
