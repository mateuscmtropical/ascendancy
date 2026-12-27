class_name MotionTuning
extends Resource
## Every number of the hero's body on the move (HeroMotion), to be tuned in the inspector: open
## features/player/motion_tuning.tres, or change it with the game running (remote tab, any of the
## hero's motion layers). The ranges and most defaults are the owner's (26/12); the ones the owner
## did not choose are Claude's and say so.

@export_group("Weight")
## How much of the whole layer shows (0 = only the clips and the old tilt of the body).
@export_range(0.0, 1.0, 0.01) var influence: float = 1.0
## What is left of it during a blow or a spell, and how long (s) it takes to go and come back.
@export_range(0.0, 1.0, 0.01) var acting_influence: float = 0.25
@export_range(0.02, 0.5, 0.01, "suffix:s") var influence_seconds: float = 0.12

@export_group("Lean")
## Forward lean at the speed of the run and of the sprint (a walk is upright), and the most it gets
## with the push of the start on top.
@export_range(0.0, 20.0, 0.1, "suffix:°") var run_lean: float = 6.5
@export_range(0.0, 20.0, 0.1, "suffix:°") var sprint_lean: float = 9.0
@export_range(0.0, 20.0, 0.1, "suffix:°") var max_lean: float = 12.0
## The most with a buckler in the hand, and how far that arm goes up and out at the sprint: leaning
## more, or without it, the rising knee goes into the buckler. Claude's.
@export_range(0.0, 20.0, 0.1, "suffix:°") var shield_max_lean: float = 6.0
@export_range(0.0, 45.0, 0.5, "suffix:°") var shield_arm_lift: float = 22.0
## Part of the tilt of the acceleration (BodySway, up to ~10°) that adds to it. Claude's.
@export_range(0.0, 1.0, 0.01) var acceleration_share: float = 0.6
## Lean into a curve at the speed of the run and of the sprint, reached at this turning speed
## (smoothed over curve_seconds). The last two are Claude's.
@export_range(0.0, 20.0, 0.1, "suffix:°") var run_curve_lean: float = 8.0
@export_range(0.0, 20.0, 0.1, "suffix:°") var sprint_curve_lean: float = 12.0
@export_range(0.5, 10.0, 0.1, "suffix:rad/s") var full_curve_rate: float = 3.0
@export_range(0.02, 0.5, 0.01, "suffix:s") var curve_seconds: float = 0.12
## How long (s) the trunk takes to follow the lean asked. Claude's.
@export_range(0.02, 0.5, 0.01, "suffix:s") var lean_seconds: float = 0.07

@export_group("Stride")
## The shoulders against the hips at the widest point of the stride: walking, running, sprinting.
@export_range(0.0, 8.0, 0.1, "suffix:°") var walk_twist: float = 2.0
@export_range(0.0, 8.0, 0.1, "suffix:°") var run_twist: float = 3.5
@export_range(0.0, 8.0, 0.1, "suffix:°") var sprint_twist: float = 5.0
## The hips rise this much with the legs open and sink as much with them together (run and
## sprint). Claude's.
@export_range(0.0, 0.05, 0.001, "suffix:m") var hip_bob: float = 0.012

@export_group("Ground")
## Seconds the speed on the ground takes to follow the keys, starting and stopping (it stops faster
## than it starts).
@export_range(0.02, 0.5, 0.01, "suffix:s") var start_seconds: float = 0.16
@export_range(0.02, 0.5, 0.01, "suffix:s") var stop_seconds: float = 0.14
## How fast the body turns to where it goes, and to the side of a roll (part of the way per second).
@export_range(1.0, 40.0, 0.5, "suffix:/s") var turn_rate: float = 12.0
@export_range(1.0, 60.0, 0.5, "suffix:/s") var roll_turn_rate: float = 30.0
## The speed the steps are blended by (Idle, Walk, Run, Sprint) follows the real one in this long.
@export_range(0.0, 0.3, 0.01, "suffix:s") var speed_smoothing: float = 0.06

@export_group("Transitions")
## Into the steps from anything else, and out of them (over the blend of the new clip).
@export_range(0.12, 0.2, 0.01, "suffix:s") var stride_blend: float = 0.15
@export_range(0.08, 0.12, 0.01, "suffix:s") var stride_release: float = 0.08
@export_range(0.08, 0.12, 0.01, "suffix:s") var jump_blend: float = 0.1
@export_range(0.08, 0.12, 0.01, "suffix:s") var fall_blend: float = 0.12
@export_range(0.08, 0.12, 0.01, "suffix:s") var landing_blend: float = 0.12

@export_group("Air")
## The game pulls harder going down than going up.
@export_range(20.0, 28.0, 0.5, "suffix:m/s²") var rise_gravity: float = 22.0
@export_range(20.0, 28.0, 0.5, "suffix:m/s²") var fall_gravity: float = 28.0
## After walking off an edge a jump still comes out for this long.
@export_range(0.0, 0.3, 0.01, "suffix:s") var coyote_seconds: float = 0.1

@export_group("Landing")
## Until the knees reach the bottom of a landing, and how deep they go (1 = a full jump lowers the
## hips ~6 cm). The depth is what the game already had.
@export_range(0.08, 0.12, 0.005, "suffix:s") var landing_seconds: float = 0.1
@export_range(0.0, 2.0, 0.05) var landing_depth: float = 1.0

@export_group("Head")
## How much the head turns to where the camera looks or he goes, and to the locked enemy.
@export_range(0.0, 1.0, 0.01) var head_influence: float = 0.3
@export_range(0.0, 1.0, 0.01) var head_target_influence: float = 0.5
## The furthest it would turn to each side and up or down (before the influence).
@export_range(0.0, 90.0, 1.0, "suffix:°") var head_side_limit: float = 60.0
@export_range(0.0, 60.0, 1.0, "suffix:°") var head_height_limit: float = 25.0
## How long the head takes to follow. Claude's.
@export_range(0.02, 1.0, 0.01, "suffix:s") var head_seconds: float = 0.2

@export_group("Feet on slopes")
@export_range(0.0, 1.0, 0.01) var slope_influence: float = 1.0
## The furthest a foot goes up or down to meet the ground; past it, it is an edge. Claude's.
@export_range(0.0, 0.6, 0.01, "suffix:m") var slope_reach: float = 0.35
## The steepest the sole turns. Claude's.
@export_range(0.0, 60.0, 1.0, "suffix:°") var sole_limit: float = 40.0
## How long the feet and the hips take to follow the ground. Claude's.
@export_range(0.01, 0.5, 0.01, "suffix:s") var slope_seconds: float = 0.06
