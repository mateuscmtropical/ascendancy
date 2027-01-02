class_name CreatureFlinch
extends RefCounted
## O tranco de corpo inteiro do bicho que apanha (relatório de 2026-12-09, A12 e A13: o goblin
## piscava branco a cada golpe "sem mudar de pose que se veja"; o clipe Hit dobra 10° de quadril e
## some na distância da câmera). O modelo tomba para longe do golpe em volta dos pés, amassa e
## volta passando do ponto; a gosma treme como gelatina. Mexe só no modelo, por cima do clipe: o
## deslize, o susto e o sumiço mexem no CreatureBody. Só desenho: atordoamento, vida e tempos do
## golpe não mudam.

## Quanto tomba (rad) e quanto amassa (parte da altura). O slime grande não é jogado: balança.
const LEAN_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BOAR: 0.22,
	Creature.Species.SLIME: 0.2,
	Creature.Species.SLIME_BRUTE: 0.07,
	Creature.Species.WOLF: 0.28,
	Creature.Species.GOBLIN_RAGGED: 0.5,
	Creature.Species.GOBLIN: 0.42,
	Creature.Species.BANDIT: 0.2,
	Creature.Species.COW: 0.12,
	Creature.Species.HORSE: 0.14,
	Creature.Species.PIG: 0.22,
	Creature.Species.ZEBRA: 0.14,
	Creature.Species.LIVING_ARMOR: 0.1,
	Creature.Species.THRESHER: 0.3,
	Creature.Species.LINKMITE: 0.2,
	Creature.Species.SHELLTICK: 0.2,
	Creature.Species.LOCKJAW: 0.14,
	Creature.Species.GLOAMWING: 0.4,
	Creature.Species.BRINEBELL: 0.3,
	Creature.Species.DELVEMAW: 0.12,
	Creature.Species.HOARSKULL: 0.22,
	Creature.Species.MURKCAP: 0.24,
	Creature.Species.BANDIT_CHIEF: 0.1,
}
const SQUASH_BY_SPECIES: Dictionary[Creature.Species, float] = {
	Creature.Species.BOAR: 0.08,
	Creature.Species.SLIME: 0.3,
	Creature.Species.SLIME_BRUTE: 0.14,
	Creature.Species.WOLF: 0.08,
	Creature.Species.GOBLIN_RAGGED: 0.12,
	Creature.Species.GOBLIN: 0.12,
	Creature.Species.BANDIT: 0.04,
	Creature.Species.COW: 0.05,
	Creature.Species.HORSE: 0.05,
	Creature.Species.PIG: 0.08,
	Creature.Species.ZEBRA: 0.05,
	Creature.Species.LIVING_ARMOR: 0.03,
	Creature.Species.THRESHER: 0.06,
	Creature.Species.LINKMITE: 0.06,
	Creature.Species.SHELLTICK: 0.05,
	Creature.Species.LOCKJAW: 0.05,
	Creature.Species.GLOAMWING: 0.1,
	Creature.Species.BRINEBELL: 0.16,
	Creature.Species.DELVEMAW: 0.05,
	Creature.Species.HOARSKULL: 0.02,
	Creature.Species.MURKCAP: 0.18,
	Creature.Species.BANDIT_CHIEF: 0.03,
}
## A volta: uma passada do ponto, ou as várias da gelatina.
const RETURN_BY_SPECIES: Dictionary[Creature.Species, Tween.TransitionType] = {
	Creature.Species.SLIME: Tween.TRANS_ELASTIC,
	Creature.Species.SLIME_BRUTE: Tween.TRANS_ELASTIC,
}
## The hit clip under a second name: a blow on top of another blends from the middle of the first
## reaction to the start of the second. Under one name the AnimationPlayer just went on with the
## first, and the second blow did not show.
const HIT_AGAIN_CLIP: StringName = &"Hit_Again"
## The mark on the player of who lies on the ground, and from where in his death he already lies.
const DOWN: StringName = &"down"
const LYING_SHARE: float = 0.85
## The guard of a living armor gave way (ArmorGuard): down on one knee.
const BROKEN_CLIP: StringName = &"Guard_Break"
const KNEEL_BLEND_SECONDS: float = 0.06
## O tombo chega junto com a parada do golpe (CombatFeel.STOP_DELAY_SECONDS): o quadro parado
## mostra o bicho já torto.
const OUT_SECONDS: float = 0.03
const BACK_SECONDS: float = 0.4
## How high (m) the push throws a body per metre it goes, on the way: it goes through the air, not
## along the ground on planted paws.
const HOP: float = 0.22
const KEPT_SECONDS: float = 0.25
## Quanto (rad) o corpo empina ao ver o jogador.
const NOTICE_REAR: float = -0.3
const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
const FLASH_SHADER: Shader = preload("res://features/mobs/creature_flash.gdshader")

## One of each for every creature: the white of a blow taken and the steel of a blocked one.
static var _flash_looks: Dictionary[bool, ShaderMaterial] = {}
static var _stark_look: ShaderMaterial


## Tomba model (que descansa em rest) para away, no espaço do pai dele, e devolve.
static func play(
	model: Node3D, rest: Transform3D, away: Vector3, species: Creature.Species, share: float = 1.0
) -> Tween:
	var tween: Tween = model.create_tween()
	var is_jelly: bool = RETURN_BY_SPECIES.has(species)
	var back: Tween.TransitionType = RETURN_BY_SPECIES.get(species, Tween.TRANS_BACK)
	var back_seconds: float = TUNING.soft_settle_seconds if is_jelly else BACK_SECONDS
	var squash: float = (
		SQUASH_BY_SPECIES[species] * share * (TUNING.soft_squash if is_jelly else 1.0)
	)
	var pose: Callable = pose_at.bind(model, rest, away, LEAN_BY_SPECIES[species] * share, squash)

	tween.tween_method(pose, 0.0, 1.0, OUT_SECONDS)
	tween.tween_method(pose, 1.0, 0.0, back_seconds).set_trans(back).set_ease(Tween.EASE_OUT)

	return tween


## O modelo em amount do tranco (0 = em pé, 1 = o mais torto): o topo vai para away, o corpo
## fica mais baixo e mais largo, e os pés não saem do lugar.
static func pose_at(
	amount: float, model: Node3D, rest: Transform3D, away: Vector3, lean: float, squash: float
) -> void:
	var axis: Vector3 = Vector3.UP.cross(away)
	var tilt: Basis = Basis.IDENTITY
	var wide: float = 1.0 + squash * amount
	var flat: Basis = Basis.from_scale(Vector3(wide, 1.0 - squash * amount, wide))

	if not axis.is_zero_approx():
		tilt = Basis(axis.normalized(), lean * amount)

	model.transform = Transform3D(tilt * flat, Vector3.ZERO) * rest


## Viu o jogador: o corpo empina e volta, em seconds.
static func rear_up(body: Node3D, seconds: float) -> void:
	var tween: Tween = body.create_tween().set_trans(Tween.TRANS_QUAD)

	tween.tween_property(body, "rotation:x", NOTICE_REAR, seconds * 0.25).set_ease(Tween.EASE_OUT)
	tween.tween_property(body, "rotation:x", 0.0, seconds * 0.5).set_ease(Tween.EASE_IN_OUT)


## What the body is covered with for the moment of the blow.
static func flash_look(is_blocked: bool, is_black: bool = false) -> ShaderMaterial:
	if is_black and not is_blocked:
		return _starkened()

	if not _flash_looks.has(is_blocked):
		var look: ShaderMaterial = ShaderMaterial.new()

		look.shader = FLASH_SHADER
		look.set_shader_parameter(&"tint", TUNING.block_flash_color if is_blocked else Color.WHITE)
		look.set_shader_parameter(
			&"veil", TUNING.block_flash_veil if is_blocked else TUNING.flash_veil
		)
		look.set_shader_parameter(
			&"glow", TUNING.block_flash_glow if is_blocked else TUNING.flash_glow
		)
		_flash_looks[is_blocked] = look

	return _flash_looks[is_blocked]


## Under the black sword he is for that moment all white: a shape cut out of the dusk.
static func _starkened() -> ShaderMaterial:
	if _stark_look == null:
		_stark_look = ShaderMaterial.new()
		_stark_look.shader = FLASH_SHADER
		_stark_look.set_shader_parameter(&"tint", Color.WHITE)
		_stark_look.set_shader_parameter(&"veil", 0.93)
		_stark_look.set_shader_parameter(&"glow", 2.2)

	return _stark_look


## White for `seconds` from now (show turns it on and off), by its own clock, in real seconds: the
## body may be held still on the blow meanwhile. `running` is the white of the blow before.
static func whiten(body: Node, running: Tween, seconds: float, show: Callable) -> Tween:
	var tween: Tween

	if running != null:
		running.kill()

	show.call(seconds > 0.0)

	if seconds <= 0.0:
		return null

	tween = body.create_tween().set_ignore_time_scale(true)
	tween.tween_callback(show.bind(false)).set_delay(seconds)

	return tween


## Plays the clip of the blow taken (or held on the shield), blended from the pose it found; false
## if the body has none. The push and the stun of one blow ask for it twice: it starts once.
static func react(player: AnimationPlayer, is_blocked: bool = false) -> bool:
	var clip: StringName = CreatureBody.BLOCK_CLIP if is_blocked else CreatureBody.HIT_CLIP

	if player == null or not player.has_animation(clip):
		return false

	if is_down(player) or _goes_on(player, is_blocked):
		return true

	if is_reacting(player) and not is_blocked:
		if player.current_animation_position <= 0.0:
			return true

		if player.current_animation == String(clip):
			clip = _again(player)

	player.speed_scale = 1.0
	player.play(clip, CreatureBody.TUNING.flinch_blend_seconds)

	return true


## What no blow takes the whole body out of: the knee of the broken guard (ArmorWard shakes the
## trunk) and, when it was turned aside, the blow he is in the middle of.
static func _goes_on(player: AnimationPlayer, is_blocked: bool) -> bool:
	return (
		player.current_animation == String(BROKEN_CLIP)
		or (is_blocked and player.current_animation.begins_with(ArtBody.LIBRARY))
	)


## His guard is broken: the whole way down to the knee, whatever he was doing.
static func kneel(body: CreatureBody) -> void:
	var player: AnimationPlayer = body._animation_player

	if player == null or not player.has_animation(BROKEN_CLIP):
		return

	body._is_busy = true
	player.speed_scale = 1.0
	player.play(BROKEN_CLIP, KNEEL_BLEND_SECONDS)
	player.seek(0.0)


## Thrown on his back by a blow (HeavyFall): no other one stands him up.
static func is_down(player: AnimationPlayer) -> bool:
	return player != null and player.has_meta(DOWN)


## His death, from the start; from the ground if he already lies there.
static func fall(player: AnimationPlayer, clip: StringName, blend: float) -> void:
	if not is_down(player):
		player.play(clip, blend)

		return

	# The way he went down, and not another of his deaths.
	clip = player.assigned_animation
	player.play(clip, 0.0)
	player.seek(
		maxf(player.current_animation_position, player.current_animation_length * LYING_SHARE), true
	)


## In the middle of the clip of a blow taken.
static func is_reacting(player: AnimationPlayer) -> bool:
	return (
		player.is_playing()
		and (player.current_animation in [String(CreatureBody.HIT_CLIP), String(HIT_AGAIN_CLIP)])
	)


## The body reacting (to a blow taken or held) already goes somewhere on its own: after KEPT_SECONDS
## the legs are the gait's again instead of sliding in the reaction. Until then it is still being
## pushed, on feet that step (CreatureFeet) or through the air (throw).
static func gives_way(player: AnimationPlayer, speed: float) -> bool:
	return (
		(is_reacting(player) or is_guarding(player))
		and speed > CreatureBody.STILL_SPEED
		and player.current_animation_position >= KEPT_SECONDS
	)


static func is_guarding(player: AnimationPlayer) -> bool:
	return player.is_playing() and player.current_animation == String(CreatureBody.BLOCK_CLIP)


## The body eases from where it is to where push (in its parent's space) left the creature. With
## no feet to step back with it goes through the air, as high as the push was strong.
static func throw(body: Node3D, running: Tween, push: Vector3, is_on_feet: bool) -> Tween:
	var hop: float = 0.0 if is_on_feet else push.length() * HOP
	var tween: Tween

	if running != null:
		running.kill()

	body.position -= push
	tween = body.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_thrown_at.bind(body, body.position, hop), 0.0, 1.0, TUNING.push_seconds)

	return tween


## Waits with the held pose and goes on with it: sliding while the pose was still, the body went
## most of the way like a statue.
static func hold_throw(tween: Tween, is_held: bool) -> void:
	if tween == null or not tween.is_valid():
		return

	if is_held:
		tween.pause()
	# The one that just ended is still at hand for a frame, and playing it again is an error.
	elif tween.get_total_elapsed_time() < TUNING.push_seconds:
		tween.play()


static func _thrown_at(amount: float, body: Node3D, start: Vector3, hop: float) -> void:
	body.position = start * (1.0 - amount) + Vector3.UP * 4.0 * hop * amount * (1.0 - amount)


static func _again(player: AnimationPlayer) -> StringName:
	var hit: Animation = player.get_animation(CreatureBody.HIT_CLIP)
	var library: AnimationLibrary = player.get_animation_library(player.find_animation_library(hit))

	# One library serves every creature of the species: the first of them names it for all.
	if not library.has_animation(HIT_AGAIN_CLIP):
		library.add_animation(HIT_AGAIN_CLIP, hit)

	return HIT_AGAIN_CLIP
