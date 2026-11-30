class_name WorldActionShots
extends RefCounted
## Full 54-shot table (181.4 s) for "Hearth and Steel" v2, split across A-E (<400 lines each).


static func all_shots() -> Array[Dictionary]:
	var combined: Array[Dictionary] = []

	combined.append_array(WorldActionShotsA.SHOTS)
	combined.append_array(WorldActionShotsB.SHOTS)
	combined.append_array(WorldActionShotsC.SHOTS)
	combined.append_array(WorldActionShotsD.SHOTS)
	combined.append_array(WorldActionShotsE.SHOTS)

	return combined
