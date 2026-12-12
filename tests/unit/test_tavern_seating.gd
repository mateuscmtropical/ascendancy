extends GutTest
## Onde os fregueses da taverna sentam (TavernSeats): o quadril cai no móvel de verdade da planta
## (tools_src/tavern_layout.py, shop_props_food.py), virado para a mesa, na altura da banqueta e do
## palco, e a pose sentada sempre entra na chegada (TavernGuest).

const DAY_SECONDS: float = 1440.0


func test_every_seated_guest_hips_land_on_their_furniture_facing_target() -> void:
	var furniture: Array[Dictionary] = _layout_seats()

	for seat in TavernSeats.roster():
		if not String(seat["animation"]).begins_with("ual1/Sitting"):
			continue

		var forward: Vector3 = _forward_of(seat["facing"])
		var hips: Vector3 = seat["seat"] - forward * TavernSeats.SITTER_FORWARD
		var match_seat: Dictionary = _nearest_furniture(hips, furniture)
		var gap: float = Vector2(hips.x, hips.z).distance_to(
			Vector2(match_seat["at"].x, match_seat["at"].z)
		)
		var to_target: Vector3 = (match_seat["look"] - match_seat["at"]).normalized()

		assert_lt(gap, 0.15, "quadril fora do móvel em %s" % seat["group"])
		assert_lt(
			forward.angle_to(to_target), deg_to_rad(10.0), "virado errado em %s" % seat["group"]
		)


func test_arriving_guest_near_end_of_walk_still_snaps_to_seat_facing() -> void:
	var guest: TavernGuest = TavernGuest.new()

	guest.body_scene = TavernCrowd.BODY_SCENES[&"villager_female"]
	guest.path = PackedVector3Array([Vector3(0.0, 0.05, 0.0), Vector3(1.0, 0.05, 0.0)])
	guest.seat_facing = 0.0
	guest.seat_animation = TavernSeats.SITTING_IDLE
	add_child_autofree(guest)

	var span: float = guest.walk_span(DAY_SECONDS)
	var almost_there: float = TavernSchedule.SUNSET + guest.seated_at - span * 0.000005
	## Um passo depois da chegada: no instante exato o arredondamento ainda dá walked < 1.
	var arrived: float = TavernSchedule.SUNSET + guest.seated_at + span * 0.01

	guest.update(almost_there, DAY_SECONDS, true, 1.0)
	assert_eq(guest.phase(almost_there, DAY_SECONDS), TavernSchedule.Phase.ARRIVING)

	guest.update(arrived, DAY_SECONDS, true, 1.0)
	assert_eq(guest.phase(arrived, DAY_SECONDS), TavernSchedule.Phase.INSIDE)
	assert_almost_eq(absf(angle_difference(guest.rotation.y, guest.seat_facing)), 0.0, 0.001)


func test_bar_stool_and_stage_seats_match_furniture_height() -> void:
	var expected_bar_y: float = TavernSeats.FLOOR_Y + TavernSeats.BAR_STOOL_LIFT

	for seat in TavernSeats.roster():
		if seat["group"] == &"bar":
			assert_almost_eq(seat["seat"].y, expected_bar_y, 0.001)
		elif seat["group"] == TavernSeats.GROUP_STAGE:
			assert_almost_eq(seat["seat"].y, TavernSeats.STAGE_SEAT_Y, 0.001)


func test_bard_sits_on_the_stage_stool_facing_the_hall() -> void:
	var bard: Dictionary = TavernSeats.roster()[0]
	var forward: Vector3 = _forward_of(bard["facing"])
	var hips: Vector3 = bard["seat"] - forward * TavernSeats.SITTER_FORWARD

	assert_eq(bard["group"], TavernSeats.GROUP_STAGE)
	assert_eq(bard["animation"], TavernSeats.SITTING_TALKING)
	assert_almost_eq(hips.x, -1.1, 0.05)
	assert_almost_eq(hips.z, -13.2, 0.05)
	assert_gt(forward.z, 0.9, "menestrel virado para o salão")


func _forward_of(facing: float) -> Vector3:
	return Vector3(sin(facing), 0.0, cos(facing))


## Assentos reais da planta (tools_src/tavern_layout.py e shop_props_food.py) com alvo do olhar.
func _layout_seats() -> Array[Dictionary]:
	var r: float = TavernSeats.CHAIR_RADIUS
	var seats: Array[Dictionary] = [
		_furniture(-1.1, 13.2, 1.0, 4.0),
		_furniture(-0.2, 3.96, -3.0, 3.96),
		_furniture(-0.2, 7.8, -3.0, 7.8),
		_furniture(1.8, 11.95, 1.8, 13.5),
		_furniture(0.6, 12.35, 1.8, 13.5),
		_furniture(3.0, 12.35, 1.8, 13.5),
	]

	for table: Vector2 in [
		Vector2(2.23, 2.53), Vector2(2.23, 5.78), Vector2(5.48, 5.78), Vector2(4.8, 12.8)
	]:
		seats.append(_furniture(table.x + r, table.y, table.x, table.y))
		seats.append(_furniture(table.x - r, table.y, table.x, table.y))
		seats.append(_furniture(table.x, table.y + r, table.x, table.y))
		seats.append(_furniture(table.x, table.y - r, table.x, table.y))

	return seats


func _furniture(u: float, d: float, look_u: float, look_d: float) -> Dictionary:
	return {"at": Vector3(u, 0.0, -d), "look": Vector3(look_u, 0.0, -look_d)}


func _nearest_furniture(hips: Vector3, furniture: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = furniture[0]
	var best_gap: float = INF
	var hips_xz: Vector2 = Vector2(hips.x, hips.z)

	for item in furniture:
		var gap: float = hips_xz.distance_to(Vector2(item["at"].x, item["at"].z))

		if gap < best_gap:
			best_gap = gap
			best = item

	return best
