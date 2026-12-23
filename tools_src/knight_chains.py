"""What runs into what in the forsworn knight's chains: for every pair, a short clip that starts in the very pose the
blow before stopped in and ends in the wound-up pose of the next one, where the next one's own clip takes over
(`<next>_from_<before>`, BossBody.perform). Baked by boss_knight_moves.py.

The same numbers are in features/floor/knight_moves.gd (joins, link, carry, then), in seconds;
tests/unit/test_boss_knight.gd holds them together.
"""

import sword_rig
from sword_rig import DIRECTION_CHANNELS, P, over_the_front

# a foot that goes further than this between two blows (m) steps, this high
STEPS_FROM = 0.2
STEP_LIFT = P(0.0, 0.0, 0.07)

# clip: (frame of its wound-up pose, where the clip before runs into it; frame it stops at to run into the next)
FRAMES = {
    "twin_fangs": (11, 36.5), "viper_lunge": (10, 30), "whirling_fangs": (11, 42), "fang_flurry": (11, 54), "low_rake": (10, 26),
    "parting_cut": (10, 33), "falling_scissors": (8, 36), "drawn_fangs": (7, 42),
    "cross_cuts": (14, 58.5), "held_overhead": (18, 49.5), "lunging_thrust": (19, 37.5), "wide_spin": (14, 36), "low_reap": (14, 34.5),
    "rising_cleave": (14, 34.5), "broken_vow": (14, 87), "falling_judgement": (10, 43.5), "drawn_judgement": (7, 45),
    "Winded": (8, None), "Dagger_Winded": (8, None),
}
# frames of its start a blow skips when it is run into (link): the daggers are there at once, the sword takes its time
LINKS = {
    "twin_fangs": 6, "viper_lunge": 5, "whirling_fangs": 6, "fang_flurry": 6, "low_rake": 5, "parting_cut": 5, "falling_scissors": 3,
    "cross_cuts": 4, "held_overhead": 6, "lunging_thrust": 7, "wide_spin": 4, "low_reap": 4, "rising_cleave": 4, "falling_judgement": 0,
}
FOLLOWS = {
    "twin_fangs": ("low_rake", "whirling_fangs", "parting_cut", "drawn_judgement", "Dagger_Winded"),
    "viper_lunge": ("twin_fangs", "low_rake", "drawn_judgement", "Dagger_Winded"),
    "whirling_fangs": ("falling_scissors", "parting_cut", "drawn_judgement", "Dagger_Winded"),
    "fang_flurry": ("parting_cut", "drawn_judgement", "Dagger_Winded"),
    "low_rake": ("fang_flurry", "falling_scissors", "drawn_judgement", "Dagger_Winded"),
    "parting_cut": ("viper_lunge", "drawn_judgement", "Dagger_Winded"),
    "falling_scissors": ("twin_fangs", "drawn_judgement", "Dagger_Winded"),
    "drawn_fangs": ("whirling_fangs", "fang_flurry", "parting_cut", "viper_lunge", "Dagger_Winded"),
    "cross_cuts": ("held_overhead", "wide_spin", "rising_cleave", "lunging_thrust", "drawn_fangs", "Winded"),
    "low_reap": ("rising_cleave", "wide_spin", "falling_judgement", "drawn_fangs", "Winded"),
    "rising_cleave": ("held_overhead", "low_reap", "falling_judgement", "drawn_fangs", "Winded"),
    "wide_spin": ("low_reap", "lunging_thrust", "drawn_fangs", "Winded"),
    "lunging_thrust": ("rising_cleave", "low_reap", "falling_judgement", "drawn_fangs", "Winded"),
    "held_overhead": ("rising_cleave", "low_reap", "lunging_thrust", "drawn_fangs", "Winded"),
    "broken_vow": ("falling_judgement", "rising_cleave", "drawn_fangs", "Winded"),
    "falling_judgement": ("wide_spin", "lunging_thrust", "drawn_fangs", "Winded"),
    "drawn_judgement": ("cross_cuts", "wide_spin", "low_reap", "lunging_thrust", "Winded"),
}


def name_of(clip: str, before: str) -> str:
    return f"{clip}_from_{before}"


def pins(clip: str) -> tuple:
    """The frames of the clip that must be exactly the keyed pose: another clip starts or ends there."""
    return tuple(frame for frame in FRAMES.get(clip, ()) if frame is not None)


def pose_at(clip: str, keys: list, frame: float, cut: bool) -> dict:
    """The clip's channels at a pinned frame, as sword_rig.bake solves them."""
    channels = sword_rig.channel_keys(keys, cut)
    found = {channel: sword_rig.stops(own) if channel in sword_rig.SETTLE_SHARE else [] for channel, own in channels.items()}

    return {
        channel: sword_rig.authored_at(channel, own, frame, keys[-1][0], found[channel], pins(clip)) for channel, own in channels.items()
    }


def link_keys(start: dict, end: dict, last: float) -> list:
    """From one pose to the other, the blades going round the front where they have half a turn to make and the feet
    that change place lifted on the way, not dragged."""
    ways = {channel: over_the_front([(0, start[channel]), (last, end[channel])]) for channel in DIRECTION_CHANNELS}
    halfway = {channel: way[1][1] for channel, way in ways.items() if len(way) == 3}
    halfway |= {
        foot: (start[foot] + end[foot]) / 2.0 + STEP_LIFT for foot in ("foot_l", "foot_r") if (end[foot] - start[foot]).length > STEPS_FROM
    }

    return [(0, start), *([(last / 2.0, halfway)] if halfway else []), (last, end)]
