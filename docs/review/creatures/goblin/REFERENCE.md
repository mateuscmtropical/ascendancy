# Goblin: reference notes against our clips

One sheet per clip in this folder (`<Clip>.jpg`): eight moments from the side with a 50 cm ruler, and the same
moments from three quarters, rendered by `tools_src/build_goblin.py`.

No game footage is kept here (copyrighted; public repository), and the cloud box that keyed these clips could
not open video or most wiki pages: the reference column is the three-phase reading of a soulslike enemy attack
(anticipation long enough to block or step away, a strike of a few frames, a recovery that can be punished)
and how small shielded goblin-kind enemies carry themselves (crouched, asymmetric, head snapping from one
look to the next). Check against footage on a machine that can play it.

| Clip | Reference | Ours |
|---|---|---|
| Attack 1.2 s | Slash from behind the shield: shield pulled in, blade drawn back behind the hip with the trunk coiled, a fast cut, the hips unwinding after the shoulders, back to guard. | 0-0.5 s coil to its right, blade back and up, knees sink, the blade trembles (the game warns for 0.55 s); 0.5-0.6 s the cut with a step of the right foot while the shield swings open; held to 0.68 s; guard again by 1.15 s. |
| Shoot 1.1 s | Overhand throw: arm cocked behind the head, weight back, step with the opposite foot, release near the top of the arc, follow-through across the body. | Cocked by 0.38 s, left foot steps 0.38-0.5 s, release at 0.56 s, follow-through to 0.78 s. It throws with the blade still in the hand: the model has no separate missile (see the handoff note). |
| Walk 0.6 s | Short crouched steps, trunk leaning, shield held still in front while the weapon arm swings. | Duty 0.6, stride 0.46 m, 1.3 m/s; hips twist 6 degrees against the chest; shield arm almost still. |
| Run 0.4 s | Scrappy sprint, head forward, weapon arm trailing. | Duty 0.25 (each foot down 0.1 s, both in the air between), stride 0.5 m, 5.0 m/s, the game's chase; trunk 14 degrees forward, blade arm back. |
| Hit 0.47 s | Head snaps back, shield tucks in, knees give, a step back; short for a weak enemy. | 0.06 s jolt, right foot steps back, guard again by 0.42 s. |
| Death 1.4 s | Knocked off its feet onto its back in about a second. | Reels 0-0.45 s, falls back 0.25-0.75 s, bounce, the shield settles on the chest and the blade arm flops out to the side (ends 0.64 m tall, the shield on top). |
| Idle 3 s | Never calm: bouncing crouch, weight shifts, head darting and holding, the blade twitching. | Head snaps at 0.4, 1.1, 1.9 and 2.6 s (0.08 s each), blade twitch at 1.16 s, breathing every 1.5 s. |

## Read on the sixth run (2026-12-06)
A research pass on the owner's PC could read pages but not watch video; nothing below is a frame count.
- Small archer enemies of an action RPG (enemy data page): the shooter stands still and charges its shot for
  about 4 s before loosing, and being hit resets the charge. Much longer than our 0.55 s warning; ours is a thrown
  blade read from the raised arm, not a drawn bow.
- A bow was not modelled: the raw goblin holds a shield and a blade, so both hands are taken. For an archer model
  of its own: a shortbow of 0.8 to 1.0 m for a 1.2 m creature (general proportion, not from a page).
