# Slime (proposal: a blob): reference notes against our clips

Proposal waiting for the owner: the slime in the game is still the jelly humanoid of `build_slime.py`
(`../slime/`). `../slime/proposta_vs_atual.jpg` shows both at the same scale. Sheets here: one per clip, eight
moments from the side with a 50 cm ruler and the same moments from three quarters, by `tools_src/build_slime_blob.py`.

No footage was watched (the research could only read pages, and no frame of any game is kept here). What was
read: enemy pages of an action RPG's slimes (a large slime inflates before its attack and bursts like a balloon
when hit while inflated; another lets go a shockwave around itself). No page gave a hop cadence or frame counts,
so timings below come from the animation principle for jelly (squash and stretch at constant volume, the top
arriving after the bottom, every stop overshooting) and from the game's own numbers (0.45 s warning, 2.5 hops
a second). The shape follows the limbless dome with a small tip and two eyes that classic RPG slimes share.

| Clip | Reference | Ours |
|---|---|---|
| Idle 2.4 s | Never still: a slow squash of a few percent, the top a beat late. | 5% breathing every 1.2 s, middle and top each later, a sway every 2.4 s. |
| Walk 0.6 s | A limbless blob creeps: leans and stretches forward, then gathers. | Foot squashes 14% and slides 4 cm, the body leans 12 degrees with the top 0.17 s behind. In place; no feet to slide. |
| Run 0.4 s | The hop: flat on landing, tall in the air. | One hop per loop, in step with the game's 2.5 hops a second: 66% tall on the ground at 0 s, 124% in the air at 0.2 s; the game lifts the body. |
| Attack 1.3 s | A deep squash held as the tell (or inflating), a stretched leap, a flat slam, one or two rings. | 0-0.45 s squashes to 58% with a shiver (the game's warning time), pounces 0.42 m forward and 0.3 m up stretched to 140%, slams at 0.62 s (55%), rings out, back by 1.25 s. |
| Hit 0.5 s | A fast dent away from the blow, then a jelly rebound. | Dent in 0.06 s (80% tall, top thrown back 27 degrees), two rings, still by 0.5 s. |
| Death 1.4 s | Loses its shape and melts (or pops). | Shudder, top droops (0.15-0.7 s), melts 0.3-1.2 s into a puddle 0.1 m tall and 1.5 times as wide. |
