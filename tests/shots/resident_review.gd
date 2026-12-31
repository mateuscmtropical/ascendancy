extends Node3D
## Grupos pequenos na mesma luz. Usa o mesmo roteiro para os dois lados do filme.

const WALKER := preload("res://features/hub/walking_npc.tscn")
const GROUPS := [
	["street", "road", "carter"],
	["guest", "bard"],
	["welcome", "offer", "village"],
	["guard", "anchor", "holdfast"],
	["glass", "worker", "market"],
	["spire", "field"],
	["hop"],
	["couple_him", "couple_her"]
]
const CLIPS := {
	"street": &"ual1/Walk",
	"road": &"ual1/Walk",
	"carter": &"ual2/Idle_FoldArms",
	"village": &"ual1/Idle_Talking",
	"guest": &"ual1/Sitting_Idle",
	"worker": &"ual2/TreeChopping",
	"field": &"ual2/TreeChopping",
	"hop": &"combat/Saci_Hop",
	"couple_him": &"combat/Couple_Embrace",
	"couple_her": &"combat/Couple_Lean",
}


func _ready() -> void:
	seed(991)
	_run.call_deferred()


func _run() -> void:
	for group: Array in GROUPS:
		var actors := Node3D.new()
		add_child(actors)
		var pair := group.has("couple_him")
		var center := Vector3.UP * (1.08 if pair else 1.36)
		var distance := 1.78 if pair else 3.0
		if group.has("hop"):
			center.y = 0.88
		if group.has("guest"):
			center.y = 1.07
		$Camera.look_at_from_position(center + Vector3(0.32, 0.09, distance), center)
		for index in group.size():
			var role: String = group[index]
			var who := WALKER.instantiate() as WalkingNpc
			var body := role if pair else ("villager_male" if index % 2 == 0 else "villager_female")
			if role == "hop":
				body = "saci"
				who.body_scale = 0.78
				who.walk_animation = CLIPS[role]
			who.name = role
			who.position.x = (index - (group.size() - 1) * 0.5) * (0.47 if pair else 1.14)
			who.body_scene = load("res://art/characters/%s.gltf" % body)
			who.activity = WalkingNpc.Activity.STAND
			who.idle_animation = CLIPS.get(role, &"ual1/Idle")
			if "manner" in who and role not in ["welcome", "offer"]:
				who.set("manner", StringName(role))
			actors.add_child(who)
			var model := who.model()
			for cull in model.find_children("*", "VisibleOnScreenEnabler3D", false, false):
				cull.free()
			model.process_mode = Node.PROCESS_MODE_INHERIT
			if role in ["guest", "bard"]:
				var hold := TavernLute.LAP_POSE if role == "guest" else BandstandBard.STANDING_POSE
				TavernLute.equip(model, hold).set_playing(true)
			if model.skeleton().find_bone(&"neck_01") < 0:
				push_error("Sem pescoço em " + body)
			print("PROBE ", role, " ", model.current_animation())
		for frame in 500:
			if frame == 45 and group.has("welcome"):
				for role in ["welcome", "offer"]:
					var npc := actors.get_node(role)
					if npc.has_method("greet"):
						npc.call("greet", StringName(role))
			await get_tree().physics_frame
		actors.queue_free()
	print("RESIDENTS COMPLETE")
	get_tree().quit()
