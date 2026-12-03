"""Temporary: wraps functions so the time spent in each is summed per second (reverted with git checkout)."""
import io
import re
import sys

R = sys.argv[1].rstrip("/") + "/"
TARGETS = [
    ("features/combat/explosion_spell.gd", "release"),
    ("features/combat/explosion_spell.gd", "_prepare_ground"),
    ("features/combat/explosion_spell.gd", "_foresee"),
    ("features/combat/explosion_spell.gd", "_play_boom"),
    ("features/combat/explosion_spell.gd", "_scorch_pieces"),
    ("features/combat/explosion_spell.gd", "aim_point"),
    ("features/destruction/explosion_effect.gd", "play_strike"),
    ("features/destruction/explosion_effect.gd", "play_blast"),
    ("features/destruction/explosion_effect.gd", "burn_grass"),
    ("features/destruction/mushroom_cloud.gd", "play"),
    ("features/destruction/blast_wind.gd", "_pass_by"),
    ("features/wilds/wilds_scars.gd", "prepare_blast"),
    ("features/wilds/wilds_scars.gd", "dig_crater"),
    ("features/wilds/wilds_scars.gd", "scorch"),
    ("features/wilds/wilds_scars.gd", "_scar_for"),
    ("features/wilds/wilds_scars.gd", "ignite"),
    ("features/wilds/wilds_breakables.gd", "_hit_tree"),
    ("features/wilds/wilds_breakables.gd", "_hit_shrub"),
    ("features/wilds/wilds_breakables.gd", "_hit_stone"),
    ("features/wilds/wilds_breakables.gd", "_set_damage"),
    ("features/wilds/wilds_breakables.gd", "_show_damage"),
    ("features/wilds/wilds_breakables.gd", "_contents_near"),
    ("features/wilds/wilds_breakables.gd", "_sweep"),
    ("features/wilds/wilds_flora_debris.gd", "throw"),
    ("features/wilds/wilds_chunk_content.gd", "set_base"),
    ("features/wilds/wilds_chunk_content.gd", "drop"),
    ("features/wilds/wilds_chunk_content.gd", "place"),
    ("features/player/hand_charge.gd", "_process"),
    ("features/player/hand_glow.gd", "_process"),
    ("features/destruction/breakable_piece.gd", "break_free"),
    ("features/sky/storm.gd", "_strike"),
    ("features/wilds/wilds_spell_marks.gd", "take_world_impact"),
    ("features/audio/cleave_hearing.gd", "_process"),
    ("features/audio/explosion_hearing.gd", "_process"),
    ("features/audio/soundscape.gd", "_process"),
    ("features/audio/water_voices.gd", "_process"),
    ("features/combat/spell_grade.gd", "_process"),
    ("features/destruction/blast_wind.gd", "_process"),
    ("features/destruction/grass_fire_ring.gd", "_process"),
    ("features/hub/hub.gd", "_process"),
    ("features/hub/walking_npc.gd", "_process"),
    ("features/life/bird_flock.gd", "_process"),
    ("features/life/butterfly_swarm.gd", "_process"),
    ("features/life/leaf_fall.gd", "_process"),
    ("features/life/world_life.gd", "_process"),
    ("features/player/character_model.gd", "_process"),
    ("features/player/face_animator.gd", "_process"),
    ("features/player/grass_pusher.gd", "_process"),
    ("features/player/player_controller.gd", "_process"),
    ("features/sky/day_night_cycle.gd", "_process"),
    ("features/wilds/air_motes.gd", "_process"),
    ("features/wilds/wilds_horizon.gd", "_process"),
    ("features/wilds/wilds_debris_ground.gd", "_physics_process"),
    ("features/destruction/restorable_structure.gd", "_physics_process"),
    ("features/combat/fireball.gd", "_physics_process"),
    ("features/combat/cleave_spell.gd", "_physics_process"),
    ("features/combat/fireball_spell.gd", "_physics_process"),
    ("features/mobs/boitata_lair.gd", "_physics_process"),
    ("features/hub/walking_npc.gd", "_physics_process"),
    ("features/hub/carriage.gd", "_physics_process"),
    ("features/audio/footstep_player.gd", "_physics_process"),
    ("features/player/spell_caster.gd", "_physics_process"),
    ("features/mobs/mula_mount.gd", "_physics_process"),
    ("features/destruction/breakable_piece.gd", "_on_body_entered"),
    ("features/destruction/blast_ground.gd", "adopt_damage"),
    ("features/destruction/blast_ground.gd", "_ready"),
    ("features/destruction/fire_grid.gd", "adopt_fire"),
    ("features/destruction/fire_grid.gd", "_ready"),
    ("features/wilds/wilds_scars.gd", "_close_scar"),
    ("features/wilds/wilds_scars.gd", "_update_cutouts"),
    ("features/wilds/wilds_scar.gd", "restore_flora"),
    ("features/wilds/wilds_scar.gd", "_ready"),
    ("features/wilds/wilds_grass.gd", "lay_on_ground"),
    ("features/wilds/wilds_grass.gd", "lift_off_ground"),
    ("features/wilds/wilds_near_clutter.gd", "exclude_scar"),
    ("features/wilds/wilds_near_clutter.gd", "restore_scar"),
    ("features/wilds/wilds_breakables.gd", "_hit_standing"),
    ("features/wilds/wilds_breakables.gd", "_burn_plants"),
    ("features/wilds/wilds_breakables.gd", "_clear_away"),
    ("features/wilds/wilds_breakables.gd", "foresee_world_impact"),
    ("features/wilds/wilds_chunk_content.gd", "take_out"),
    ("features/wilds/wilds_chunk_content.gd", "finish_falls"),
    ("features/wilds/wilds_breakables.gd", "_break_outward"),
    ("features/wilds/wilds_flora_debris.gd", "throw_tree"),
    ("features/wilds/wilds_flora_debris.gd", "drop_fruit"),
    ("features/wilds/wilds_flora_debris.gd", "keep_burning"),
    ("features/wilds/wilds_tree_falls.gd", "start"),
    ("features/wilds/wilds_scars.gd", "_on_placed"),
    ("features/wilds/wilds_scars.gd", "_place_scar"),
    ("features/wilds/wilds_scars.gd", "_settle_chunk"),
    ("features/wilds/wilds_scars.gd", "_track_chunk_flora"),
    ("features/wilds/wilds_scars.gd", "_light_fire"),
    ("features/destruction/blast_ground_body.gd", "follow"),
    ("features/player/player_controller.gd", "_physics_process"),
    ("features/player/player_camera.gd", "_process"),
    ("features/wilds/wilds_scar_flora.gd", "conform_part"),
    ("features/wilds/wilds_scar_flora.gd", "burn_near"),
    ("features/wilds/wilds_grass.gd", "_start_tile"),
    ("features/wilds/wilds_grass.gd", "_plant_grown_tile"),
    ("features/wilds/wilds_grass.gd", "_refresh_materials"),
    ("features/wilds/wilds_breakables.gd", "_process"),
    ("features/wilds/wilds_scars.gd", "_process"),
    ("features/wilds/wilds_tree_falls.gd", "_process"),
    ("features/destruction/fire_grid.gd", "_process"),
    ("features/wilds/wilds_chunk_content.gd", "_upload_dirty_groups"),
    ("features/wilds/wilds_streamer.gd", "_process"),
    ("features/wilds/wilds_far_trees.gd", "_process"),
    ("features/wilds/wilds_grass.gd", "_process"),
    ("features/wilds/wilds_near_clutter.gd", "_process"),
    ("features/wilds/wilds_fauna_keeper.gd", "_process"),
    ("features/wilds/wilds_fauna_keeper.gd", "_physics_process"),
    ("features/destruction/mushroom_cloud.gd", "_process"),
    ("features/destruction/blast_ground.gd", "_process"),
    ("features/sky/storm.gd", "_process"),
    ("features/combat/explosion_spell.gd", "_physics_process"),
    ("features/combat/explosion_spell.gd", "_blast"),
    ("features/wilds/wilds_falling_group.gd", "upload"),
    ("features/wilds/wilds_chunk_content.gd", "set_solid"),
    ("features/wilds/wilds_chunk_view.gd", "set_solid"),
    ("features/wilds/wilds_chunk_content.gd", "remove_obstacle_at"),
    ("features/wilds/wilds_breakables.gd", "_fell_tree"),
]
HELPER = r'''

static func _prof_add(label: String, started: int) -> void:
	var book: Dictionary = Engine.get_meta(&"prof", {})
	var second: int = Time.get_ticks_msec() / 1000
	var spent: int = Time.get_ticks_usec() - started

	if book.get("second", -1) != second:
		if not book.is_empty():
			var keys: Array = book.keys().filter(func(key: String) -> bool: return key != "second" and book[key] > 6000)
			keys.sort_custom(func(a: String, b: String) -> bool: return book[a] > book[b])
			Engine.get_meta(&"prof_log").append(str("BENCH PROF ", book["second"], " ms: ", ", ".join(keys.map(func(key: String) -> String: return "%s %d" % [key, book[key] / 1000]))))
		Engine.get_meta(&"prof_log").append(str("BENCH MON ", second, " process ", snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1), " physics ", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1), " active ", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), " pairs ", Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " setup ", snappedf(RenderingServer.get_frame_setup_time_cpu(), 0.1), " fps ", Engine.get_frames_per_second()))
		book = {"second": second}

	var frame: Dictionary = Engine.get_meta(&"prof_frame", {})
	var number: int = Engine.get_process_frames()

	if frame.get("number", -1) != number:
		if not frame.is_empty() and Time.get_ticks_usec() - frame["at"] > 20000:
			var slow: Array = frame.keys().filter(func(key: String) -> bool: return key != "number" and key != "at" and frame[key] > 700)
			Engine.get_meta(&"prof_log").append(str("BENCH SLOW ", (Time.get_ticks_usec() - frame["at"]) / 1000, " ms: ", ", ".join(slow.map(func(key: String) -> String: return "%s %.1f" % [key, frame[key] / 1000.0]))))
		frame = {"number": number, "at": Time.get_ticks_usec()}

	frame[label] = frame.get(label, 0) + spent
	Engine.set_meta(&"prof_frame", frame)
	book[label] = book.get(label, 0) + spent
	book[label + " MAX"] = maxi(book.get(label + " MAX", 0), spent)
	Engine.set_meta(&"prof", book)
'''
seen = {}

# Measuring the same function twice would declare its wrapper twice.
for path, name in dict.fromkeys(TARGETS):
    try:
        text = seen.get(path) or io.open(R + path, encoding="utf-8", newline="").read().replace("\r\n", "\n")
    except FileNotFoundError:
        print("no file", path)
        continue

    match = re.search(r"^func %s\((.*?)\)( -> \w+)?:\n" % name, text, re.M)

    if not match:
        print("no", path, name)
        continue

    arguments = ", ".join(part.split(":")[0].strip() for part in match.group(1).split(",") if part.strip())
    label = path.split("/")[-1][:-3] + "." + name
    inner = "_prof_inner_" + path.split("/")[-1][:-3] + name
    kind = (match.group(2) or " -> void").replace(" -> ", "")
    keep = "" if kind == "void" else "var _r: %s = " % kind
    back = "" if kind == "void" else "\treturn _r\n"
    head = "func %s(%s)%s:\n" % ("%s", match.group(1), match.group(2) or "")
    wrapper = (head % name) + "\tvar _t0: int = Time.get_ticks_usec()\n\t" + keep + "%s(%s)\n" % (inner, arguments)
    wrapper += "\t_prof_add(\"%s\", _t0)\n" % label + back + "\n\n" + (head % inner)
    text = text[:match.start()] + wrapper + text[match.end():]

    if "_prof_add(label" not in text:
        text = text.rstrip("\n") + "\n" + HELPER

    seen[path] = text

for path, text in seen.items():
    io.open(R + path, "w", encoding="utf-8", newline="").write(text)

print("instrumented", len(seen))
