"""How a big spell sounds big: the shaping every blast goes through after its layers are mixed.

Measured against eight anime and game spells (2026-12-20): theirs live between 150 Hz and 5 kHz, ours spent the whole
headroom under 60 Hz, where small speakers play nothing, and stayed flat against the limiter instead of dying away.
So: less under 60 Hz, more body over 150 Hz, a loudness that follows a drawn fall, and the crack laid on top.
"""

import numpy as np

from compose_sounds import RATE, fade_edges, normalized, saturated

# Hz where the tilt bends: under the first the low gain, over the last the middle gain.
TILT_HZ = (60.0, 90.0, 150.0)
EVEN_SECONDS = 0.3


def level(sound: np.ndarray) -> np.ndarray:
    """Sound at RMS 1, so layers mix by how loud they are and not by their tallest spike."""
    return sound / (np.sqrt(np.mean(sound**2)) + 1e-9)


def evened(sound: np.ndarray, seconds: float) -> np.ndarray:
    """Sound held at one loudness (averaged over seconds), so only the swell laid over it grows or dies."""
    window = np.hanning(int(seconds * RATE))
    size = 1 << (len(sound) + len(window)).bit_length()
    start = len(window) // 2
    spectrum = np.fft.rfft(window, size)
    power, near = (
        np.maximum(np.fft.irfft(np.fft.rfft(row, size) * spectrum, size)[start : start + len(sound)], 0.0)
        for row in (sound**2, np.ones(len(sound)))
    )

    return sound / (np.sqrt(power / near) + 0.05 * np.sqrt(np.mean(sound**2)))


def tilted(sound: np.ndarray, low_db: float, middle_db: float) -> np.ndarray:
    """Sound with low_db under 60 Hz and middle_db over 150 Hz."""
    frequencies = np.maximum(np.fft.rfftfreq(len(sound), 1.0 / RATE), 1.0)
    gains_db = np.interp(np.log2(frequencies), np.log2(TILT_HZ), (low_db, 0.0, middle_db))

    return np.fft.irfft(np.fft.rfft(sound) * 10.0 ** (gains_db / 20.0), len(sound))


def falling(sound: np.ndarray, fall: tuple) -> np.ndarray:
    """Sound whose loudness follows fall, a row of (second, dB) points, whatever its layers did."""
    seconds, gains_db = zip(*fall)
    time = np.arange(len(sound)) / RATE

    return evened(sound, EVEN_SECONDS) * 10.0 ** (np.interp(time, seconds, gains_db) / 20.0)


def blasted(body: np.ndarray, crack: np.ndarray, fall: tuple, tilt: tuple, peak: float, drive: float = 1.6) -> np.ndarray:
    """The finished blast: body tilted by (low dB, middle dB) and dying along fall, the crack over it at its own
    height (1 is as tall as the body), only the tallest spikes rounded off, at that peak."""
    shaped = falling(tilted(body, *tilt), fall)
    over = np.zeros(len(shaped))
    over[: len(crack)] = crack / (np.abs(crack).max() + 1e-9) * np.abs(shaped).max()

    return normalized(fade_edges(saturated(shaped + over, drive), 0.0005, 0.5), peak)
