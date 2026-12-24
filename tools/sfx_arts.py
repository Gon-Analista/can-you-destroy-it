#!/usr/bin/env python3
"""Sonidos de las Artes (Corte Dimensional, Forja Solar, Constelación, Dragón de Escarcha) y de las
bombas de nivel 13 a 15.

Uso:
    python3 tools/sfx_arts.py            # escribe en game/audio/sfx
    python3 tools/sfx_arts.py --out DIR

Deterministas: semillas fijas. Los `amb_*_loop` se importan con `loop=true`.
"""
import argparse
from pathlib import Path

import numpy as np

from sfx_synth import SR, bandpass, bell, fade, highpass, lowpass, normalize, reverb, t_axis, write


def sweep(t, f0, f1, curve=1.0):
    """Fase de un tono que va de f0 a f1 (Hz)."""
    u = np.clip(t / t[-1], 0, 1) ** curve
    return 2 * np.pi * np.cumsum(f0 * (f1 / f0) ** u) / SR


def seamless(x, sec=0.4):
    """Bucle sin costura: el final se funde con el principio."""
    n = int(sec * SR)
    k = np.linspace(0, 1, n)
    out = x[:-n].copy()
    out[:n] = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k)
    return out


def art_ready(seed):
    rng = np.random.default_rng(seed)
    t = t_axis(1.3)
    x = np.zeros_like(t)
    for i, f in enumerate((880.0, 1318.5, 1760.0)):
        s = int(0.075 * i * SR)
        x[s:] += bell(t[:len(t) - s], f, [1.0, 2.0, 3.01], [1.0, 0.35, 0.12], [0.5, 0.25, 0.12], rng)
    return normalize(fade(reverb(x, rng, 1.2, 0.35), 0.001, 0.2), -7)


def time_stop(seed):
    """Todo se frena: un tono y un aire que caen, un golpe sordo y el tictac que se queda atrás."""
    rng = np.random.default_rng(seed)
    t = t_axis(1.8)
    fall = np.sin(sweep(t, 620, 38, 0.45)) * np.exp(-t / 0.55)
    fall += 0.4 * np.sin(sweep(t, 1240, 60, 0.4)) * np.exp(-t / 0.3)
    air = bandpass(rng.standard_normal(len(t)), 500, 3800, 2) * np.exp(-t / 0.18) * 0.8
    thud = np.sin(sweep(t, 90, 32, 0.3)) * np.exp(-np.maximum(t - 0.1, 0) / 0.35) * (t > 0.1) * 1.2
    ticks = np.zeros_like(t)
    for i, at in enumerate((0.3, 0.62, 1.05, 1.6)):
        s = int(at * SR)
        n = min(int(0.05 * SR), len(t) - s)
        ticks[s:s + n] += bandpass(rng.standard_normal(n), 2200, 5200, 2) * np.exp(-t[:n] / 0.006) * (0.7 - 0.13 * i)
    return normalize(fade(reverb(fall + air + thud + ticks, rng, 1.8, 0.35, 4500), 0.002, 0.4), -2)


def time_resume(seed):
    rng = np.random.default_rng(seed)
    t = t_axis(0.9)
    rise = np.sin(sweep(t, 45, 700, 1.6)) * (t / t[-1]) ** 1.5 * np.clip((t[-1] - t) / 0.06, 0, 1)
    air = bandpass(rng.standard_normal(len(t)), 700, 5000, 2) * (t / t[-1]) ** 3 * np.clip((t[-1] - t) / 0.05, 0, 1)
    return normalize(fade(reverb(rise * 0.8 + air, rng, 0.9, 0.25), 0.01, 0.1), -3)


def cut_draw(seed):
    """La hoja que se abre: metal que canta y un hilo de vacío debajo."""
    rng = np.random.default_rng(seed)
    t = t_axis(0.9)
    ring = bell(t, 1480, [1.0, 1.51, 2.74, 4.1], [0.8, 0.6, 0.4, 0.25], [0.45, 0.35, 0.2, 0.1], rng)
    slide = highpass(rng.standard_normal(len(t)), 3500) * np.exp(-((t - 0.07) / 0.06) ** 2) * 1.6
    hole = np.sin(2 * np.pi * 73 * t + 2.5 * np.sin(2 * np.pi * 6 * t)) * np.exp(-t / 0.4) * 0.6
    return normalize(fade(reverb(ring * 0.5 + slide + hole, rng, 1.0, 0.3), 0.001, 0.12), -4)


def cut_launch(seed):
    rng = np.random.default_rng(seed)
    t = t_axis(0.7)
    noise = rng.standard_normal(len(t))
    whoosh = bandpass(noise, 900, 6500, 2) * np.exp(-((t - 0.1) / 0.075) ** 2) * 1.5
    whoosh += bandpass(noise, 250, 1200, 2) * np.exp(-((t - 0.17) / 0.11) ** 2)
    tone = np.sin(sweep(t, 2600, 260, 0.6)) * np.exp(-t / 0.12) * 0.5
    return normalize(fade(reverb(whoosh + tone, rng, 0.8, 0.22), 0.002, 0.1), -3)


def cut_hit(seed):
    """El espacio que se parte: chasquido, cristal que raja a lo largo y un hueco grave."""
    rng = np.random.default_rng(seed)
    t = t_axis(2.2)
    snap = highpass(rng.standard_normal(len(t)), 1800) * np.exp(-t / 0.012) * 1.4
    split = np.zeros_like(t)
    for _ in range(55):
        s = int(rng.uniform(0, 0.38) * SR)
        n = int(rng.uniform(0.003, 0.018) * SR)
        split[s:s + n] += rng.standard_normal(n) * np.hanning(n) * rng.uniform(0.3, 1.0) * np.exp(-s / SR / 0.2)
    split = bandpass(split, 1300, 8500)
    low = np.sin(sweep(t, 130, 30, 0.35)) * np.exp(-t / 0.5) * 1.5
    glass = bell(t, 990, [1.0, 2.32, 4.25], [0.4, 0.25, 0.15], [0.8, 0.4, 0.2], rng) * 0.6
    x = np.tanh((snap + split * 1.3 + low + glass) * 1.1)
    return normalize(fade(reverb(x, rng, 1.8, 0.28, 5000), 0.0005, 0.4), -1.5)


def sun_birth(seed):
    rng = np.random.default_rng(seed)
    t = t_axis(1.9)
    whump = np.sin(sweep(t, 48, 95, 0.7)) * np.exp(-((t - 0.35) / 0.32) ** 2) * 1.3
    fire = bandpass(rng.standard_normal(len(t)), 180, 2400, 2) * np.clip(t / 0.3, 0, 1) * np.exp(-t / 0.55)
    choir = sum(np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) for f in (220, 277.2, 329.6, 440))
    choir *= np.sin(np.pi * np.clip(t / 1.9, 0, 1)) ** 1.5 * 0.14
    return normalize(fade(reverb(whump + fire * 0.8 + choir, rng, 1.6, 0.35, 5000), 0.02, 0.3), -2)


def sun_forge_loop(seed):
    """Plasma que hierve: rugido con burbujas y un zumbido de cuarta y quinta."""
    rng = np.random.default_rng(seed)
    t = t_axis(4.4)
    roar = lowpass(rng.standard_normal(len(t)), 420, 2) * (1 + 0.35 * np.sin(2 * np.pi * 3 * t)) * 1.8
    hiss = bandpass(rng.standard_normal(len(t)), 1500, 5200, 2) * 0.16
    hum = sum(a * np.sin(2 * np.pi * f * t) for f, a in ((55, 0.5), (110, 0.35), (165, 0.18), (220.5, 0.12)))
    bubbles = np.zeros_like(t)
    for _ in range(60):
        s = rng.integers(0, len(t) - SR // 4)
        n = int(rng.uniform(0.04, 0.14) * SR)
        tt = np.arange(n) / SR
        f = rng.uniform(90, 260)
        bubbles[s:s + n] += np.sin(2 * np.pi * (f * tt + f * 2.5 * tt ** 2)) * np.hanning(n) * rng.uniform(0.1, 0.45)
    return normalize(seamless(roar + hiss + hum + bubbles), -5)


def sun_fall(seed):
    rng = np.random.default_rng(seed)
    t = t_axis(2.9)
    u = t / t[-1]
    noise = rng.standard_normal(len(t))
    roar = lowpass(noise, 240, 2) * u ** 1.8 * 3.0
    air = bandpass(noise, 400, 2600, 2) * u ** 2.6
    tone = np.sin(sweep(t, 330, 62, 1.4)) * (0.25 + 0.75 * u) * 0.5
    tone += np.sin(sweep(t, 495, 93, 1.4)) * 0.2 * (0.3 + u)
    x = np.tanh((roar + air + tone) * 0.9)
    return normalize(fade(reverb(x, rng, 1.2, 0.25, 4000), 0.15, 0.25), -2)


def star_place(seed):
    rng = np.random.default_rng(seed)
    t = t_axis(1.1)
    x = bell(t, 1174.7, [1.0, 2.0, 2.99, 5.4], [1.0, 0.4, 0.22, 0.1], [0.5, 0.3, 0.16, 0.07], rng)
    zap = highpass(rng.standard_normal(len(t)), 4200) * np.exp(-t / 0.02) * 0.7
    zap += np.sign(np.sin(sweep(t, 1900, 300, 0.3))) * np.exp(-t / 0.03) * 0.25
    return normalize(fade(reverb(x * 0.7 + zap, rng, 1.1, 0.32), 0.0005, 0.15), -5)


def star_close(seed):
    rng = np.random.default_rng(seed)
    t = t_axis(1.8)
    x = np.zeros_like(t)
    for i, f in enumerate((587.3, 740.0, 880.0, 1174.7, 1480.0)):
        s = int(0.045 * i * SR)
        x[s:] += bell(t[:len(t) - s], f, [1.0, 2.0, 3.0], [1.0, 0.4, 0.15], [0.9, 0.5, 0.25], rng) * 0.5
    return normalize(fade(reverb(x, rng, 1.8, 0.4), 0.001, 0.3), -4)


def star_fire(seed):
    """El rayo que corre por la figura: descarga larga que chisporrotea y sube."""
    rng = np.random.default_rng(seed)
    t = t_axis(2.2)
    gate = np.repeat(rng.random(int(2.2 * 90) + 2), SR // 90)[:len(t)]
    buzz = np.sign(np.sin(sweep(t, 120, 420, 1.0))) * 0.35 + highpass(rng.standard_normal(len(t)), 2200) * 0.7
    buzz *= (gate > 0.35) * np.exp(-t / 0.8)
    crack = highpass(rng.standard_normal(len(t)), 1200) * np.exp(-t / 0.03) * 1.6
    low = np.sin(sweep(t, 110, 40, 0.5)) * np.exp(-t / 0.45)
    return normalize(fade(reverb(np.tanh(buzz + crack + low), rng, 1.6, 0.3, 6000), 0.0005, 0.4), -2)


def dragon_roar(seed):
    """Rugido de hielo: garganta grave con formantes que se abren, aire y cristal que tiembla."""
    rng = np.random.default_rng(seed)
    t = t_axis(2.6)
    u = t / t[-1]
    f = 62 + 58 * np.sin(np.pi * np.clip(u * 1.25, 0, 1)) ** 0.8
    f = f * (1 + 0.05 * np.sin(2 * np.pi * 23 * t) + 0.02 * lowpass(rng.standard_normal(len(t)), 30, 2) * 8)
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1.0) - 1 + 0.6 * (2 * ((ph * 1.503) % 1.0) - 1)
    rasp = saw * (1 + 0.8 * lowpass(rng.standard_normal(len(t)), 90, 2) * 4)
    throat = bandpass(rasp, 180, 520, 2) * 1.2 + bandpass(rasp, 700, 1500, 2) * 0.9 + bandpass(rasp, 2300, 3400, 2) * 0.35
    breath = bandpass(rng.standard_normal(len(t)), 900, 4800, 2) * 0.45
    env = np.clip(t / 0.12, 0, 1) * np.clip((t[-1] - t) / 1.1, 0, 1) ** 1.3
    ice = bell(t, 1320, [1.0, 1.34, 2.32, 3.1], [0.4, 0.3, 0.25, 0.2], [1.2, 0.9, 0.6, 0.4], rng) * 0.35
    x = np.tanh((throat + breath + lowpass(rasp, 140, 2)) * env * 1.8) + ice * env
    return normalize(fade(reverb(x, rng, 2.4, 0.34, 4200), 0.005, 0.6), -1)


def dragon_bite(seed):
    rng = np.random.default_rng(seed)
    t = t_axis(0.8)
    crunch = np.zeros_like(t)
    for _ in range(26):
        s = int(rng.uniform(0, 0.16) * SR)
        n = int(rng.uniform(0.004, 0.02) * SR)
        crunch[s:s + n] += rng.standard_normal(n) * np.hanning(n) * rng.uniform(0.4, 1.0)
    crunch = bandpass(crunch, 700, 7000)
    low = np.sin(sweep(t, 150, 45, 0.4)) * np.exp(-t / 0.12)
    ice = bell(t, 1900, [1.0, 2.6, 4.7], [0.3, 0.2, 0.1], [0.25, 0.12, 0.06], rng)
    return normalize(fade(reverb(crunch * 1.4 + low + ice, rng, 0.8, 0.2), 0.0005, 0.1), -3)


def dragon_fly_loop(seed):
    rng = np.random.default_rng(seed)
    t = t_axis(4.4)
    noise = rng.standard_normal(len(t))
    wind = bandpass(noise, 220, 1300, 2) * (0.7 + 0.3 * np.sin(2 * np.pi * 1.25 * t))
    beat = lowpass(noise, 130, 2) * np.maximum(np.sin(2 * np.pi * 1.25 * t), 0) ** 2 * 3.0
    frost = highpass(rng.standard_normal(len(t)), 6000) * (0.05 + 0.05 * np.sin(2 * np.pi * 2.5 * t))
    return normalize(seamless(wind + beat + frost), -6)


def nuke_boom(seed):
    """La bomba: medio latido de silencio aspirado, destello, bombo subgrave larguísimo y un trueno que
    rueda por las montañas."""
    rng = np.random.default_rng(seed)
    dur = 7.5
    t = t_axis(dur)
    lead = int(0.05 * SR)
    late = np.maximum(t - 0.05, 0)
    on = (t >= 0.05).astype(float)
    crack = highpass(rng.standard_normal(len(t)), 1500) * np.exp(-late / 0.022) * on * 1.8
    blast = bandpass(rng.standard_normal(len(t)), 120, 3200, 2) * np.exp(-late / 0.32) * on * 2.0
    kick = np.sin(sweep(t, 120, 24, 0.28)) * np.exp(-late / 0.9) * on * 2.4
    second = np.zeros_like(t)
    s = int(0.42 * SR)
    second[s:] = (np.sin(sweep(t, 70, 22, 0.3)) * np.exp(-t / 1.1) * 1.7)[:len(t) - s]
    roll = lowpass(rng.standard_normal(len(t)), 110, 2)
    roll *= np.clip(late / 0.5, 0, 1) * np.exp(-late / 2.2) * (1 + 0.5 * np.sin(2 * np.pi * 1.3 * t + 1)) * 4.5
    wind = bandpass(rng.standard_normal(len(t)), 260, 1100, 2) * np.clip((late - 0.3) / 0.6, 0, 1) * np.exp(-late / 1.6) * 0.7
    debris = np.zeros_like(t)
    for _ in range(120):
        p = int(rng.uniform(0.2, 4.5) * SR)
        n = int(rng.uniform(0.005, 0.045) * SR)
        debris[p:p + n] += rng.standard_normal(n) * np.hanning(n) * rng.uniform(0.1, 0.5) * np.exp(-p / SR / 1.6)
    debris = bandpass(debris, 350, 4500, 2)
    x = crack + blast + kick + second + roll + wind + debris
    x[:lead] *= 0.0
    x = np.tanh(x / np.max(np.abs(x)) * 2.2)
    return normalize(fade(reverb(x, rng, 3.4, 0.32, 2600), 0.001, 2.0), -0.8)


SOUNDS = {
    "sfx_art_ready_01": art_ready,
    "sfx_time_stop_01": time_stop,
    "sfx_time_resume_01": time_resume,
    "sfx_cut_draw_01": cut_draw,
    "sfx_cut_launch_01": cut_launch,
    "sfx_cut_hit_01": cut_hit,
    "sfx_sun_birth_01": sun_birth,
    "amb_sun_forge_loop": sun_forge_loop,
    "sfx_sun_fall_01": sun_fall,
    "sfx_star_place_01": star_place,
    "sfx_star_close_01": star_close,
    "sfx_star_fire_01": star_fire,
    "sfx_dragon_roar_01": dragon_roar,
    "sfx_dragon_bite_01": dragon_bite,
    "amb_dragon_fly_loop": dragon_fly_loop,
    "sfx_nuke_boom_01": nuke_boom,
}


def main() -> None:
    ap = argparse.ArgumentParser()
    root = Path(__file__).resolve().parent.parent
    ap.add_argument("--out", default=str(root / "game" / "audio" / "sfx"))
    out = Path(ap.parse_args().out)
    for i, (name, make) in enumerate(SOUNDS.items()):
        write(out, name, make(4100 + i))
    print(f"{len(SOUNDS)} sonidos en {out}")


if __name__ == "__main__":
    main()
