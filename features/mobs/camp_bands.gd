class_name CampBands
extends RefCounted
## Who lives in the bandits' camps and fort (WildsPlace.Kind.CAMP and STRONGHOLD): as many bandits
## as the tents hold (the owner, 23/12: "ter mais bandidos, conforme a quantidade de barracas"), two
## to a tent, each pair in front of its own, and the leader with two guards at the door of his house
## (CampHouse), whose key he carries. These bands take the place of the ones CreatureWildSites draws
## at random inside those places; the post the bandits took keeps its own. Two to a tent and two
## guards are Claude's numbers, the owner did not pick them.

const TENTS: Array[int] = [WildsOutlawParts.Part.TENT_ROUND, WildsOutlawParts.Part.TENT_RIDGE]
const CAMPS: Array[WildsPlace.Kind] = [WildsPlace.Kind.CAMP, WildsPlace.Kind.STRONGHOLD]
const PER_TENT: int = 2
## The leader and his guards.
const LEADER_BAND: int = 3
## How far from the front of its tent or house the middle of a band is, how far apart its members
## are, and the clear ground it asks for (metres).
const DOORSTEP: float = 1.8
const SPREAD: float = 1.2
const CLEARANCE: float = 1.7


static func camps_among(places: Array[WildsPlace]) -> Array[WildsPlace]:
	return places.filter(
		func(place: WildsPlace) -> bool:
			return place.kind in CAMPS and place.layout is WildsOutlawLayout
	)


## The sites given, without the bandits drawn inside the camps, plus the bands of the camps.
static func settle(
	sites: Array[CreatureRings.Site], camps: Array[WildsPlace]
) -> Array[CreatureRings.Site]:
	var settled: Array[CreatureRings.Site] = sites.filter(
		func(site: CreatureRings.Site) -> bool:
			return site.species != Creature.Species.BANDIT or not camps.any(_holds.bind(site.spot))
	)

	for camp in camps:
		settled.append_array(bands_of(camp))

	return settled


static func bands_of(camp: WildsPlace) -> Array[CreatureRings.Site]:
	var layout: WildsOutlawLayout = camp.layout
	var bands: Array[CreatureRings.Site] = []

	for index in layout.houses.size():
		var part: int = layout.house_parts[index]

		if part in TENTS:
			bands.append(_band_at(layout, layout.houses[index], PER_TENT))
		elif CampHouse.PLAN_BY_PART.has(part):
			bands.append(_band_at(layout, layout.houses[index], LEADER_BAND))
			bands.back().has_leader = true

	return bands


static func _band_at(
	layout: WildsOutlawLayout, lot: WildsPlaceLot, count: int
) -> CreatureRings.Site:
	var step: Vector2 = lot.center + lot.facing * (lot.half.y + DOORSTEP)
	var spot: Vector2 = layout.free_spot(step, CLEARANCE)
	var band: CreatureRings.Site = CreatureRings.Site.new(
		Creature.Species.BANDIT, Vector3(spot.x, 0.0, spot.y)
	)

	band.headcount = count
	band.spread = SPREAD

	return band


static func _holds(camp: WildsPlace, spot: Vector3) -> bool:
	return camp.clear().has_point(Vector2(spot.x, spot.z))
