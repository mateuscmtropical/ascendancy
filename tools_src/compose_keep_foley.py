"""Recorded foley for the keep. Run python -I tools_src/compose_keep_foley.py INPUT.

INPUT contains the same verified recordings as preview_keep_sfx.py. Reimport
with Godot preserving the forward-loop settings on the three continuous beds.
"""
import argparse
from pathlib import Path
import runpy

import numpy as np
from scipy import signal
import soundfile as sf

preview = runpy.run_path(str(Path(__file__).with_name("preview_keep_sfx.py")))
RATE = preview["RATE"]
AUDIO = preview["AUDIO"]
OUT = AUDIO / "keep"
fade, frame, gain, level, stack = (preview[k] for k in ("fade", "frame", "gain", "level", "stack"))

# Extra recorded layers from art/audio/src. Start and duration in seconds.
EXTRA = {
    "embers": ("fire_crackle", 0, 2.8),
    "flame": ("fire_whoosh_deep", .57, 1.55),
    "storm": ("thunder_crash_close", .33, 2.2),
    "sparks": ("welding_sparks", .71, 1.1),
    "ice": ("ice_block_hit", 0, 1.2),
    "rubble": ("rock_breaking", 0, 1.1),
    "grunt": ("bandit_grunt_haeldb_1", .1, .4),
    "gasp": ("bandit_grunt_haeldb_2", .14, .46),
    "cry": ("bandit_yell_haeldb_1", .18, .62),
    "yell": ("bandit_yell_haeldb_2", .25, .55),
    "snarl": ("creature80_grunt_02", .1, .43),
    "growl": ("creature80_grunt_04", 0, .6),
    "mail": ("rpg_chain_01", .12, .36),
    "rings": ("rpg_chain_02", 0, .47),
    "chain": ("rpg_chain_03", 0, .9),
}

# Duration, playback rate and layers. The front layer rotates between takes.
# Each supporting layer has its own gain, offset (ms) and optional speed.
CUES = {
    "armor_rise": (.93, 1, "rise", ("chain", -7, 98), ("plate", -9, 330)),
    "armor_fall": (1.4, .84, "plate", ("slam", -1, 11), ("shield", -4, 146), ("mail", -7, 362)),
    "ground": (.78, .92, "slam", ("plate", -4, 18)),
    "knight_rise": (1.33, .73, "rise", ("chain", -5, 159), ("effort", -6, 291)),
    "armor_knee": (.5, .84, "heel", ("plate", -3, 28)),
    "armor_hurt": (.44, .76, "rings", ("effort", -6, 0, .79)),
    "armor_guard": (.61, .93, "shield", ("ice", -9, 20)),
    "armor_break": (1.1, .87, "plate", ("rubble", -3, 20), ("chain", -6, 78)),
    "armor_hit": (.52, 1, "plate", ("slice", -8, 0)),
    "armor_kill": (.81, .87, "plate", ("ice", -5, 20), ("chain", -5, 144)),
    "fade": (1.22, .85, "orb", ("cast", -7, 130, -.76), ("mail", -10, 25)),
    "warrior_step": (.34, .96, "heel", ("rings", -8, 52)),
    "warrior_ready": (.46, .87, "rings", ("blade", -4, 0, -.96), ("stride", -5, 13)),
    "warrior_attack": (.58, .94, "blade", ("rings", -8, 50)),
    "thrust": (.46, 1.10, "flight", ("blade", -3, 0), ("rings", -9, 94)),
    "kick": (.39, .93, "stride", ("flight", -3, 0), ("rings", -7, 26)),
    "bash": (.4, .8, "stride", ("counter", -2, 0)),
    "yard_step": (.39, .86, "heel", ("chain", -5, 38)),
    "yard_ready": (.44, .77, "hinge", ("mail", -4, 0)),
    "yard_attack": (.6, .88, "blade", ("chain", -5, 39), ("hinge", -10, 6)),
    "assassin_step": (.27, 1.22, "stride", ("mail", -9, 13)),
    "assassin_ready": (.32, 1.2, "rings", ("flight", -4, 0, -1.4)),
    "assassin_attack": (.38, 1.05, "knife_l", ("flight", -6, 9)),
    "left_knife": (.34, 1.13, "knife_r", ("rings", -7, 13)),
    "twin_knives": (.46, 1.06, "knife_l", ("knife_r", -1, 63), ("mail", -8, 9)),
    "slip": (.53, 1.14, "flight", ("stride", -4, 0), ("mail", -6, 201)),
    "vanish": (.68, .98, "flight", ("cast", -5, 15, -.87)),
    "reveal": (.56, 1.19, "burst", ("knife_r", -3, 16)),
    "archer_step": (.33, 1.09, "heel", ("trigger", -11, 18)),
    "archer_ready": (.44, 1.17, "hinge", ("rings", -7, 20)),
    "archer_attack": (.43, .95, "counter", ("hinge", -5, 10)),
    "release": (.47, 1, "trigger", ("flight", -9, 38)),
    "volley": (.55, .96, "trigger", ("rings", -6, 4), ("flight", -4, 39), ("trigger", -7, 57, 1.18)),
    "stick": (.42, 1.08, "pierce", ("hinge", -4, 18)),
    "shatter": (.76, 1.14, "ice", ("burst", -6, 7)),
    "mage_step": (.37, 1.12, "stride", ("orb", -13, 26)),
    "mage_ready": (.64, 1, "cast", ("rings", -8, 0)),
    "mage_attack": (.52, 1.11, "counter", ("orb", -5, 20)),
    "staff": (.49, .87, "counter", ("hinge", -5, 7), ("orb", -9, 0)),
    "blink": (.58, 1.12, "orb", ("cast", -3, 48, -1.43), ("stride", -6, 0)),
    "orb_fan": (.79, .88, "cast", ("orb", -4, 56), ("flight", -3, 12, 1.25)),
    "throw": (.72, .96, "cast", ("flight", -4, 0)),
    "burst_magic": (.95, .93, "burst", ("ice", -7, 13)),
    "bind": (.93, .82, "chain", ("cast", -3, 12), ("ice", -9, 88)),
    "mend": (1.25, 1.15, "orb", ("parry", -7, 108, -1.1), ("cast", -4, 234)),
    "jaw_step": (.38, .92, "stride", ("hinge", -6, 30)),
    "jaw_ready": (.61, .89, "hinge", ("growl", -5, 11)),
    "jaw_attack": (.54, 1, "jaw", ("snarl", -5, 7)),
    "jaw_lash": (.49, 1.09, "slice", ("flight", -2, 0), ("jaw", -7, 89)),
    "jaw_drop": (.91, .74, "jaw", ("slam", -2, 9)),
    "jaw_rise": (.94, .79, "hinge", ("growl", -2, 50), ("rings", -6, 107)),
    "jaw_hit": (.43, .97, "flesh", ("hinge", -3, 5)),
    "jaw_hurt": (.52, .83, "snarl", ("mail", -7, 32)),
    "jaw_hop": (.53, .85, "stride", ("hinge", -4, 12), ("flight", -6, 49)),
    "jaw_shut": (.41, .94, "hinge", ("jaw", -2, 31), ("mail", -8, 63)),
    "jaw_fall": (1.12, .72, "jaw", ("rubble", -4, 32), ("hinge", -6, 206)),
    "flesh": (.42, 1, "flesh", ("slice", -8, 9)),
    "heavy": (.55, .91, "slice", ("flesh", -1, 12), ("heel", -5, 20)),
    "pierce": (.46, 1, "pierce", ("slice", -6, 14)),
    "guard": (.66, 1.06, "shield", ("heel", -7, 10)),
    "perfect": (1.15, 1, "parry", ("shield", -8, 0)),
    "dodge": (.52, 1.13, "flight", ("counter", -6, 21, -.93)),
    "knight_step": (.49, .78, "heel", ("mail", -6, 69), ("plate", -9, 23)),
    "knight_stride": (.35, .83, "stride", ("rings", -5, 0)),
    "knight_march": (.73, .69, "heel", ("plate", -6, 36), ("chain", -5, 87)),
    "knight_rush": (.57, .66, "flight", ("stride", -3, 0), ("chain", -7, 30)),
    "knight_effort": (.63, .96, "effort", ("mail", -9, 0)),
    "knight_hurt": (.53, .81, "grunt", ("plate", -8, 9)),
    "knight_cut_daggers": (.52, 1, "knife_l", ("rings", -10, 20)),
    "knight_cut_sword": (.87, 1, "greatsword", ("chain", -9, 73)),
    "knight_crackle": (.61, 1.03, "lightning", ("sparks", -6, 23)),
    "knight_blaze": (.93, .91, "flame", ("embers", -4, 17)),
    "knight_draw_daggers": (.87, 1.09, "plate", ("knife_r", -5, 126)),
    "knight_draw_sword": (1.12, .78, "rise", ("parry", -5, 98), ("greatsword", -6, 182)),
    "knight_plant": (1.07, .83, "plate", ("slam", -1, 9), ("rubble", -6, 77)),
    "knight_call": (1.22, .83, "cast", ("parry", -5, 0, -.86), ("chain", -7, 102)),
    "knight_rip": (.93, .83, "rubble", ("blade", -2, 50), ("plate", -6, 120)),
    "knight_catch": (.67, .81, "shield", ("rings", -3, 54)),
    "knight_ward": (.86, .75, "shield", ("plate", -6, 30)),
    "knight_slam": (1.42, 1, "slam", ("rubble", -6, 65)),
    "knight_roar": (1.48, .71, "cry", ("storm", -8, 48), ("effort", -6, 161, .7)),
    "knight_fall": (1.85, .69, "plate", ("slam", -1, 20), ("chain", -4, 241), ("shield", -6, 480)),
    "knight_flight": (1.29, .67, "flight", ("greatsword", -6, 0), ("rings", -8, 217)),
    "knight_pyre": (1.59, .76, "flame", ("slam", -5, 0), ("embers", -4, 168)),
    "knight_crescent": (.98, .81, "greatsword", ("flight", -4, 30)),
    "knight_rift": (1.14, .81, "rubble", ("slam", -4, 16), ("plate", -8, 113)),
    "knight_snap": (.49, 1.17, "sparks", ("lightning", -2, 15)),
    "knight_strike": (.93, .81, "lightning", ("storm", -4, 0), ("sparks", -7, 130)),
    "knight_thunder": (2.25, .9, "storm", ("slam", -6, 12), ("sparks", -8, 64)),
}

ALTERNATES = {
    "heel": "stride", "stride": "heel", "plate": "shield", "shield": "plate",
    "blade": "counter", "counter": "blade", "knife_l": "knife_r", "knife_r": "knife_l",
    "rings": "chain", "chain": "mail", "mail": "rings", "snarl": "growl", "growl": "snarl",
    "grunt": "gasp", "cry": "yell", "effort": "grunt", "slice": "flesh", "flesh": "slice",
}
# Distinct strokes and draws, with different attacks and delayed second blades.
PAIRS = {
    "knight_cut_daggers": [
        ("knife_l", ("rings", -10, 20)), ("knife_r", ("counter", -5, 87)),
        ("counter", ("knife_l", -2, 19)), ("knife_r", ("knife_l", -4, 153), ("parry", -14, 145)),
        ("blade", ("knife_r", -2, 36, 1.42)),
    ],
    "knight_draw_daggers": [
        ("plate", ("knife_r", -5, 126)), ("rings", ("parry", -3, 23)),
        ("rise", ("knife_l", -3, 84)), ("trigger", ("plate", -3, 211)),
    ],
}


def sources(folder):
    takes = {name: stack([preview["layer"](folder, *row) for row in rows])
             for name, rows in preview["TAKES"].items()}
    for name, (source, start, duration) in EXTRA.items():
        wave = preview["read"](AUDIO / "src" / (source + ".wav"))
        takes[name] = fade(wave[frame(start):frame(start + duration)])
    return takes


def voice(takes, cue, index):
    duration, speed, front, *layers = CUES[cue]
    if cue in PAIRS:
        front, *layers = PAIRS[cue][index]
        # Short flick, crossing blades, ringing parry and a trailing backhand.
        duration = ((.20, .49, .28, .64, .34) if cue == "knight_cut_daggers"
                    else (.39, 1.06, .72, .48))[index]
    elif index == 3:
        layers.append(("chain", -6, 59, .85))
    elif index == 4:
        front = ALTERNATES.get(front, front)
        layers.append(("plate", -7, 112, .79))
    elif index == 1:
        front = ALTERNATES.get(front, front)
    parts = []
    for i, (name, db, offset, *rate) in enumerate([(front, 0, 0), *layers]):
        if index == 2 and i:
            name = ALTERNATES.get(name, name)
        factor = (rate or [speed])[0] * (1, .89, 1.14, .94, 1.21)[index]
        x = takes[name]
        if factor < 0:
            x = x[::-1]
        x = signal.resample_poly(x, 100, round(100 * abs(factor)))
        delay = frame(offset * (1, 1.25, .72, 1, 1)[index] / 1000)
        parts.append(np.pad(level(x) * gain(db), (delay, 0)))
    return fade(stack(parts)[:frame(duration)], .0008, min(.12, duration / 4))


def write(name, x, db=-12):
    # Round isolated peaks before matching the strongest 40 ms again.
    if name.startswith(("knight_cut_sword_", "knight_cut_daggers_")):
        db += 2.0
        x = np.tanh(level(x) * .51)
    elif name.startswith("release_"):
        db -= 2.0
        x = np.tanh(level(x) * .36)
    elif name.startswith("warrior_ready_"):
        db += 1.0
        x = np.tanh(level(x) * .44)
    else:
        x = np.tanh(level(x) * .36)
    x = level(x) * gain(db)
    peak = np.max(np.abs(signal.resample_poly(x, 4, 1)))
    sf.write(OUT / (name + ".wav"), x * min(1, .83 / peak), RATE, subtype="PCM_16")


def bank(cue, size, loop=False):
    lines = [f'[gd_resource type="AudioStreamRandomizer" load_steps={size+1} format=3]', '']
    for i in range(1, size + 1):
        # The original first loops are also used in the approved audition.
        take = cue if loop and i == 1 else f"{cue}_{i}"
        path = f"res://art/audio/keep/{take}.wav"
        lines.append(f'[ext_resource type="AudioStream" path="{path}" id="{i}"]')
    lines += ['', '[resource]', 'random_pitch = 1.04', 'random_volume_offset_db = 0.7',
              f'streams_count = {size}']
    lines += [f'stream_{i}/stream = ExtResource("{i+1}")' for i in range(size)]
    (OUT / (cue + ".tres")).write_text("\n".join(lines) + "\n")


def beds(takes):
    # Keep the first audition take verbatim. Use different sections and layers
    # for the next draw of the sword and the next projectile.
    for cue, source, accents in (
        ("burning", "embers", (("flame", -9), ("sparks", -13))),
        ("bolt", "flight", (("knife_l", -8), ("counter", -10))),
        ("orb", "orb", (("cast", -7), ("flight", -6))),
    ):
        wave = takes[source]
        yield cue, wave
        for i, (accent, db) in enumerate(accents):
            body = signal.resample_poly(wave, 100, (87, 113)[i])
            tail = level(takes[accent]) * gain(db)
            start = len(body) // (5 if i else 3)
            mix = level(body)
            for at in range(start, len(body), len(tail)):
                count = min(len(tail), len(body) - at)
                mix[at:at + count] += tail[:count]
            yield f"{cue}_{i+2}", fade(mix)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    takes = sources(parser.parse_args().folder)
    OUT.mkdir(exist_ok=True)
    often = {"knight_effort", "knight_cut_sword", "knight_ward", "knight_stride",
             "knight_march", "assassin_attack", "warrior_attack"}
    for cue in CUES:
        count = len(PAIRS[cue]) if cue in PAIRS else 3
        if cue in often or cue.endswith("_step"):
            count = 5
        for i in range(count):
            write(f"{cue}_{i+1}", voice(takes, cue, i))
        bank(cue, count)
    # Forward loops. Overlap the ends across a 90 ms equal-power crossfade.
    for cue, wave in beds(takes):
        n = min(len(wave) // 4, frame(.09))
        t = np.linspace(0, np.pi / 2, n)
        overlap = wave[-n:] * np.cos(t) + wave[:n] * np.sin(t)
        cycle = np.r_[overlap, wave[n:-n]]
        if cue.endswith(("_2", "_3")):
            # Start the new beds at a quiet point in the crossfade so that
            # starting and stopping playback also lands near zero.
            near = cycle[:frame(.015)]
            cut = np.argmin(np.abs(near[1:]) + np.abs(near[:-1])) + 1
            cycle = np.roll(cycle, -cut)
        write(cue, cycle, -16)
    for cue in ("burning", "bolt", "orb"):
        bank(cue, 3, loop=True)


if __name__ == "__main__":
    main()
