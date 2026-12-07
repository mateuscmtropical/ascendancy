# Wolf: reference notes against our clips

One sheet per clip in this folder (`<Clip>.jpg`): eight moments from the side with a 50 cm ruler, and the same
moments from three quarters, rendered by `tools_src/build_wolf.py`.

No game footage is kept here (copyrighted; public repository), and the cloud box that keyed these clips could
not open video or most wiki pages: the reference column is what is known of how game wolves and real canids
move, not a frame count taken from footage. Check against footage on a machine that can play it.
Fourth run: web search answered, but only with text (a lunge from a distance with a tight dodge window, the wolf
landing past its target and recovering there; anticipation, attack, recovery as the three parts of an enemy
attack; a rotary gallop lands hind, hind, fore, fore with one moment of suspension). No frame counts.

The model is a hunched, short-legged, heavy-maned beast (0.85 m tall, 0.97 m long), not a long-legged real
wolf, so strides are short and the cadence is quick.

| Clip | Reference | Ours |
|---|---|---|
| Attack 1.1 s | Pack wolves of action RPGs: crouch with the head and tail low, a short explosive lunge with the bite at the end of it, a shake, then a quick hop back out of reach. | 0-0.4 s crouch back (the game's warning time), 0.4-0.52 s spring with the jaws thrown open and the forepaws off the ground, bite at 0.52 s with one head shake, hops back by 1.05 s. The tail (three bones) tucks in the crouch, is thrown back by the spring and swings once past the rest; each bone moves 0.05 s after the one before it, so it whips instead of turning like a stick. |
| Walk 0.4 s | Lateral-sequence walk, head carried low and steady, tail swinging behind the hips. | hind.L 0, front.L 0.25, hind.R 0.5, front.R 0.75; duty 0.6; stride 0.34 m; 1.4 m/s. |
| Run 0.33 s | Rotary gallop: hind pair, then fore pair, the back folding and opening, tail streaming low. At full chase a paw is down for about 0.07 s. | hind pair down 0..0.3 of the cycle, fore pair 0.5..0.8; duty 0.2; stride 0.5 m; the body sinks 8 cm and gives 4 cm back on each pair so the short hind legs reach; the tail stays pressed low on the rump; shoulder and haunch give over a wide band, no sheet of skin pulled from the belly; 7.5 m/s, the game's chase. |
| Hit 0.47 s | Yelp: head thrown up and away, a skip of the forepaws, tail tucked. | 0.06 s jolt, forepaws skip one after the other, back to the stance by 0.42 s. |
| Death 1.5 s | Head rears with the yelp, forelegs give first, then the body rolls on its side and the tail drops last. | Yelp 0-0.4 s, kneels 0.2-0.5 s, falls on the left side 0.4-0.82 s, small bounce, limp by 1.25 s (ends 0.51 m tall). |
| Idle 3 s | Breathing fast, head scanning side to side, a snarl, tail tip twitching. | Same; snarl at 1.85 s. |

## Read on the sixth run (2026-12-06)
A research pass on the owner's PC could read pages but not watch video; nothing below is a frame count.
- Gait study of dogs (open-access paper) and a veterinary gait page: the walk is a lateral sequence, the trot
  diagonal, the gallop asymmetric with one aerial phase; carnivores use the rotary gallop; a limb is on the
  ground more than half the cycle in the walk and less in trot and gallop. Agrees with our Walk (duty 0.6) and Run
  (rotary, duty 0.2). No stride frequency was found.
- The owner read this wolf as a blue-grey lion: see the proposal in `../wolf_grey/` and `proposta_vs_atual.jpg`.
