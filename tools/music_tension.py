#!/usr/bin/env python3
"""Tema de tensión del Núcleo (`mus_core_tension_loop`, 84 BPM): lo que suena hasta la Gran Convergencia.

    python3 tools/music_tension.py            # escribe en game/audio/music
    python3 tools/music_tension.py --out DIR

Semilla fija: ejecutar dos veces da lo mismo. Requiere numpy, scipy y ffmpeg.
"""
import argparse
import shutil
import subprocess
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
BPM = 84.0
BEAT = 60.0 / BPM


def t_axis(dur: float) -> np.ndarray:
    return np.arange(int(dur * SR)) / SR


def bandpass(x: np.ndarray, lo: float, hi: float, order: int = 4) -> np.ndarray:
    sos = signal.butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lowpass(x: np.ndarray, f: float, order: int = 4) -> np.ndarray:
    return signal.sosfilt(signal.butter(order, f, btype="low", fs=SR, output="sos"), x)


def reverb(x: np.ndarray, rng: np.random.Generator, length: float = 0.7, mix: float = 0.18,
           tone: float = 6000) -> np.ndarray:
    n = int(length * SR)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * (6.0 / length))
    ir = lowpass(ir, tone, 2)
    ir /= np.sqrt(np.sum(ir ** 2))
    conv = signal.fftconvolve(x, ir)
    wet = np.zeros(len(x) + n)
    wet[: len(conv)] = conv[: len(x) + n]
    out = np.zeros(len(x) + n)
    out[: len(x)] += x
    return out * (1 - mix) + wet * mix


def normalize(x: np.ndarray, peak_db: float = -1.0) -> np.ndarray:
    peak = np.max(np.abs(x))
    return x if peak == 0 else x / peak * (10 ** (peak_db / 20))


def note(n: int) -> float:
    """Semitonos respecto a A5 (880 Hz)."""
    return 880 * 2 ** (n / 12)


def loopable(x: np.ndarray, xfade: float = 0.5) -> np.ndarray:
    """Hace el final empalmar con el principio (crossfade)."""
    n = int(xfade * SR)
    head, body, tail = x[:n], x[n:-n], x[-n:]
    ramp = np.linspace(0, 1, n)
    joined = tail * (1 - ramp) + head * ramp
    return np.concatenate([body, joined])


def write(out: Path, name: str, x: np.ndarray) -> None:
    """Escribe OGG Vorbis (vía ffmpeg) para no inflar el repo; si no hay ffmpeg, WAV."""
    out.mkdir(parents=True, exist_ok=True)
    if not np.all(np.isfinite(x)):
        raise ValueError(f"{name}: muestras no finitas")
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    wav = out / f"{name}.wav"
    wavfile.write(wav, SR, data)
    if shutil.which("ffmpeg"):
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis",
                        "-q:a", "6", str(out / f"{name}.ogg")], check=True)
        wav.unlink()


def voice(f, t, rng, vib=0.005):
    """Vocal "aa" suave (sierra filtrada por dos formantes)."""
    ph = 2 * np.pi * np.cumsum(f * (1 + vib * np.sin(2 * np.pi * 4.7 * t + rng.uniform(0, 6)))) / SR
    src = sum(np.sin(k * ph) / k for k in range(1, 16) if f * k < 7000)
    return bandpass(src, 600, 1150, 2) * 0.8 + bandpass(src, 2300, 3100, 2) * 0.3 + np.sin(ph) * 0.4


def tension_loop(seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    dur = BEAT * 16
    t = t_axis(dur)
    x = np.zeros_like(t)
    # Pedal grave (La1 + Mi2) con pulsación lenta.
    for f, a in [(55.0, 1.0), (82.5, 0.5), (110.0, 0.35)]:
        x += a * np.sin(2 * np.pi * f * t) * (0.8 + 0.2 * np.sin(2 * np.pi * t / (BEAT * 4)))
    x = lowpass(x, 300, 2) * 0.5
    # Latido: dos golpes graves por compás (lub-dub) que crecen hacia el final del bucle.
    for bar in range(4):
        for k, (off, a) in enumerate([(0.0, 1.0), (0.32, 0.6)]):
            s = int((bar * BEAT * 4 + off) * SR)
            n = int(0.5 * SR)
            tt = np.arange(n) / SR
            f = 52 + 40 * np.exp(-tt / 0.04)
            thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt / 0.16) * a
            x[s:s + n] += thump[: len(x) - s] * 0.9
    # Cuerdas altas suspendidas: Si4 y Fa#5 trémolo, entrando y saliendo.
    strings = np.zeros_like(t)
    for n0, a in [(-10, 0.5), (-3, 0.35), (2, 0.18)]:
        f = note(n0)
        trem = 0.65 + 0.35 * np.sin(2 * np.pi * (1.0 / BEAT * 2) * t)
        strings += voice(f, t, rng, 0.003) * a * trem
    swell = 0.5 - 0.5 * np.cos(2 * np.pi * t / dur)
    x += bandpass(strings, 300, 5000, 2) * (0.35 + 0.65 * swell) * 0.35
    # Aire oscuro.
    x += lowpass(rng.standard_normal(len(t)), 500, 2) * 0.04
    x = reverb(x, rng, 1.8, 0.28)[: len(t) + int(0.8 * SR)]
    return normalize(loopable(x, 0.8), -6)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=Path, default=Path(__file__).resolve().parent.parent / "game" / "audio" / "music")
    write(ap.parse_args().out, "mus_core_tension_loop", tension_loop(1801))


if __name__ == "__main__":
    main()
