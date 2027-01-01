class_name KnightModel
extends Node3D
## Corpo do Cavaleiro renegado (boss_2): a armadura de art/bosses/forsworn_knight.glb sobre o
## esqueleto do herói, com as armas dele (KnightArms) e a capa de pregas
## (CapeDrape). Começa com duas adagas e, no clipe da troca (DRAW_CLIP), guarda as duas e puxa a
## espada grande das costas (dono, 21/12). Os golpes têm o nome do BossCatalog e são clipes só dele
## (tools_src/boss_knight_moves.py); guarda e passo mudam com a arma. Os olhos brilham azul e o
## poder que corre nas fendas das placas e na lâmina vem nos .glb (PowerWisps); nas mãos dele as
## adagas têm raio e a espada, fogo (KnightPower; dono, 01/01). Na última fase (kindle) tudo acende
## na força da fúria, o azul vira roxo, o corpo solta fogo (KnightRage) e cada arma tem os dois.

## Uma arma chegou às mãos no meio de um golpe ou da troca de fase.
signal drew(weapon: StringName)

## Guard and walk with the daggers (tools_src/bake_knight_stride.gd).
const STRIDE: AnimationLibrary = preload("res://art/animations/knight_stride.res")
const MOVES: AnimationLibrary = preload("res://art/animations/boss_knight.glb")
## A corrida das duas armas, a investida e o que emenda nela, feitas de clipes prontos
## (tools_src/knight_rush.py; dono, 28/12: a corrida e os golpes seguem a luta que ele mandou).
const RUSH: AnimationLibrary = preload("res://art/animations/knight_rush.glb")
## The blows of the daggers made out of the sword combos of Quaternius (tools_src/knight_fangs.py):
## they take the place of the ones of the same name, with what runs into them.
const FANGS: AnimationLibrary = preload("res://art/animations/knight_fangs.glb")
## All he does with the great sword, out of the sword clips of Quaternius
## (tools_src/knight_greatsword.py): deep, tall and never two alike, as the knights the owner gave
## for models. The feet of its blows take their own steps.
const GREAT_SWORD: AnimationLibrary = preload("res://art/animations/knight_greatsword.glb")
## The string of blows of his berserk (tools_src/knight_storm.py; KnightStormMoves), made in the
## same way.
const STORM: AnimationLibrary = preload("res://art/animations/knight_storm.glb")
## Of two clips with the same name, the one that plays is of the first of these.
const SOURCES: Array[AnimationLibrary] = [STORM, GREAT_SWORD, FANGS, RUSH, STRIDE, MOVES]
## The ones in which he goes all the way round on his feet.
const TURNING_CLIPS: Array[StringName] = [&"wide_spin", &"storm_onset"]
## What the Boss asks for while he waits and when he is woken.
const WAITING: StringName = &"Waiting"
const RISE: StringName = &"Rise"
## Por arma, o clipe que o CreatureBody e o Boss pedem -> o que toca; os que faltam são os do nome.
const CLIPS_BY_WEAPON: Dictionary[StringName, Dictionary] = {
	KnightArms.SWORD:
	{
		&"Idle": &"Sword_Idle",
		&"Walk": &"Sword_Walk",
		&"Run": &"Sword_Run",
		WAITING: &"Waiting",
		RISE: &"Rise",
		&"Broken": &"Broken",
	},
	KnightArms.DAGGERS:
	{
		&"Idle": &"Dagger_Idle",
		&"Walk": &"Dagger_Walk",
		&"Run": &"Dagger_Run",
		WAITING: &"Dagger_Waiting",
		RISE: &"Dagger_Rise",
		&"Broken": &"Dagger_Broken",
	},
}
const SWORD: PackedScene = preload("res://art/weapons/espada_renegada.glb")
## His own, off the forge of the great sword (owner, 2026-12-29: "a adaga do cavaleiro poderia ser
## no mesmo estilo dele"); made at his size.
const DAGGER: PackedScene = preload("res://art/weapons/adaga_renegada.glb")
## O corpo dá a volta inteira entre estes segundos dos clipes de giro.
const SPIN_SECONDS: Dictionary[StringName, Vector2] = {
	&"whirling_fangs": Vector2(0.65, 1.28),
}
## Lying in the air he goes round twice, a turn for each cut.
const TURNS: Dictionary[StringName, float] = {&"whirling_fangs": 2.0}
const DRAW_CLIP: StringName = &"Draw_Sword"
## Seated on his throne with the great sword across his knees, and how he leaves it: the sword goes
## to his back and the daggers come out (tools_src/knight_throne.py).
const SEATED_CLIP: StringName = &"Throne"
const LEAVING_CLIP: StringName = &"Throne_Rise"
## Clipes em que ele troca de arma: a que entra, e quando uma sai das mãos e a outra entra (os
## quadros em tools_src/knight_dagger_moves.py e knight_sword_moves.py).
const SWAP_WEAPONS: Dictionary[StringName, StringName] = {
	DRAW_CLIP: KnightArms.SWORD,
	LEAVING_CLIP: KnightArms.DAGGERS,
	&"drawn_judgement": KnightArms.SWORD,
	&"drawn_fangs": KnightArms.DAGGERS,
}
const SWAP_SECONDS: Dictionary[StringName, Vector2] = {
	DRAW_CLIP: Vector2(0.9, 1.4),
	LEAVING_CLIP: Vector2(37.0 / 30.0, 49.0 / 30.0),
	&"drawn_judgement": Vector2(8.0 / 30.0, 0.5),
	&"drawn_fangs": Vector2(8.0 / 30.0, 0.5),
}
const EYES_MATERIAL: String = "M_KnightEyes"
const GLOW_COLOR: Color = Color(0.3, 0.65, 1.0)
## Os olhos, as faíscas e a luz da lâmina na fúria.
const FURY_COLOR: Color = Color(0.68, 0.26, 1.0)
const CALM_GLOW: float = 2.0
const KINDLED_GLOW: float = 7.0
const KINDLE_SECONDS: float = 0.6
const LIGHT_ENERGY: float = 1.6
const SPARKS: int = 28
## He holds the great sword up for this long before it is let fall, and there it gleams.
const GLEAM_AHEAD: float = 0.42

## How high the leap of now has him (m).
var risen: float = 0.0

var _eyes: StandardMaterial3D
var _light: OmniLight3D = OmniLight3D.new()
var _sparks: CPUParticles3D = CPUParticles3D.new()
var _rage: KnightRage = KnightRage.new()
var _arms: KnightArms
var _wake: KnightWake
var _flash: KnightFangFlash = KnightFangFlash.new(KnightArms.FANG_COLORS)
var _flare: KnightSwordFlare
var _storm: KnightStormWake
var _sword: Node3D = SWORD.instantiate()
var _is_cutting: bool = false
## He waits on a throne: his clip of rising is the one that leaves it.
var _has_throne: bool = false
## The clip and where it was on the last frame.
var _clip: StringName = &""
var _seconds: float = 0.0
## A arma que a troca de agora põe nas mãos.
var _drawing: StringName = KnightArms.DAGGERS

@onready var _body: Node3D = $Body
@onready var _animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	var skeleton: Skeleton3D = _body.get_node(CharacterModel.SKELETON_PATH)

	_add_clips()
	_arms = KnightArms.new(skeleton, self, _sword, [DAGGER.instantiate(), DAGGER.instantiate()])
	arm(KnightArms.DAGGERS)
	ApparelSway.attach(skeleton, skeleton, ApparelSway.KNIGHT_PADDING)
	ApparelSway.attach(skeleton, skeleton, 0.0, ApparelSway.PLUME_PREFIX)
	_eyes = _own_material(_body, EYES_MATERIAL)
	_glow(_eyes, GLOW_COLOR, CALM_GLOW)
	_add_sparks(_sword)
	add_child(_rage)
	_wake = KnightWake.new(_animation_player)
	_wake.falls_on = _under.bind(_sword.find_child(WeaponHands.BLADE_TIP_MARKER, true, false))
	add_child(_wake)
	add_child(_flash)
	_flare = KnightSwordFlare.new(_sword)
	add_child(_flare)
	_storm = KnightStormWake.new(self, skeleton, _sword, KnightWake.MARK_COLOR)
	add_child(_storm)
	_animation_player.play(&"Idle")


## O giro: o clipe guarda a pose com as lâminas esticadas e o corpo todo roda por cima dela. Na
## troca, cada arma muda de lugar quando a mão chega nela.
func _process(delta: float) -> void:
	var clip: StringName = _animation_player.current_animation
	var seconds: float = _animation_player.current_animation_position if clip != &"" else 0.0
	var before: float = _seconds if clip == _clip else 0.0
	var spin: Vector2 = SPIN_SECONDS.get(clip, Vector2.ZERO)

	_arms.stream(_wake.is_streaming(), delta)
	_arms.cut(_is_cutting or _wake.is_wheeling())
	_flash_blades(clip, before, seconds)
	_storm.follow(clip, before, seconds, delta)

	if clip != _clip and clip in CreatureBody.DEATH_CLIPS:
		_arms.put_out()

	_clip = clip
	_seconds = seconds
	_flare.follow(
		_arms.in_hand == KnightArms.SWORD,
		_is_cutting or _wake.is_wheeling(),
		global_position.y - risen,
		delta
	)
	_body.rotation.y = 0.0

	if spin != Vector2.ZERO:
		_body.rotation.y = TAU * TURNS.get(clip, 1.0) * smoothstep(spin.x, spin.y, seconds)

	if _has_throne and clip == RISE:
		clip = LEAVING_CLIP

	if SWAP_WEAPONS.has(clip):
		_drawing = SWAP_WEAPONS[clip]
		_change_arms(_drawing, SWAP_SECONDS[clip], seconds)
	elif _arms.in_hand == &"":
		# a luta acabou no meio da troca: ele não espera de mãos vazias
		arm(_drawing)


## The blades bite the air at each strike of the blow he is in; the great sword gleams over his
## head before it is let fall.
func _flash_blades(clip: StringName, before: float, seconds: float) -> void:
	var fangs: PackedVector3Array = _arms.fangs()
	var move: Dictionary = KnightMoves.MOVES.get(clip, {})

	for strike: Vector4 in move.get("strikes", []):
		var is_last: bool = strike == move["strikes"][-1]

		if KnightWake.passes(strike.x, before, seconds):
			if fangs.is_empty():
				_flare.bite()
			else:
				_flash.strike(fangs, global_position.y - risen)

		if is_last and move.get("slams", false) and _arms.in_hand == KnightArms.SWORD:
			if KnightWake.passes(strike.x - GLEAM_AHEAD, before, seconds):
				_flare.gleam()

	_flash.watch(fangs)


## The floor under the point of the great sword.
func _under(tip: Node3D) -> Vector3:
	return Vector3(tip.global_position.x, global_position.y - risen, tip.global_position.z)


## Põe a arma nas mãos (KnightArms), com a guarda, o passo e as quedas dela.
func arm(weapon: StringName) -> void:
	if _arms.in_hand == weapon:
		return

	# Se a morte interrompeu a troca, ele cai com a arma na mão e o poder apagado.
	_arms.take(weapon, _animation_player.current_animation not in CreatureBody.DEATH_CLIPS)

	for clip: StringName in CLIPS_BY_WEAPON[weapon]:
		# the daggers come out before he is done with leaving the throne
		if not (_has_throne and clip == RISE):
			_put_clip(clip, CLIPS_BY_WEAPON[weapon][clip])


## On his throne until he is woken.
func sit() -> void:
	_has_throne = true
	_arms.take(KnightArms.SWORD, false)
	_put_clip(WAITING, SEATED_CLIP)
	_put_clip(RISE, LEAVING_CLIP)
	_animation_player.play(WAITING)


## The clip that plays when he is asked for title.
func _put_clip(title: StringName, clip: StringName) -> void:
	var library: AnimationLibrary = _animation_player.get_animation_library(&"")

	if library.has_animation(title):
		library.remove_animation(title)

	library.add_animation(title, _source_of(clip))


## O que ele tem nas mãos.
func arms() -> KnightArms:
	return _arms


func wake() -> KnightWake:
	return _wake


func sword() -> Node3D:
	return _sword


## He is gone, and what burns on him with him; what he left in the air and on the floor stays.
func vanish(is_gone: bool) -> void:
	_body.visible = not is_gone
	_rage.visible = not is_gone


## A lâmina risca o ar.
func cut(is_cutting: bool) -> void:
	_is_cutting = is_cutting
	_arms.cut(is_cutting or _wake.is_wheeling())


func kindle() -> void:
	var tween: Tween = create_tween()

	_sparks.emitting = true
	_rage.flare()
	_rage.clothe(_body.find_children("*", "PowerWisps", true, false)[0].get_parent())
	tween.tween_property(_light, "light_energy", LIGHT_ENERGY, KINDLE_SECONDS)
	_glow(_eyes, FURY_COLOR, KINDLED_GLOW)
	PowerWisps.enrage(self)
	PowerWisps.ignite(self, PowerWisps.FURY)

	for energy: BladeEnergy in find_children("*", "BladeEnergy", true, false):
		energy.enrage()

	# after the violet of all of him: the sword in his hands stays of fire
	_arms.enrage()
	_flash.rage(KnightArms.FURY_COLORS)
	_flare.rage(FURY_COLOR)
	_wake.rage(FURY_COLOR)
	_storm.tint(FURY_COLOR)


## Os pés deste golpe são do clipe: no ar não há chão para o passo de Footwork.
func keeps_feet(move: StringName) -> bool:
	return move == KnightWake.RUSH or KnightWake.LEAPS_BY_BLOW.has(move)


## The clip of now says where his feet step.
func steps_by_clip() -> bool:
	var clip: StringName = _animation_player.current_animation

	return GREAT_SWORD.has_animation(clip) or STORM.has_animation(clip)


## Its feet turn on the ground under him.
func turns_by_clip() -> bool:
	return _animation_player.current_animation in TURNING_CLIPS


func is_kindled() -> bool:
	return _sparks.emitting


func _add_clips() -> void:
	var library: AnimationLibrary = AnimationLibrary.new()

	for source in SOURCES:
		for clip in source.get_animation_list():
			if not library.has_animation(clip):
				library.add_animation(clip, source.get_animation(clip))

	WholeClips.complete(library, _body.get_node(CharacterModel.SKELETON_PATH))
	_animation_player.add_animation_library(&"", library)


func _source_of(clip: StringName) -> Animation:
	for source in SOURCES:
		if source.has_animation(clip):
			return source.get_animation(clip)

	return null


func _change_arms(weapon: StringName, times: Vector2, seconds: float) -> void:
	if _arms.in_hand == weapon:
		return

	if seconds >= times.y:
		arm(weapon)
		drew.emit(weapon)

		if weapon == KnightArms.SWORD:
			_flare.catch_fire()
	elif seconds >= times.x and _arms.in_hand != &"":
		_arms.take(&"")


## Uma cópia só deste cavaleiro do material de nome material_name, já posta na malha.
func _own_material(root: Node3D, material_name: String) -> StandardMaterial3D:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var surface: int = _surface_of(mesh, material_name)

		if surface >= 0:
			var material: StandardMaterial3D = mesh.get_active_material(surface).duplicate()

			mesh.set_surface_override_material(surface, material)

			return material

	return StandardMaterial3D.new()


func _surface_of(mesh: MeshInstance3D, material_name: String) -> int:
	for surface in mesh.mesh.get_surface_count():
		var material: Material = mesh.get_active_material(surface)

		# a malha só de sombra do corpo (SingleShadow) não tem material
		if material != null and material.resource_name == material_name:
			return surface

	return -1


func _glow(material: StandardMaterial3D, color: Color, energy: float) -> void:
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy


## Faíscas roxas que sobem da lâmina acesa e a luz dela no corpo e no chão.
func _add_sparks(sword: Node3D) -> void:
	var spark: QuadMesh = QuadMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	var tip: Node3D = sword.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_color = FURY_COLOR
	material.emission_enabled = true
	material.emission = FURY_COLOR
	material.emission_energy_multiplier = 3.0
	spark.size = Vector2(0.022, 0.022)
	spark.material = material
	_sparks.mesh = spark
	_sparks.amount = SPARKS
	_sparks.lifetime = 0.9
	_sparks.emitting = false
	_sparks.local_coords = false
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(0.04, tip.position.y * 0.4, 0.02)
	_sparks.position.y = tip.position.y * 0.55
	_sparks.direction = Vector3.UP
	_sparks.spread = 40.0
	_sparks.gravity = Vector3(0.0, 1.2, 0.0)
	_sparks.initial_velocity_min = 0.1
	_sparks.initial_velocity_max = 0.5
	_sparks.scale_amount_min = 0.4
	sword.add_child(_sparks)
	_light.position.y = tip.position.y * 0.6
	_light.light_color = FURY_COLOR
	_light.light_energy = 0.0
	_light.omni_range = 4.0
	_light.shadow_enabled = false
	sword.add_child(_light)
