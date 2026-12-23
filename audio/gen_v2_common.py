"""Shared helpers for the audio v2 generators (music loops and one-shots)."""

from __future__ import annotations

import math

import synth_v2 as sy

# Loudness target for all six zone loops. The v1 ids file records only the peak
# of the existing zone loop (-5.91 dBFS), so every loop is peak-matched to that
# value AND loudness-matched to the same integrated loudness (LUFS).
MASTER_PEAK_DB = -5.91
MASTER_LUFS = -16.0

# Hard upload caps: under 30 s and under 3 MB per file.
MAX_SECONDS = 30.0
MAX_BYTES = 3_000_000


def swing_beat(b: float, k: float = 0.085) -> float:
    """Map a straight beat position to a swung one (8th and 16th notes)."""
    whole = math.floor(b)
    u = b - whole
    if u <= 0.25:
        return whole + u * (1.0 + 2.0 * k)
    if u <= 0.5:
        return whole + 0.25 + 0.5 * k + (u - 0.25) * (1.0 + 2.0 * k)
    if u <= 0.75:
        return whole + 0.5 + k + (u - 0.5) * (1.0 - 2.0 * k)
    return whole + 0.75 + 0.5 * k + (u - 0.75) * (1.0 - 2.0 * k)


def apply_pump(dst: list[float], times: list[float], depth: float = 0.3, tau: float = 0.085, loop: bool = True) -> None:
    """Duck the buffer after each time (kick) and let it recover exponentially."""
    n = len(dst)
    length = int(tau * 6.0 * sy.SR)
    env = [1.0 - depth * math.exp(-i / (tau * sy.SR)) for i in range(length)]
    for t in times:
        s = int(round(t * sy.SR))
        if loop:
            s %= n
            for i in range(length):
                dst[(s + i) % n] *= env[i]
        else:
            for i in range(min(length, n - s)):
                dst[s + i] *= env[i]


def rough(buf: list[float], rate: float = 29.0, depth: float = 0.55, phase: float = 0.0) -> None:
    """Rough amplitude modulation for growls."""
    for i in range(len(buf)):
        t = i / sy.SR
        buf[i] *= 1.0 - depth * (0.5 - 0.5 * math.cos(sy.TWO_PI * rate * t + phase))


def _shift_octave(x: list[float], factor: float) -> list[float]:
    n = len(x)
    m = n // 2
    return [x[i] + factor * x[2 * i] for i in range(m)]


_BAND_CENTERS = (50.0, 120.0, 300.0, 700.0, 1600.0, 3500.0, 7000.0, 12000.0)


def band_profile(samples: list[float]) -> dict[str, float]:
    """Quick spectral balance check: RMS level (dBFS) around eight band centres."""
    out: dict[str, float] = {}
    for c in _BAND_CENTERS:
        fc = c if c < 300.0 else c
        if c <= 120.0:
            f = sy.lowpass2(samples, c * 1.6, 0.8)
            if c > 60.0:
                f = sy.highpass(f, 60.0, 0.7)
        elif c >= 12000.0:
            f = sy.highpass(samples, 9000.0, 0.7)
        else:
            f = sy.bandpass(samples, fc, 1.1)
            if c == 300.0:
                f = sy.highpass(samples, 140.0, 0.7)
                f = sy.lowpass(f, 520.0, 0.7)
            elif c == 700.0:
                f = sy.bandpass(samples, 700.0, 1.2)
            elif c == 1600.0:
                f = sy.bandpass(samples, 1600.0, 1.2)
            elif c == 3500.0:
                f = sy.bandpass(samples, 3500.0, 1.2)
            elif c == 7000.0:
                f = sy.bandpass(samples, 6500.0, 1.1)
        out["%d" % int(c)] = round(sy.rms_db(f), 1)
    return out
