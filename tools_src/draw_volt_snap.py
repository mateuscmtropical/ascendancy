"""Rebuild the wheel glyph with the other starters' shared engraved frame."""

from pathlib import Path

from draw_starter_icons import Plate, diamond, frame, star

plate = Plate()
frame(plate)
for side in (1, -1):

    def turn(x, y):
        return 128 + side * (x - 128), 128 + side * (y - 128)

    plate.line(
        [
            turn(66, 159),
            turn(46, 135),
            turn(65, 138),
            turn(57, 112),
            turn(84, 116),
            turn(80, 89),
        ],
        1.4,
        210,
    )
    plate.shape(star(turn(79, 78), 14, 4, 12), 180)
    plate.shape(diamond(turn(101, 61), 6, 2.5, 30), 255)
    plate.shape(diamond(turn(51, 96), 4, 1.8, 20), 225)

plate.shape(
    [(160, 42), (83, 144), (122, 139), (92, 215), (175, 109), (134, 116)], 35, 2.3
)
plate.line([(160, 42), (109, 132), (154, 123), (92, 215)], 1.3)
plate.line([(83, 144), (109, 132)], 1.1)
plate.line([(154, 123), (175, 109)], 1.1)
plate.saved(Path(__file__).resolve().parents[1] / "art/ui/spells/volt_snap.png")
