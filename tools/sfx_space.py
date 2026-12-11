#!/usr/bin/env python3
"""Sonidos del "espacio" de los golpes grandes (`ImpactAcoustics`).

Uso:
    python3 tools/sfx_space.py            # escribe en game/audio/sfx
    python3 tools/sfx_space.py --out DIR

- sfx_sub_tail_01..03: la cola grave que queda tras un golpe grande: un bombo subgrave que cae
  de tono despacio y un retumbe muy grave que rueda por el valle unos segundos. Sin ataque
  propio (el golpe ya lo trae): entra suave y sólo da peso debajo.
- sfx_inhale_01: el valle "toma aire" justo antes de que caiga el Meteoro o el Cañón: un soplo
  al revés (ruido con eco invertido) que sube de brillo y se corta en seco en el golpe.
Deterministas: semillas fijas.
"""
import argparse
from pathlib import Path

import numpy as np

from sfx_synth import SR, bandpass, fade, highpass, lowpass, normalize, reverb, t_axis, write


def sub_tail(seed: int, f0: float) -> np.ndarray:
    rng = np.random.default_rng(seed)
    dur = 3.4
    t = t_axis(dur)
    # Seno subgrave que cae de f0 a ~0,55 f0 (se siente más que se oye).
    f = f0 * (0.55 + 0.45 * np.exp(-t / 0.7))
    sub = np.sin(2 * np.pi * np.cumsum(f) / SR)
    sub += 0.25 * np.sin(2 * 2 * np.pi * np.cumsum(f) / SR)
    sub *= np.clip(t / 0.06, 0, 1) * np.exp(-t / 1.1) * 1.6
    # Retumbe que rueda lejos: ruido muy grave con vaivén lento (el eco del valle).
    roll = lowpass(rng.standard_normal(len(t)), 70)
    roll *= 0.55 + 0.45 * np.sin(2 * np.pi * rng.uniform(0.9, 1.6) * t + rng.uniform(0, 6))
    roll *= np.clip(t / 0.35, 0, 1) * np.exp(-t / 1.5) * 2.4
    # Un poco de aire grave para que se note en altavoces pequeños (Steam Deck).
    air = bandpass(rng.standard_normal(len(t)), 90, 260, 2) * np.exp(-t / 0.6) * 0.35
    x = sub + roll + air
    x = np.tanh(x / np.max(np.abs(x)) * 1.3)
    return normalize(fade(x, 0.01, 0.8), -2)


def inhale(seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    dur = 0.9
    t = t_axis(dur)
    # Un soplo corto con eco largo, dado la vuelta: el eco llega antes que el golpe.
    burst = np.zeros(int(1.6 * SR))
    n = int(0.12 * SR)
    burst[:n] = bandpass(rng.standard_normal(n), 300, 6000, 2) * np.hanning(n * 2)[n:]
    wet = reverb(burst, rng, 1.5, 0.95, 5000)[: len(burst)]
    x = wet[::-1][-len(t):]
    # Sube de brillo hacia el final y un tono grave que se tensa.
    u = t / dur
    bright = highpass(rng.standard_normal(len(t)), 3500) * u ** 3 * 0.25
    f = 70 + 40 * u ** 2
    tense = np.sin(2 * np.pi * np.cumsum(f) / SR) * u ** 2.5 * 0.5
    x = x / (np.max(np.abs(x)) + 1e-9) * u ** 1.5 + bright + tense
    # Corte en seco al final (ahí entra el golpe).
    x[-int(0.004 * SR):] *= np.linspace(1, 0, int(0.004 * SR))
    return normalize(fade(x, 0.05, 0.0), -3)


def main() -> None:
    ap = argparse.ArgumentParser()
    root = Path(__file__).resolve().parent.parent
    ap.add_argument("--out", default=str(root / "game" / "audio" / "sfx"))
    out = Path(ap.parse_args().out)
    write(out, "sfx_sub_tail_01", sub_tail(1401, 52.0))
    write(out, "sfx_sub_tail_02", sub_tail(1402, 46.0))
    write(out, "sfx_sub_tail_03", sub_tail(1403, 58.0))
    write(out, "sfx_inhale_01", inhale(1404))


if __name__ == "__main__":
    main()
