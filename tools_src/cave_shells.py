"""Data of the dungeons dug into a hill (read by build_cave_shells.py): where the air is, in the
dungeon's own metres (x east, z south, y up, zero on the floor of the mouth), and how the rock looks.

Air pieces (every one has a floor; "open" ones are not roofed and pierce the hill to the sky):
  ("tube", [(x, z, floor, half width, height), ...])  a gallery through the points
  ("room", (x, z, floor, radius, height), squash)     a domed chamber, squash stretches it along x
  ("box", (x0, z0, floor, x1, z1, top))                a square shaft (the mine lift)
  ("shaft", (x, z, floor, radius))                     a crack or a well up to the sky (always open)
open_rim: the height of the rock rim around an open piece (the canyon walls, the pit of the den).
yard: the polygon (x, z) kept free of rock in front of the mouth.
pillars: (x, z, foot, height, foot radius, top radius) sandstone goblets on the hill.
Layouts are the Claude's, from docs/review/masmorras/plantas.md; the owner did not choose them.
"""

MINE = {
    "ground": "mini_south_ground.json",
    "output": "mine_shell.glb",
    "style": "schist",
    "box": (-33.0, -31.0, 27.0, 46.0),
    "yard": [(-17, -53), (17, -53), (17, -27.5), (-17, -27.5)],
    "pillars": [],
    "air": [
        ("tube", [(0, -36, 0, 2.4, 4.2), (0, -14, 0, 2.4, 4.2)], False),
        ("room", (0, -8, 0, 7.5, 6.0), 1.15, False),
        ("box", (-1.8, -2.2, 0, 1.8, 1.4, 12.0), False),
        # caminho A: o trilho a oeste, que sobe em rampa
        ("tube", [(-6, -9, 0, 2.2, 3.8), (-17, -9, 0, 2.3, 3.8), (-17, 7, 6, 2.3, 3.8), (-10, 4, 8, 2.2, 3.6), (-3.5, 2.5, 8, 2.2, 3.6)], False),
        ("tube", [(-17, -1, 3, 2.0, 3.2), (-24, -2, 3, 2.2, 3.4)], False),
        ("room", (-26.5, -2, 3, 3.4, 3.8), 1.0, False),
        # caminho B: a galeria velha a leste
        ("tube", [(6, -9, 0, 2.0, 3.4), (16, -8, 0, 2.0, 3.4), (19, 4, 5, 2.1, 3.6), (10, 4, 8, 2.0, 3.4), (3.5, 2.5, 8, 2.1, 3.6)], False),
        ("room", (0, 3, 8, 5.0, 4.6), 1.0, False),
        ("tube", [(0, 6, 8, 2.2, 3.8), (0, 9, 8, 2.4, 4.2)], False),
        ("room", (0, 19, 8, 13.0, 10.0), 1.0, False),
        # o lago de baixo, fora do chão da luta (10,5 m livres do meio da arena)
        ("room", (2, 37.5, 6.2, 6.0, 2.6), 1.3, False),
    ],
    "open_rim": {},
}

DEN = {
    "ground": "mini_north_ground.json",
    "output": "den_shell.glb",
    "style": "sandstone",
    "box": (-66.0, -29.0, 38.0, 28.0),
    "yard": [],
    "pillars": [(-24, -10, 9.0, 15.0, 1.7, 5.2), (-30, 17, 6.0, 9.0, 1.2, 3.4)],
    "air": [
        # a fenda de entrada, aberta para o céu
        ("tube", [(-64, 9, 0, 3.4, 40), (-50, 8, 0, 2.6, 40), (-40, 5, 0, 3.0, 40), (-31, 9, 0, 2.4, 40), (-22, 6, 0, 2.8, 40), (-15, 3, 0, 3.0, 40)], True),
        ("room", (-10, 1, 0, 6.5, 7.0), 1.0, False),
        ("shaft", (-9, -1.5, 3.0, 1.0)),
        # caminho A, norte: o ossário
        ("tube", [(-10, -4, 0, 2.1, 3.5), (-8, -12, 0.4, 2.2, 3.6)], False),
        ("room", (-4, -17, 0.6, 5.5, 5.0), 1.0, False),
        ("shaft", (-3, -19, 3.0, 0.8)),
        ("tube", [(0, -15, 0.6, 2.2, 3.6), (6, -10, 0.6, 2.2, 3.6), (9.5, -8, 0.8, 2.4, 4.0)], False),
        ("shaft", (3.5, -13, 2.5, 0.6)),
        # caminho B, sul: a saliência do riacho gelado
        ("tube", [(-9, 7, 0, 2.0, 3.4), (-5, 12, 1.2, 2.1, 3.6), (2, 15, 3.0, 2.2, 3.8), (9, 14, 3.0, 2.2, 3.8), (13, 12, 0.8, 2.3, 3.8), (14.5, 10.5, 0.8, 2.4, 4.0)], False),
        ("shaft", (5, 16, 4.0, 0.7)),
        # o nicho do baú, fora do caminho B, embaixo da mesma fresta
        ("tube", [(3, 15, 3.0, 1.7, 3.2), (1.5, 19.5, 3.2, 1.7, 3.0)], False),
        ("room", (0.5, 21, 3.2, 2.5, 3.2), 1.0, False),
        # atalho: do poço de volta à forquilha, numa saliência 1,8 m acima dela (o salto alcança 1,1)
        ("tube", [(9, 2, 0.8, 2.0, 3.4), (-1, 2, 1.8, 2.0, 3.8), (-4.5, 1.5, 1.8, 2.0, 3.8)], False),
        # o poço da arena, aberto, e a lagoa da queda d'água
        ("room", (20, 0, 0.8, 12.5, 40), 1.0, True),
        ("room", (31.5, 0, 0.1, 4.0, 40), 1.0, True),
    ],
    "open_rim": {0: 14.0, 11: 22.0, 12: 22.0},
}

SHELLS = {"mine": MINE, "den": DEN}
