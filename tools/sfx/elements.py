"""Vocabulario de los elementos: fuego, hielo, rayo, roca, arcano y viento, con grabaciones reales.

Cada función devuelve una toma distinta según `r` (generador con semilla). `e` (0..1) es la fuerza.
Las que acaban en `_bed` son texturas largas para bucles y colas.
"""
import numpy as np

from kit import *  # noqa: F403

GLASS = [f"hit/impactGlass_{w}_00{i}" for w in ("light", "medium", "heavy") for i in range(5)]
GLASS_BIG = [f"hit/impactGlass_heavy_00{i}" for i in range(5)] + ["oga/dishes-2", "oga/dishes-4"]
ICE = [f"oga/ice-{i}" for i in range(1, 5)]
STONE = [f"hit/impactMining_00{i}" for i in range(5)] + ["oga/hammer-1", "oga/hammer-2", "oga/wood_chop-4"]
SLAM = [f"oga/ground_slam-{i}" for i in range(1, 6)]
PUNCH = [f"hit/impactPunch_heavy_00{i}" for i in range(5)] + [f"hit/impactSoft_heavy_00{i}" for i in range(5)]
METAL = [f"hit/impactMetal_heavy_00{i}" for i in range(5)] + [f"hit/impactMetal_medium_00{i}" for i in range(5)]
PLATE = [f"hit/impactPlate_heavy_00{i}" for i in range(5)]
DRUM = ["vs1/bdrum_ff_1", "vs1/bdrum_fff_1", "vs1/bdrum_fff_2", "vs2/bdrum_ff_1", "vs2/bdrum_fff_1", "vs2/bdrum_fff_2"]
TOM = ["sp/drum_tom_lo_hard", "sp/drum_tom_mid_hard", "sp/drum_bass_hard", "sp/drum_heavy_kick"]
BLAST = ["bb/033-explosion", "bb/034-explosion"] + [f"sci/explosionCrunch_00{i}" for i in range(5)]
GUN = [f"oga/gunshot-{i}" for i in range(1, 5)]
AIR = ["bb/001-whoosh-fast", "bb/002-whoosh-fast", "bb/003-whoosh-fast", "bb/008-swish"]
EMBER = ["oga/twig_snap-1", "oga/twig_snap-2", "oga/wood_chop-2", "hit/impactGeneric_light_000", "hit/impactGeneric_light_003"]
SPARKLE = ["oga/chain-1", "oga/chain-3", "oga/sprinkle-1", "hit/impactGlass_light_001", "hit/impactGlass_light_003"]
PENTA = (0, 2, 4, 7, 9)


def drum(r, p=0.0, dur=1.6):
    """Bombo de orquesta (VSCO 2), grave y con cuerpo."""
    names = [n for n in DRUM if n in sources.index()]
    return norm(hit(pick(r, names), p + r.uniform(-0.6, 0.6), dur))


def boom(r, e=0.7, dur=2.4):
    """Estruendo grave: bombo, explosión real y subgrave que cae."""
    m = Mix(dur)
    m.add(drum(r, -5 * e), 0, 0)
    m.add(decay(hit(pick(r, BLAST[:2]), r.uniform(-9, -5) - 3 * e), 0.5 + 0.5 * e), 0.005, -4, hi=2600)
    m.add(hit(pick(r, ["kit/cinematic-slam-massive", "kit/cinematic-drum-massive", "kit/boom-hit-strong"]), r.uniform(-1, 1)), 0, -3)
    m.add(sub(r.uniform(85, 110), r.uniform(30, 36), dur, 0.09, 0.25 + 0.5 * e, 1.4), 0, -2)
    return norm(m.done(drive=1.6))


def rumble(r, dur, lo=30, hi=160):
    """Retumbe que rueda (trueno real estirado + marrón que respira)."""
    x = bp(noise(r, dur, 2), lo, hi) * wobble(r, dur, 2.2, 0.3)
    y = fit(stretch(src("oga/thunder-1", 0.5, 3.0), dur / 3.0 + 0.1, 0.3, int(r.integers(99))), dur)
    return norm(norm(x) + norm(lp(y, hi * 3)) * 0.8)


# ------------------------------------------------------------------ fuego
def fire_bed(r, dur):
    """Fuego vivo: rugido que aletea, soplete y brasas."""
    flut = 0.55 + 0.45 * np.clip(lp(r.standard_normal((int(dur * SR), 1)), 14) * 26, -1, 1)
    roar = norm(bp(noise(r, dur, 1.4), 70, 900) * flut)
    jet = tile(src(f"sci/thrusterFire_00{int(r.integers(5))}", 0.8, 3.2, r.uniform(-5, -1)), dur)
    crack = grains(r, EMBER, dur, 16, (-2, 9), (-22, 0), glen=0.07)
    return norm(roar + norm(lp(jet, 3200)) * 0.5 + hp(crack, 900) * 0.45 + norm(hp(tile(src("oga/cooking-4", 0, 7), dur), 2500)) * 0.12)


def fire_burst(r, e=0.6, dur=1.8):
    """Llamarada: aire que se traga, "fuuum" y brasas que caen."""
    m = Mix(dur)
    m.add(decay(fire_bed(r, dur), 0.16 + 0.35 * e, 0.05), 0, -3)
    m.add(decay(src("oga/whoosh-3", 1.9 + r.uniform(0, 0.3), 1.2, r.uniform(-7, -3)), 0.25 + 0.2 * e), 0, -5)
    m.add(decay(hit(pick(r, BLAST[:2]), r.uniform(-4, 1)), 0.18 + 0.3 * e), 0, -5)
    m.add(sub(140, 45, 0.7, 0.05, 0.13 + 0.15 * e), 0, -4)
    m.add(grains(r, EMBER, dur, 26, (-1, 9), (-20, 0), lambda t: (1 - t) ** 2, 0.06), 0.03, -9, lo=1200)
    return norm(m.done(drive=1.5))


def lava_bed(r, dur):
    """Lava: burbujas graves y espesas sobre un fuego hondo."""
    bub = grains(r, [f"oga/bubbles-{i}" for i in (1, 2, 3, 5)], dur, 5, (-14, -5), (-12, 0), glen=0.7)
    return norm(norm(lp(bub, 1400)) + norm(lp(fire_bed(r, dur), 900)) * 0.6 + rumble(r, dur) * 0.5)


# ------------------------------------------------------------------ hielo
def ice_shatter(r, e=0.6, dur=1.7):
    """Hielo que revienta: crujido real, vasos rotos y esquirlas que llueven."""
    m = Mix(dur)
    m.add(hit(pick(r, ICE), r.uniform(-3, 2)), 0, -3)
    for i in range(2 + int(3 * e)):
        m.add(hit(pick(r, GLASS_BIG), r.uniform(-6, 4)), r.uniform(0, 0.05 + 0.03 * i), -3 - 1.5 * i, r.uniform(-0.6, 0.6))
    m.add(grains(r, GLASS, dur, 22 + 30 * e, (0, 14), (-24, -3), lambda t: (1 - t) ** 2.2, 0.25), 0.02, -5, lo=900)
    m.add(sub(190, 70, 0.35, 0.03, 0.08 + 0.08 * e), 0, -5)
    return norm(m.done(drive=1.25))


def ice_creak(r, dur=0.8):
    """Hielo que se tensa y cruje al crecer."""
    x = src(pick(r, ICE), 0, None, r.uniform(-4, 5))
    return norm(fade(fit(hp(x, 250), dur), 0.02, 0.15))


def frost_bed(r, dur):
    """Escarcha: aire helado, vidrio frotado y tintineos sueltos."""
    air = bp(noise(r, dur, 0.6), 3500, 11000) * wobble(r, dur, 1.1, 0.15)
    hum = stretch(src("sp/ambi_glass_rub"), dur / 3.1 + 0.05, 0.4, int(r.integers(99)))
    tinkle = grains(r, GLASS[:5] + SPARKLE, dur, 5, (3, 15), (-20, 0), glen=0.4)
    return norm(norm(air) * 0.35 + norm(fit(hum, dur)) * 0.35 + hp(tinkle, 1500) * 0.5)


# ------------------------------------------------------------------ rayo
def bolt_crack(r, e=0.6, dur=1.6):
    """Latigazo de rayo: chasquido seco, desgarro eléctrico y cola de trueno."""
    m = Mix(dur)
    m.add(decay(hit(pick(r, GUN), r.uniform(0, 5)), 0.09), 0, 0, lo=500)
    m.add(decay(hit("oga/whip-1", r.uniform(-2, 5)), 0.12), 0, -5)
    m.add(decay(src("oga/electric-1", r.uniform(0, 3.5), 0.9, r.uniform(-3, 4)), 0.1 + 0.18 * e), 0, -3)
    for _ in range(1 + int(3 * e)):
        m.add(decay(src("oga/electric-1", r.uniform(0, 4.5), 0.12, r.uniform(-4, 6)), 0.04), r.uniform(0.06, 0.3), -8, r.uniform(-0.8, 0.8))
    m.add(decay(src("bb/146-thunder", r.uniform(0, 1.0), None, r.uniform(-2, 2)), 0.25 + 0.7 * e), 0.02, -5, hi=2500)
    m.add(sub(120, 42, 0.8, 0.04, 0.12 + 0.2 * e), 0.005, -5)
    return norm(m.done(drive=1.5))


def bolt_bed(r, dur):
    """Electricidad viva: arcos que saltan sobre un zumbido."""
    arcs = tile(src("oga/electric-1"), dur) * (wobble(r, dur, 5, 0.0) ** 2)
    hum = tremolo(tile(src(f"sci/spaceEngineLow_00{int(r.integers(5))}", 0.5, 4.0), dur), 13, 0.4, r)
    pops = grains(r, ["sp/elec_twip", "sp/elec_flip", "itf/glitch_002", "sp/perc_snap2"], dur, 7, (0, 12), (-20, -2), glen=0.06)
    return norm(norm(arcs) + norm(lp(hum, 700)) * 0.45 + hp(pops, 900) * 0.35)


def zap(r, up=True, dur=0.6):
    """Arco corto que sube (o baja) de tono."""
    x = bend(src("oga/electric-1", r.uniform(0, 3.8), dur * 1.4), *((-8, 9) if up else (9, -8)))
    y = bend(src(f"sci/laserLarge_00{int(r.integers(5))}", 0, 0.6), *((0, 7) if up else (5, -7)))
    return norm(fade(fit(norm(x), dur) + fit(norm(y), dur) * 0.5, 0.01, 0.12))


# ------------------------------------------------------------------ roca
def rock_slam(r, e=0.6, dur=1.6):
    """Peñasco contra el suelo: golpe hondo, piedra partida y cascotes."""
    m = Mix(dur)
    m.add(hit(pick(r, SLAM), r.uniform(-7, -2) - 2 * e), 0, 0)
    m.add(hit(pick(r, STONE), r.uniform(-9, -3)), 0.004, -2)
    m.add(hit(pick(r, STONE), r.uniform(-4, 1)), r.uniform(0.02, 0.06), -6, r.uniform(-0.5, 0.5))
    m.add(drum(r, -4), 0, -4 + 3 * e)
    m.add(sub(100, 36, 0.9, 0.05, 0.14 + 0.2 * e), 0, -3)
    m.add(debris(r, dur, 20 + 20 * e), 0.05, -7)
    return norm(m.done(drive=1.6))


def debris(r, dur, rate_hz=24):
    """Cascotes que ruedan y se paran."""
    x = grains(r, STONE + ["oga/dig-1", "hit/footstep_concrete_001", "hit/footstep_concrete_003"], dur, rate_hz, (-10, 5), (-24, -2), lambda t: (1 - t) ** 1.8, 0.2)
    dust = decay(bp(noise(r, dur, 1), 250, 2600), dur / 3)
    return norm(x + norm(dust) * 0.16)


def stone_bed(r, dur):
    """Tierra que se mueve: retumbe, losas que rozan y piedrecitas."""
    grind = tile(src("oga/sawing-2", 0.5, 4.0, -12), dur) * wobble(r, dur, 1.5, 0.2)
    return norm(rumble(r, dur, 30, 190) + norm(bp(grind, 90, 1500)) * 0.5 + grains(r, STONE, dur, 7, (-9, 4), (-20, -4), glen=0.2) * 0.5)


def sand_bed(r, dur):
    """Arena que azota: silbido áspero que va y viene."""
    a = bp(noise(r, dur, 0.4), 1800, 9000) * wobble(r, dur, 2.4, 0.1) ** 1.6
    b = tile(src("sp/ambi_lunar_land", 0.5, 5.5), dur)
    return norm(norm(a) * 0.8 + norm(hp(b, 700)) * 0.5 + wind_bed(r, dur) * 0.6)


# ------------------------------------------------------------------ viento
def wind_bed(r, dur):
    """Viento de verdad: silbido que sube y baja y cuerpo que empuja."""
    w = tile(src("oga/wind-4", r.uniform(0, 3), 9.0, r.uniform(-5, 0)), dur)
    g = bp(noise(r, dur, 1.2), 120, 1400) * wobble(r, dur, 1.2, 0.15)
    return norm(norm(w) + norm(g) * 0.8)


def gust(r, e=0.6, dur=1.3):
    """Ráfaga que pasa de un lado a otro."""
    side = pick(r, (-1, 1))
    m = Mix(dur)
    m.add(sweep_pan(src(pick(r, AIR), 0, None, r.uniform(-9, -3)), -0.7 * side, 0.7 * side), 0, 0)
    m.add(sweep_pan(src(f"oga/ocean_wave-{int(r.integers(2, 5))}", 0.3, 1.2, r.uniform(-2, 4)), 0.6 * side, -0.6 * side), 0, -6)
    m.add(decay(bend(src("oga/whoosh-3", 1.2, 1.5), 3, -7), 0.25 + 0.4 * e, 0.12), 0, -4)
    m.add(sub(90, 50, 0.5, 0.06, 0.12), 0.02, -9)
    return norm(m.done(drive=1.3, out=0.4))


# ------------------------------------------------------------------ arcano
def choir(r, semis, dur, dark=False):
    """Coro etéreo: una vocal real estirada y afinada (la grabación suena en Re#5)."""
    x = stretch(src("sp/ambi_choir", 0.1, 1.2), dur / 1.2 * 2 ** ((semis - 18.5) / 12) + 0.15, 0.28, int(r.integers(999)))
    x = fit(rate(x, semis - 18.5), dur)
    return norm(lp(x, 1500) if dark else x)


def glass_tone(r, semis, dur):
    """Copa frotada (grabación real en Fa#5)."""
    x = stretch(src("sp/ambi_glass_rub", 0.4, 2.2), dur / 2.2 * 2 ** ((semis - 21) / 12) + 0.15, 0.3, int(r.integers(999)))
    return norm(fit(rate(x, semis - 21), dur))


def bell(r, semis, dur=2.0, warm=False):
    """Campana mágica: metal real afinado y modos de cristal."""
    a = tuned(f"hit/impactBell_heavy_00{int(r.integers(2))}", semis if semis < 14 else semis - 12)
    parts = ((1, 1, 1), (2.0, 0.5, 0.7), (3.01, 0.22, 0.5), (4.2, 0.12, 0.3)) if warm else ((1, 1, 1), (2.76, 0.4, 0.6), (5.4, 0.18, 0.3), (8.9, 0.07, 0.16))
    b = modal(hz(semis), dur, parts, dur / 3.2, r)
    m = Mix(dur).add(b, 0, 0).add(a, 0, -7)
    return norm(m.done(out=0.3))


def arc_bloom(r, e=0.6, dur=1.6, root=0):
    """Flor arcana: aire al revés, vocal que se abre y polvo de estrellas."""
    m = Mix(dur)
    m.add(fade(choir(r, root + 12, dur * 0.9), 0.05, 0.6), 0, -4)
    m.add(decay(hit(f"oga/portal-{int(r.integers(1, 5))}", r.uniform(-7, 0)), 0.3), 0, -5)
    m.add(decay(hit(f"oga/magic-{pick(r, (3, 5))}", r.uniform(-5, 2)), 0.5), 0, -10)
    m.add(src(pick(r, ("kit/shimmer-medium-soft", "kit/shimmer-medium-bright", "kit/shimmer-long-sparkle")), 0, None, pick(r, (0, 2, -3))), 0.02, -11)
    m.add(sub(130, 55, 0.7, 0.07, 0.16 + 0.1 * e), 0, -4)
    return norm(m.done("plate", -12, 1.2, 0.4))


def arc_bed(r, dur, root=0):
    """Colchón arcano: coro grave, copa y un latido que respira."""
    a = choir(r, root, dur, True)
    b = choir(r, root + 7, dur)
    c = glass_tone(r, root + 12, dur) * wobble(r, dur, 0.8, 0.1)
    return norm(a + b * 0.5 + norm(c) * 0.25 + grains(r, SPARKLE, dur, 3, (0, 12), (-22, -6), glen=0.3) * 0.2)


def gather(r, x, dur=0.7):
    """Lo que se junta: cualquier golpe con su eco, al revés, que acaba en seco."""
    y = verb(fit(x, dur), "plate", -4)[: int(dur * SR)]
    return norm(fade(swell(rev(y), 1.3), 0.02, 0.012))
