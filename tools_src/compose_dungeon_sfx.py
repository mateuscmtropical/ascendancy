#!/usr/bin/env python3
"""Composes the Aldric's Dungeon & combat SFX into art/audio/:

- Living Armor footsteps: art/audio/creatures/armor_step_1..4.wav + armor_step.tres
- Organic body fall thud: art/audio/creatures/body_fall_1..3.wav + body_fall.tres
- Shield raise: art/audio/blows/shield_raise_1..3.wav + shield_raise.tres
- Weapon draw & sheath: art/audio/blows/weapon_draw_1..2.wav + weapon_draw.tres,
  art/audio/blows/weapon_sheath_1..2.wav + weapon_sheath.tres
- Projectile flight loops (seamless, crossfaded): art/audio/arcane_flight.wav,
  art/audio/bolt_flight.wav
- Quick-use consume SFX: art/audio/ui/consume_drink.wav, art/audio/ui/consume_eat.wav

Every recording layer is a CC0 1.0 clip already in art/audio/src (credited in CREDITS.md),
combined with original numpy synthesis (MIT).

Usage: python3 tools_src/compose_dungeon_sfx.py [output_dir]   (default art/audio)
"""

import sys
from pathlib import Path

import numpy as np

from compose_knight_sounds import attacked
from compose_sounds import (
    OUTPUT_DIR,
    RATE,
    band,
    burst,
    crackle,
    decay,
    fade_edges,
    filtered,
    looped,
    normalized,
    placed,
    recording,
    saturated,
    shaped_noise,
    sub_drop,
    sweep,
    timeline,
    write_wav,
)


def clip(
    source: str,
    start: float,
    seconds: float,
    pace: float,
    low: float,
    high: float,
    attack_sec: float = 0.002,
    release_sec: float = 0.025,
    trim_attack: bool = True,
) -> np.ndarray:
    """Slice a CC0 recording from art/audio/src, band-limit it, and fade its edges cleanly."""
    taken = recording(source, start, pace)
    if trim_attack:
        taken = attacked(taken)
    if seconds > 0.0:
        taken = taken[: int(seconds * RATE)]
    shaped = filtered(taken, low, high)
    return normalized(fade_edges(shaped, attack_sec, min(release_sec, len(shaped) / RATE * 0.45)), 1.0)


def mix_layers(seconds: float, layers: list, drive: float = 1.15, peak: float = 0.6) -> np.ndarray:
    """Mix (gain, delay_s, signal) tuples onto a shared timeline with soft glue saturation."""
    length = int(seconds * RATE)
    total = np.zeros(length)
    for gain, delay_s, layer in layers:
        if len(layer) == 0:
            continue
        unit_layer = layer / (np.abs(layer).max() + 1e-9)
        total += placed(unit_layer, length, int(delay_s * RATE)) * gain
    glued = saturated(total, drive) if drive > 1.0 else total
    return normalized(fade_edges(glued, 0.001, min(0.035, seconds * 0.25)), peak)


def steel_shimmer(seconds: float, base_hz: float, seed: int) -> np.ndarray:
    """Short, subtle high metallic ring for a greave click or blade draw."""
    rng = np.random.default_rng(seed)
    time = timeline(seconds)
    ratios = (1.0, 1.68, 2.71, 3.85)
    ring = sum(
        np.sin(2.0 * np.pi * base_hz * ratio * rng.uniform(0.985, 1.015) * time)
        * np.exp(-time / (seconds * 0.36 / (1.0 + 0.65 * idx)))
        / (1.0 + 0.7 * idx)
        for idx, ratio in enumerate(ratios)
    )
    return fade_edges(ring, 0.001, seconds * 0.3)


def write_randomizer(
    path: Path,
    folder: str,
    names: list,
    random_pitch: float = 1.06,
    random_volume_db: float = 1.0,
) -> None:
    """Write a Godot AudioStreamRandomizer .tres referencing the given WAV stems."""
    prefix = f"res://art/audio/{folder}/" if folder else "res://art/audio/"
    resources = [
        f'[ext_resource type="AudioStream" path="{prefix}{name}.wav" id="{index}"]'
        for index, name in enumerate(names, 1)
    ]
    streams = [
        f'stream_{index - 1}/stream = ExtResource("{index}")'
        for index in range(1, len(names) + 1)
    ]
    header = [f'[gd_resource type="AudioStreamRandomizer" load_steps={len(names) + 1} format=3]', ""]
    body = [
        "",
        "[resource]",
        f"random_pitch = {random_pitch}",
        f"random_volume_offset_db = {random_volume_db}",
        f"streams_count = {len(names)}",
    ]
    path.write_text("\n".join(header + resources + body + streams) + "\n", encoding="utf-8", newline="\n")


# ---------- 1. Living Armor footsteps (~0.18s) ----------

def armor_step(variant: int) -> np.ndarray:
    """Crisp steel greave/boot impact on flagstone: short stone tap + subtle metallic clink."""
    rng = np.random.default_rng(9100 + variant)
    specs = (
        ("rpg_item_stone_02", 0.0, 0.09, 1.10, "rpg_metal_02", 0.24, 0.08, 1.35, "rpg_chain_01", 0.02, 0.08, 1.15, 0.175, 112.0, 1480.0),
        ("rock_breaking", 0.0, 0.07, 1.25, "rpg_metal_03", 0.10, 0.08, 1.45, "rpg_chain_02", 0.04, 0.08, 1.05, 0.180, 102.0, 1620.0),
        ("rpg_item_stone_02", 0.03, 0.09, 0.96, "rpg_item_misc_03", 0.0, 0.08, 1.25, "rpg_chain_03", 0.06, 0.09, 1.20, 0.185, 95.0, 1340.0),
        ("rock_falling", 0.18, 0.07, 1.30, "rpg_metal_02", 0.30, 0.07, 1.50, "rpg_chain_01", 0.10, 0.07, 1.30, 0.175, 118.0, 1740.0),
    )
    stone_src, s_off, s_dur, s_pace, met_src, m_off, m_dur, m_pace, ch_src, c_off, c_dur, c_pace, dur, thump_hz, ring_hz = specs[variant]

    sole_thump = sub_drop(0.08, thump_hz * 1.4, thump_hz * 0.72, 0.018)
    stone_tap = clip(stone_src, s_off, s_dur, s_pace, 180.0, 3200.0, 0.001, 0.03)
    grit = burst(int(0.05 * RATE), 1600.0, 6200.0, 0.008, rng)
    greave_clink = clip(met_src, m_off, m_dur, m_pace, 950.0, 7200.0, 0.001, 0.035)
    mail_settle = clip(ch_src, c_off, c_dur, c_pace, 1400.0, 8200.0, 0.004, 0.035)
    subtle_ring = steel_shimmer(0.08, ring_hz, 9120 + variant)

    return mix_layers(
        dur,
        [
            (0.85, 0.0, sole_thump),
            (0.95, 0.0, stone_tap),
            (0.32, 0.002, grit),
            (0.34, 0.008, greave_clink),
            (0.20, 0.022, mail_settle),
            (0.14, 0.006, subtle_ring),
        ],
        drive=1.18,
        peak=0.52,
    )


# ---------- 2. Body fall thud (~0.35s) ----------

def body_fall(variant: int) -> np.ndarray:
    """Muted heavy thud of a fallen body hitting the floor (organic, non-metallic)."""
    rng = np.random.default_rng(9200 + variant)
    specs = (
        ("punch_heavy_1", 0.0, 0.28, 0.78, "tree_fall", 0.04, 0.24, 0.92, "swish_1", 0.65, 0.35, 92.0, 42.0),
        ("punch_heavy_2", 0.0, 0.26, 0.74, "cannon_blast", 0.0, 0.22, 1.35, "swish_5", 0.60, 0.36, 86.0, 38.0),
        ("punch_heavy_3", 0.0, 0.28, 0.82, "tree_fall", 0.08, 0.22, 1.02, "swish_1", 0.58, 0.34, 98.0, 44.0),
    )
    body_src, b_off, b_dur, b_pace, low_src, l_off, l_dur, l_pace, cloth_src, c_pace, dur, hi_hz, lo_hz = specs[variant]

    weight = sub_drop(0.22, hi_hz, lo_hz, 0.055)
    flesh_thud = clip(body_src, b_off, b_dur, b_pace, 38.0, 460.0, 0.002, 0.06)
    ground_boom = clip(low_src, l_off, l_dur, l_pace, 35.0, 340.0, 0.002, 0.07)
    cloth_slump = clip(cloth_src, 0.0, 0.14, c_pace, 140.0, 1150.0, 0.006, 0.05, trim_attack=False)
    limb_settle = burst(int(0.12 * RATE), 90.0, 520.0, 0.030, rng)
    grit = clip("rock_falling", 0.15 + 0.04 * variant, 0.10, 0.85, 160.0, 1800.0, 0.004, 0.04)

    return mix_layers(
        dur,
        [
            (0.95, 0.0, weight),
            (1.00, 0.0, flesh_thud),
            (0.65, 0.006, ground_boom),
            (0.28, 0.020, cloth_slump),
            (0.42, 0.065, limb_settle),
            (0.18, 0.080, grit),
        ],
        drive=1.35,
        peak=0.76,
    )


# ---------- 3. Shield raise (~0.18s) ----------

def shield_raise(variant: int) -> np.ndarray:
    """Tight leather & iron buckler lift into guard stance."""
    rng = np.random.default_rng(9300 + variant)
    specs = (
        ("swish_1", 0.85, "rpg_metal_02", 0.20, 0.10, 1.15, "punch_heavy_2", 0.08, 1.15, 0.18, 130.0),
        ("swish_5", 0.90, "rpg_metal_03", 0.10, 0.10, 1.25, "tree_fall", 0.09, 1.40, 0.185, 118.0),
        ("whoosh_punch", 1.55, "rpg_item_misc_03", 0.0, 0.10, 1.10, "punch_heavy_3", 0.08, 1.25, 0.175, 140.0),
    )
    sw_src, sw_pace, met_src, m_off, m_dur, m_pace, wood_src, w_dur, w_pace, dur, thump_hz = specs[variant]

    leather_pull = clip(sw_src, 0.0, 0.11, sw_pace, 260.0, 3200.0, 0.004, 0.035, trim_attack=False)
    strap_snap = burst(int(0.06 * RATE), 900.0, 4200.0, 0.012, rng)
    brace_knock = clip(wood_src, 0.0, w_dur, w_pace, 110.0, 920.0, 0.002, 0.03)
    arm_thump = sub_drop(0.07, thump_hz * 1.35, thump_hz * 0.7, 0.020)
    iron_settle = clip(met_src, m_off, m_dur, m_pace, 650.0, 6200.0, 0.001, 0.035)

    return mix_layers(
        dur,
        [
            (0.75, 0.0, leather_pull),
            (0.35, 0.018, strap_snap),
            (0.65, 0.028, brace_knock),
            (0.50, 0.026, arm_thump),
            (0.45, 0.042, iron_settle),
        ],
        drive=1.22,
        peak=0.58,
    )


# ---------- 4. Weapon draw & sheath (~0.25s) ----------

def weapon_draw(variant: int) -> np.ndarray:
    """Crisp steel blade drawn from leather scabbard: quick brush + bright edge ring."""
    rng = np.random.default_rng(9400 + variant)
    specs = (
        ("swish_1", 0.68, "rpg_metal_02", 0.08, 0.20, 1.16, "rpg_item_misc_03", 0.0, 0.14, 1.32, 0.27, 1980.0),
        ("swish_5", 0.72, "rpg_metal_03", 0.05, 0.20, 1.22, "rpg_metal_02", 0.25, 0.14, 1.38, 0.27, 2180.0),
    )
    sw_src, sw_pace, met_src, m_off, m_dur, m_pace, edge_src, e_off, e_dur, e_pace, dur, ring_hz = specs[variant]

    scabbard_slide = clip(sw_src, 0.0, 0.15, sw_pace, 420.0, 4800.0, 0.004, 0.04, trim_attack=False)
    blade_scrape = clip(met_src, m_off, m_dur, m_pace, 1000.0, 10500.0, 0.003, 0.05)
    edge_hiss = burst(int(0.15 * RATE), 2800.0, 9600.0, 0.036, rng)
    steel_exit = clip(edge_src, e_off, e_dur, e_pace, 1400.0, 11500.0, 0.002, 0.04)
    ring = steel_shimmer(0.19, ring_hz, 9410 + variant)

    return mix_layers(
        dur,
        [
            (0.58, 0.0, scabbard_slide),
            (0.84, 0.015, blade_scrape),
            (0.45, 0.020, edge_hiss),
            (0.52, 0.062, steel_exit),
            (0.52, 0.055, ring),
        ],
        drive=1.16,
        peak=0.62,
    )


def weapon_sheath(variant: int) -> np.ndarray:
    """Steel sliding home into leather scabbard, ending in a crisp crossguard click."""
    rng = np.random.default_rng(9450 + variant)
    specs = (
        ("swish_5", 0.78, "rpg_metal_02", 0.18, 0.14, 0.92, "rpg_item_misc_03", 0.0, 0.09, 1.15, 0.25, 160.0),
        ("swish_1", 0.82, "rpg_metal_03", 0.12, 0.14, 0.98, "rpg_item_coins_03", 0.0, 0.08, 0.95, 0.245, 145.0),
    )
    sw_src, sw_pace, met_src, m_off, m_dur, m_pace, click_src, c_off, c_dur, c_pace, dur, thump_hz = specs[variant]

    leather_in = clip(sw_src, 0.0, 0.13, sw_pace, 280.0, 3400.0, 0.004, 0.04, trim_attack=False)
    blade_in = clip(met_src, m_off, m_dur, m_pace, 520.0, 5600.0, 0.003, 0.04)
    guard_click = clip(click_src, c_off, c_dur, c_pace, 950.0, 8200.0, 0.001, 0.025)
    throat_stop = sub_drop(0.06, thump_hz * 1.4, thump_hz * 0.75, 0.015)
    latch_tick = burst(int(0.03 * RATE), 1800.0, 7200.0, 0.005, rng)

    return mix_layers(
        dur,
        [
            (0.62, 0.0, leather_in),
            (0.45, 0.015, blade_in),
            (0.88, 0.125, guard_click),
            (0.65, 0.122, throat_stop),
            (0.40, 0.126, latch_tick),
        ],
        drive=1.20,
        peak=0.60,
    )


# ---------- 5. Seamless projectile flight loops (~1.0-1.25s) ----------

def _seamless_recording_loop(
    source: str, start: float, pace: float, length: int, fade: int, low: float, high: float
) -> np.ndarray:
    """Tile (if needed) and equal-power crossfade a CC0 recording into a seamless loop."""
    raw = recording(source, start, pace)
    need = length + fade
    if len(raw) < need:
        unit_tile = np.concatenate((raw, raw[::-1]))
        raw = np.tile(unit_tile, need // len(unit_tile) + 2)
    body = looped(raw, length, fade)
    shaped = filtered(body, low, high)
    return shaped / (np.sqrt(np.mean(shaped ** 2)) + 1e-9)


def arcane_flight() -> np.ndarray:
    """Ethereal arcane hum for the Living Mage's orb (1.25s seamless loop, distinct from fire)."""
    rng = np.random.default_rng(9501)
    seconds = 1.25  # 1/seconds = 0.8 Hz -> all multiples of 0.8 Hz wrap with exact 0 phase error
    length = round(seconds * RATE)
    fade = round(0.28 * RATE)
    time = np.arange(length) / RATE

    # Ethereal crystalline chord (A3/E4/A4/C#5/E5 quantized to exact periodic cycles over 1.25s)
    harmonics = ((220.0, 1.00), (330.4, 0.62), (440.0, 0.45), (554.4, 0.28), (660.0, 0.24), (880.0, 0.14))
    hum = sum(amp * np.sin(2.0 * np.pi * hz * time + idx * 0.7) for idx, (hz, amp) in enumerate(harmonics))
    pulse = 0.78 + 0.14 * np.sin(2.0 * np.pi * 2.4 * time) + 0.08 * np.sin(2.0 * np.pi * 4.0 * time + 1.1)
    tonal = hum * pulse
    tonal = tonal / (np.sqrt(np.mean(tonal ** 2)) + 1e-9)

    crystal_bed = _seamless_recording_loop("crystal_air", 1.8, 0.92, length, fade, 380.0, 6200.0)
    air_swirl = _seamless_recording_loop("wind_whirl_loop", 0.5, 1.15, length, fade, 180.0, 1500.0)
    shimmer = shaped_noise(length, band(1800.0, 5600.0, 2.5), rng) * (0.75 + 0.25 * np.sin(2.0 * np.pi * 3.2 * time))
    shimmer = shimmer / (np.sqrt(np.mean(shimmer ** 2)) + 1e-9)

    combined = 0.55 * tonal + 0.42 * crystal_bed + 0.30 * air_swirl + 0.16 * shimmer
    return normalized(saturated(combined, 1.15), 0.48)


def bolt_flight() -> np.ndarray:
    """Sharp crystalline whistle & rushing air for the Living Archer's SoulBolt (1.0s loop)."""
    rng = np.random.default_rng(9502)
    seconds = 1.0  # Integer Hz wrap with exact 0 phase error
    length = round(seconds * RATE)
    fade = round(0.24 * RATE)
    time = np.arange(length) / RATE

    # Sleek, aerodynamic crystalline whistle (airy & taut, not siren-like)
    whistle_tones = ((660.0, 0.55), (990.0, 0.42), (1320.0, 0.30), (1980.0, 0.16))
    shimmer = 0.84 + 0.10 * np.sin(2.0 * np.pi * 4.0 * time) + 0.06 * np.sin(2.0 * np.pi * 7.0 * time + 0.8)
    whistle = sum(amp * np.sin(2.0 * np.pi * hz * time + idx * 1.1) for idx, (hz, amp) in enumerate(whistle_tones)) * shimmer
    whistle = whistle / (np.sqrt(np.mean(whistle ** 2)) + 1e-9)

    wind_whistle = _seamless_recording_loop("wind_plain", 1.2, 1.55, length, fade, 1100.0, 6200.0)
    crystal_edge = _seamless_recording_loop("crystal_air", 4.0, 1.35, length, fade, 950.0, 7400.0)
    slipstream = shaped_noise(length, band(1400.0, 5200.0, 3.0), rng) * (0.82 + 0.18 * np.sin(2.0 * np.pi * 5.0 * time))
    slipstream = slipstream / (np.sqrt(np.mean(slipstream ** 2)) + 1e-9)

    combined = 0.24 * whistle + 0.52 * wind_whistle + 0.42 * crystal_edge + 0.36 * slipstream
    return normalized(saturated(combined, 1.12), 0.46)


# ---------- 6. QuickUseWheel consume SFX (~0.55s) ----------

def _gulp_wave(seconds: float, rng: np.random.Generator, pitch_bias: float = 1.0) -> np.ndarray:
    """One grounded liquid swallow: filtered burble resonance + soft throat thump, no cartoon bleeps."""
    length = round(seconds * RATE)
    time = np.arange(length) / RATE
    env = np.sin(np.pi * np.clip(time / seconds, 0.0, 1.0)) ** 1.6
    # Soft throat/liquid body (narrow filtered noise + gentle low-mid formant)
    low_body = shaped_noise(length, band(180.0 * pitch_bias, 520.0 * pitch_bias, 3.0), rng) * env
    mid_glug = shaped_noise(length, band(520.0 * pitch_bias, 1450.0 * pitch_bias, 3.0), rng) * (env ** 1.4)
    # Soft muted water resonance (very subtle, short)
    throat = sweep(190.0 * pitch_bias, 310.0 * pitch_bias, seconds) * (env ** 2.2) * 0.28
    # Tiny crisp water lip-pop near the middle of the swallow
    pop_at = int(seconds * 0.52 * RATE)
    pop = burst(length, 900.0, 3200.0, 0.012, rng, pop_at) * 0.35
    return fade_edges(0.70 * low_body + 0.55 * mid_glug + throat + pop, 0.010, 0.030)


def consume_drink() -> np.ndarray:
    """Crisp potion drink: soft bottle swish followed by two realistic liquid gulps."""
    rng = np.random.default_rng(9601)
    bottle_swish = clip("swish_1", 0.0, 0.09, 0.95, 350.0, 2600.0, 0.008, 0.035, trim_attack=False)
    gulp_1 = _gulp_wave(0.18, rng, 0.96)
    gulp_2 = _gulp_wave(0.19, rng, 1.08)
    liquid_1 = clip("creature80_burble_01", 0.06, 0.16, 1.18, 280.0, 2100.0, 0.015, 0.05)
    liquid_2 = clip("creature80_burble_02", 0.10, 0.16, 1.28, 300.0, 2300.0, 0.015, 0.05)
    exhale = burst(int(0.10 * RATE), 600.0, 2400.0, 0.035, rng)

    return mix_layers(
        0.56,
        [
            (0.32, 0.0, bottle_swish),
            (0.85, 0.055, gulp_1),
            (0.72, 0.065, liquid_1),
            (0.82, 0.255, gulp_2),
            (0.68, 0.265, liquid_2),
            (0.24, 0.435, exhale),
        ],
        drive=1.10,
        peak=0.60,
    )


def _crunch_bite(seconds: float, rng: np.random.Generator) -> np.ndarray:
    """One grounded food bite/crunch: crisp bread crust crackle + warm muted chew."""
    length = round(seconds * RATE)
    grains = crackle(length, 1900.0, 0.042, rng)
    crispy = filtered(grains, 650.0, 4200.0)
    chew_body = burst(length, 180.0, 950.0, 0.048, rng)
    jaw_thump = sub_drop(min(0.09, seconds), 155.0, 82.0, 0.026)
    combined = 0.85 * normalized(crispy, 1.0) + 0.70 * normalized(chew_body, 1.0) + 0.42 * placed(jaw_thump, length, 0)
    return fade_edges(combined, 0.004, 0.040)


def consume_eat() -> np.ndarray:
    """Crisp food bite & chew: two dry crunchy bites of crusty bread or roast meat."""
    rng = np.random.default_rng(9602)
    bite_1 = _crunch_bite(0.19, rng)
    bite_2 = _crunch_bite(0.20, rng)
    crust_1 = clip("ice_crack_short", 0.0, 0.10, 1.05, 550.0, 3800.0, 0.003, 0.04)
    crust_2 = clip("rock_breaking", 0.04, 0.09, 1.25, 500.0, 3600.0, 0.004, 0.04)
    soft_chew = burst(int(0.11 * RATE), 220.0, 1200.0, 0.038, rng)

    return mix_layers(
        0.54,
        [
            (0.95, 0.018, bite_1),
            (0.45, 0.020, crust_1),
            (0.88, 0.240, bite_2),
            (0.42, 0.245, crust_2),
            (0.38, 0.390, soft_chew),
        ],
        drive=1.16,
        peak=0.60,
    )


def main() -> None:
    audio_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else OUTPUT_DIR
    creatures_dir = audio_dir / "creatures"
    blows_dir = audio_dir / "blows"
    ui_dir = audio_dir / "ui"

    for folder in (audio_dir, creatures_dir, blows_dir, ui_dir):
        folder.mkdir(parents=True, exist_ok=True)

    sets = (
        (creatures_dir, "creatures", "armor_step", 4, armor_step, 1.07, 1.2),
        (creatures_dir, "creatures", "body_fall", 3, body_fall, 1.06, 1.0),
        (blows_dir, "blows", "shield_raise", 3, shield_raise, 1.06, 1.0),
        (blows_dir, "blows", "weapon_draw", 2, weapon_draw, 1.05, 1.0),
        (blows_dir, "blows", "weapon_sheath", 2, weapon_sheath, 1.05, 1.0),
    )

    for folder_path, folder_rel, stem, count, maker, pitch, vol_db in sets:
        names = []
        for idx in range(count):
            name = f"{stem}_{idx + 1}"
            made = maker(idx)
            write_wav(folder_path / f"{name}.wav", made)
            rms = float(np.sqrt(np.mean(made ** 2)))
            print(f"SOUND {folder_rel}/{name}: {len(made) / RATE:.2f} s, peak {np.abs(made).max():.2f}, rms {rms:.3f}")
            names.append(name)
        write_randomizer(folder_path / f"{stem}.tres", folder_rel, names, pitch, vol_db)

    singles = (
        (audio_dir / "arcane_flight.wav", arcane_flight),
        (audio_dir / "bolt_flight.wav", bolt_flight),
        (ui_dir / "consume_drink.wav", consume_drink),
        (ui_dir / "consume_eat.wav", consume_eat),
    )

    for out_path, maker in singles:
        made = maker()
        write_wav(out_path, made)
        rms = float(np.sqrt(np.mean(made ** 2)))
        print(f"SOUND {out_path.relative_to(audio_dir)}: {len(made) / RATE:.2f} s, peak {np.abs(made).max():.2f}, rms {rms:.3f}")


if __name__ == "__main__":
    main()
