class_name ImpactTuning
extends Resource
## The numbers of a landed blow that are tuned by eye, all in the inspector: open
## features/combat/impact_tuning.tres. What the struck creature shows (white, push, flinch), how the
## camera is thrown along the blow and how the hero turns to and closes on the enemy he is about to
## strike. The ranges marked "owner" are his (26/12); the others are Claude's.

@export_group("Hit reaction")
## White of a blow (s). Owner: 0.05 to 0.08.
@export_range(0.05, 0.08, 0.005, "suffix:s") var flash_seconds: float = 0.07
## How bright the white is (over 1 it glows) and how much of the body it covers.
@export_range(1.0, 4.0, 0.05) var flash_glow: float = 1.7
@export_range(0.0, 1.0, 0.01) var flash_veil: float = 0.38
## Crossfade into the hit clip (s). Owner: 0.08 to 0.15.
@export_range(0.08, 0.15, 0.005, "suffix:s") var flinch_blend_seconds: float = 0.1
## The push along the blow: per point of damage, and its least and most (m).
@export_range(0.0, 0.1, 0.005, "suffix:m") var push_per_damage: float = 0.02
@export_range(0.0, 0.5, 0.01, "suffix:m") var push_least: float = 0.12
@export_range(0.1, 3.0, 0.05, "suffix:m") var push_most: float = 1.2
@export_range(0.05, 0.6, 0.01, "suffix:s") var push_seconds: float = 0.25
## Times the squash of the soft ones (the slimes), and how long the jelly takes to settle (s).
@export_range(0.0, 2.0, 0.05) var soft_squash: float = 1.2
@export_range(0.1, 1.5, 0.05, "suffix:s") var soft_settle_seconds: float = 0.6

@export_group("Boss flinch")
## How far a boss's trunk bends from a light blow and from the hardest one (BossRecoil), over the
## clip it is playing.
@export_range(0.0, 30.0, 0.5, "suffix:deg") var boss_lean_light: float = 9.0
@export_range(0.0, 45.0, 0.5, "suffix:deg") var boss_lean_heavy: float = 22.0
## The share of it when struck from behind, and in the middle of a blow of its own.
@export_range(0.0, 1.0, 0.05) var boss_lean_forward_share: float = 0.4
@export_range(0.0, 1.0, 0.05) var boss_lean_striking_share: float = 0.6
## How much it also turns with a blow from the side.
@export_range(0.0, 1.5, 0.05) var boss_twist_share: float = 0.7
@export_range(0.1, 1.0, 0.01, "suffix:s") var boss_settle_seconds: float = 0.42
## Times it goes to and fro before it settles.
@export_range(0.0, 3.0, 0.25) var boss_swings: float = 1.0

@export_group("Blocked blow")
## The pale steel a creature that holds the blow on its shield shines with, for this long (s), how
## bright and how much of the body it covers.
@export_range(0.0, 0.15, 0.005, "suffix:s") var block_flash_seconds: float = 0.06
@export_color_no_alpha var block_flash_color: Color = Color(0.72, 0.86, 1.0)
@export_range(0.5, 4.0, 0.05) var block_flash_glow: float = 1.3
@export_range(0.0, 1.0, 0.01) var block_flash_veil: float = 0.24

@export_group("Camera")
## How far (m) the view is thrown along the blow.
@export_range(0.0, 0.3, 0.005, "suffix:m") var throw_light: float = 0.03
@export_range(0.0, 0.3, 0.005, "suffix:m") var throw_slash: float = 0.055
## The last blow of a combo, a heavy one and a death, over the common cut. Owner: 1.5 to 1.8.
@export_range(1.5, 1.8, 0.05, "suffix:x") var throw_heavy_scale: float = 1.7
## A blow the hero takes: the strongest of every day; a heavy one, times this.
@export_range(0.0, 0.3, 0.005, "suffix:m") var throw_hurt: float = 0.11
@export_range(1.0, 2.0, 0.05, "suffix:x") var throw_hurt_heavy_scale: float = 1.3
## A scratch, and a blow held on the shield.
@export_range(0.0, 0.3, 0.005, "suffix:m") var throw_graze: float = 0.04
@export_range(0.0, 0.3, 0.005, "suffix:m") var throw_guard: float = 0.06
## The view is back this long (s) after the stop of the blow ends. Owner: 0.06.
@export_range(0.02, 0.2, 0.005, "suffix:s") var throw_settle_seconds: float = 0.06
## How fast the swing dies during the stop, and how many times it goes to and fro.
@export_range(0.0, 6.0, 0.1) var throw_damping: float = 1.6
@export_range(0.0, 3.0, 0.25) var throw_swings: float = 1.0
## A blow with no stop swings this long (s) before it settles.
@export_range(0.0, 0.2, 0.005, "suffix:s") var throw_least_seconds: float = 0.035

@export_group("Shots")
## An arrow or an orb strikes the hero when it passes this near (m) the middle of his body.
@export_range(0.2, 1.0, 0.05, "suffix:m") var shot_body_radius: float = 0.4
## The arrow stops with its tip this short (m) of the bone it struck, at most shot_off_side to the
## side of it: it stands in the body, never in the air beside it.
@export_range(0.0, 0.3, 0.01, "suffix:m") var shot_tip_short: float = 0.08
@export_range(0.0, 0.3, 0.01, "suffix:m") var shot_off_side: float = 0.1
## How long (s) an arrow stays in the body, and in the ground or in a wall.
@export_range(0.0, 10.0, 0.1, "suffix:s") var shot_in_body_seconds: float = 1.6
@export_range(0.0, 20.0, 0.5, "suffix:s") var shot_in_ground_seconds: float = 4.0
## Off the shield: how fast (m/s) it springs back, and off a guard raised in time.
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var shot_rebound: float = 5.5
@export_range(0.0, 30.0, 0.5, "suffix:m/s") var shot_rebound_timely: float = 12.0
@export_range(0.0, 40.0, 0.5, "suffix:m/s²") var shot_fall: float = 14.0
## The burst on the hero's body against that of a light cut, and of a heavy shot. Seen from behind
## him it has to be wider than he is.
@export_range(0.5, 3.0, 0.05, "suffix:x") var shot_burst: float = 1.4
@export_range(0.5, 3.0, 0.05, "suffix:x") var shot_burst_heavy: float = 1.9
## The white over the hero: softer than on a creature, or his clothes went blank under it.
@export_range(1.0, 4.0, 0.05) var hero_flash_glow: float = 1.3
@export_range(0.0, 1.0, 0.01) var hero_flash_veil: float = 0.1
@export_range(0.0, 1.0, 0.01) var hero_flash_edge: float = 0.3
## The flash of light a shot gives off on what is around, for this long (s).
@export_range(0.0, 8.0, 0.1) var shot_light: float = 6.0
@export_range(0.02, 1.0, 0.01, "suffix:s") var shot_light_seconds: float = 0.42
## What opens there (ShotBloom): how big, on the body and on the shield, and as much again for a
## heavy shot or a guard raised in time.
@export_range(0.2, 2.0, 0.05, "suffix:x") var shot_bloom: float = 1.0
@export_range(0.2, 2.0, 0.05, "suffix:x") var shot_bloom_shield: float = 0.8
@export_range(1.0, 2.0, 0.05, "suffix:x") var shot_bloom_strong: float = 1.35

@export_group("Aim and lunge")
## With nobody locked, a blow turns the hero to the nearest enemy inside this cone (the whole of
## it) around where he goes or looks. Owner: about 60 degrees.
@export_range(0.0, 180.0, 1.0, "suffix:deg") var aim_cone_degrees: float = 60.0
@export_range(0.5, 6.0, 0.1, "suffix:m") var aim_range: float = 3.2
## How fast he turns to it (per second, the share of what is left).
@export_range(1.0, 40.0, 0.5) var aim_turn_speed: float = 10.0
## The lunge stops with the enemy this far (m), goes at most this far and at least this much when
## the enemy is locked; with nobody in the cone it is this small step.
@export_range(0.5, 3.0, 0.05, "suffix:m") var lunge_stand_off: float = 1.4
@export_range(0.0, 2.5, 0.05, "suffix:m") var lunge_most: float = 0.6
@export_range(0.0, 1.0, 0.05, "suffix:m") var lunge_locked_least: float = 0.3
@export_range(0.0, 1.0, 0.05, "suffix:m") var lunge_alone: float = 0.1
## The lunge happens in the last of these seconds before the strike.
@export_range(0.05, 1.0, 0.01, "suffix:s") var lunge_seconds: float = 0.32


## How far (m) a blow of that damage pushes what it strikes.
func push_of(damage: float) -> float:
	return clampf(damage * push_per_damage, push_least, push_most)
