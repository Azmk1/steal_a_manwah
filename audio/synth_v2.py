"""Small pure-standard-library synthesizer for Steal a Manhwa Pack audio v2.

No third-party packages: only Python's math, wave, array and collections.
All buffers are mono float lists at 44.1 kHz. Loops are rendered circularly
(every note, echo and reverb wraps around the buffer end), so the last sample
flows into the first one without a seam.
"""

from __future__ import annotations

import array
import math
import wave
from collections import deque

SR = 44100
TWO_PI = 2.0 * math.pi
TABLE_SIZE = 2048

_NOTE_PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


# --------------------------------------------------------------------------
# Pitch helpers
# --------------------------------------------------------------------------

def hz(midi: float) -> float:
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))


def midi_of(name: str) -> int:
    s = name.strip()
    pc = _NOTE_PC[s[0].upper()]
    i = 1
    while i < len(s) and s[i] in "#b":
        pc += 1 if s[i] == "#" else -1
        i += 1
    return 12 * (int(s[i:]) + 1) + pc


def f(note: object) -> float:
    """Frequency of a note name like 'F#4' or a MIDI number."""
    if isinstance(note, str):
        return hz(midi_of(note))
    return hz(float(note))


def buf(seconds: float) -> list[float]:
    return [0.0] * int(round(seconds * SR))


# --------------------------------------------------------------------------
# Wavetables
# --------------------------------------------------------------------------

def _harmonic_amps(kind: str, cap: int) -> list[tuple[int, float]]:
    if kind == "sine":
        return [(1, 1.0)]
    if kind == "tri":
        return [
            (h, (1.0 if ((h - 1) // 2) % 2 == 0 else -1.0) / (h * h))
            for h in range(1, cap + 1, 2)
        ]
    if kind == "saw":
        return [(h, (1.0 / h) * math.exp(-h / 24.0)) for h in range(1, cap + 1)]
    if kind == "bright":
        return [(h, (1.0 / h) * math.exp(-((h / (cap * 0.55)) ** 2))) for h in range(1, cap + 1)]
    if kind == "square":
        return [(h, (1.0 / h) * math.exp(-h / 10.0)) for h in range(1, cap + 1, 2)]
    if kind == "pulse":
        out = []
        for h in range(1, cap + 1):
            s = math.sin(math.pi * h * 0.25)
            if abs(s) > 1e-6:
                out.append((h, (2.0 / (h * math.pi)) * s * math.exp(-h / 20.0)))
        return out
    if kind == "reed":
        return [(h, ((1.0 if h % 2 else 0.3) / h) * math.exp(-h / 12.0)) for h in range(1, cap + 1)]
    if kind == "brass":
        return [
            (h, (1.0 / (h ** 0.7)) * math.exp(-h / 7.0) * (0.6 + 0.4 * min(1.0, h / 3.0)))
            for h in range(1, cap + 1)
        ]
    if kind == "organ":
        return [(h, a) for h, a in [(1, 1.0), (2, 0.55), (3, 0.28), (4, 0.38), (5, 0.08), (6, 0.16), (8, 0.12)] if h <= cap]
    if kind == "glass":
        return [(h, a) for h, a in [(1, 1.0), (2, 0.5), (3, 0.32), (4, 0.2), (5, 0.12), (6, 0.08), (8, 0.04)] if h <= cap]
    if kind == "hollow":
        return [(h, a) for h, a in [(1, 1.0), (3, 0.3), (5, 0.10), (7, 0.04)] if h <= cap]
    raise ValueError("unknown table kind: %s" % kind)


_TABLES: dict[tuple[str, int], list[float]] = {}
_HARM_CAPS = (36, 18, 9, 4)


def get_table(kind: str, fmax: float) -> list[float]:
    cap = 4
    for h in _HARM_CAPS:
        if h * fmax < 15500.0:
            cap = h
    key = (kind, cap if kind not in ("sine", "tri", "organ", "glass", "hollow") else 0)
    tab = _TABLES.get(key)
    if tab is not None:
        return tab
    amps = _harmonic_amps(kind, cap)
    size = TABLE_SIZE
    tab = [0.0] * (size + 1)
    for n, a in amps:
        if a == 0.0 or n * fmax > SR * 0.48:
            continue
        w = TWO_PI * n / size
        for i in range(size):
            tab[i] += a * math.sin(w * i)
    top = max(abs(v) for v in tab) or 1.0
    inv = 1.0 / top
    for i in range(size):
        tab[i] *= inv
    tab[size] = tab[0]
    _TABLES[key] = tab
    return tab


# --------------------------------------------------------------------------
# Mixing helpers
# --------------------------------------------------------------------------

def add_at(dst: list[float], t0: float, src: list[float], gain: float = 1.0, loop: bool = False) -> None:
    """Add src into dst starting at t0 seconds. With loop=True the add wraps."""
    n = len(src)
    N = len(dst)
    start = int(round(t0 * SR))
    if loop:
        pos = 0
        idx = start % N
        while pos < n:
            m = min(n - pos, N - idx)
            for i in range(m):
                dst[idx + i] += gain * src[pos + i]
            pos += m
            idx = 0
    else:
        if start < 0:
            pos = -start
            start = 0
        else:
            pos = 0
        end = min(N, start + n - pos)
        if end > start:
            for i in range(end - start):
                dst[start + i] += gain * src[pos + i]


# --------------------------------------------------------------------------
# Oscillator voice (wavetable, ADSR-ish envelope, glide, vibrato, tremolo)
# --------------------------------------------------------------------------

def add_wave(
    dst: list[float],
    t0: float,
    dur: float,
    freq: float,
    kind: str = "saw",
    gain: float = 0.2,
    attack: float = 0.005,
    decay: float = 0.0,
    sustain: float = 1.0,
    release: float = 0.05,
    freq_end: float | None = None,
    vib_cents: float = 0.0,
    vib_rate: float = 5.5,
    vib_delay: float = 0.12,
    phase: float = 0.0,
    detune_cents: float = 0.0,
    loop: bool = False,
    lfo_rate: float = 0.0,
    lfo_depth: float = 0.0,
) -> None:
    n = int(round(dur * SR))
    if n < 2:
        return
    f0 = freq * (2.0 ** (detune_cents / 1200.0))
    f1 = f0 if freq_end is None else freq_end * (2.0 ** (detune_cents / 1200.0))
    tab = get_table(kind, max(f0, f1))
    size = TABLE_SIZE
    out = [0.0] * n
    inc = f0 / SR
    inc_end = f1 / SR
    gliding = abs(inc_end - inc) > 1e-12
    mult = (inc_end / inc) ** (1.0 / n) if gliding else 1.0
    ph = phase % 1.0
    n_att = max(1, min(n, int(attack * SR)))
    n_rel = max(1, min(n, int(release * SR)))
    dec_k = math.exp(-1.0 / (decay * SR)) if decay > 0.0 else 1.0
    dec = 1.0
    has_vib = vib_cents > 0.0
    v_tab = get_table("sine", 30.0)
    vph = 0.0
    v_inc = vib_rate / SR
    vib_start = int(vib_delay * SR)
    vib_amt = 0.00057762265 * vib_cents  # ln(2) / 1200
    has_lfo = lfo_depth > 0.0 and lfo_rate > 0.0
    l_tab = v_tab
    lph = 0.0
    l_inc = lfo_rate / SR
    for i in range(n):
        c = inc
        if gliding:
            inc *= mult
            c = inc
        if has_vib and i >= vib_start:
            pv = vph * size
            iv = int(pv)
            sv = v_tab[iv] + (pv - iv) * (v_tab[iv + 1] - v_tab[iv])
            ph += c * (1.0 + vib_amt * sv)
            vph += v_inc
            if vph >= 1.0:
                vph -= 1.0
        else:
            ph += c
        if ph >= 1.0:
            ph -= int(ph)
        p = ph * size
        ip = int(p)
        val = tab[ip] + (p - ip) * (tab[ip + 1] - tab[ip])
        if i < n_att:
            e = i / n_att
        else:
            e = 1.0
            if decay > 0.0:
                dec *= dec_k
                e = sustain + (1.0 - sustain) * dec
        if i >= n - n_rel:
            e *= (n - 1 - i) / n_rel
        if has_lfo:
            pl = lph * size
            il = int(pl)
            ls = l_tab[il] + (pl - il) * (l_tab[il + 1] - l_tab[il])
            e *= 1.0 - lfo_depth * (0.5 - 0.5 * ls)
            lph += l_inc
            if lph >= 1.0:
                lph -= 1.0
        out[i] = val * e
    add_at(dst, t0, out, gain, loop)


# --------------------------------------------------------------------------
# Additive damped-partial voices (bells, plucks, electric piano, harp)
# --------------------------------------------------------------------------

BELL_PARTIALS = [(1.0, 1.0, 1.0), (2.0, 0.42, 1.7), (3.0, 0.2, 2.4), (4.2, 0.16, 3.4), (5.4, 0.09, 4.6)]
GLASS_PARTIALS = [(1.0, 1.0, 1.0), (2.76, 0.32, 2.2), (5.4, 0.14, 3.6), (8.9, 0.05, 5.5)]
EP_PARTIALS = [(1.0, 1.0, 1.0), (2.0, 0.33, 1.7), (3.0, 0.11, 2.6), (4.0, 0.045, 3.6)]
HARP_PARTIALS = [(1.0, 1.0, 1.0), (2.0, 0.5, 1.9), (3.0, 0.26, 2.8), (4.0, 0.12, 3.8), (5.0, 0.06, 4.8)]
PLUCK_PARTIALS = [(1.0, 1.0, 1.0), (2.0, 0.55, 1.5), (3.0, 0.3, 2.1), (4.0, 0.16, 2.8), (5.0, 0.08, 3.6)]


def add_bell(
    dst: list[float],
    t0: float,
    freq: float,
    dur: float,
    gain: float = 0.2,
    partials: list[tuple[float, float, float]] | None = None,
    decay: float = 1.2,
    attack: float = 0.004,
    detune_cents: float = 0.0,
    loop: bool = False,
) -> None:
    parts = partials or BELL_PARTIALS
    n = int(round(dur * SR))
    if n < 2:
        return
    out = [0.0] * n
    fbase = freq * (2.0 ** (detune_cents / 1200.0))
    for ratio, pa, dm in parts:
        pf = fbase * ratio
        if pf > SR * 0.46:
            continue
        w = TWO_PI * pf / SR
        cw, sw = math.cos(w), math.sin(w)
        s, c = 0.0, 1.0
        e = pa
        de = math.exp(-decay * dm / SR)
        for i in range(n):
            out[i] += e * s
            s, c = s * cw + c * sw, c * cw - s * sw
            e *= de
    n_att = max(1, min(n, int(attack * SR)))
    inv = 1.0 / n_att
    for i in range(n_att):
        out[i] *= i * inv
    add_at(dst, t0, out, gain, loop)


# --------------------------------------------------------------------------
# Noise, shaped noise and state-variable sweeps
# --------------------------------------------------------------------------

def _xorshift(state: int) -> int:
    state ^= (state << 13) & 0xFFFFFFFF
    state ^= state >> 17
    state ^= (state << 5) & 0xFFFFFFFF
    return state


def add_noise(
    dst: list[float],
    t0: float,
    dur: float,
    gain: float = 0.3,
    attack: float = 0.002,
    decay: float = 0.1,
    hold: float = 0.0,
    color: str = "white",
    seed: int = 1,
    loop: bool = False,
    fade_out: float = 0.0,
    hp: float = 0.0,
    lp: float = 0.0,
) -> None:
    n = int(round(dur * SR))
    if n < 2:
        return
    out = [0.0] * n
    x = (seed * 2654435761 + 12345) & 0xFFFFFFFF
    n_att = max(1, min(n, int(attack * SR)))
    n_hold = int(hold * SR)
    n_fade = min(n, int(fade_out * SR))
    de = math.exp(-1.0 / (decay * SR)) if decay > 0.0 else 1.0
    e = 1.0
    a_lp = 1.0 - math.exp(-TWO_PI * lp / SR) if lp > 0.0 else 0.0
    a_hp = 1.0 - math.exp(-TWO_PI * hp / SR) if hp > 0.0 else 0.0
    lps = 0.0
    hps = 0.0
    p0 = p1 = p2 = 0.0
    pink = color == "pink"
    for i in range(n):
        x = _xorshift(x)
        v = (x / 2147483648.0) - 1.0
        if pink:
            p0 = 0.99765 * p0 + v * 0.0990460
            p1 = 0.96300 * p1 + v * 0.2965164
            p2 = 0.57000 * p2 + v * 1.0526913
            v = (p0 + p1 + p2 + v * 0.1848) * 0.25
        if a_lp > 0.0:
            lps += a_lp * (v - lps)
            v = lps
        if a_hp > 0.0:
            hps += a_hp * (v - hps)
            v -= hps
        if i < n_att:
            eg = i / n_att
        elif i >= n_att + n_hold:
            e *= de
            eg = e
        else:
            eg = 1.0
        if n_fade > 0 and i >= n - n_fade:
            eg *= (n - 1 - i) / n_fade
        out[i] = v * eg
    add_at(dst, t0, out, gain, loop)


def add_whoosh(
    dst: list[float],
    t0: float,
    dur: float,
    f_start: float,
    f_end: float,
    q: float = 2.0,
    gain: float = 0.3,
    shape: str = "swell",
    seed: int = 7,
    loop: bool = False,
    curve: float = 1.5,
) -> None:
    """Band-passed noise sweep (Chamberlin SVF)."""
    n = int(round(dur * SR))
    if n < 2:
        return
    out = [0.0] * n
    x = (seed * 2654435761 + 12345) & 0xFFFFFFFF
    low = 0.0
    band = 0.0
    inv_q = 1.0 / q
    ratio = f_end / f_start
    for i in range(n):
        u = i / (n - 1)
        fc = f_start * (ratio ** u)
        ff = 2.0 * math.sin(math.pi * fc / SR)
        if ff > 1.15:
            ff = 1.15
        x = _xorshift(x)
        v = (x / 2147483648.0) - 1.0
        high = v - low - inv_q * band
        band += ff * high
        low += ff * band
        if shape == "swell":
            env = math.sin(math.pi * u) ** curve
        elif shape == "rise":
            env = u ** curve
        else:
            env = (1.0 - u) ** curve
        out[i] = band * env
    add_at(dst, t0, out, gain, loop)


# --------------------------------------------------------------------------
# Drums and impacts
# --------------------------------------------------------------------------

def add_kick(
    dst: list[float],
    t0: float,
    gain: float = 0.6,
    f_hi: float = 125.0,
    f_lo: float = 46.0,
    pitch_tau: float = 0.028,
    amp_tau: float = 0.15,
    click: float = 0.25,
    drive: float = 1.6,
    loop: bool = False,
) -> None:
    dur = amp_tau * 6.0 + 0.03
    n = int(dur * SR)
    out = [0.0] * n
    ph = 0.0
    e = 1.0
    eb = 1.0
    de = math.exp(-1.0 / (amp_tau * SR))
    db = math.exp(-1.0 / (pitch_tau * SR))
    x = 99
    for i in range(n):
        fr = f_lo + (f_hi - f_lo) * eb
        eb *= db
        ph += fr / SR
        body = e * math.sin(TWO_PI * ph)
        e *= de
        c = 0.0
        if click > 0.0 and i < int(0.004 * SR):
            x = _xorshift(x)
            c = click * ((x / 2147483648.0) - 1.0) * (1.0 - i / (0.004 * SR))
        out[i] = math.tanh(drive * (body + c)) / math.tanh(drive)
    add_at(dst, t0, out, gain, loop)


def add_snare(
    dst: list[float],
    t0: float,
    gain: float = 0.4,
    tone: float = 190.0,
    tone_tau: float = 0.055,
    noise_tau: float = 0.11,
    noise_hp: float = 900.0,
    noise_lp: float = 7500.0,
    seed: int = 5,
    loop: bool = False,
) -> None:
    dur = max(tone_tau, noise_tau) * 6.0 + 0.02
    n = int(dur * SR)
    out = [0.0] * n
    ph = 0.0
    et = 1.0
    dt = math.exp(-1.0 / (tone_tau * SR))
    en = 1.0
    dn = math.exp(-1.0 / (noise_tau * SR))
    a_lp = 1.0 - math.exp(-TWO_PI * noise_lp / SR)
    a_hp = 1.0 - math.exp(-TWO_PI * noise_hp / SR)
    lps = 0.0
    hps = 0.0
    x = (seed * 7919 + 13) & 0xFFFFFFFF
    for i in range(n):
        fr = tone * (1.0 + 0.35 * et)
        ph += fr / SR
        body = et * math.sin(TWO_PI * ph) * 0.75
        et *= dt
        x = _xorshift(x)
        v = (x / 2147483648.0) - 1.0
        lps += a_lp * (v - lps)
        hps += a_hp * (v - hps)
        nz = (lps - hps) * en
        en *= dn
        out[i] = body + nz
    add_at(dst, t0, out, gain, loop)


def add_clap(
    dst: list[float],
    t0: float,
    gain: float = 0.3,
    center: float = 1400.0,
    q: float = 0.9,
    tail_tau: float = 0.11,
    bursts: tuple[float, ...] = (0.0, 0.011, 0.023, 0.033),
    seed: int = 11,
    loop: bool = False,
) -> None:
    dur = 0.033 + tail_tau * 6.0 + 0.01
    n = int(dur * SR)
    out = [0.0] * n
    x = (seed * 104729 + 3) & 0xFFFFFFFF
    low = 0.0
    band = 0.0
    ff = 2.0 * math.sin(math.pi * center / SR)
    starts = [int(b * SR) for b in bursts]
    tail_start = starts[-1]
    dt = math.exp(-1.0 / (tail_tau * SR))
    e_tail = 1.0
    for i in range(n):
        x = _xorshift(x)
        v = (x / 2147483648.0) - 1.0
        high = v - low - (1.0 / q) * band
        band += ff * high
        low += ff * band
        env = 0.0
        for k, s in enumerate(starts):
            if i >= s:
                d = i - s
                # short burst until the next burst, last one opens into the tail
                if k < len(starts) - 1:
                    nxt = starts[k + 1]
                    if d < nxt - s:
                        env = max(env, 0.85 * (1.0 - d / float(nxt - s)))
                else:
                    env = max(env, e_tail)
        if i >= tail_start:
            e_tail *= dt
        out[i] = band * env
    add_at(dst, t0, out, gain, loop)


def add_hat(
    dst: list[float],
    t0: float,
    gain: float = 0.1,
    tau: float = 0.025,
    hp: float = 7500.0,
    seed: int = 3,
    loop: bool = False,
) -> None:
    dur = tau * 6.0 + 0.01
    n = int(dur * SR)
    out = [0.0] * n
    x = (seed * 1299709 + 17) & 0xFFFFFFFF
    a_hp = 1.0 - math.exp(-TWO_PI * hp / SR)
    hp1 = 0.0
    hp2 = 0.0
    e = 1.0
    de = math.exp(-1.0 / (tau * SR))
    for i in range(n):
        x = _xorshift(x)
        v = (x / 2147483648.0) - 1.0
        hp1 += a_hp * (v - hp1)
        w = v - hp1
        hp2 += a_hp * (w - hp2)
        out[i] = (w - hp2) * e
        e *= de
    add_at(dst, t0, out, gain, loop)


def add_shaker(
    dst: list[float],
    t0: float,
    gain: float = 0.06,
    attack: float = 0.012,
    tau: float = 0.035,
    center: float = 5200.0,
    seed: int = 21,
    loop: bool = False,
) -> None:
    dur = attack + tau * 6.0 + 0.01
    n = int(dur * SR)
    out = [0.0] * n
    x = (seed * 15485863 + 7) & 0xFFFFFFFF
    low = 0.0
    band = 0.0
    ff = 2.0 * math.sin(math.pi * center / SR)
    n_att = max(1, int(attack * SR))
    e = 1.0
    de = math.exp(-1.0 / (tau * SR))
    for i in range(n):
        x = _xorshift(x)
        v = (x / 2147483648.0) - 1.0
        high = v - low - 0.8 * band
        band += ff * high
        low += ff * band
        if i < n_att:
            env = i / n_att
        else:
            e *= de
            env = e
        out[i] = band * env
    add_at(dst, t0, out, gain, loop)


def add_tom(
    dst: list[float],
    t0: float,
    gain: float = 0.25,
    freq: float = 110.0,
    drop: float = 0.7,
    amp_tau: float = 0.22,
    pitch_tau: float = 0.07,
    drive: float = 1.4,
    loop: bool = False,
) -> None:
    dur = amp_tau * 6.0 + 0.03
    n = int(dur * SR)
    out = [0.0] * n
    ph = 0.0
    e = 1.0
    eb = 1.0
    de = math.exp(-1.0 / (amp_tau * SR))
    db = math.exp(-1.0 / (pitch_tau * SR))
    x = 41
    for i in range(n):
        ph += freq * (drop + (1.0 - drop) * eb) / SR
        eb *= db
        body = e * math.sin(TWO_PI * ph)
        e *= de
        nz = 0.0
        if i < int(0.012 * SR):
            x = _xorshift(x)
            nz = 0.3 * ((x / 2147483648.0) - 1.0) * (1.0 - i / (0.012 * SR))
        out[i] = math.tanh(drive * (body + nz)) / math.tanh(drive)
    add_at(dst, t0, out, gain, loop)


def add_impact(
    dst: list[float],
    t0: float,
    gain: float = 0.5,
    f_hi: float = 90.0,
    f_lo: float = 36.0,
    amp_tau: float = 0.45,
    noise_gain: float = 0.35,
    noise_lp: float = 700.0,
    seed: int = 77,
    loop: bool = False,
) -> None:
    """Deep boom for big hits (timpani-like sub drop plus low noise)."""
    dur = amp_tau * 6.0 + 0.05
    n = int(dur * SR)
    out = [0.0] * n
    ph = 0.0
    e = 1.0
    eb = 1.0
    de = math.exp(-1.0 / (amp_tau * SR))
    db = math.exp(-1.0 / (0.09 * SR))
    a_lp = 1.0 - math.exp(-TWO_PI * noise_lp / SR)
    lps = 0.0
    en = 1.0
    dn = math.exp(-1.0 / (amp_tau * 0.45 * SR))
    x = (seed * 15485863 + 5) & 0xFFFFFFFF
    for i in range(n):
        ph += (f_lo + (f_hi - f_lo) * eb) / SR
        eb *= db
        body = e * math.sin(TWO_PI * ph)
        e *= de
        x = _xorshift(x)
        v = (x / 2147483648.0) - 1.0
        lps += a_lp * (v - lps)
        nzv = lps * en * noise_gain
        en *= dn
        out[i] = body + nzv
    add_at(dst, t0, out, gain, loop)


# --------------------------------------------------------------------------
# Filters (RBJ biquads)
# --------------------------------------------------------------------------

def _lp_coeff(fc: float, q: float) -> tuple[float, float, float, float, float]:
    w0 = TWO_PI * min(fc, SR * 0.45) / SR
    c = math.cos(w0)
    alpha = math.sin(w0) / (2.0 * q)
    a0 = 1.0 + alpha
    return ((1.0 - c) / 2.0 / a0, (1.0 - c) / a0, (1.0 - c) / 2.0 / a0, -2.0 * c / a0, (1.0 - alpha) / a0)


def _hp_coeff(fc: float, q: float) -> tuple[float, float, float, float, float]:
    w0 = TWO_PI * min(fc, SR * 0.45) / SR
    c = math.cos(w0)
    alpha = math.sin(w0) / (2.0 * q)
    a0 = 1.0 + alpha
    return ((1.0 + c) / 2.0 / a0, -(1.0 + c) / a0, (1.0 + c) / 2.0 / a0, -2.0 * c / a0, (1.0 - alpha) / a0)


def _bp_coeff(fc: float, q: float) -> tuple[float, float, float, float, float]:
    w0 = TWO_PI * min(fc, SR * 0.45) / SR
    c = math.cos(w0)
    alpha = math.sin(w0) / (2.0 * q)
    a0 = 1.0 + alpha
    return (alpha / a0, 0.0, -alpha / a0, -2.0 * c / a0, (1.0 - alpha) / a0)


def _biquad(x: list[float], co: tuple[float, float, float, float, float], loop: bool = False, warm: int = 4096) -> list[float]:
    b0, b1, b2, a1, a2 = co
    n = len(x)
    y = [0.0] * n
    x1 = x2 = y1 = y2 = 0.0
    if loop and n > warm:
        # warm the filter state from the end of the loop so sample 0 has no step
        for i in range(n - warm, n):
            xi = x[i]
            yi = b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            x2 = x1
            x1 = xi
            y2 = y1
            y1 = yi
    for i in range(n):
        xi = x[i]
        yi = b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1
        x1 = xi
        y2 = y1
        y1 = yi
        y[i] = yi
    return y


def lowpass(x: list[float], fc: float, q: float = 0.7071, loop: bool = False) -> list[float]:
    return _biquad(x, _lp_coeff(fc, q), loop)


def highpass(x: list[float], fc: float, q: float = 0.7071, loop: bool = False) -> list[float]:
    return _biquad(x, _hp_coeff(fc, q), loop)


def bandpass(x: list[float], fc: float, q: float = 1.0, loop: bool = False) -> list[float]:
    return _biquad(x, _bp_coeff(fc, q), loop)


def lowpass2(x: list[float], fc: float, q: float = 0.7071, loop: bool = False) -> list[float]:
    return lowpass(lowpass(x, fc, q, loop), fc, q, loop)


def soft_sat(x: list[float], drive: float = 1.5) -> list[float]:
    k = 1.0 / math.tanh(drive)
    return [math.tanh(drive * v) * k for v in x]


def scale(x: list[float], gain: float) -> list[float]:
    return [v * gain for v in x]


def mix_into(dst: list[float], src: list[float], gain: float = 1.0) -> None:
    for i in range(len(dst)):
        dst[i] += gain * src[i]


# --------------------------------------------------------------------------
# Echo and reverb
# --------------------------------------------------------------------------

def add_delay(
    dst: list[float],
    delay_s: float,
    feedback: float = 0.35,
    mix: float = 0.25,
    taps: int = 5,
    loop: bool = True,
) -> None:
    """Feed-forward echo series. Wraps around the buffer end for loops."""
    N = len(dst)
    d = int(round(delay_s * SR))
    if d <= 0 or mix <= 0.0:
        return
    src = dst[:]
    for k in range(1, taps + 1):
        s = d * k
        g = mix * (feedback ** (k - 1))
        if loop:
            s %= N
            for i in range(N):
                dst[(i + s) % N] += g * src[i]
        else:
            if s >= N:
                break
            for i in range(N - s):
                dst[i + s] += g * src[i]


def add_reverb(
    dst: list[float],
    mix: float = 0.25,
    decay: float = 0.80,
    damp_hz: float = 4200.0,
    size: float = 1.0,
    loop: bool = False,
    pre_ms: float = 12.0,
) -> None:
    """Circular 6-comb reverb with two input diffusers and damped feedback."""
    N = len(dst)
    if mix <= 0.0:
        return
    pre = int(pre_ms * 0.001 * SR)
    x = [0.0] * N
    if loop:
        for i in range(N):
            x[i] = dst[(i - pre) % N]
    else:
        for i in range(pre, N):
            x[i] = dst[i - pre]
    for d_ms, g in ((5.0 * size, 0.7), (1.7 * size, 0.7)):
        d = max(1, int(d_ms * 0.001 * SR))
        ap = [0.0] * d
        idx = 0
        y = [0.0] * N
        for i in range(N):
            bo = ap[idx]
            v = x[i] + g * bo
            ap[idx] = v
            y[i] = bo - g * v
            idx += 1
            if idx == d:
                idx = 0
        x = y
    damp = 1.0 - math.exp(-TWO_PI * damp_hz / SR)
    wet = [0.0] * N
    for d_ms in (29.7 * size, 37.1 * size, 41.1 * size, 43.7 * size, 33.3 * size, 35.9 * size):
        d = max(1, int(d_ms * 0.001 * SR))
        line = [0.0] * d
        idx = 0
        lp = 0.0
        for i in range(N):
            y = line[idx]
            lp += damp * (y - lp)
            line[idx] = x[i] + lp * decay
            wet[i] += y
            idx += 1
            if idx == d:
                idx = 0
    g = mix / 3.0
    for i in range(N):
        dst[i] += g * wet[i]


# --------------------------------------------------------------------------
# Loudness measurement (ITU-R BS.1770 style), limiter and mastering
# --------------------------------------------------------------------------

def _k_weight_coeffs(sr: int = SR):
    f0 = 1681.974450955533
    g_db = 3.999843853973347
    q = 0.7071752369554196
    a = 10.0 ** (g_db / 40.0)
    w0 = TWO_PI * f0 / sr
    alpha = math.sin(w0) / (2.0 * q)
    c = math.cos(w0)
    sa = math.sqrt(a)
    b0 = a * ((a + 1.0) + (a - 1.0) * c + 2.0 * sa * alpha)
    b1 = -2.0 * a * ((a - 1.0) + (a + 1.0) * c)
    b2 = a * ((a + 1.0) + (a - 1.0) * c - 2.0 * sa * alpha)
    a0 = (a + 1.0) - (a - 1.0) * c + 2.0 * sa * alpha
    a1 = 2.0 * ((a - 1.0) - (a + 1.0) * c)
    a2 = (a + 1.0) - (a - 1.0) * c - 2.0 * sa * alpha
    s1 = (b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0)
    f0 = 38.13547087602444
    q = 0.5003270373238773
    w0 = TWO_PI * f0 / sr
    alpha = math.sin(w0) / (2.0 * q)
    c = math.cos(w0)
    b0 = (1.0 + c) / 2.0
    b1 = -(1.0 + c)
    b2 = (1.0 + c) / 2.0
    a0 = 1.0 + alpha
    a1 = -2.0 * c
    a2 = 1.0 - alpha
    s2 = (b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0)
    return s1, s2


def _k_weighted(samples: list[float], sr: int = SR) -> list[float]:
    (b0, b1, b2, a1, a2), (c0, c1, c2, d1, d2) = _k_weight_coeffs(sr)
    n = len(samples)
    y = [0.0] * n
    x1 = x2 = y1 = y2 = u1 = u2 = v1 = v2 = 0.0
    for i in range(n):
        xi = samples[i]
        yi = b0 * xi + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1
        x1 = xi
        y2 = y1
        y1 = yi
        vi = c0 * yi + c1 * u1 + c2 * u2 - d1 * v1 - d2 * v2
        u2 = u1
        u1 = yi
        v2 = v1
        v1 = vi
        y[i] = vi
    return y


def integrated_lufs(samples: list[float], sr: int = SR) -> float:
    n = len(samples)
    if n == 0:
        return -120.0
    y = _k_weighted(samples, sr)
    blk = int(0.4 * sr)
    hop = int(0.1 * sr)
    pre = [0.0] * (n + 1)
    acc = 0.0
    for i, v in enumerate(y):
        acc += v * v
        pre[i + 1] = acc
    if n < blk:
        ms = acc / n
        return -0.691 + 10.0 * math.log10(ms) if ms > 0.0 else -120.0
    powers = []
    start = 0
    while start + blk <= n:
        powers.append((pre[start + blk] - pre[start]) / blk)
        start += hop
    abs_thr = 10.0 ** ((-70.0 + 0.691) / 10.0)
    gated = [z for z in powers if z > abs_thr]
    if not gated:
        return -120.0
    rel_thr = (sum(gated) / len(gated)) * 0.1
    final = [z for z in gated if z > rel_thr]
    if not final:
        final = gated
    ms = sum(final) / len(final)
    return -0.691 + 10.0 * math.log10(ms) if ms > 0.0 else -120.0


def peak_db(samples: list[float]) -> float:
    p = 0.0
    for v in samples:
        a = v if v >= 0.0 else -v
        if a > p:
            p = a
    return 20.0 * math.log10(p) if p > 0.0 else -120.0


def rms_db(samples: list[float]) -> float:
    n = len(samples)
    if n == 0:
        return -120.0
    s = 0.0
    for v in samples:
        s += v * v
    ms = s / n
    return 10.0 * math.log10(ms) if ms > 0.0 else -120.0


def limiter(dst: list[float], ceiling_db: float = -5.9, look_ms: float = 2.0) -> None:
    """Look-ahead peak limiter (sliding min + moving average gain), circular."""
    N = len(dst)
    c = 10.0 ** (ceiling_db / 20.0)
    need = [1.0] * N
    for i in range(N):
        a = dst[i] if dst[i] >= 0.0 else -dst[i]
        if a > c:
            need[i] = c / a
    W = max(1, int(look_ms * 0.001 * SR))
    gmin = [1.0] * N
    dq: deque[tuple[int, float]] = deque()
    for k in range(-W, N + W):
        val = need[k % N]
        while dq and dq[-1][1] >= val:
            dq.pop()
        dq.append((k, val))
        lo = k - 2 * W
        while dq[0][0] < lo:
            dq.popleft()
        center = k - W
        if 0 <= center < N:
            gmin[center] = dq[0][1]
    win = 2 * W + 1
    s = 0.0
    for k in range(-W, W + 1):
        s += gmin[k % N]
    for i in range(N):
        g = s / win
        dst[i] *= g
        s += gmin[(i + W + 1) % N] - gmin[(i - W) % N]


def master_loop(
    src: list[float],
    target_peak_db: float = -5.91,
    target_lufs: float = -16.0,
    iters: int = 6,
    tol: float = 0.03,
) -> tuple[list[float], dict]:
    """Normalise a loop: peak sits on target_peak_db and loudness on target_lufs."""
    N = len(src)
    mean = sum(src) / N
    base = [v - mean for v in src] if abs(mean) > 1e-7 else src[:]
    gain_db = target_lufs - integrated_lufs(base)
    out = base
    for _ in range(iters):
        g = 10.0 ** (gain_db / 20.0)
        out = [v * g for v in base]
        limiter(out, target_peak_db)
        err = target_lufs - integrated_lufs(out)
        if abs(err) <= tol:
            break
        gain_db += err
    return out, {"lufs": integrated_lufs(out), "peakDb": peak_db(out), "rmsDb": rms_db(out)}


def master_shot(
    src: list[float],
    peak: float = -2.0,
    head_fade: float = 0.0015,
    tail_fade: float = 0.03,
    target_lufs: float | None = None,
) -> tuple[list[float], dict]:
    """Trim DC, fade edges and normalise a one-shot to a sample peak in dBFS."""
    n = len(src)
    mean = sum(src) / n
    out = [v - mean for v in src] if abs(mean) > 1e-7 else src[:]
    nh = max(1, min(n, int(head_fade * SR)))
    nt = max(1, min(n, int(tail_fade * SR)))
    for i in range(nh):
        out[i] *= i / nh
    for i in range(nt):
        out[n - 1 - i] *= i / nt
    p = 0.0
    for v in out:
        a = v if v >= 0.0 else -v
        if a > p:
            p = a
    g = (10.0 ** (peak / 20.0)) / p if p > 0.0 else 0.0
    out = [v * g for v in out]
    return out, {"lufs": integrated_lufs(out), "peakDb": peak_db(out), "rmsDb": rms_db(out)}


# --------------------------------------------------------------------------
# WAV input / output (44.1 kHz, 16-bit PCM, mono)
# --------------------------------------------------------------------------

def write_wav(path: str, samples: list[float]) -> int:
    pcm = array.array("h", [int(round(max(-1.0, min(1.0, v)) * 32767.0)) for v in samples])
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    return len(pcm) * 2 + 44


def read_wav(path: str) -> tuple[list[float], dict]:
    with wave.open(path, "rb") as w:
        ch = w.getnchannels()
        sw = w.getsampwidth()
        sr = w.getframerate()
        nf = w.getnframes()
        raw = w.readframes(nf)
    if sw != 2:
        raise ValueError("expected 16-bit PCM WAV: %s" % path)
    a = array.array("h")
    a.frombytes(raw)
    if ch > 1:
        a = array.array("h", a[::ch])
    inv = 1.0 / 32768.0
    return [v * inv for v in a], {"channels": ch, "sampleWidth": sw, "sampleRate": sr, "frames": nf}


def wav_metrics(path: str) -> dict:
    import os

    samples, info = read_wav(path)
    n = len(samples)
    dur = n / float(info["sampleRate"])
    return {
        "durationSeconds": round(dur, 3),
        "frames": n,
        "sampleRate": info["sampleRate"],
        "channels": info["channels"],
        "sizeBytes": os.path.getsize(path),
        "peakDbfs": round(peak_db(samples), 2),
        "rmsDbfs": round(rms_db(samples), 2),
        "loudnessLufs": round(integrated_lufs(samples, info["sampleRate"]), 2),
    }
