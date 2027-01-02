"""Sounds of the forsworn knight (features/floor/knight_voice.gd): his steps and his run, the rush at the prey, the cut of
the daggers and of the great sword, the lightning and the fire on them, the floor that bursts in flames, each weapon
drawn, the great sword driven into the floor, called, torn out of it, through the air and into his hand, a blow turned
away by the steel, the slam, his effort, the war cry of the last phase and the fall. The balance
follows the fight the owner sent (28/12), only measured and never sampled: blades are air with a body (100 to 700 Hz)
that swells for a sixth of a second, armour is soft and low, the weight comes after the blade as a push under 120 Hz, and
he hardly uses his voice. Writes the wavs and an AudioStreamRandomizer .tres per set into art/audio/knight.

Every layer is a CC0 recording already in art/audio/src (credited in CREDITS.md). Two variants of a set never start from
the same stretch of the same recording: played at another pace, one recording is still heard as one sound (owner, 21/12).
His voice is a grown man's inside a helmet, at his own pace (VOICE_PACES), never a creature. No recording here holds a
man out of breath, so a breath is noise through the mouth of the shouting man: provisional.

Usage: python tools_src/compose_knight_sounds.py [output_dir]   (default art/audio/knight)
"""

import sys
from pathlib import Path

import numpy as np

from compose_sounds import OUTPUT_DIR as AUDIO_DIR
from compose_sounds import RATE, fade_edges, filtered, normalized, outdoor_reverb, placed, recording, saturated, write_wav

OUTPUT_DIR = AUDIO_DIR / "knight"
# a man's voice slower than this is an ogre's, faster a boy's
VOICE_PACES = (0.92, 1.05)
VOICES = ("bandit_", "breath_")
# the shut vowel the breath borrows its mouth from: (recording, start s, seconds)
MOUTHS = {"breath_out": ("bandit_yell_haeldb_1", 0.2, 0.3), "breath_in": ("bandit_yell_haeldb_2", 0.35, 0.3)}
# the steel box round the head: its notes (Hz), how long each rings (s) and how loud against the voice
HELMET = ((410.0, 0.030, 0.10), (980.0, 0.022, 0.12), (1730.0, 0.016, 0.08), (2650.0, 0.010, 0.05))
# set: (peak, drive, variants); a variant: (seconds, layers)
# a layer: (recording, start s, seconds taken (0: to the end), pace (negative: backwards), gain, delay s, lowest and highest Hz,
# and the seconds in which it dies away to a third, if it goes faster than it was recorded)
SETS = {
    # a heavy man in plate who treads softly: the sole has the weight under it, cloth and one plate answer
    "step": (0.42, 1.1, [
        (0.34, [("punch_heavy_3", 0, 0, 0.8, 0.8, 0.0, 40, 500), ("gust", 21, 0.16, 1.0, 0.2, 0.0, 250, 1600)]),
        (0.36, [("punch_heavy_2", 0, 0, 1.1, 0.6, 0.0, 60, 900), ("punch_heavy_3", 0, 0, 1.2, 0.45, 0.11, 70, 600), ("rpg_chain_02", 0, 0.14, 0.7, 0.22, 0.12, 500, 6000)]),
        (0.42, [("gust", 22, 0.3, 1.0, 0.7, 0.0, 600, 3600), ("punch_heavy_1", 0, 0, 0.72, 0.8, 0.08, 40, 500)]),
        (0.26, [("cannon_blast", 0, 0.1, 1.7, 0.6, 0.0, 45, 420), ("rock_breaking", 0, 0.07, 0.6, 0.6, 0.0, 120, 2600), ("rpg_item_misc_03", 0, 0, 0.6, 0.25, 0.03, 400, 6000)]),
        (0.5, [("punch_heavy_3", 0, 0, 0.68, 0.8, 0.0, 40, 420), ("rpg_metal_02", 0.05, 0.24, 0.6, 0.3, 0.1, 250, 5000), ("gust", 23, 0.2, 1.0, 0.35, 0.18, 200, 1500)]),
    ]),
    # down from his throne (owner, 01/01): each step is all of his weight on the stone, then the plates and the daggers answer
    "march": (0.55, 1.3, [
        (0.55, [("cannon_blast", 0, 0.16, 1.2, 0.8, 0.0, 35, 420), ("punch_heavy_3", 0, 0, 0.7, 0.8, 0.0, 40, 600), ("rpg_metal_02", 0.05, 0.3, 0.6, 0.3, 0.07, 250, 5200), ("gust", 91, 0.24, 1.0, 0.2, 0.16, 250, 1600)]),
        (0.6, [("punch_heavy_1", 0, 0, 0.66, 0.9, 0.0, 35, 520), ("rock_breaking", 0, 0.08, 0.55, 0.5, 0.0, 90, 2200), ("rpg_chain_02", 0, 0.24, 0.6, 0.26, 0.09, 400, 6000), ("steel", 31, 0.3, 1.3, 0.05, 0.12, 900, 9000)]),
        (0.5, [("boom_low_short", 0.06, 0.3, 1.2, 0.8, 0.0, 34, 260), ("punch_heavy_2", 0, 0, 0.9, 0.6, 0.0, 60, 1000), ("rpg_metal_03", 0.08, 0.2, 0.5, 0.24, 0.08, 250, 5000)]),
        (0.62, [("punch_heavy_3", 0, 0, 0.62, 0.9, 0.0, 38, 460), ("cannon_blast", 0, 0.1, 1.5, 0.6, 0.0, 45, 500), ("rpg_chain_01", 0, 0.28, 0.55, 0.3, 0.1, 350, 5200), ("rpg_item_misc_03", 0, 0, 0.5, 0.16, 0.2, 300, 4500)]),
    ]),
    # the great sword goes into the floor before the throne: the stone gives, and the blade goes on ringing in it for the hall
    "plant": (0.9, 1.7, [
        (2.4, [("cannon_blast", 0, 0, 0.8, 1.0, 0.0, 28, 1300), ("boom_low_long", 0.08, 1.5, 0.9, 0.9, 0.0, 26, 240), ("rock_breaking", 0, 0, 0.7, 0.8, 0.0, 90, 7000), ("rock_falling", 0.15, 0, 0.8, 0.4, 0.12, 120, 6000), ("steel", 32, 2.2, 0.42, 0.5, 0.005, 180, 9000)]),
        (2.2, [("distant_explosion", 0, 1.2, 1.1, 0.8, 0.0, 28, 600), ("punch_heavy_1", 0, 0, 0.6, 1.0, 0.0, 35, 900), ("wham_shatter", 0, 0.5, 0.6, 0.5, 0.0, 150, 7000), ("rock_breaking", 0.1, 0.4, 0.5, 0.6, 0.02, 90, 5000), ("steel", 33, 2.0, 0.5, 0.55, 0.005, 220, 10000)]),
        (2.3, [("synthetic_explosion", 0, 1.3, 1.0, 0.8, 0.0, 26, 420), ("punch_heavy_3", 0, 0, 0.5, 1.0, 0.0, 40, 1100), ("rock_falling", 0, 0.5, 0.6, 0.8, 0.0, 100, 5200), ("rpg_metal_03", 0.08, 0, 0.42, 0.5, 0.0, 160, 7000), ("steel", 39, 2.1, 0.46, 0.5, 0.01, 200, 8000)]),
    ]),
    # he calls it, and it shakes in the stone: grit, the blade against its bed, and air drawn toward his hand
    "call": (0.7, 1.4, [
        (0.7, [("air_suck", 0.1, 0.6, 1.0, 0.9, 0.0, 120, 3600), ("rock_falling", 0.1, 0.6, 1.1, 0.6, 0.02, 200, 7000), ("rpg_metal_02", 0, 0.5, -0.5, 0.5, 0.1, 250, 7000), ("boom_low_short", 0.06, 0, 0.7, 0.5, 0.05, 30, 220)]),
        (0.75, [("spell_wind_5", 0.18, 0.9, -1.3, 0.9, 0.0, 80, 2400), ("rock_falling", 0.4, 0.6, 1.3, 0.6, 0.0, 250, 8000), ("rpg_chain_03", 0.05, 0.5, 0.6, 0.35, 0.08, 400, 6000), ("steel", 34, 0.5, 0.8, 0.12, 0.2, 500, 8000)]),
        (0.72, [("fire_whoosh_deep", 2.2, 0.7, -1.2, 0.8, 0.0, 90, 2600), ("rock_breaking", 0.1, 0.5, 1.5, 0.45, 0.05, 220, 6500), ("rpg_metal_03", 0.08, 0.5, -0.6, 0.45, 0.16, 300, 7000), ("cannon_blast", 0, 0.3, 0.7, 0.5, 0.1, 30, 200)]),
    ]),
    # out of the floor at once, with the fire after it
    "rip": (0.9, 1.7, [
        (1.5, [("rock_breaking", 0, 0, 0.85, 1.0, 0.0, 90, 8000), ("cannon_blast", 0, 0, 1.0, 0.8, 0.0, 32, 900), ("steel", 35, 1.2, 0.75, 0.6, 0.01, 350, 11000), ("fire_burst_flash", 0, 0, 0.8, 0.8, 0.03, 90, 8000), ("rock_falling", 0.15, 0, 0.9, 0.4, 0.2, 200, 7000)]),
        (1.4, [("wham_shatter", 0, 0.5, 0.75, 0.9, 0.0, 120, 8000), ("punch_heavy_1", 0, 0, 0.7, 0.9, 0.0, 35, 900), ("rpg_metal_03", 0.08, 0, 0.6, 0.6, 0.0, 300, 9000), ("steel", 36, 1.0, 0.9, 0.5, 0.02, 400, 12000), ("fire_whoosh_deep", 2.2, 0.9, 1.3, 0.5, 0.02, 120, 2400)]),
        (1.45, [("rock_falling", 0, 0.7, 1.2, 1.0, 0.0, 120, 8000), ("distant_explosion", 0, 0.8, 1.5, 0.8, 0.0, 34, 700), ("rpg_metal_02", 0.05, 0.4, 0.7, 0.7, 0.0, 300, 10000), ("steel", 40, 1.1, 0.65, 0.55, 0.01, 300, 10000), ("fireball_whoosh", 0.2, 1.0, 1.2, 0.7, 0.03, 90, 5000)]),
    ]),
    # end over end through the hall: the long blade beats the air once in each turn, lower and nearer, and its fire tears
    "flight": (0.85, 1.5, [
        (1.55, [("gust", 92, 0.3, 1.0, 0.50, 0.14, 70, 900), ("whoosh_punch", 0.05, 0.22, 1.00, 0.25, 0.16, 120, 6000), ("gust", 93, 0.3, 1.0, 0.62, 0.38, 90, 1160), ("whoosh_punch", 0.05, 0.22, 1.08, 0.35, 0.40, 120, 6000), ("gust", 94, 0.3, 1.0, 0.74, 0.62, 110, 1420), ("whoosh_punch", 0.05, 0.22, 1.16, 0.45, 0.64, 120, 6000), ("gust", 95, 0.3, 1.0, 0.86, 0.86, 130, 1680), ("whoosh_punch", 0.05, 0.22, 1.24, 0.55, 0.88, 120, 6000), ("gust", 96, 0.3, 1.0, 0.98, 1.10, 150, 1940), ("whoosh_punch", 0.05, 0.22, 1.32, 0.65, 1.12, 120, 6000), ("flamethrower_roar", 1.9, 1.3, 1.1, 0.35, 0.05, 300, 7000)]),
        (1.55, [("gust", 97, 0.3, 1.0, 0.50, 0.14, 90, 900), ("whoosh_punch", 0.05, 0.22, 1.00, 0.25, 0.16, 120, 6000), ("gust", 98, 0.3, 1.0, 0.62, 0.38, 110, 1160), ("whoosh_punch", 0.05, 0.22, 1.08, 0.35, 0.40, 120, 6000), ("gust", 99, 0.3, 1.0, 0.74, 0.62, 130, 1420), ("whoosh_punch", 0.05, 0.22, 1.16, 0.45, 0.64, 120, 6000), ("gust", 100, 0.3, 1.0, 0.86, 0.86, 150, 1680), ("whoosh_punch", 0.05, 0.22, 1.24, 0.55, 0.88, 120, 6000), ("gust", 101, 0.3, 1.0, 0.98, 1.10, 170, 1940), ("whoosh_punch", 0.05, 0.22, 1.32, 0.65, 1.12, 120, 6000), ("fireball_whoosh", 0.2, 1.4, 1.0, 0.5, 0.0, 60, 1800)]),
    ]),
    # the hilt slams into his hand: steel on steel, the weight of it through all of him, and the blade rings
    "catch": (0.95, 1.8, [
        (1.7, [("rpg_metal_03", 0.08, 0, 0.55, 0.9, 0.0, 250, 9000), ("punch_heavy_2", 0, 0, 0.8, 1.0, 0.0, 45, 1500), ("cannon_blast", 0, 0, 1.0, 0.9, 0.0, 30, 900), ("steel", 37, 1.5, 0.62, 0.65, 0.004, 300, 11000), ("fire_burst_flash", 0, 0, 0.9, 0.6, 0.03, 110, 7000)]),
        (1.6, [("rpg_metal_02", 0.05, 0.4, 0.5, 0.9, 0.0, 220, 8000), ("punch_heavy_1", 0, 0, 0.75, 1.0, 0.0, 40, 1200), ("boom_low_short", 0.06, 0, 0.9, 0.9, 0.0, 28, 300), ("steel", 38, 1.4, 0.55, 0.7, 0.006, 260, 10000), ("rpg_spell_fire_07", 0, 0, 0.7, 0.5, 0.02, 120, 4000)]),
        (1.65, [("rpg_chain_01", 0, 0.3, 0.45, 0.6, 0.0, 200, 7000), ("punch_heavy_3", 0, 0, 0.6, 1.0, 0.0, 40, 1400), ("wham_shatter", 0, 0.3, 1.0, 0.45, 0.0, 300, 9000), ("steel", 41, 1.5, 0.7, 0.75, 0.003, 340, 12000), ("fireball_whoosh", 0.3, 0.8, 1.1, 0.5, 0.02, 110, 5000)]),
    ]),
    # at the run the feet are quick and low, and the torn cape beats behind
    "stride": (0.38, 1.1, [
        (0.2, [("punch_heavy_3", 0, 0, 1.1, 0.9, 0.0, 50, 500), ("gust", 31, 0.14, 1.0, 0.35, 0.05, 160, 1200)]),
        (0.3, [("punch_heavy_2", 0, 0, 1.4, 0.5, 0.0, 90, 1200), ("gust", 32, 0.26, 1.0, 0.9, 0.04, 500, 3800), ("rpg_chain_02", 0, 0.14, 0.8, 0.12, 0.05, 500, 6000)]),
        (0.32, [("punch_heavy_1", 0, 0, 0.75, 0.9, 0.0, 40, 300), ("punch_heavy_3", 0, 0, 1.3, 0.35, 0.09, 80, 700), ("gust", 33, 0.16, 1.0, 0.5, 0.14, 120, 700)]),
        (0.22, [("rock_breaking", 0, 0.05, 0.7, 0.5, 0.0, 150, 2600), ("cannon_blast", 0, 0.08, 2.0, 0.6, 0.0, 60, 420), ("rpg_metal_02", 0.32, 0.12, 0.85, 0.16, 0.03, 400, 6000)]),
        (0.34, [("gust", 34, 0.3, 1.0, 1.0, 0.0, 180, 900), ("punch_heavy_3", 0, 0, 0.9, 0.8, 0.07, 45, 420)]),
    ]),
    # he throws himself at the prey: cloth and air gather and tear away, no cry
    "rush": (0.55, 1.2, [
        (0.6, [("gust", 41, 0.5, 1.0, 1.0, 0.0, 90, 700), ("spell_wind_5", 0.18, 0.7, 1.7, 0.7, 0.02, 60, 1600), ("gust", 42, 0.34, 1.0, 0.16, 0.12, 2200, 8000)]),
        (0.42, [("punch_heavy_1", 0, 0, 0.8, 0.9, 0.0, 40, 300), ("gust", 43, 0.3, 1.0, 0.8, 0.06, 300, 2600), ("rpg_chain_03", 0.05, 0.2, 0.7, 0.07, 0.04, 500, 5000)]),
        (0.75, [("fireball_whoosh", 0.3, 0.9, 1.3, 0.9, 0.0, 40, 500), ("gust", 44, 0.22, 1.0, 0.6, 0.0, 600, 4000), ("gust", 45, 0.3, 1.0, 0.5, 0.3, 400, 2400)]),
    ]),
    # the breath he lets go of, or only the plates shifting: he is nearly silent
    "effort": (0.34, 1.1, [
        (0.34, [("breath_out", 0, 0.24, 1.0, 1.0, 0.03, 160, 3200), ("gust", 51, 0.26, 1.0, 0.4, 0.0, 150, 1200)]),
        (0.3, [("gust", 52, 0.26, 1.0, 1.0, 0.0, 140, 1000), ("rpg_metal_02", 0, 0.24, 0.55, 0.14, 0.02, 250, 3500)]),
        (0.36, [("bandit_grunt_haeldb_2", 0.36, 0.2, 0.92, 0.5, 0.05, 90, 2200), ("gust", 53, 0.3, 1.0, 0.7, 0.0, 180, 1500)]),
        (0.28, [("gust", 54, 0.24, 1.0, 1.0, 0.0, 110, 800), ("rpg_chain_01", 0, 0.2, 0.6, 0.08, 0.04, 500, 4500)]),
        (0.4, [("breath_in", 0, 0.26, 1.0, 0.9, 0.0, 200, 3600), ("rpg_item_misc_03", 0, 0, 0.5, 0.08, 0.16, 300, 4000)]),
    ]),
    # a wide body of air that swells for a sixth of a second and opens on top where the blade is fastest (measured on the
    # fight the owner sent): one blade, both, a deep one, a long one, one that leaves the steel ringing
    "cut_daggers": (0.62, 1.3, [
        (0.3, [("gust", 1, 0.24, 1.0, 1.0, 0.02, 240, 1100), ("whoosh_punch", 0.12, 0.16, 1.9, 0.6, 0.08, 300, 9000), ("gust", 2, 0.12, 1.0, 0.35, 0.09, 3000, 11000)]),
        (0.44, [("gust", 3, 0.16, 1.0, 1.0, 0.0, 130, 700), ("whoosh_punch", 0.12, 0.14, 1.8, 0.4, 0.04, 200, 7000), ("gust", 4, 0.2, 1.0, 1.0, 0.19, 100, 480), ("swish_5", 0, 0, 0.7, 0.6, 0.23, 180, 6000)]),
        (0.6, [("fireball_whoosh", 0.3, 1.0, 1.5, 0.6, 0.0, 60, 420), ("gust", 5, 0.56, 1.0, 1.0, 0.0, 60, 300)]),
        (0.5, [("air_slash", 0, 0, 0.5, 0.7, 0.06, 200, 4000), ("gust", 7, 0.22, 1.0, 0.8, 0.03, 100, 420), ("gust", 6, 0.4, 1.0, 0.7, 0.1, 1800, 9000)]),
        (0.5, [("gust", 8, 0.2, 1.0, 0.9, 0.05, 160, 760), ("whoosh_punch", 0, 0.3, 1.3, 0.5, 0.05, 120, 5000), ("steel", 1, 0.36, 1.0, 0.2, 0.15, 900, 13000)]),
    ]),
    # the same air under a blade as long as a man: lower, wider, and slow to leave
    "cut_sword": (0.78, 1.5, [
        (0.62, [("gust", 11, 0.42, 1.0, 1.0, 0.0, 70, 360), ("whoosh_punch", 0, 0, 0.8, 0.8, 0.04, 80, 5000)]),
        (0.8, [("fireball_whoosh", 0.3, 1.0, 1.25, 1.0, 0.0, 45, 900), ("gust", 12, 0.3, 1.0, 0.7, 0.04, 90, 420), ("gust", 13, 0.4, 1.0, 0.3, 0.16, 1600, 8000)]),
        (0.6, [("gust", 16, 0.28, 1.0, 1.0, 0.02, 160, 900), ("whoosh_punch", 0.05, 0.4, 1.1, 0.7, 0.05, 140, 9000), ("steel", 2, 0.45, 1.0, 0.2, 0.17, 500, 10000)]),
        (0.85, [("gust", 14, 0.3, 1.0, 0.7, 0.0, 60, 300), ("gust", 17, 0.44, 1.0, 1.0, 0.16, 70, 420), ("air_slash", 0, 0, 0.4, 0.6, 0.2, 100, 3600)]),
        (0.5, [("whoosh_punch", 0.08, 0.24, 0.8, 0.9, 0.04, 100, 7000), ("cannon_blast", 0, 0.2, 1.3, 0.7, 0.15, 35, 300)]),
    ]),
    # the lightning of the daggers and the fire of the great sword, over the air of each cut and as the blade comes to his
    # hand (owner, 01/01): recordings alone, nothing synthesised. An arc snaps and fizzes, snaps twice, gathers and lets go,
    # hums low and spits, or only spits; flames burst, swell, tear past, or breathe low and leave embers
    "crackle": (0.55, 1.4, [
        (0.45, [("spell_lightning_1", 0.5, 0.36, 1.5, 0.9, 0.02, 250, 7000, 0.07), ("electric_arcs", 8.1, 0.4, 1.1, 0.6, 0.02, 1200, 13000, 0.14)]),
        (0.5, [("spell_lightning_2", 0.46, 0.2, 1.7, 0.7, 0.0, 300, 6000, 0.03), ("spell_lightning_2", 0.5, 0.3, 1.3, 1.0, 0.17, 250, 8000, 0.06), ("welding_sparks", 1.6, 0.3, 1.2, 0.5, 0.2, 1500, 13000, 0.1)]),
        (0.5, [("spell_lightning_4", 0.82, 0.3, -1.7, 0.6, 0.0, 400, 9000), ("thunder_whip", 0.1, 0.3, 1.6, 1.0, 0.2, 400, 9000, 0.05), ("electric_arcs", 4.75, 0.2, 1.0, 0.5, 0.22, 1200, 13000, 0.08)]),
        (0.6, [("spell_lightning_3", 0.62, 0.5, 1.1, 1.0, 0.0, 120, 2200, 0.2), ("welding_sparks", 0.74, 0.3, 1.0, 0.35, 0.28, 2500, 13000, 0.06)]),
        (0.4, [("welding_sparks", 1.06, 0.12, 1.4, 0.8, 0.0, 1800, 14000, 0.03), ("welding_sparks", 2.01, 0.12, 1.2, 0.5, 0.11, 2200, 14000, 0.03), ("electric_arcs", 6.97, 0.16, 1.4, 0.9, 0.19, 900, 14000, 0.05)]),
    ]),
    "blaze": (0.6, 1.4, [
        (0.95, [("fire_burst_flash", 0, 0, 0.9, 0.9, 0.03, 110, 7000), ("flamethrower_blast", 0.12, 0.9, 1.35, 0.6, 0.0, 180, 3600, 0.2), ("rpg_spell_fire_03", 0.08, 0.9, 1.1, 0.75, 0.02, 900, 13000, 0.3)]),
        (1.0, [("rpg_spell_fire_07", 0, 0, 0.62, 1.0, 0.0, 120, 3000), ("air_suck", 0.45, 0.5, 1.0, 0.6, 0.0, 200, 4000), ("flamethrower_roar", 1.9, 0.6, 1.2, 0.5, 0.3, 400, 9000, 0.12)]),
        (0.7, [("fireball_whoosh", 0.42, 0.6, 2.1, 0.8, 0.0, 200, 4000, 0.16), ("rpg_spell_fire_05", 0.14, 0.6, 1.7, 0.9, 0.0, 900, 14000, 0.12)]),
        (1.1, [("fire_whoosh_deep", 2.2, 0.8, 1.4, 0.35, 0.0, 160, 1600, 0.25), ("rpg_spell_fire_04", 0.12, 0.7, 0.8, 0.5, 0.05, 300, 5000, 0.3), ("fire_crackle", 0.45, 1.0, 1.0, 0.7, 0.08, 1500, 13000, 0.5)]),
    ]),
    # the floor bursts in flames under the great sword (KnightPyre): a breath of fire that opens at once, roars and dies in embers
    "pyre": (0.8, 1.6, [
        (2.0, [("fire_burst_flash", 0, 0, 0.7, 1.0, 0.0, 60, 9000), ("flamethrower_blast", 0.1, 1.7, 0.95, 0.5, 0.02, 90, 3200, 0.5), ("rpg_spell_fire_04", 0.06, 0, 0.85, 0.7, 0.0, 900, 13000, 0.4), ("fire_crackle", 0.45, 1.6, 1.0, 0.45, 0.3, 900, 12000, 0.7)]),
        (1.8, [("fire_whoosh_deep", 0.15, 1.6, 1.1, 0.4, 0.0, 70, 1600, 0.45), ("rpg_spell_fire_03", 0.05, 0, 0.85, 0.8, 0.0, 700, 13000, 0.45), ("rpg_spell_fire_07", 0, 0, 0.6, 0.9, 0.03, 90, 4000)]),
        (2.1, [("synthetic_explosion", 0, 0.7, 0.9, 0.8, 0.0, 60, 5000, 0.1), ("fireball_whoosh", 0.3, 1.5, 0.95, 0.8, 0.1, 70, 2000, 0.5), ("flamethrower_roar", 4.8, 1.8, 0.9, 0.9, 0.16, 300, 9000, 0.35), ("fire_crackle", 1.45, 1.6, 0.9, 0.4, 0.4, 900, 12000, 0.7)]),
    ]),
    # both at once out of the belt, one after the other, dragged out long: steel along leather, then a short clear ring
    "draw_daggers": (0.5, 1.2, [
        (0.5, [("gust", 61, 0.22, 1.0, 0.5, 0.0, 700, 5000), ("rpg_metal_02", 0.1, 0.24, 0.8, 0.6, 0.02, 400, 9000), ("steel", 3, 0.36, 1.35, 0.4, 0.12, 900, 12000)]),
        (0.7, [("rpg_metal_03", 0.08, 0.16, 0.8, 0.5, 0.0, 500, 9000), ("steel", 4, 0.3, 1.5, 0.35, 0.1, 900, 13000), ("rpg_metal_02", 0.1, 0.2, 0.95, 0.5, 0.26, 500, 10000), ("steel", 5, 0.32, 1.25, 0.4, 0.36, 900, 13000)]),
        (0.85, [("rpg_metal_02", 0, 0.42, -0.5, 0.8, 0.0, 250, 6000), ("gust", 62, 0.5, 1.0, 0.4, 0.05, 300, 2500), ("steel", 6, 0.4, 1.1, 0.35, 0.42, 700, 11000)]),
        (0.42, [("gust", 63, 0.26, 1.0, 1.0, 0.0, 150, 900), ("rpg_metal_03", 0.08, 0, 0.7, 0.4, 0.06, 400, 8000), ("punch_heavy_2", 0, 0, 1.1, 0.4, 0.2, 60, 700)]),
    ]),
    "draw_sword": (0.7, 1.3, [
        (1.15, [("rpg_metal_02", 0, 0, 0.5, 0.8, 0.0, 180, 7000), ("gust", 71, 0.6, 1.0, 0.7, 0.2, 80, 600), ("steel", 7, 0.8, 0.62, 0.55, 0.32, 300, 10000)]),
        (1.0, [("rpg_metal_03", 0, 0, -0.42, 0.7, 0.0, 250, 7000), ("steel", 8, 0.7, 0.7, 0.5, 0.36, 350, 11000), ("spell_wind_5", 0.18, 0.8, 1.5, 0.6, 0.3, 50, 1200)]),
        (1.3, [("gust", 72, 0.7, 1.0, 0.6, 0.0, 200, 1800), ("rpg_metal_02", 0.05, 0.4, -0.42, 0.7, 0.12, 200, 6000), ("steel", 9, 0.8, 0.55, 0.6, 0.5, 280, 9000)]),
    ]),
    # his plates turn the blade away: a hard dead knock with weight, and the steel answers after it
    "ward": (0.75, 1.6, [
        (0.5, [("punch_heavy_2", 0, 0, 1.0, 0.9, 0.0, 60, 1800), ("rpg_metal_03", 0.08, 0.15, 0.7, 0.7, 0.0, 400, 9000), ("steel", 10, 0.4, 0.9, 0.4, 0.004, 400, 9000)]),
        (0.65, [("punch_heavy_1", 0, 0, 0.9, 0.8, 0.0, 50, 1500), ("rpg_metal_02", 0, 0.3, -0.5, 0.6, 0.02, 250, 8000), ("steel", 11, 0.5, 0.75, 0.4, 0.01, 300, 8000)]),
        (0.45, [("rock_breaking", 0, 0.1, 0.6, 0.8, 0.0, 60, 2600), ("rpg_metal_02", 0.12, 0.2, 0.5, 0.8, 0.0, 200, 7000)]),
        (0.6, [("wham_shatter", 0, 0.12, 0.6, 0.5, 0.0, 200, 5000), ("punch_heavy_3", 0, 0, 0.9, 0.9, 0.0, 50, 900), ("steel", 12, 0.5, 1.1, 0.35, 0.006, 500, 10000)]),
        (0.5, [("cannon_blast", 0, 0.16, 1.4, 0.7, 0.0, 45, 600), ("rpg_metal_03", 0.08, 0.2, 0.55, 0.8, 0.0, 300, 7000), ("steel", 13, 0.4, 0.65, 0.3, 0.02, 300, 7000)]),
    ]),
    # the weight comes down after the air: a deep push that goes on under the stone, blades into the floor on top
    "slam": (0.85, 1.8, [
        (1.2, [("boom_low_short", 0.06, 0, 0.9, 1.0, 0.0, 28, 300), ("cannon_blast", 0, 0, 0.9, 0.7, 0.0, 30, 1200), ("rock_breaking", 0, 0, 0.8, 0.45, 0.01, 90, 6000), ("steel", 14, 0.5, 0.8, 0.12, 0.01, 400, 9000)]),
        (1.1, [("distant_explosion", 0, 0.9, 1.3, 0.8, 0.0, 30, 700), ("punch_heavy_1", 0, 0, 0.7, 0.9, 0.0, 35, 900), ("rock_falling", 0.15, 0, 0.7, 0.55, 0.02, 80, 6000), ("rpg_metal_03", 0.08, 0, 0.5, 0.25, 0.0, 300, 7000)]),
        (1.4, [("boom_low_long", 0.08, 1.1, 1.0, 1.0, 0.0, 28, 260), ("cannon_blast", 0.0, 0.5, 1.1, 0.7, 0.0, 35, 1500), ("wham_shatter", 0, 0.4, 0.7, 0.3, 0.0, 200, 7000), ("rock_breaking", 0.2, 0.3, 0.6, 0.4, 0.14, 100, 5000)]),
    ]),
    # the last oath: one long shout from the bottom of the chest, the air of his power rising under it
    "roar": (0.85, 1.6, [
        (1.7, [("spell_wind_1", 0.3, 1.2, 0.9, 0.8, 0.0, 40, 900), ("bandit_yell_haeldb_1", 0, 0, 0.92, 1.0, 0.12, 80, 5000), ("boom_low_short", 0.06, 0, 0.8, 0.7, 0.12, 28, 260), ("steel", 15, 0.9, 0.5, 0.12, 0.14, 250, 6000)]),
        (1.6, [("fireball_whoosh", 0.2, 1.4, 1.1, 0.7, 0.0, 40, 1100), ("bandit_yell_haeldb_2", 0.25, 0, 0.92, 1.0, 0.16, 80, 5000), ("cannon_blast", 0, 0.7, 0.9, 0.6, 0.16, 30, 400)]),
        (2.0, [("breath_in", 0, 0.34, 1.0, 0.45, 0.0, 250, 5000), ("bandit_yell_haeldb_2", 0.27, 0.22, 0.94, 0.6, 0.36, 80, 4500), ("bandit_yell_haeldb_1", 0.05, 0, 0.92, 1.0, 0.7, 80, 5000), ("spell_wind_5", 0.1, 1.2, 0.9, 0.8, 0.6, 40, 800)]),
    ]),
    # the last breath, then the weight of him: knees first, all at once, or the sword before him
    "fall": (0.8, 1.4, [
        (2.4, [("bandit_grunt_haeldb_2", 0.33, 0, 0.92, 0.6, 0.0, 80, 4000), ("breath_out", 5, 0.7, 1.0, 0.4, 0.3, 160, 4500), ("punch_heavy_1", 0, 0, 0.6, 0.9, 0.75, 35, 700), ("rpg_metal_02", 0, 0, 0.5, 0.4, 0.78, 200, 6000), ("cannon_blast", 0, 0.4, 0.9, 0.9, 1.1, 30, 800), ("steel", 16, 0.7, 0.55, 0.3, 1.14, 250, 7000)]),
        (1.9, [("bandit_yell_haeldb_1", 0.4, 0.4, 0.92, 0.5, 0.0, 80, 3800), ("breath_out", 6, 0.5, 1.0, 0.35, 0.35, 160, 4500), ("boom_low_short", 0.06, 0, 0.9, 0.9, 0.6, 28, 300), ("rock_falling", 0.15, 0, 0.7, 0.5, 0.6, 60, 4000), ("rpg_metal_02", 0.12, 0, 0.45, 0.6, 0.62, 150, 6000), ("steel", 17, 0.6, 0.7, 0.2, 0.9, 300, 8000)]),
        (2.7, [("steel", 18, 1.0, 0.6, 0.6, 0.0, 300, 9000), ("punch_heavy_2", 0, 0, 0.8, 0.6, 0.0, 50, 900), ("breath_out", 7, 0.9, 1.0, 0.5, 0.5, 160, 4500), ("cannon_blast", 0, 0.5, 0.8, 1.0, 1.45, 30, 700), ("rock_breaking", 0, 0.3, 0.55, 0.5, 1.45, 50, 3500), ("rpg_metal_03", 0.08, 0, 0.45, 0.4, 1.5, 200, 6000)]),
    ]),
}


def gust(take: int, seconds: float) -> np.ndarray:
    """Air pushed aside by something big and quick: noise that swells to its fastest a little before the middle and goes
    as fast as it came, never quite even."""
    generator = np.random.default_rng(7400 + take)
    way = np.linspace(0.0, 1.0, int(seconds * RATE))
    swell = np.exp(-0.5 * ((way - 0.45) / np.where(way < 0.45, 0.17, 0.2)) ** 2) * np.minimum(1.0, (1.0 - way) / 0.12)
    uneven = np.interp(way, np.linspace(0.0, 1.0, 9), generator.uniform(0.72, 1.0, 9))

    return generator.normal(size=len(way)) * swell * uneven


def steel(take: int, seconds: float, pitch: float) -> np.ndarray:
    """A blade that rings: the notes of a bar held at one end, never in tune with one another, the high ones gone first."""
    generator = np.random.default_rng(7600 + take)
    moment = np.arange(int(seconds * RATE)) / RATE
    notes = np.array((1.0, 1.71, 2.76, 3.9, 5.4, 7.1, 8.93)) * 1120.0 * pitch * generator.uniform(0.97, 1.03, 7)
    lasts = seconds * 0.42 / (1.0 + np.arange(7) * 0.55)
    ring = sum(np.sin(2.0 * np.pi * note * moment + generator.uniform(0.0, 6.0)) * np.exp(-moment / last) / (1.0 + index * 0.45) for index, (note, last) in enumerate(zip(notes, lasts)))
    beat = 1.0 + 0.25 * np.sin(2.0 * np.pi * generator.uniform(17.0, 29.0) * moment)

    return ring * beat * np.minimum(1.0, moment / 0.004)


def attacked(sound: np.ndarray) -> np.ndarray:
    """The recording from where it is first a quarter as loud as its peak (a breath before): a cue must not come late."""
    first = int(np.argmax(np.abs(sound) > np.abs(sound).max() * 0.25))

    return sound[max(first - int(0.02 * RATE), 0):]


def breathed(kind: str, take: int, seconds: float) -> np.ndarray:
    """A breath as long as seconds: noise through the mouth of a man shouting (the smoothed spectrum of his vowel).
    Going out it bursts and dies away, coming in it swells and stops."""
    name, start, length = MOUTHS[kind]
    vowel = recording(name, start)[: int(length * RATE)]
    count = int(seconds * RATE)
    heard = np.abs(np.fft.rfft(vowel * np.hanning(len(vowel)), count))
    width = max(3, int(350.0 * seconds))
    mouth = np.convolve(heard, np.hanning(width), "same")
    noise = np.fft.irfft(np.fft.rfft(np.random.default_rng(7100 + take).normal(size=count)) * mouth, count)
    way = np.linspace(0.0, 1.0, count)
    swell = {"breath_out": np.minimum(1.0, way / 0.12) * (1.0 - way) ** 1.3, "breath_in": way**1.2 * np.minimum(1.0, (1.0 - way) / 0.1)}

    return noise * swell[kind]


def helmeted(voice: np.ndarray) -> np.ndarray:
    """The voice from inside the helmet: muffled, and the steel round it answering for a moment."""
    moment = np.arange(int(0.12 * RATE)) / RATE
    ring = sum(gain * np.sin(2.0 * np.pi * note * moment) * np.exp(-moment / seconds) for note, seconds, gain in HELMET)
    size = len(voice) + len(ring)
    answer = np.fft.irfft(np.fft.rfft(voice, size) * np.fft.rfft(ring, size), size)
    muffled = np.concatenate([filtered(voice, 140, 3400), np.zeros(len(ring))])

    return muffled + 0.45 * answer / (np.abs(answer).max() + 1e-9) * np.abs(muffled).max()


def layered(source: str, start: float, seconds: float, pace: float, low: float, high: float) -> np.ndarray:
    is_voice = source.startswith(VOICES)

    assert "creature" not in source and (not is_voice or VOICE_PACES[0] <= pace <= VOICE_PACES[1]), f"not a man's voice: {source} at {pace}"

    if source == "gust":
        return fade_edges(filtered(gust(int(start), seconds), low, high), 0.004, 0.02)

    if source == "steel":
        return fade_edges(filtered(steel(int(start), seconds, pace), low, high), 0.001, 0.05)

    if source in MOUTHS:
        return helmeted(fade_edges(filtered(breathed(source, int(start), seconds), low, high), 0.01, 0.04))

    taken = recording(source, start, abs(pace))
    taken = taken[: int(seconds / abs(pace) * RATE)] if seconds > 0 else taken
    # a stretch cut out of a shout must open and close like a mouth, not like a switch
    taken = fade_edges(filtered(attacked(taken[::-1] if pace < 0 else taken), low, high), 0.012 if is_voice else 0.002, 0.09 if is_voice else 0.04)

    return helmeted(taken) if is_voice else taken


def sound(name: str, variant: int) -> np.ndarray:
    peak, drive, variants = SETS[name]
    seconds, layers = variants[variant - 1]
    length = int(seconds * RATE)
    mix = np.zeros(length)

    for source, start, taken, pace, gain, delay, low, high, *dies in layers:
        layer = layered(source, start, taken, pace, low, high)

        if dies:
            layer = layer * np.exp(-np.arange(len(layer)) / RATE / dies[0])

        mix += placed(layer / (np.abs(layer).max() + 1e-9), length, int(delay * RATE)) * gain

    generator = np.random.default_rng(7000 + variant)
    wet = outdoor_reverb(saturated(mix, drive), 0.45, 4500.0, 0.08, generator)[: length + int(0.15 * RATE)]

    return normalized(fade_edges(wet, 0.001, 0.12), peak)


def heard_as(made: np.ndarray, frames: int = 100, bands: int = 30) -> np.ndarray:
    """The first second as the ear takes it: loudness (dB, 60 under the peak at most) per band and hundredth of a second."""
    edges = np.geomspace(80.0, 14000.0, bands + 1)
    padded = np.concatenate([made, np.zeros(RATE + 1024)])
    frequencies = np.fft.rfftfreq(1024, 1.0 / RATE)
    power = np.abs(np.fft.rfft(np.stack([padded[at * RATE // 100 :][:1024] for at in range(frames)]) * np.hanning(1024))) ** 2
    share = np.stack([(frequencies >= low - 22) & (frequencies < high + 22) for low, high in zip(edges, edges[1:])], 1)
    loud = 10.0 * np.log10(power @ share + 1e-12)

    return np.maximum(loud - loud.max(), -60.0)


def likeness(sounds: list) -> tuple:
    """How alike the variants of a set are, pair by pair (1: the same sound): the mean and the most."""
    heard = [heard_as(made).ravel() for made in sounds]
    pairs = np.corrcoef(heard)[np.triu_indices(len(heard), 1)]

    return float(pairs.mean()), float(pairs.max())


def write_randomizer(path: Path, names: list, folder: str = "knight") -> None:
    """The set as one Godot stream: a variant at random, with a little jitter of pitch and volume."""
    resources = [f'[ext_resource type="AudioStream" path="res://art/audio/{folder}/{name}.wav" id="{index}"]' for index, name in enumerate(names, 1)]
    streams = [f'stream_{index - 1}/stream = ExtResource("{index}")' for index in range(1, len(names) + 1)]
    header = [f'[gd_resource type="AudioStreamRandomizer" load_steps={len(names) + 1} format=3]', ""]
    body = ["", "[resource]", "random_pitch = 1.05", "random_volume_offset_db = 1.0", f"streams_count = {len(names)}"]

    path.write_text("\n".join(header + resources + body + streams) + "\n", encoding="utf-8", newline="\n")


def main() -> None:
    output_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    output_dir.mkdir(parents=True, exist_ok=True)

    for name, (_, _, variants) in SETS.items():
        names = [f"knight_{name}_{variant}" for variant in range(1, len(variants) + 1)]
        sounds = [sound(name, variant) for variant in range(1, len(variants) + 1)]

        for file_name, made in zip(names, sounds):
            write_wav(output_dir / f"{file_name}.wav", made)
            print(f"SOUND {file_name}: {len(made) / RATE:.2f} s, rms {np.sqrt(np.mean(made**2)):.3f}")

        print("LIKENESS {}: mean {:.2f}, most {:.2f}".format(name, *likeness(sounds)))
        write_randomizer(output_dir / f"knight_{name}.tres", names)


if __name__ == "__main__":
    main()
