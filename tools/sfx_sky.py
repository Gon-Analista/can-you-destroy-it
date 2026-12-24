#!/usr/bin/env python3
"""Sonidos del cielo de constelaciones (el Grimorio al pulsar Tab): abrir, cerrar, girar,
encender una estrella y el colchón que suena mientras se mira. Todo en La mayor / pentatónica
de La, como el resto del juego, y con semilla fija.

Uso: python3 tools/sfx_sky.py [--out game/audio/sfx]
"""
import argparse
from pathlib import Path

import numpy as np

from sfx_synth import SR, bandpass, bell, fade, highpass, lowpass, normalize, reverb, t_axis, write

A3 = 220.0
PENTA = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]


def hz(semitones: float, base: float = A3) -> float:
    return base * 2 ** (semitones / 12)


def sweep(rng: np.random.Generator, t: np.ndarray, lo: float, hi: float, up: bool) -> np.ndarray:
    """Aire que se abre (o se cierra): ruido por bandas que van entrando de grave a agudo."""
    noise = rng.standard_normal(len(t))
    edges = np.geomspace(lo, hi, 8)
    out = np.zeros_like(t)
    total = t[-1]
    for i in range(7):
        k = i / 6 if up else 1 - i / 6
        mid = (0.12 + 0.6 * k) * total
        out += bandpass(noise, edges[i], edges[i + 1]) * np.exp(-((t - mid) / (0.2 * total)) ** 2)
    return out


def sky_open(seed: int) -> np.ndarray:
    """Levantar la cabeza: soplo que sube, acorde que se abre y un puñado de estrellas."""
    rng = np.random.default_rng(seed)
    t = t_axis(3.4)
    x = normalize(sweep(rng, t, 160, 7000, True)) * 0.32
    for semi, amp in [(-12, 0.5), (0, 0.4), (7, 0.32), (12, 0.26), (16, 0.2), (19, 0.14)]:
        env = np.clip(t / 0.95, 0, 1) ** 2 * np.exp(-np.clip(t - 0.95, 0, None) / 0.9)
        for det in (-0.0025, 0.0025):
            x += 0.32 * amp * np.sin(2 * np.pi * hz(semi) * (1 + det) * t) * env
    for i in range(16):
        at = 0.55 + 1.3 * (i / 16) + rng.uniform(0, 0.06)
        f = hz(PENTA[rng.integers(3, 11)] + 24)
        s = np.clip(t - at, 0, None)
        x += (t >= at) * bell(s, f, [1, 2.76, 5.4], [1, 0.35, 0.12], [0.5, 0.2, 0.08], rng) * 0.075
    return normalize(fade(reverb(x, rng, 1.8, 0.35), 0.02, 0.5), -2)


def sky_close(seed: int) -> np.ndarray:
    """Bajar la cabeza: el aire baja y el acorde se apaga."""
    rng = np.random.default_rng(seed)
    t = t_axis(1.1)
    x = normalize(sweep(rng, t, 160, 5000, False)) * 0.45
    for semi, amp in [(12, 0.4), (7, 0.35), (0, 0.4)]:
        x += 0.3 * amp * np.sin(2 * np.pi * hz(semi) * t) * np.exp(-t / 0.3) * np.clip(t / 0.03, 0, 1)
    return normalize(fade(reverb(x, rng, 0.8, 0.25), 0.01, 0.25), -4)


def sky_turn(seed: int) -> np.ndarray:
    """El cielo gira: paso de aire grave con un rastro de campanillas."""
    rng = np.random.default_rng(seed)
    t = t_axis(1.0)
    env = np.exp(-(((t - 0.3) / 0.17) ** 2))
    x = bandpass(rng.standard_normal(len(t)), 220, 1500) * env * 1.4
    x += lowpass(rng.standard_normal(len(t)), 180) * env * 1.2
    for i, semi in enumerate([24, 28, 31]):
        at = 0.2 + i * 0.09
        s = np.clip(t - at, 0, None)
        x += (t >= at) * bell(s, hz(semi), [1, 2.76], [1, 0.3], [0.3, 0.1], rng) * 0.09
    return normalize(fade(reverb(x, rng, 0.8, 0.25), 0.01, 0.2), -5)


def sky_wake(seed: int) -> np.ndarray:
    """Una estrella se enciende: campana limpia en La con brillo de polvo. El juego la afina."""
    rng = np.random.default_rng(seed)
    t = t_axis(2.4)
    x = bell(t, hz(24), [1, 2, 3.01, 4.24, 6.8], [1, 0.5, 0.22, 0.16, 0.08],
             [1.1, 0.8, 0.45, 0.25, 0.12], rng, 0.0008)
    x += 0.4 * np.sin(2 * np.pi * hz(12) * t) * np.exp(-t / 0.7) * np.clip(t / 0.01, 0, 1)
    x += highpass(rng.standard_normal(len(t)), 6000) * np.exp(-t / 0.25) * 0.08
    x += highpass(rng.standard_normal(len(t)), 3000) * np.exp(-t / 0.004) * 0.3
    return normalize(fade(reverb(x, rng, 1.6, 0.35), 0.0005, 0.4), -2)


def sky_pad(seed: int, sec: float = 16.0) -> np.ndarray:
    """Colchón en bucle: quinta de La que respira y destellos sueltos. Frecuencias redondeadas al
    bucle y destellos que dan la vuelta, para que no se oiga la costura."""
    rng = np.random.default_rng(seed)
    n = int(SR * sec)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for semi, amp in [(-12, 0.5), (0, 0.34), (7, 0.26), (12, 0.2), (14, 0.1), (19, 0.1), (24, 0.06)]:
        for det in (-1, 1):
            f = round(hz(semi) * sec + det * rng.integers(1, 4)) / sec
            slow = rng.integers(1, 4) / sec
            breathe = 0.65 + 0.35 * np.sin(2 * np.pi * (slow * t + rng.uniform()))
            x += amp * 0.5 * np.sin(2 * np.pi * (f * t + rng.uniform())) * breathe
    x *= 0.5
    tail = t_axis(4.0)
    for _ in range(18):
        f = hz(PENTA[rng.integers(2, 11)] + 24)
        s = bell(tail, f, [1, 2.76], [1, 0.25], [0.9, 0.3], rng) * np.clip(tail / 0.02, 0, 1)
        s = fade(s, 0.001, 0.5) * rng.uniform(0.015, 0.05)
        idx = (int(rng.uniform(0, n)) + np.arange(len(s))) % n
        x[idx] += s
    return normalize(x, -6)


def main() -> None:
    ap = argparse.ArgumentParser()
    root = Path(__file__).resolve().parent.parent
    ap.add_argument("--out", default=str(root / "game" / "audio" / "sfx"))
    out = Path(ap.parse_args().out)
    write(out, "sfx_sky_open_01", sky_open(1801))
    write(out, "sfx_sky_close_01", sky_close(1802))
    write(out, "sfx_sky_turn_01", sky_turn(1803))
    write(out, "sfx_sky_wake_01", sky_wake(1804))
    write(out, "amb_sky_loop", sky_pad(1805))


if __name__ == "__main__":
    main()
