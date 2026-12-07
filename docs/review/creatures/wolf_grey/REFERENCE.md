# Wolf (proposal: grey, no mane): reference notes against our clips

Proposal waiting for the owner: the wolf in the game is still `build_wolf.py` (`../wolf/`), which reads as a
pale blue lion. `../wolf/proposta_vs_atual.jpg` shows both at the same scale. Sheets here: one per clip, by
`tools_src/build_wolf_grey.py`. Clips are those of `../wolf/REFERENCE.md` plus a jaw that opens and bites.

What tells a wolf from a lion in silhouette (general knowledge, no page read gave more than "no mane, smaller"):
a long narrow muzzle, tall pointed ears, a ruff but no mane, a bushy tail carried low, a level back.

| Part | Raw model | Proposal |
|---|---|---|
| Mane | As tall as the body, spikes over the back. | Pressed into the neck and back (`reshape` tube): the back is level, 0.75 m at the withers. |
| Muzzle | Short and broad. | 45% longer, 15% narrower at the nose. |
| Ears | Hidden in the mane. | Two pointed ears, 0.19 m. |
| Tail | Thin, upright, with a tuft, loose from the body. | A brush carried low behind the rump, clear of the hind legs and part of the body; the three tail bones follow it. |
| Coat | Pale blue-white. | Grey with a little brown (80% of the colour taken out, then warmed). |
| Size | 0.85 m with the mane. | Built 1.2 times larger: 0.84 m to the ear tips, 1.3 m long. |
| Jaw | No bone, mouth half open. | `jaw` bone: drops 26 degrees in the spring, snaps shut on the bite, hangs open when hit and dead. |

Not changed: the stocky legs and the hunched stance of the raw model (it still stands mid-step). A wolf has
longer, thinner legs; that needs a new model, not a reshape.

No footage was watched. Read: a gait study of dogs (walk is a lateral sequence, trot diagonal, gallop asymmetric
with one aerial phase; a limb is on the ground more than half the cycle in the walk and less in trot and gallop)
and a veterinary gait page (carnivores use the rotary gallop). Both agree with the Walk and Run keyed here.
