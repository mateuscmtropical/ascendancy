extends SceneTree
## Cost of assembling the real first-floor dungeons and advancing their own real boss scenes on CPU.
## Headless instrumentation only. Never writes repository assets, never loads or starts a Soundscape.
const FRAMES := 360
const WARM := 90

func _initialize() -> void:
	measure.call_deferred()

func clocks() -> Array:
	var f := FileAccess.open("/proc/self/stat",FileAccess.READ)
	if f == null:return [-1,-1]
	var s:=f.get_line()
	var xs:=s.substr(s.rfind(")") + 2).split(" ",false)
	return [xs[11].to_int(),xs[12].to_int()] if xs.size()>12 else [-1,-1]

func phase(id: String, tag: String, actor: Node3D, fight, record: Dictionary) -> void:
	var warm:=0
	for i in WARM:
		await process_frame
		if fight.is_fighting():warm+=1
	var samples:=PackedInt64Array()
	samples.resize(FRAMES)
	var armed:=0
	var from:Vector3=actor.global_position
	var nodes:=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var clock:=clocks()
	var start_tick:=Engine.get_physics_frames()
	var t:=Time.get_ticks_usec()
	for i in FRAMES:
		await process_frame
		var now:=Time.get_ticks_usec()
		samples[i]=now-t;t=now
		if fight.is_fighting():armed+=1
	var elapsed:=0
	for v in samples:elapsed+=v
	var endclock:=clocks()
	samples.sort()
	record[tag]={"frame_us_mean":float(elapsed)/FRAMES,"p50":samples[FRAMES/2],"p95":samples[ceili(FRAMES*.95)-1],"p99":samples[ceili(FRAMES*.99)-1],"max":samples[-1],"samples":FRAMES,"warm_fighting":warm,"frames_fighting":armed,"physics_ticks":Engine.get_physics_frames()-start_tick,"process_cpu_ticks":(endclock[0]-clock[0])+(endclock[1]-clock[1]),"nodes_start":nodes,"nodes_end":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),"start_pos":[from.x,from.y,from.z],"end_pos":[actor.global_position.x,actor.global_position.y,actor.global_position.z]}
	print("DUNGEON_PHASE ",id," ",tag," ",JSON.stringify(record[tag]))

func measure() -> void:
	# Dynamic loading after SceneTree setup so project autoload class instances resolve normally.
	var place_resource=load("res://world/wilds_place.gd")
	var factory=load("res://features/floor/dungeon.gd")
	var entries:Dictionary=load("res://world/dungeons/dungeon_catalog.gd").BY_BOSS
	var player_scene=load("res://features/player/player.tscn")
	var ids:Array=entries.keys()
	ids.sort()
	if OS.get_environment("DUNGEON_ORDER")=="reverse":ids.reverse()
	var one:=OS.get_environment("DUNGEON_ONLY")
	var results:Dictionary={}
	for idx in ids.size():
		var id:StringName=ids[idx]
		if not one.is_empty() and String(id)!=one:continue
		seed(41280+String(id).hash())
		var site=place_resource.new()
		site.boss_id=id
		var r:Dictionary={"order":idx}
		var t:=Time.get_ticks_usec()
		var stage=factory.make(site)
		r["factory_us"]=Time.get_ticks_usec()-t
		stage.position=Vector3(0,.06,0)
		t=Time.get_ticks_usec();root.add_child(stage);r["enter_tree_us"]=Time.get_ticks_usec()-t
		var arena:Vector3=stage.arena_center()
		# The real player's own locomotion alone is pinned; the boss, UI, animation and all other scripts run.
		# This reproducible target stands still. Do not interpret this as a trip through the open world.
		var actor=player_scene.instantiate()
		actor.position=arena+Vector3(195,1,0)
		root.add_child(actor)
		actor.set_physics_process(false);actor.is_input_enabled=false
		actor.get_node("PlayerCombat").vitals.god_mode=true
		t=Time.get_ticks_usec()
		var fight=stage.station_boss(actor)
		r["station_boss_us"]=Time.get_ticks_usec()-t
		r["arena"]=[arena.x,arena.y,arena.z]
		await phase(String(id),"fora",actor,fight,r)
		actor.global_position=arena+Vector3(3,.3,0)
		await phase(String(id),"arena",actor,fight,r)
		if r["fora"]["frames_fighting"]!=0 or r["arena"]["frames_fighting"]!=FRAMES:
			r["valid_stage_pair"]=false
		else:r["valid_stage_pair"]=true
		results[id]=r
		# Normal release (not inside a physics callback). Allow queued boss/UI descendants to drain.
		stage.queue_free();actor.queue_free()
		for i in 5:await process_frame
		print("DUNGEON_DONE ",id," ",JSON.stringify(r))
	var out:=FileAccess.open(OS.get_environment("DUNGEON_RESULT"),FileAccess.WRITE)
	if out==null:quit(3);return
	out.store_string(JSON.stringify(results));out.close();quit()
