"""El resto del juego: elementos sueltos, cristal, Pilón y Tragón, bichos, valle, menús, Artes y final."""
from elements import *  # noqa: F403
from spells import _chordhit, _falling, _starfall, _thunder, _twister, away, launch, play, strike

JOBS = []


def sfx(name, n=1, takes=1, **opt):
    """Registra `name_01..n` y sus otras tomas (`_b`, `_c`...). La función recibe (r, i)."""

    def deco(fn):
        for i in range(n):
            for k in range(takes):
                tag = "" if k == 0 else "_" + "abcdefgh"[k]
                full = f"{name}_{i + 1:02d}{tag}"
                JOBS.append((full, lambda r, i=i, fn=fn: fn(r, i), {"lvl": f"{name}_{i + 1:02d}", **opt}))
        return fn

    return deco


def bed(name, dur, xf=1.0, **opt):
    """Registra un bucle sin costura `name` de `dur` s. La función recibe (r, d) con el largo total."""

    def deco(fn):
        JOBS.append((name, lambda r: loop(hp(fit(fn(r, dur + xf), dur + xf), 26), xf), {"lvl": name, **opt}))
        return fn

    return deco


def jobs():
    return JOBS


def snap(x):
    """Recorta lo que haya antes del ataque: el sonido empieza justo cuando se le pide."""
    e = np.abs(x).max(1)
    i = max(0, int(np.argmax(e > 0.3 * e.max())) - int(0.006 * SR))
    return fade(x[i:], 0.004, 0.04)


def down(x):
    """Se apaga a lo largo de toda la toma."""
    return x * np.linspace(1, 0, len(x))[:, None] ** 1.3


# =================================================================== lanzamientos sueltos
@sfx("sfx_spark_cast", 3, 2)
def _(r, i):
    m = Mix(0.7)
    m.add(decay(src("oga/electric-1", r.uniform(0, 4.3), 0.35, r.uniform(1, 6)), 0.05), 0, -3)
    m.add(decay(hit(pick(r, EMBER), r.uniform(0, 6)), 0.05), 0, 0)
    m.add(decay(bend(src(pick(r, AIR), 0, None, 4), 3, -5), 0.1), 0, -4)
    m.add(modal(hz(24 + pick(r, PENTA)), 0.4, dec=0.09, r=r), 0.01, -13)
    m.add(sub(230, 90, 0.2, 0.03, 0.05), 0, -4)
    return m.done("room", -14, 1.3, 0.1)


@sfx("sfx_spark_fizzle", 1, 4)
def _(r, i):
    m = Mix(0.8)
    m.add(decay(hit(f"oga/hiss-{int(r.integers(1, 5))}", r.uniform(-6, -2)), 0.13), 0, 0, hi=6000)
    m.add(decay(bend(fire_bed(r, 0.6), 2, -9), 0.12), 0, -4)
    m.add(grains(r, EMBER, 0.5, 16, (2, 9), (-14, 0), glen=0.05), 0.03, -8)
    return m.done("room", -14, 1.1, 0.15)


@sfx("sfx_spark_ready", 1, 4)
def _(r, i):
    n = pick(r, (19, 21, 24))
    m = Mix(1.6).add(play(r, "chime", n, 1.2), 0, -2).add(play(r, "chime", n + pick(r, (3, 5, 7)) - (n % 12 == 9), 1.1), 0.07, -5)
    m.add(gather(r, hit(pick(r, GLASS[:5]), 5), 0.12), 0, -14)
    return m.done("sky", -13, 1, 0.4)


@sfx("sfx_frost_cast", 2, 3)
def _(r, i):
    m = Mix(1.3).add(ice_creak(r, 0.5), 0, -5).add(ice_shatter(r, 0.15, 0.8), 0.01, -3)
    m.add(away(src("oga/whoosh-4", 0, None, r.uniform(-10, -5)), 3, -6, 0.2), 0, -6)
    m.add(play(r, "glass", 19 + pick(r, (0, 2, 5)), 0.9), 0, -11)
    return m.done("plate", -14, 1.1, 0.4)


@sfx("sfx_frost_impact", 2, 3)
def _(r, i):
    m = Mix(2.0).add(ice_shatter(r, 0.55, 1.7), 0, 0).add(play(r, "glass", 12 + pick(r, PENTA), 1.2), 0, -12)
    return m.done("hall", -15, 1.2, 0.4)


@sfx("sfx_bolt_cast", 2, 3)
def _(r, i):
    return Mix(1.2).add(bolt_crack(r, 0.35, 1.0), 0, 0).add(zap(r, bool(i), 0.35), 0, -4).done("hall", -17, 1.3, 0.3)


@sfx("sfx_bolt_impact", 1, 4)
def _(r, i):
    m = Mix(1.6).add(bolt_crack(r, 0.55, 1.4), 0, 0)
    for _ in range(4):
        m.add(decay(src("oga/electric-1", r.uniform(0, 4.6), 0.1, r.uniform(0, 7)), 0.03), r.uniform(0.08, 0.5), -10, r.uniform(-0.8, 0.8))
    return m.done("hall", -16, 1.3, 0.4)


@sfx("sfx_earth_cast", 2, 3)
def _(r, i):
    m = Mix(1.2).add(rock_slam(r, 0.35, 1.1), 0, 0).add(bend(src(pick(r, AIR), 0, None, -9), 3, -4), 0.02, -5)
    return m.done("hall", -18, 1.4, 0.3)


@sfx("sfx_earth_impact", 1, 4)
def _(r, i):
    return Mix(1.9).add(rock_slam(r, 0.8, 1.7), 0, 0).add(hit(pick(r, GLASS_BIG), -7), 0.01, -9).done("hall", -16, 1.4, 0.4)


@sfx("sfx_arcane_cast", 2, 3)
def _(r, i):
    a = pick(r, (7, 9, 12))
    m = Mix(1.8).add(play(r, "bell", a, 1.3), 0, -3).add(play(r, "bell", a + 7, 1.2), 0.05, -7, 0.4)
    m.add(arc_bloom(r, 0.4, 1.2), 0, -4).add(bend(src(pick(r, AIR), 0, None, -3), 4, -4), 0, -8)
    return m.done("plate", -13, 1.1, 0.5)


@sfx("sfx_arcane_impact", 1, 4)
def _(r, i):
    m = Mix(2.6).add(arc_bloom(r, 0.8, 1.9), 0, -2).add(play(r, "bell", pick(r, (0, 4, 7)), 2.0), 0, -4).add(hit(pick(r, PUNCH), -5), 0, -5)
    return m.done("hall", -11, 1.2, 0.7)


@sfx("sfx_arcane_echo", 2, 3)
def _(r, i):
    n = pick(r, (12, 14, 16)) + 3 * i - (3 * i if i else 0)
    x = Mix(0.9).add(play(r, "bell", n, 0.8), 0, -2).add(fade(choir(r, n, 0.8), 0.05, 0.4), 0, -7).x
    return Mix(2.7).add(echoes(x, 0.24, 4, -5, 0.15), 0, 0).done("sky", -9, 1, 0.8)


@sfx("sfx_wind_cast", 2, 3)
def _(r, i):
    return Mix(1.4).add(gust(r, 0.6, 1.2), 0, 0).add(hit(f"rpg/knifeSlice{pick(r, ('', '2'))}", -3), 0, -7).done("hall", -17, 1.2, 0.4)


@sfx("sfx_wind_impact", 1, 4)
def _(r, i):
    m = Mix(1.9).add(gust(r, 0.9, 1.4), 0, 0).add(hit(f"rpg/knifeSlice{pick(r, ('', '2'))}", r.uniform(-6, 0)), 0, -4)
    return m.add(hit(pick(r, GLASS), -4), 0.03, -10).done("hall", -14, 1.3, 0.4)


BODY = {"fire": fire_burst, "arcane": arc_bloom, "ice": ice_shatter, "bolt": bolt_crack, "rock": rock_slam, "wind": gust}
for _id, _fn in BODY.items():

    @sfx(f"sfx_hit_{_id}", 3, 1, mono=True)
    def _(r, i, fn=_fn):
        return Mix(2.0).add(fn(r, 0.6, 1.6), 0, 0).add(boom(r, 0.25, 1.4), 0, -6).done("hall", -18, 1.4, 0.5)


@sfx("sfx_release", 1, 5)
def _(r, i):
    """El golpe con el que sale cualquier combinado (sin color de elemento: va debajo del suyo)."""
    m = Mix(1.8).add(boom(r, 0.5, 1.6), 0, 0).add(bend(src("oga/whoosh-3", 1.4 + r.uniform(0, 0.6), 1.2, -6), 5, -8), 0, -4)
    return m.add(gather(r, hit(pick(r, PUNCH), 0), 0.1), 0, -12).done("valley", -17, 1.4, 0.6)


@sfx("sfx_spell_combine", 1, 3)
def _(r, i):
    """Cambiar de elemento o subir de nivel un hechizo."""
    m = Mix(2.0).add(gather(r, bell(r, 7, 0.6), 0.16), 0, -8).add(arc_bloom(r, 0.5, 1.4), 0.15, -3)
    a = pick(r, (0, 4, 7))
    return m.add(play(r, "warmbell", a, 1.5), 0.15, -3).add(play(r, "warmbell", a + 12, 1.3), 0.22, -8, 0.4).done("plate", -12, 1.1, 0.6)


@sfx("sfx_triple_combine", 1, 3)
def _(r, i):
    m = Mix(3.4)
    for j, n in enumerate(((-12, -5, 4), (-12, 0, 7), (-8, -5, 4))[int(r.integers(3))]):
        m.add(play(r, "horn", n, 2.2 - 0.3 * j), 0.13 * j, -3, 0.4 * (j - 1))
        m.add(play(r, "bell", n + 12, 1.8), 0.13 * j, -9, -0.4 * (j - 1))
        m.add(drum(r, -3 + j), 0.13 * j, -7 + 2 * j)
    return m.add(arc_bloom(r, 0.9, 2.2, -5), 0.26, -7).done("hall", -10, 1.3, 1.0)


@sfx("sfx_combo_discovered", 1)
def _(r, i):
    m = Mix(5.2).add(gather(r, _chordhit(r, "bell", (0, 7, 12), 0.7), 0.3), 0, -7)
    for j, n in enumerate((0, 4, 7, 12, 16)):
        m.add(play(r, "warmbell", n, 2.6), 0.28 + 0.1 * j, -5, 0.3 * (-1) ** j)
    m.add(_chordhit(r, "horn", (-12, -5, 0, 4), 3.0, 0.02), 0.68, -3).add(_chordhit(r, "violin", (4, 12, 16), 3.2, 0.03), 0.68, -9)
    return m.add(drum(r), 0.68, -3).add(src("kit/shimmer-long-sparkle"), 0.682, -10).done("hall", -9, 1.2, 1.6)


# =================================================================== Runas
@sfx("sfx_rune_multishot", 2, 2)
def _(r, i):
    m = Mix(1.5)
    for j in range(3 + i):
        m.add(away(src(pick(r, AIR), 0, None, 2 + j), 5, -7, 0.14), 0.055 * j, -3, 0.6 * (-1) ** j)
        m.add(modal(hz(19 + (0, 2, 5, 9)[j]), 0.7, dec=0.16, r=r), 0.055 * j, -7, -0.5 * (-1) ** j)
    return m.done("plate", -13, 1.1, 0.4)


@sfx("sfx_rune_bounce", 3, 2)
def _(r, i):
    m = Mix(1.1).add(hit(pick(r, GLASS_BIG), 3 + 2 * i), 0, 0).add(bend(modal(hz(19 + 2 * i), 0.5, dec=0.1, r=r), -3, 7), 0, -4)
    return m.add(hit("bb/170-cup-clink", 2 * i + r.uniform(-1, 1), 0.6), 0, -8).done("plate", -15, 1, 0.3)


@sfx("sfx_rune_pierce", 2, 2)
def _(r, i):
    m = Mix(2.0).add(hit(pick(r, PUNCH), -4), 0, -1).add(hit("oga/arrow-1" if i else "rpg/drawKnife2", -4, 0.5), 0, -6)
    m.add(ice_shatter(r, 0.5, 1.4), 0.03, -4).add(bend(tuned("sci/forceField_002", -5), 3, -9), 0.02, -5)
    return m.done("hall", -15, 1.3, 0.5)


@sfx("sfx_rune_echo", 2, 2)
def _(r, i):
    x = Mix(0.7).add(play(r, "bell", 7 + 5 * i, 0.6), 0, 0).add(choir(r, 7 + 5 * i, 0.5), 0, -8).x
    return Mix(2.4).add(gather(r, x, 0.25), 0, -5).add(echoes(x, 0.27, 3, -5), 0.25, 0).done("sky", -11, 1, 0.7)


@sfx("sfx_rune_harvest", 2, 3)
def _(r, i):
    m = Mix(1.4).add(src(f"oga/leaves-{pick(r, (1, 3))}", 0, None, 2), 0, -5).add(hit(pick(r, ("rpg/handleCoins", "rpg/handleCoins2")), 3), 0.04, -7)
    return m.add(play(r, "chime", 19 + 2 * i, 0.8), 0.05, -5).add(play(r, "chime", 24 + 4 * i, 0.9), 0.14, -5).done("plate", -14, 1, 0.4)


def _chisel(r, m, at, n=3):
    for j in range(n):
        m.add(hit(pick(r, STONE[:5]), r.uniform(2, 6)), at + 0.11 * j + r.uniform(0, 0.02), -4 - (n - j), r.uniform(-0.3, 0.3))
        m.add(hit(pick(r, METAL), 9), at + 0.11 * j, -12)


@sfx("sfx_rune_inscribe", 1, 3)
def _(r, i):
    m = Mix(2.9)
    _chisel(r, m, 0, 3)
    m.add(arc_bloom(r, 0.8, 2.0), 0.36, -1).add(_chordhit(r, "warmbell", (0, 7, 16), 2.0, 0.03), 0.36, -5)
    return m.add(sub(110, 45, 0.8, 0.05, 0.2), 0.36, -4).done("hall", -12, 1.2, 0.9)


@sfx("sfx_rune_erase", 1, 2)
def _(r, i):
    m = Mix(1.9).add(src("oga/sawing-1", 1.6, 0.5, -5), 0, -6).add(decay(debris(r, 1.0, 26), 0.4), 0.05, -5)
    return m.add(play(r, "warmbell", 4, 1.0), 0.05, -5).add(play(r, "warmbell", -3, 1.2), 0.2, -5).done("plate", -13, 1, 0.6)


@sfx("sfx_rune_buy", 1, 3)
def _(r, i):
    m = Mix(3.0)
    _chisel(r, m, 0, 2)
    for j, n in enumerate(((0, 4, 7, 12), (0, 7, 9, 16), (4, 7, 12, 16))[int(r.integers(3))]):
        m.add(play(r, "warmbell", n, 1.8), 0.2 + 0.08 * j, -4, 0.3 * (-1) ** j)
    return m.add(arc_bloom(r, 0.5, 1.6), 0.24, -7).done("hall", -12, 1.1, 0.9)


@sfx("sfx_rune_table_open", 1, 2)
def _(r, i):
    m = Mix(2.4).add(fade(stone_bed(r, 1.2), 0.1, 0.4), 0, -2).add(rock_slam(r, 0.4, 1.0), 0.9, -3).add(arc_bloom(r, 0.6, 1.4, -5), 0.8, -4)
    return m.done("cave", -12, 1.3, 0.6)


@sfx("sfx_rune_table_close", 1, 2)
def _(r, i):
    m = Mix(1.9).add(fade(stone_bed(r, 0.7), 0.05, 0.1), 0, -4).add(rock_slam(r, 0.7, 1.3), 0.6, 0)
    return m.done("cave", -13, 1.4, 0.6)


@sfx("sfx_rune_unseal", 1)
def _(r, i):
    m = Mix(5.4)
    for j in range(4):
        m.add(hit(f"oga/chain-{1 + j}", -5), 0.05 + 0.27 * j, -4, 0.5 * (-1) ** j).add(hit(pick(r, METAL), -5), 0.05 + 0.27 * j, -5)
    m.add(fade(stone_bed(r, 1.4), 0.3, 0.2), 0, -6).add(rock_slam(r, 0.9), 1.25, -1)
    m.add(_chordhit(r, "horn", (-24, -12, -5, 0, 4), 3.2, 0.03), 1.3, -3).add(arc_bloom(r, 1.0, 3.0), 1.3, -4)
    return m.done("cave", -10, 1.3, 1.6)


@bed("amb_rune_table_hum_loop", 8, mono=True)
def _(r, d):
    return norm(choir(r, -5, d, True) + glass_tone(r, 7, d) * 0.3 + rumble(r, d, 40, 120) * 0.3)


# =================================================================== báculo
@sfx("sfx_staff_summon", 1)
def _(r, i):
    m = Mix(5.0).add(swell(_twister(r, 1.0, 2), 1.5), 0, -5).add(gather(r, _chordhit(r, "bell", (0, 7, 12), 0.9), 0.95), 0.05, -4)
    m.add(tuned("bb/180-gong", -12), 1.0, -3).add(boom(r, 0.7), 1.0, -4).add(_chordhit(r, "horn", (-12, -5, 0, 4, 7), 3.0, 0.02), 1.0, -4)
    return m.add(_chordhit(r, "bell", (12, 16, 19, 24), 3.0, 0.07), 1.05, -8).add(arc_bloom(r, 1.0, 2.6), 1.0, -5).done("hall", -10, 1.3, 1.4)


@sfx("sfx_staff_cycle", 2, 3)
def _(r, i):
    m = Mix(1.5).add(hit(pick(r, ("rpg/metalClick", "rpg/metalLatch")), r.uniform(-2, 2)), 0, -4).add(play(r, "warmbell", 7 + 5 * i + pick(r, (0, 0, 12)), 1.2), 0.03, -2)
    return m.add(arc_bloom(r, 0.2, 0.9), 0.03, -8).done("plate", -13, 1, 0.5)


@bed("amb_storm_cloud_loop", 14, 1.5)
def _(r, d):
    m = Mix(d).add(tile(src("oga/rain-1"), d, 1.0), 0, -7).add(wind_bed(r, d), 0, -6).add(rumble(r, d, 30, 220), 0, -1)
    for j in range(3):
        m.add(decay(src("oga/thunder-1", 0.4, None, r.uniform(-7, -2)), 1.0, 0.3), 1.5 + 4 * j + r.uniform(0, 1.6), -5, r.uniform(-0.8, 0.8))
    return m.x


@sfx("sfx_hail", 1, 3)
def _(r, i):
    m = Mix(2.2).add(grains(r, GLASS + ["oga/dishes-3", "oga/pour-1"], 1.9, 46, (2, 13), (-18, 0), lambda t: 1 - t, 0.14), 0, 0, lo=700)
    return m.add(debris(r, 1.6, 18), 0, -10).done("hall", -16, 1, 0.5)


@sfx("sfx_nova_gather", 1, 3)
def _(r, i):
    m = Mix(1.15).add(gather(r, arc_bloom(r, 1.0, 1.4), 1.1), 0, 0).add(gather(r, _chordhit(r, "bell", (0, 7, 12, 19), 1.1, 0.01), 1.1), 0, -4)
    return m.add(swell(bend(wind_bed(r, 1.6), -8, 10), 2)[: int(1.1 * SR)], 0, -5).done(None, 0, 1.2, 0.02)


@sfx("sfx_steam_burst", 1, 3)
def _(r, i):
    m = Mix(2.8).add(decay(src("oga/spray-2", 0.2, None, r.uniform(-9, -5)), 0.55), 0, 0).add(decay(hit("oga/hiss-3", -8), 0.4), 0, -3)
    return m.add(boom(r, 0.4, 1.4), 0, -2).add(lp(src("oga/bubbles-1", 2.8, 1.2, -5), 1500), 0.1, -8).done("hall", -13, 1.4, 0.8)


@bed("amb_plasma_loop", 6)
def _(r, d):
    hum = sum(np.sin(2 * np.pi * hz(n) * taxis(d)[:, None] + r.uniform(0, 6, 2)) * a for n, a in ((-24, 1), (-12, 0.6), (-5, 0.35), (0, 0.2)))
    return norm(bolt_bed(r, d) + norm(tremolo(hum, 23, 0.5)) * 0.7 + norm(lp(fire_bed(r, d), 2500)) * 0.4)


@sfx("sfx_magnet", 1, 3)
def _(r, i):
    m = Mix(2.3).add(fit(bend(src("sci/engineCircular_003", 0, 2.6), -10, 9), 2.0), 0, -2).add(swell(rev(tuned("bb/180-gong", 0))), 0.4, -3)
    return m.add(hit(pick(r, PLATE), -7), 1.35, -3).add(zap(r, True, 0.8), 0.1, -9).done("hall", -14, 1.3, 0.5)


@sfx("sfx_quake", 1, 3)
def _(r, i):
    m = Mix(3.2).add(fade(stone_bed(r, 2.8), 0.05, 1.2), 0, -2)
    for j in range(4):
        m.add(rock_slam(r, 0.8 - 0.12 * j, 1.4), 0.32 * j + r.uniform(0, 0.1), -1 - 2 * j, r.uniform(-0.5, 0.5))
    return m.done("cave", -14, 1.6, 0.8)


# --- meteorito
@sfx("sfx_meteor_glint", 1, 3)
def _(r, i):
    n = pick(r, (24, 28, 31))
    m = Mix(2.8).add(play(r, "chime", n, 2.0), 0, -2).add(play(r, "chime", n + 12, 1.6), 0.05, -9).add(src("kit/shimmer-long-bright", 0, None, pick(r, (0, 2))), 0, -5)
    return m.done("sky", -7, 1, 0.9)


@sfx("sfx_meteor_whistle", 1, 4)
def _(r, i):
    m = Mix(1.75).add(_falling(r, 1.7), 0, 0)
    t = taxis(1.7)
    f = np.linspace(1900, 520, len(t)) * (1 + 0.012 * np.sin(2 * np.pi * 9 * t))
    w = st(np.sin(2 * np.pi * np.cumsum(f) / SR)) + 0.5 * bp(noise(r, 1.7), 600, 2400)
    return m.add(swell(norm(w), 1.6), 0, -15).add(swell(fire_bed(r, 1.7), 1.5), 0, -5).done(None, 0, 1.3, 0.04)


@sfx("sfx_meteor_boom", 1, 4)
def _(r, i):
    m = Mix(7.2).add(boom(r, 1.0, 3.6), 0, 0).add(rock_slam(r, 1.0, 2.4), 0, -1).add(fire_burst(r, 1.0, 3.0), 0.01, -2)
    m.add(decay(rumble(r, 6.5, 28, 180), 1.8, 0.6), 0.05, -4).add(debris(r, 4.5, 26), 0.35, -9)
    return m.add(decay(src("sp/misc_cineboom", 1.5), 1.8, 0.4), 0, -3).done("valley", -13, 1.7, 1.8)


@sfx("sfx_nuke_boom", 1, 3)
def _(r, i):
    m = Mix(11)
    at = 0.01
    m.add(boom(r, 1.0, 4.5), at, 0).add(_thunder(r, 1.0, 6.0), at, -3).add(fire_burst(r, 1.0, 4.0), at, -2).add(rock_slam(r, 1.0, 2.6), at, -2)
    m.add(boom(r, 0.9, 3.0), at + 0.55, -4).add(decay(rumble(r, 10, 25, 170), 3.2, 1.2), at, -2)
    m.add(decay(src("sp/misc_cineboom", 1.3), 2.6, 0.8), at, -1).add(debris(r, 7, 22), 1.2, -11)
    return m.add(down(wind_bed(r, 9.0)), 0.6, -10).done("valley", -11, 1.8, 3.0)


@sfx("sfx_sub_tail", 3, sub=True)
def _(r, i):
    m = Mix(3.5).add(fade(sub(62 - 4 * i, 27, 3.2, 0.5, 0.9, 1.3), 0.03), 0, 0).add(fade(decay(rumble(r, 3.4, 24, 95), 1.0, 0.2), 0.05), 0, -4)
    return m.done("cave", -20, 1.2, 1.0)


@sfx("sfx_inhale", 1)
def _(r, i):
    x = gather(r, norm(gust(r, 1.0, 1.0) + arc_bloom(r, 0.6, 1.0) * 0.4), 0.9)
    return Mix(0.9).add(x, 0, 0).add(swell(bend(wind_bed(r, 1.3), -6, 8), 2.2)[: int(0.9 * SR)], 0, -3).done(None, 0, 1.2, 0.008)


# =================================================================== Artes
# Los seis hechizos con tecla propia (Z, X, C, V, T, G): los más espectaculares del juego. Cada una tiene
# su entrada, su cuerpo y un final de 7 a 11 s con orquesta y coro; `levels.json` las pone por encima
# de cualquier combinación.
def _wail(r, n, dur, tail=0.6):
    """Coro que se abre de golpe y se va apagando."""
    x = norm(choir(r, n, dur) + choir(r, n + 7, dur) * 0.6 + choir(r, n - 12, dur) * 0.7)
    return fade(x, 0.03, dur * tail)


def _tutti(r, chord, dur):
    """Orquesta entera en un golpe: metales, cuerdas graves y agudas, y timbal."""
    m = Mix(dur).add(_chordhit(r, "horn", chord, dur, 0.012), 0, 0)
    m.add(_chordhit(r, "bone", [n - 12 for n in chord[:3]], dur * 0.9, 0.012), 0, -1)
    m.add(_chordhit(r, "cello", [n - 12 for n in chord[:2]], dur, 0.012), 0, -4)
    m.add(_chordhit(r, "violin", [n + 12 for n in chord[-3:]], dur, 0.02), 0, -4)
    return norm(m.add(play(r, "timp", -12, 1.6), 0, -3).x)


@sfx("sfx_cut_begin", 1, 2)
def _(r, i):
    """El tiempo se para y el filo se desenvaina."""
    m = Mix(5.0).add(hit("rpg/drawKnife1", -9), 0, 0).add(hit("rpg/drawKnife3", -4), 0.12, -2, 0.4)
    m.add(modal(hz(12), 4.0, ((1, 1, 1), (2.32, 0.8, 0.9), (4.25, 0.6, 0.7), (6.63, 0.4, 0.5)), 1.4, r), 0.3, -7)
    m.add(boom(r, 0.9, 3.0), 0.3, -1).add(_tutti(r, (-12, -5, -2, 3), 3.0), 0.3, -5).add(_wail(r, 12, 3.6), 0.3, -8)
    return m.done("cave", -8, 1.4, 1.6)


@sfx("sfx_cut_split", 1, 2)
def _(r, i):
    """La pantalla se parte: tajo, y un vacío que aspira 0,62 s y se corta en el estallido."""
    m = Mix(0.62)
    for j in range(4):
        m.add(hit(f"rpg/knifeSlice{pick(r, ('', '2'))}", -7 + 3 * j), 0.03 * j, 0, 0.7 * (-1) ** j)
    m.add(bend(play(r, "metal", 7, 0.6), 2, -7), 0, -4).add(ice_shatter(r, 0.8, 0.5), 0.02, -6)
    m.add(gather(r, norm(_tutti(r, (-12, -5, 0), 0.9) + boom(r, 0.8, 0.9)), 0.5), 0.12, -2)
    return m.done(None, 0, 1.4, 0.01)


@sfx("sfx_cut_rift", 1, 3)
def _(r, i):
    """Los cortes estallan a la vez y el mundo se parte en dos."""
    m = Mix(9.2)
    a = 0.0
    m.add(boom(r, 1.0, 5.0), a, 0).add(rock_slam(r, 1.0, 2.6), a, -2).add(_thunder(r, 1.0, 5.0), a, -4).add(ice_shatter(r, 1.0, 5.0), a, -1)
    m.add(_tutti(r, ((-12, -5, 0, 4), (-12, -5, 0, 7))[int(r.integers(2))], 5.0), a, -1).add(_wail(r, 12, 6.5), a, -3)
    m.add(bend(rev(swell(_twister(r, 3.5), 0.5)), 6, -12), a, -7).add(boom(r, 1.0, 3.0), a + 0.5, -4)
    m.add(decay(rumble(r, 8.0, 28, 170), 2.4, 1.0), a, -4).add(debris(r, 6.0, 26), a + 0.4, -9)
    return m.done("valley", -9, 1.8, 2.6)


@sfx("sfx_sun_begin", 1, 2)
def _(r, i):
    """Cuernos que llaman al sol."""
    m = Mix(5.2).add(play(r, "horn", -12, 1.4), 0, -2).add(play(r, "horn", -5, 3.6), 0.55, 0).add(play(r, "bone", -17, 3.6), 0.55, -2)
    m.add(drum(r, -4), 0, -4).add(boom(r, 0.8), 0.55, -2).add(_wail(r, 7, 3.6), 0.55, -7)
    return m.add(fire_burst(r, 1.0, 3.0), 0.55, -2).done("valley", -10, 1.4, 1.6)


@sfx("sfx_sun_burst", 1, 3)
def _(r, i):
    """El sol revienta dentro del cristal."""
    m = Mix(11.5)
    for a, k in ((0.0, 1.0), (0.42, 0.9), (0.95, 0.8)):
        m.add(boom(r, k, 4.5), a, -3 * (1 - k) * 5).add(fire_burst(r, k, 4.0), a, -1 - 2 * a, 0.5 * (a > 0) * (-1) ** int(a * 9))
    m.add(_thunder(r, 1.0, 6.0), 0, -4).add(rock_slam(r, 1.0, 2.8), 0, -2).add(decay(src("sp/misc_cineboom", 1.3), 2.8, 0.9), 0, 0)
    m.add(_tutti(r, (-12, -5, 0, 4, 7), 6.0), 0.02, -1).add(_wail(r, 12, 8.0), 0.05, -3)
    m.add(decay(fire_bed(r, 10.0), 3.0, 1.2), 0.1, -5).add(decay(rumble(r, 10.5, 26, 170), 3.2, 1.4), 0, -3)
    return m.add(debris(r, 7.0, 22), 1.0, -10).done("valley", -9, 1.9, 3.0)


@sfx("sfx_star_begin", 1, 2)
def _(r, i):
    """El cielo se oscurece y las estrellas contestan."""
    m = Mix(5.6).add(boom(r, 0.5, 3.0), 0, -4).add(_chordhit(r, "chime", (0, 7, 12, 19, 24, 31), 3.6, 0.09), 0, -2)
    m.add(_chordhit(r, "violin", (-12, 0, 7, 14), 4.2, 0.05), 0, -3).add(_wail(r, 12, 4.4), 0, -6)
    return m.add(src("kit/shimmer-long-sparkle"), 0.3, -8).add(_starfall(r, 3.0), 0.3, -9).done("sky", -7, 1.1, 1.8)


@sfx("sfx_star_collapse", 1, 2)
def _(r, i):
    """La figura gigante se desploma: 0,6 s de caída que se cortan en el golpe."""
    m = Mix(0.62).add(swell(bend(_chordhit(r, "chime", (12, 19, 24, 28), 1.0, 0.01), 5, -14)[: int(0.6 * SR)], 0.8), 0, -1)
    m.add(gather(r, norm(_tutti(r, (-12, 0, 7), 0.9) + arc_bloom(r, 1.0, 0.9)), 0.6), 0, 0)
    return m.add(swell(bend(wind_bed(r, 1.0), 6, -8)[: int(0.6 * SR)], 1.6), 0, -3).done(None, 0, 1.3, 0.01)


@sfx("sfx_dragon_begin", 1, 2)
def _(r, i):
    """La puerta de hielo se abre detrás del mago: cuerno de guerra y alas enormes."""
    m = Mix(5.4).add(play(r, "horn", -17, 3.4), 0, 0).add(play(r, "bone", -24, 3.6), 0, 0).add(play(r, "bone", -17, 3.4), 0.03, -2)
    m.add(ice_shatter(r, 1.0, 3.0), 0, -3).add(rate(ice_creak(r, 1.6), -8), 0, -5).add(boom(r, 1.0, 3.6), 0, -1)
    for j in range(3):
        m.add(rate(src("bb/005-whoosh-slow", 0.3, 1.1), -9), 0.7 + 0.75 * j, -1, 0.7 * (j - 1)).add(sub(66, 34, 0.6, 0.08, 0.16), 0.85 + 0.75 * j, -4)
    return m.add(_wail(r, 0, 4.0), 0, -7).done("valley", -9, 1.5, 1.8)


@sfx("sfx_dragon_plunge", 1, 3)
def _(r, i):
    """Se tira en picado: aullido y aire helado que crecen 0,75 s; la cola queda bajo el estallido."""
    m = Mix(1.7).add(boom(r, 0.5, 1.2), 0, -7).add(bend(src("oga/roar-2", 0.1, 1.2, 0), 5, -9), 0, -3)
    x = norm(fit(bend(wind_bed(r, 2.0), 8, -8), 1.2) + norm(fit(bend(frost_bed(r, 2.0), 4, -8), 1.2)) * 0.4)
    t = np.arange(len(x)) / SR
    m.add(x * (np.minimum(1, t / 0.75) ** 1.4 * np.clip((1.2 - t) / 0.45, 0, 1))[:, None], 0, 0)
    return m.done("valley", -14, 1.5, 0.4)


@sfx("sfx_dragon_burst", 1, 3)
def _(r, i):
    """El dragón se estrella: último rugido, nova de hielo y el valle que se congela."""
    m = Mix(10.5).add(boom(r, 1.0, 5.0), 0, 0).add(rock_slam(r, 1.0, 2.8), 0, -2).add(_thunder(r, 0.9, 5.0), 0, -5)
    for j in range(4):
        m.add(ice_shatter(r, 1.0 - 0.12 * j, 4.5), 0.22 * j, -0.5 - 2 * j, 0.6 * (-1) ** j * (j > 0))
    m.add(bend(src("oga/roar-3", 0, None, -11), 2, -7), 0.03, -2, 0.3).add(bend(src("oga/roar-2", 0, None, -8), 3, -8), 0, -2, -0.3)
    m.add(_tutti(r, (-15, -8, -3, 0, 4), 6.0), 0.02, -2).add(_wail(r, 9, 7.5), 0.05, -4)
    m.add(fade(frost_bed(r, 8.0), 0.3, 6.0), 0.6, -9).add(_chordhit(r, "glass", (9, 16, 21, 28), 4.0, 0.14), 0.7, -8)
    return m.add(decay(rumble(r, 9.5, 26, 170), 2.8, 1.2), 0, -4).done("valley", -8, 1.8, 3.0)


@sfx("sfx_art_ready", 1, 2)
def _(r, i):
    m = Mix(2.7).add(_chordhit(r, "bell", (7, 12, 16), 2.2, 0.08), 0, -2).add(play(r, "horn", 0, 1.6), 0, -9)
    return m.add(src("kit/shimmer-medium-sparkle"), 0.1, -9).done("sky", -10, 1, 0.8)


@sfx("sfx_time_stop", 1)
def _(r, i):
    m = Mix(4.0)
    for j, a in enumerate((0, 0.2, 0.44, 0.76)):  # un reloj que se frena
        m.add(hit("oga/clock_tick-2", -2 * j, 0.25), a, -7 + j)
    m.add(bend(down(_chordhit(r, "violin", (0, 7, 12), 2.2)), 3, -16), 0, -5).add(boom(r, 0.8, 2.6), 0.78, 0)
    return m.add(rev(swell(rev(glass_tone(r, 12, 2.6)), 1)), 0.8, -8).add(hit("bb/179-gong", -14), 0.78, -4).done("cave", -8, 1.3, 1.4)


@sfx("sfx_time_resume", 1)
def _(r, i):
    m = Mix(2.0).add(gather(r, boom(r, 0.6), 0.75), 0, -3).add(swell(bend(glass_tone(r, 7, 1.2), -9, 5)), 0, -7)
    for j, a in enumerate((0.1, 0.36, 0.55, 0.68)):
        m.add(hit("oga/clock_tick-2", -5 + 2 * j, 0.2), a, -9)
    return m.add(gust(r, 0.8, 1.0), 0.72, -2).add(boom(r, 0.4, 1.2), 0.74, -3).done("hall", -14, 1.3, 0.5)


@sfx("sfx_cut_draw", 1, 4)
def _(r, i):
    m = Mix(1.9).add(hit(f"rpg/drawKnife{int(r.integers(1, 4))}", r.uniform(-7, -3)), 0, 0).add(modal(hz(pick(r, (12, 16, 19))), 1.6, ((1, 1, 1), (2.32, 0.7, 0.8), (4.25, 0.5, 0.6), (6.63, 0.3, 0.4)), 0.5, r), 0.05, -11)
    return m.add(sweep_pan(src(pick(r, AIR), 0, None, -4), -0.8, 0.8), 0, -5).done("plate", -11, 1.2, 0.6)


@sfx("sfx_cut_launch", 1, 4)
def _(r, i):
    m = Mix(2.6).add(gust(r, 1.0, 1.6), 0, 0).add(hit(f"rpg/knifeSlice{pick(r, ('', '2'))}", r.uniform(-7, -4)), 0, 0).add(boom(r, 0.6, 2.0), 0, -3)
    m.add(away(play(r, "metal", 7, 1.6), 4, -12, 0.5), 0, -5).add(bend(src("oga/whoosh-3", 1.4, 1.6, -7), 6, -9), 0, -3)
    return m.add(arc_bloom(r, 0.8, 1.8), 0, -7).done("valley", -12, 1.5, 0.8)


@sfx("sfx_cut_hit", 1, 3)
def _(r, i):
    m = Mix(4.2)
    for j in range(3):
        m.add(hit(f"rpg/knifeSlice{pick(r, ('', '2'))}", -5 + 2 * j), 0.045 * j, -2, 0.6 * (-1) ** j)
    m.add(boom(r, 0.9, 2.8), 0.1, 0).add(ice_shatter(r, 0.9, 2.2), 0.1, -3).add(bend(play(r, "metal", 0, 2.0), 1, -8), 0.08, -6)
    return m.add(arc_bloom(r, 1.0, 2.0, -12), 0.1, -5).done("valley", -12, 1.5, 1.2)


@bed("amb_sun_forge_loop", 8)
def _(r, d):
    return norm(fire_bed(r, d) + rumble(r, d, 28, 130) * 0.8 + norm(choir(r, -12, d, True)) * 0.8 + norm(choir(r, 7, d, True)) * 0.35 + norm(tile(src("sci/spaceEngineLow_001"), d)) * 0.35)


@sfx("sfx_sun_birth", 1)
def _(r, i):
    m = Mix(3.8).add(gather(r, fire_burst(r, 1.0, 1.4), 0.32), 0, -2).add(fire_burst(r, 1.0, 2.6), 0.3, 0).add(boom(r, 0.7), 0.3, -3)
    return m.add(_chordhit(r, "bone", (-24, -12, -5, 0, 4), 2.6, 0.03), 0.31, -4).add(choir(r, 12, 2.4), 0.31, -10).done("valley", -12, 1.4, 1.1)


@sfx("sfx_sun_fall", 1)
def _(r, i):
    m = Mix(4.2).add(_falling(r, 4.1), 0, 0).add(swell(fire_bed(r, 4.1), 1.6), 0, -1)
    return m.add(swell(bend(_chordhit(r, "bone", (-12, -5, 0), 5.0), 4, -7)[: int(4.1 * SR)], 1.3), 0, -7).done("valley", -15, 1.5, 0.06)


@sfx("sfx_star_place", 1, 3)
def _(r, i):  # La: el juego lo lleva a la nota de cada estrella
    m = Mix(2.3).add(play(r, "chime", 12, 1.9), 0, 0).add(play(r, "bell", 24, 1.4), 0.01, -9).add(gather(r, hit(pick(r, GLASS[:5]), 4), 0.09), 0, -13)
    return m.add(src(pick(r, ("kit/shimmer-short-soft", "kit/shimmer-short-sparkle"))), 0.02, -13).done("sky", -9, 1, 0.8)


@sfx("sfx_star_close", 1)
def _(r, i):
    m = Mix(3.8).add(_chordhit(r, "chime", (0, 7, 12, 16, 19, 24), 3.0, 0.05), 0, -1).add(arc_bloom(r, 0.9, 2.6), 0.25, -4)
    return m.add(boom(r, 0.4), 0.28, -5).add(_chordhit(r, "violin", (0, 7, 16), 2.8), 0.25, -8).done("sky", -9, 1.1, 1.2)


@sfx("sfx_star_fire", 1, 2)
def _(r, i):
    m = Mix(5.0).add(bolt_crack(r, 1.0, 2.4), 0, -1).add(boom(r, 1.0, 3.4), 0, 0).add(_starfall(r, 3.0), 0.03, -5).add(_tutti(r, (-12, 0, 7), 2.6), 0, -5)
    return m.add(away(_chordhit(r, "bell", (12, 19, 24), 2.4), 5, -12, 0.9), 0, -4).add(arc_bloom(r, 1.0, 3.0), 0, -3).add(_wail(r, 12, 3.4), 0, -8).done("valley", -10, 1.6, 1.4)


def _gun(r, e=1.0, dur=3.0):
    """Cañón de verdad: estampido seco, bronce que resuena, el pecho que tiembla y la cola del valle."""
    m = Mix(dur)
    m.add(decay(hit("sci/explosionCrunch_000", r.uniform(-9, -6)), 0.16), 0, -2, lo=140)  # el estampido
    m.add(decay(hit(f"sci/lowFrequency_explosion_00{int(r.integers(2))}", r.uniform(-4, 0)), 0.5 + 0.5 * e), 0, 0)
    m.add(decay(hit("kit/cinematic-slam-massive", r.uniform(-5, -2)), 0.5 + 0.4 * e), 0, -1)
    m.add(drum(r, -7), 0, -1).add(play(r, "timp", -24, 1.8), 0, -4)
    m.add(decay(hit(f"hit/impactBell_heavy_00{int(r.integers(5))}", -14), 0.5), 0.004, -11, hi=1800)
    m.add(sub(120, 34, dur * 0.8, 0.07, 0.22 + 0.4 * e, 1.6), 0, 0)
    return norm(m.add(decay(rumble(r, dur, 28, 220), 0.6 + 0.6 * e), 0.03, -6).x)


@sfx("sfx_cannon_ready", 1)
def _(r, i):
    """La figura está completa: la batería se abre. Bronce hondo, coro y engranajes de piedra."""
    m = Mix(3.6).add(hit("bb/179-gong", -9), 0, -2).add(_chordhit(r, "bone", (-24, -12, -5), 3.0, 0.02), 0, -2)
    m.add(drum(r, -6), 0, 0).add(drum(r, -4), 0.34, -4).add(_wail(r, 0, 3.4), 0.05, -8)
    return m.add(_chordhit(r, "chime", (0, 7, 12, 19), 2.8, 0.07), 0.02, -9).done("valley", -11, 1.4, 1.2)


@sfx("sfx_cannon_shot", 1, 4)
def _(r, i):
    """El cañonazo de una estrella: sale, cruza el cielo 0,24 s y revienta en el cristal."""
    m = Mix(3.4).add(_gun(r, 0.45, 2.6), 0, -2)
    m.add(swell(bend(src("oga/whoosh-3", 1.0, 0.8, -9), 5, -6)[: int(0.24 * SR)], 1.5), 0, -7)
    m.add(_gun(r, 0.7, 2.8), 0.24, 0).add(ice_shatter(r, 0.9, 1.8), 0.24, -7).add(debris(r, 1.6, 18), 0.3, -14)
    return m.add(play(r, "chime", int(pick(r, (0, 7, 12))), 1.8), 0.0, -13).done("valley", -14, 1.6, 0.9)


@sfx("sfx_cannon_hush", 1)
def _(r, i):
    """El cielo toma aire: todo se junta en 0,58 s y se corta. Queda el silencio."""
    d = 0.58
    m = Mix(0.64).add(gather(r, _tutti(r, (-12, 0, 7, 12), 1.2), d), 0, 0).add(gather(r, _gun(r, 1.0, 1.2), d), 0, -3)
    m.add(swell(fit(choir(r, 7, 1.0), d), 2.0), 0, -4).add(swell(bend(wind_bed(r, 1.2), -8, 3)[: int(d * SR)], 1.8), 0, -6)
    return fade(m.done(None, 0, 1.3, 0.0), 0.02, 0.05)


@sfx("sfx_cannon_fire", 1, 2)
def _(r, i):
    """El disparo grande: el cielo entero hecho cañón. Estampido, orquesta y coro, y el valle que lo devuelve."""
    m = Mix(9.0)
    for a, p, lvl, side in ((0.0, 0, 0, 0), (0.07, -3, -2, 0.5), (0.16, -6, -3, -0.5)):
        m.add(rate(_gun(r, 1.0, 4.0), p), a, lvl, side)
    m.add(boom(r, 1.0, 5.0), 0.05, 0).add(rock_slam(r, 1.0, 2.8), 0.07, -3).add(ice_shatter(r, 1.0, 4.0), 0.09, -6)
    m.add(decay(src("kit/cinematic-thunder-massive", 0, None, -5), 2.2, 0.6), 0.05, -2)
    m.add(sub(75, 24, 5.0, 0.35, 1.1, 1.6), 0.04, -2).add(hit("bb/179-gong", -16), 0.05, -3)
    # El cielo canta mientras cae la columna: acorde de La con la novena, metales y coro.
    m.add(_tutti(r, (-12, -5, 0, 2, 7, 12), 5.0), 0.06, -7).add(_chordhit(r, "tuba", (-24, -17), 4.0, 0.01), 0.06, -8)
    m.add(_wail(r, 12, 6.0), 0.1, -9).add(_wail(r, 19, 5.0), 0.5, -13)
    m.add(decay(fit(wind_bed(r, 3.0), 3.0), 0.8, 0.6), 0.05, -13).add(decay(rumble(r, 8.0, 26, 190), 2.4, 0.8), 0, -7)
    # Las montañas devuelven el cañonazo, cada vez más lejos.
    far = lp(_gun(r, 0.8, 2.6), 700)
    m.add(far, 1.15, -8, 0.7).add(rate(far, -2), 2.0, -12, -0.7).add(rate(far, -4), 3.1, -16, 0.4)
    m.add(debris(r, 5.0, 20), 0.7, -12).add(_chordhit(r, "chime", (24, 19, 14, 12, 7, 0), 3.0, 0.22), 1.9, -11)
    return m.done("valley", -13, 1.35, 2.6)


@bed("amb_cannon_sky_loop", 8)
def _(r, d):
    """El cielo cargado: coro oscuro, cuerdas graves y un retumbe hondo."""
    low = norm(tile(play(r, "cello", -24, 3.0)[int(0.4 * SR) :], d, 0.9) + tile(play(r, "cello", -17, 3.0)[int(0.4 * SR) :], d, 0.9) * 0.6)
    return norm(norm(choir(r, -12, d, True)) + low * 0.8 + norm(choir(r, 7, d)) * 0.3 + rumble(r, d, 28, 120) * 0.6)


@sfx("sfx_constellation_impact", 3, lvl="impact_star_rain")
def _(r, i):
    return strike(r, norm(Mix(2).add(_chordhit(r, "chime", (12, 19, 28), 1.8, 0.02)).add(bolt_crack(r, 0.5), 0, -2).x), 0.5, "sky", 2.8)


@sfx("sfx_dragon_roar", 1, 3)
def _(r, i):
    """Rugidos reales (oso, león) apilados y bajados, con hielo en la garganta."""
    m = Mix(5.0)
    m.add(bend(src("oga/roar-2", 0, None, -6), 2, -4), 0.05, 0).add(bend(src("oga/roar-3", 0, None, -9), 3, -3), 0, -1, 0.3)
    m.add(bend(src("oga/roar-1", 0, None, -4 + r.uniform(-1, 1)), 4, -5), 0.1, -4, -0.3).add(bend(src("oga/zombie-2", 0, None, -12), 3, -3), 0.05, -5)
    m.add(fade(rate(frost_bed(r, 2.6), -7), 0.3, 1.8), 0.1, -12).add(fade(ice_creak(r, 1.6), 0.1, 0.8), 0.3, -10)
    m.add(play(r, "bone", -24, 3.0), 0, -6).add(play(r, "horn", -17, 2.8), 0.05, -9).add(boom(r, 0.8, 3.0), 0, -5)
    return m.add(fade(rumble(r, 3.4), 0.2, 2.0), 0, -7).done("valley", -8, 2.1, 1.8)


@sfx("sfx_dragon_bite", 1, 3)
def _(r, i):
    m = Mix(1.8).add(src(f"oga/roar-{pick(r, (4, 5))}", 0, None, -7), 0, -3).add(hit("oga/chop_food-3", -7), 0.16, -2).add(ice_shatter(r, 0.8, 1.4), 0.17, -1)
    return m.add(hit(pick(r, PUNCH), -6), 0.17, -2).done("hall", -14, 1.5, 0.5)


@bed("amb_dragon_fly_loop", 6.4)
def _(r, d):
    m = Mix(d).add(wind_bed(r, d), 0, -5).add(frost_bed(r, d), 0, -8)
    for j in range(8):  # aleteo grande cada 0,8 s
        m.add(rate(src("bb/005-whoosh-slow", 0.3, 1.1), -7), 0.8 * j + 0.1, 0, 0.3 * (-1) ** j).add(sub(70, 38, 0.5, 0.08, 0.13), 0.8 * j + 0.28, -4)
    return m.x


@sfx("sfx_frost_dragon_impact", 3, lvl="impact_default")
def _(r, i):
    return strike(r, norm(Mix(3).add(ice_shatter(r, 1.0, 2.6)).add(bend(src("oga/roar-3", 0, None, -10), 2, -4), 0, -8).x), 0.7, "valley", 3.4)


@sfx("sfx_titan_begin", 1, 2)
def _(r, i):
    """El prado se abre: tambores hondos, metales y roca que cruje."""
    m = Mix(5.4).add(boom(r, 1.0, 4.0), 0, 0).add(rock_slam(r, 1.0, 2.6), 0.04, -2).add(fade(stone_bed(r, 4.0), 0.1, 2.2), 0.1, -3)
    for j, a in enumerate((0.0, 0.5, 0.95, 1.3)):
        m.add(drum(r, -7 + j), a, -3 + 0.5 * j)
    m.add(_tutti(r, (-17, -12, -5), 3.6), 0.02, -4).add(_wail(r, -5, 4.0), 0.3, -8).add(debris(r, 3.6, 26), 0.3, -9)
    return m.done("valley", -9, 1.6, 1.6)


@sfx("sfx_titan_roar", 1, 2)
def _(r, i):
    """Voz de montaña: rugidos bajadísimos con piedra moliendo dentro."""
    m = Mix(4.6).add(bend(src("oga/roar-3", 0, None, -16), 2, -5), 0, 0).add(bend(src("oga/roar-2", 0, None, -14), 1, -4), 0.06, -2, 0.3)
    m.add(fade(rate(stone_bed(r, 2.6), -6), 0.1, 1.6), 0.05, -4).add(play(r, "bone", -24, 3.0), 0, -4).add(play(r, "horn", -17, 2.6), 0.05, -8)
    return m.add(boom(r, 0.7, 3.0), 0, -4).add(fade(rumble(r, 3.4), 0.2, 2.0), 0, -5).done("valley", -8, 2.1, 1.6)


@sfx("sfx_titan_swing", 1, 3)
def _(r, i):
    m = Mix(1.4).add(rate(gust(r, 1.0, 1.2), -7), 0, 0).add(rate(src("bb/005-whoosh-slow", 0.3, 1.1), -9), 0, -2)
    return m.add(fade(stone_bed(r, 0.7), 0.05, 0.4), 0, -9).done("valley", -15, 1.4, 0.3)


@sfx("sfx_titan_punch", 1, 4)
def _(r, i):
    """Un puño del tamaño de una casa contra el cristal."""
    m = Mix(3.2).add(rock_slam(r, 1.0, 2.2), 0, 0).add(boom(r, 0.9, 2.4), 0, 0).add(hit(pick(r, PUNCH), -9), 0, -1)
    m.add(ice_shatter(r, 0.8, 1.6), 0.03, -4).add(drum(r, -8), 0, -2)
    return m.add(debris(r, 1.8, 26), 0.15, -9).done("valley", -12, 1.7, 0.9)


@sfx("sfx_titan_lift", 1)
def _(r, i):
    """Arranca una montaña: 2,1 s que crecen y se cortan en el golpe."""
    m = Mix(2.12).add(swell(fit(bend(rumble(r, 3.0), -4, 5), 2.1), 1.4), 0, -1).add(swell(stone_bed(r, 2.1), 0.8), 0, -1)
    m.add(rock_slam(r, 0.9, 1.8), 0.12, -2).add(debris(r, 1.8, 30), 0.2, -7)
    m.add(swell(bend(_chordhit(r, "bone", (-17, -12, -5), 3.0), -5, 2)[: int(2.1 * SR)], 1.2), 0, -5)
    return m.done("valley", -14, 1.5, 0.03)


@sfx("sfx_titan_burst", 1, 3)
def _(r, i):
    """La montaña entera revienta contra el cristal."""
    m = Mix(11.0)
    for a, k in ((0.0, 1.0), (0.3, 0.95), (0.75, 0.85), (1.3, 0.7)):
        m.add(rock_slam(r, k, 3.0), a, -1 - 2.2 * a, 0.5 * (a > 0) * (-1) ** int(a * 7)).add(boom(r, k, 4.5), a, -2.5 * a)
    m.add(ice_shatter(r, 1.0, 5.0), 0.02, -3).add(_thunder(r, 0.8, 5.0), 0, -7).add(decay(src("sp/misc_cineboom", 1.3), 2.8, 0.9), 0, -1)
    m.add(_tutti(r, (-17, -12, -5, 0, 4), 6.0), 0.02, -1).add(_wail(r, 7, 7.5), 0.05, -5)
    for j in range(5):
        m.add(drum(r, -9 + j % 2), 0.45 + 0.42 * j, -5 - 1.5 * j)
    m.add(decay(rumble(r, 10.5, 24, 160), 3.2, 1.4), 0, -2)
    return m.add(debris(r, 8.0, 30), 0.6, -7).done("valley", -9, 1.9, 3.0)


@sfx("sfx_titan_crumble", 1, 2)
def _(r, i):
    m = Mix(4.4).add(fade(stone_bed(r, 3.4), 0.05, 2.2), 0, 0).add(debris(r, 3.6, 34), 0, -2).add(decay(rumble(r, 4.0), 1.4, 0.6), 0, -4)
    for j in range(5):
        m.add(rock_slam(r, 0.6 - 0.07 * j, 1.6), 0.25 + 0.3 * j + r.uniform(0, 0.1), -4 - j, 0.6 * (-1) ** j)
    return m.done("valley", -12, 1.4, 1.2)


@sfx("sfx_stone_titan_impact", 3, lvl="impact_default")
def _(r, i):
    return strike(r, norm(Mix(3).add(rock_slam(r, 1.0, 2.4)).add(ice_shatter(r, 0.7, 2.0), 0.02, -5).x), 0.8, "valley", 3.4)


@sfx("sfx_hurricane_begin", 1, 2)
def _(r, i):
    """El cielo entero toma aire."""
    m = Mix(5.6).add(gather(r, norm(_twister(r, 1.6, 3)), 0.9), 0, -2).add(fade(_twister(r, 4.6, -5), 0.4, 2.6), 0.5, 0).add(boom(r, 0.8, 3.0), 0.9, -2)
    m.add(_chordhit(r, "horn", (-12, -5, 2), 3.6, 0.12), 0.5, -4).add(_chordhit(r, "violin", (0, 7, 14), 4.2, 0.08), 0.5, -6)
    return m.add(_wail(r, 14, 4.2), 0.6, -6).done("sky", -8, 1.4, 1.8)


@bed("amb_hurricane_loop", 8)
def _(r, d):
    low = norm(rate(wind_bed(r, d * 0.62), -8))
    return norm(fit(low, d) + _twister(r, d, 0)[: int(d * SR)] * 0.7 + rumble(r, d, 26, 120) * 0.6 + norm(choir(r, -5, d, True)) * 0.3)


@sfx("sfx_hurricane_lap", 1, 3)
def _(r, i):
    """Una vuelta más: ráfaga que cruza y una nota que el juego sube."""
    m = Mix(2.0).add(sweep_pan(gust(r, 1.0, 1.5), -0.9, 0.9), 0, 0).add(play(r, "violin", 0, 1.5), 0.05, -8).add(play(r, "bell", 12, 1.4), 0.05, -13)
    return m.add(boom(r, 0.5, 1.6), 0.05, -4).done("valley", -11, 1.3, 0.6)


@sfx("sfx_hurricane_calm", 1)
def _(r, i):
    """El viento se corta: medio segundo que se vacía, cristal que canta y nada más."""
    m = Mix(2.3).add(fade(bend(_twister(r, 0.8), 0, -14), 0.0, 0.6), 0, -2).add(rev(swell(rev(glass_tone(r, 14, 1.9)), 1)), 0.25, -7)
    return m.add(_chordhit(r, "glass", (14, 21, 26), 1.7, 0.09), 0.35, -10).add(ice_creak(r, 0.9), 0.5, -13).done("sky", -7, 1.0, 0.9)


@sfx("sfx_hurricane_lance", 1, 4)
def _(r, i):
    m = Mix(1.6).add(rate(src(pick(r, AIR), 0, None, 2), 3), 0, -2).add(ice_shatter(r, 0.8, 1.2), 0.03, 0).add(hit(pick(r, PUNCH), -5), 0.03, -4)
    return m.add(boom(r, 0.45, 1.0), 0.03, -5).done("valley", -14, 1.5, 0.4)


@sfx("sfx_hurricane_burst", 1, 3)
def _(r, i):
    """El ojo se desploma: columna de aire, cristal en trizas y el eco que barre el valle."""
    m = Mix(10.8).add(boom(r, 1.0, 5.0), 0, 0).add(ice_shatter(r, 1.0, 5.0), 0, -1).add(rock_slam(r, 0.9, 2.6), 0, -4)
    for j in range(4):
        m.add(sweep_pan(gust(r, 1.0, 2.4), -0.9 * (-1) ** j, 0.9 * (-1) ** j), 0.02 + 0.38 * j, -1.5 * j)
    m.add(_thunder(r, 0.8, 5.0), 0, -8).add(_tutti(r, (-12, -5, 2, 7), 6.0), 0.02, -1).add(_wail(r, 14, 7.8), 0.03, -3)
    m.add(decay(_twister(r, 8.5, -4), 2.6, 1.0), 0.1, -3).add(decay(rumble(r, 9.5, 26, 170), 2.6, 1.0), 0, -4)
    return m.add(_chordhit(r, "glass", (14, 19, 26), 3.6, 0.14), 0.9, -11).done("valley", -8, 1.8, 3.0)


@sfx("sfx_hurricane_eye_impact", 3, lvl="impact_default")
def _(r, i):
    return strike(r, norm(Mix(3).add(gust(r, 1.0, 2.0)).add(ice_shatter(r, 0.9, 2.2), 0.01, -2).x), 0.6, "valley", 3.2)


# =================================================================== canalización, Vórtice y movimiento
@bed("amb_autocast_crackle_loop", 6)
def _(r, d):
    return norm(hp(bolt_bed(r, d), 350) + hp(norm(fire_bed(r, d)), 500) * 0.5 + norm(tremolo(choir(r, 0, d), 7, 0.5)) * 0.15)


@sfx("sfx_autocast_start", 1, 3)
def _(r, i):
    return Mix(1.4).add(zap(r, True, 0.6), 0, 0).add(arc_bloom(r, 0.4, 1.1), 0.12, -4).add(play(r, "chime", 19, 0.9), 0.16, -9).done("plate", -14, 1.2, 0.4)


@sfx("sfx_autocast_pulse", 3, 2)
def _(r, i):
    m = Mix(0.45).add(sub(150 + 12 * i, 62, 0.35, 0.03, 0.07), 0, 0).add(decay(src("oga/electric-1", r.uniform(0, 4.5), 0.2, 4), 0.03), 0, -8)
    return m.add(hit(pick(r, AIR), 2, 0.25), 0, -9).done("room", -16, 1.1, 0.1)


@bed("amb_vortex_loop", 9)
def _(r, d):  # corriente grave que gira: suena mucho rato, así que nada de cristalitos encima
    return norm(lp(fit(_twister(r, d, -5), d), 900) + lp(choir(r, -12, d, True), 600) * 0.45)


@sfx("sfx_vortex_awaken", 1)
def _(r, i):
    m = Mix(5.4).add(swell(_twister(r, 1.6, 2), 1.6), 0, -1).add(_twister(r, 3.6) * np.linspace(1, 0, int(3.6 * SR))[:, None], 1.5, -3).add(boom(r, 0.7), 1.5, -3)
    m.add(_chordhit(r, "horn", (-12, -5, 0, 4), 3.0, 0.03), 1.5, -4).add(_chordhit(r, "bell", (12, 16, 19), 3.0, 0.08), 1.55, -7)
    return m.add(arc_bloom(r, 1.0, 3.0), 1.5, -5).done("hall", -10, 1.3, 1.5)


@sfx("sfx_step_grass", 4, 3)
def _(r, i):
    m = Mix(0.45).add(hit(f"hit/footstep_grass_00{(i + int(r.integers(2))) % 5}", r.uniform(-3, 1)), 0, 0).add(decay(src("oga/leaves-1", r.uniform(0, 0.4), 0.3, r.uniform(-3, 3)), 0.06), 0.01, -8)
    return m.add(hit(f"rpg/footstep0{int(r.integers(10))}", -4), 0, -9).done("room", -22, 1, 0.1)


@sfx("sfx_jump", 1, 4)
def _(r, i):
    m = Mix(0.6).add(hit(f"rpg/cloth{int(r.integers(1, 5))}", r.uniform(-3, 2)), 0, -1).add(hit(pick(r, AIR), -5, 0.3), 0.02, -5)
    return m.add(hit("hit/footstep_grass_002", -3), 0, -3).done("room", -22, 1, 0.15)


@sfx("sfx_land", 1, 4)
def _(r, i):
    m = Mix(0.7).add(hit(f"hit/footstep_grass_00{int(r.integers(5))}", -5), 0, 0).add(hit(pick(r, PUNCH[5:]), -4), 0, -3)
    return m.add(hit(f"rpg/cloth{int(r.integers(1, 5))}", -2), 0.02, -8).done("room", -20, 1.1, 0.15)


@sfx("sfx_double_jump", 1, 4)
def _(r, i):
    a = pick(r, (12, 7, 9))
    m = Mix(1.4).add(bend(gust(r, 0.6, 1.0), -4, 5), 0, 0).add(play(r, "chime", a, 0.9), 0.02, -7).add(play(r, "chime", a + 7, 1.0), 0.1, -7)
    return m.add(sub(70, 150, 0.35, 0.1, 0.12), 0, -5).done("plate", -13, 1.1, 0.4)


@bed("amb_levitate_loop", 6)
def _(r, d):
    return norm(wind_bed(r, d) + tremolo(arc_bed(r, d, 0), 5, 0.35) * 0.7)


@sfx("sfx_levitate_empty", 1, 2)
def _(r, i):
    m = Mix(1.3)
    for j in range(3):
        m.add(decay(hit(pick(r, AIR), -3 - 4 * j), 0.12), 0.19 * j, -2 * j).add(decay(hit("oga/hiss-1", -9 - 2 * j), 0.07), 0.19 * j, -8)
    return m.add(bend(play(r, "choir", 7, 0.9), 0, -9), 0, -8).done("room", -14, 1.1, 0.3)


@sfx("sfx_telekinesis", 1, 4)
def _(r, i):
    m = Mix(0.8).add(bend(tuned(f"sci/forceField_00{int(r.integers(5))}", 0), -7, 5)[: int(0.4 * SR)], 0, -2).add(hit(pick(r, AIR), 1, 0.35), 0, -4)
    return m.add(modal(hz(19 + pick(r, PENTA)), 0.5, dec=0.1, r=r), 0.05, -10).done("plate", -15, 1, 0.2)


# =================================================================== el Cristal Madre
@sfx("sfx_crystal_hit", 10, 2)
def _(r, i):
    """El "tink", la firma del juego: vaso y campana reales afinados en la pentatónica."""
    n = (0, 2, 4, 7, 9, 12, 14, 16, 19, 21)[i] + 7
    m = Mix(2.4).add(tuned(GLASS_BIG[i % 5], n), 0, -3).add(modal(hz(n), 2.1, ((1, 1, 1), (2.76, 0.45, 0.55), (5.4, 0.2, 0.3), (8.9, 0.1, 0.12)), 0.55, r), 0, -1)
    m.add(tuned("bb/170-cup-clink", n + 12, 0.45), 0, -9).add(hit(pick(r, GLASS), r.uniform(0, 5)), 0, -9)
    return m.add(sub(170, 80, 0.25, 0.03, 0.06), 0, -8).done("sky", -13, 1.0, 0.8)


@sfx("sfx_resonant_hit", 1, 3)
def _(r, i):
    m = Mix(3.1).add(_chordhit(r, "bell", pick(r, ((0, 7, 16), (-5, 4, 12), (0, 12, 19))), 2.6, 0.015), 0, -1).add(ice_shatter(r, 0.7, 1.8), 0, -4)
    return m.add(boom(r, 0.6, 2.0), 0, -2).add(arc_bloom(r, 0.7, 2.0), 0, -7).done("hall", -10, 1.4, 1.0)


@sfx("sfx_streak_chime", 1, 3)
def _(r, i):
    tune = ((0, 4, 7, 12), (4, 7, 12, 16), (0, 7, 12, 14))[int(r.integers(3))]
    m = Mix(2.6)
    for j, n in enumerate(tune):
        m.add(play(r, "chime", n + 12, 1.6), 0.055 * j, -3, 0.4 * (-1) ** j)
    return m.add(src("kit/shimmer-medium-sparkle"), 0.15, -9).done("sky", -10, 1, 0.9)


@sfx("sfx_crystal_surge", 1, 2)
def _(r, i):
    m = Mix(6.2).add(gather(r, _chordhit(r, "bell", (0, 7), 0.8), 0.1), 0, -7).add(boom(r, 1.0, 3.4), 0.08, 0).add(ice_shatter(r, 1.0, 3.0), 0.08, -3)
    m.add(_chordhit(r, "horn", (-24, -12, -5, 0), 3.6, 0.03), 0.09, -4).add(_chordhit(r, "bell", (0, 7, 12, 16, 19), 4.0, 0.06), 0.13, -7)
    return m.add(decay(rumble(r, 5), 1.6, 0.5), 0.08, -5).add(choir(r, 7, 4.0) * np.linspace(1, 0, int(4 * SR))[:, None], 0.1, -9).done("valley", -10, 1.5, 1.6)


@bed("amb_crystal_hum_loop", 12, 1.5, mono=True)
def _(r, d):
    return norm(norm(fit(tile(src("sp/ambi_glass_hum"), d, 2.0), d)) + glass_tone(r, 7, d) * 0.35 * wobble(r, d, 0.5, 0.2) + choir(r, -12, d, True) * 0.6)


@sfx("sfx_shard_break", 3, 3)
def _(r, i):
    return Mix(1.4).add(ice_shatter(r, 0.3, 1.1), 0, 0).add(hit(pick(r, GLASS_BIG), 1), 0, -3).done("hall", -18, 1.1, 0.3)


@sfx("sfx_shard_clink", 4, 3, mono=True)
def _(r, i):
    n = (12, 16, 19, 24)[i]
    m = Mix(0.95).add(tuned(pick(r, GLASS_BIG[:5]), n), 0, -1).add(modal(hz(n + 12), 0.7, dec=0.12, r=r), 0, -8).add(hit(pick(r, GLASS[:10]), 3), r.uniform(0.05, 0.1), -10)
    return m.done("room", -17, 1.7, 0.2)


@sfx("sfx_shard_pickup", 2, 6)
def _(r, i):  # se oye cientos de veces: un soplo grave y apagado, sin notas agudas ni eco largo
    k = r.uniform(-1.5, 1.5)
    m = Mix(0.6).add(fade(lp(bend(src(pick(r, AIR), 0, None, -7 + k), -3, 2), 1300), 0.03, 0.1), 0, -3)
    m.add(sub(hz(-12) * 1.25, hz((-12, -17)[i]), 0.3, 0.05, 0.09), 0.07, -4)
    return m.add(hit("kit/pop-small-in", -9 + k), 0.06, -11, hi=1200).done("room", -20, 1.1, 0.15)


@sfx("sfx_arc_crackle", 3, 3, mono=True)
def _(r, i):
    m = Mix(0.55)
    for _ in range(3):
        m.add(decay(src("oga/electric-1", r.uniform(0, 4.6), 0.14, r.uniform(-2, 7)), 0.035), r.uniform(0, 0.2), -r.uniform(0, 5))
    return m.add(hit("oga/whip-1", 5, 0.15), 0, -8).done("room", -18, 1.2, 0.1)


@sfx("sfx_vein_chime", 5, 2)
def _(r, i):
    n = (0, 2, 4, 7, 9)[i]
    m = Mix(3.5).add(play(r, "warmbell", n, 3.0), 0, -1).add(play(r, "bell", n + 12, 2.6), 0.01, -6).add(choir(r, n + 12, 2.6) * np.linspace(1, 0, int(2.6 * SR))[:, None], 0, -10)
    return m.add(tuned("sp/ambi_piano", n - 24), 0, -9).done("sky", -9, 1, 1.2)


@sfx("sfx_facet_break", 2, 2)
def _(r, i):
    m = Mix(4.2).add(boom(r, 0.8, 2.6), 0, -1).add(ice_shatter(r, 1.0, 2.4), 0, -2)
    for j in range(6):
        m.add(hit(pick(r, ICE), r.uniform(-7, -1), 0.7), 0.12 + 0.13 * j + r.uniform(0, 0.05), -5 - j, 0.6 * (-1) ** j)
    return m.add(fade(stone_bed(r, 2.4), 0.3, 1.2), 0.7, -8).done("valley", -13, 1.5, 1.2)


@sfx("sfx_facet_crash", 1, 3)
def _(r, i):
    m = Mix(3.8).add(boom(r, 0.9, 2.4), 0, 0).add(rock_slam(r, 0.9, 2.0), 0, -3)
    for j in range(3):
        m.add(ice_shatter(r, 1.0 - 0.2 * j, 2.4), 0.02 + 0.16 * j, -2 - 3 * j, 0.5 * (j - 1))
    return m.add(debris(r, 3.2, 30), 0.2, -7).done("valley", -13, 1.5, 1.0)


# =================================================================== Pilón, trituradora y Lágrimas
@sfx("sfx_mana_drop", 3, 3)
def _(r, i):
    n = (7, 12, 16)[i]
    m = Mix(1.8).add(rate(hit(f"oga/bubbles-{pick(r, (2, 3, 5))}"), -2 + 3 * i), 0, -4).add(play(r, "warmbell", n, 1.4), 0.03, -2).add(src("kit/props-drip", 0.3, None, 2 * i), 0, -8)
    return m.add(fade(choir(r, n, 1.0), 0.05, 0.6), 0.03, -12).done("cave", -11, 1, 0.6)


@bed("amb_pylon_hum_loop", 12, 1.5, mono=True)
def _(r, d):
    return norm(arc_bed(r, d, -12) + norm(tile(src("sci/spaceEngineLow_002"), d)) * 0.3 + norm(fit(stretch(src("sp/ambi_haunted_hum"), d / 9.7 + 0.2, 0.5), d)) * 0.4)


@sfx("sfx_pylon_milestone", 1)
def _(r, i):
    m = Mix(5.6).add(gather(r, choir(r, 12, 1.0), 0.5), 0, -8).add(boom(r, 0.7), 0.5, -3).add(_chordhit(r, "horn", (-12, -5, 0, 4, 7), 3.4, 0.05), 0.5, -2)
    for j, n in enumerate((0, 4, 7, 12, 16, 19)):
        m.add(play(r, "bell", n + 12, 2.2), 0.6 + 0.09 * j, -8, 0.4 * (-1) ** j)
    return m.add(choir(r, 12, 4.0) * np.linspace(1, 0, int(4 * SR))[:, None], 0.5, -8).done("hall", -9, 1.2, 1.6)


@sfx("sfx_pylon_charge", 1, 3)
def _(r, i):
    m = Mix(1.0).add(gather(r, bolt_crack(r, 0.8, 1.0), 0.9), 0, -2).add(swell(bend(arc_bed(r, 1.4, 0), -8, 9))[: int(0.9 * SR)], 0, 0).add(zap(r, True, 0.85), 0, -7)
    return m.done(None, 0, 1.3, 0.05)


@sfx("sfx_pylon_bolt", 2, 2)
def _(r, i):
    m = Mix(3.4).add(_thunder(r, 0.9, 3.0), 0, 0).add(arc_bloom(r, 1.0, 2.4, -5), 0, -4).add(play(r, "horn", -12, 1.8), 0, -7)
    return m.done("valley", -14, 1.6, 1.0)


@sfx("sfx_pylon_ascend", 1)
def _(r, i):
    m = Mix(6.4).add(swell(arc_bed(r, 2.2, 0), 1.5), 0, -3).add(swell(bend(_twister(r, 2.8), -5, 7)[: int(2.2 * SR)], 1.6), 0, -4)
    for j, n in enumerate((-12, -5, 0, 4, 7, 12)):
        m.add(play(r, "bone", n, 1.0), 0.3 * j, -8 + j).add(drum(r, j), 0.3 * j, -11 + j)
    return m.add(boom(r, 1.0), 2.1, -1).add(_chordhit(r, "horn", (-12, 0, 4, 7, 12), 3.6, 0.02), 2.1, -2).add(_chordhit(r, "bell", (12, 16, 19, 24), 3.5, 0.06), 2.12, -8).add(choir(r, 12, 3.8) * np.linspace(1, 0, int(3.8 * SR))[:, None], 2.1, -7).done("valley", -10, 1.4, 1.6)


# =================================================================== el Tragón
# Come, digiere y suelta maná. Un ruido por tamaño de cristal, cada vez más gordo y más tonto.
# La voz del Tragón: un hámster enorme. Todo sale de un gatito (oga/cat-1) subido de tono: "iiip".
def _eek(r, k, dur, a=-2.0, b=3.0):
    """Chillidito de `dur` s que se desliza de `a` a `b` semitonos; `k`, lo agudo (0 = hámster gordo)."""
    ratio = 2 ** ((k + 5 + (a + b) / 2) / 12)
    x = src("oga/cat-1", r.uniform(0.16, 0.3), min(0.55, dur * ratio + 0.03), k + 5)
    return fade(lp(bend(x, a, b), 6500), 0.012, min(0.09, dur / 2))


def _nibble(r, n, rate, k, slow=1.0):
    """Roer: `n` mordisquitos rápidos; con `slow` > 1 se va frenando porque ya no le cabe más."""
    m, t = Mix(n / rate * slow + 0.3), 0.0
    for j in range(n):
        x = hit(f"oga/eat-{pick(r, (2, 4))}", k + r.uniform(-1.5, 1.5) + (2 if j % 2 else 0), 0.09)
        m.add(decay(x, 0.03, 0.02), t, r.uniform(-3, 0)).add(decay(hit(pick(r, ICE), k + 4, 0.1), 0.02), t, -11)
        t += (1 + (slow - 1) * 2 * j / n) / rate * r.uniform(0.92, 1.08)
    return m.x


def _gulp(r, k):
    """Glup: el bocado baja y hace pop."""
    m = Mix(0.5).add(bend(hit("oga/drink-4", 3 + k), 2, -4), 0, 0)
    return m.add(bend(hit("kit/pop-medium-bubble", k), -3, 5), 0.1, -3).x


@sfx("sfx_glutton_eat_splinter", 1, 4, mono=True)
def _(r, i):  # ñic
    m = Mix(0.3).add(_nibble(r, 1, 18, 8), 0, -2).add(hit("kit/pop-small-bubble", r.uniform(3, 8)), 0.05, -3)
    return m.add(_eek(r, 9 + r.uniform(-1, 2), 0.09, 0, 4), 0.05, -7).done("room", -20, 1.2, 0.1)


@sfx("sfx_glutton_eat_shard", 1, 4, mono=True)
def _(r, i):  # ñic-ñic-ñic, glup
    m = Mix(0.55).add(_nibble(r, 3, 17, 6 + r.uniform(-1, 1)), 0, 0)
    return m.add(_gulp(r, 5 + r.uniform(-1, 2)), 0.18, -4).done("room", -18, 1.3, 0.12)


@sfx("sfx_glutton_eat_chunk", 1, 4, mono=True)
def _(r, i):  # roe deprisa, "¡mm!" y glup
    k = r.uniform(-1, 1.5)
    m = Mix(0.95).add(_nibble(r, 6, 17, 4 + k), 0, 0).add(_eek(r, 5 + k, 0.16, -1, 3), 0.36, -4)
    return m.add(_gulp(r, 2 + k), 0.52, -1).done("room", -17, 1.4, 0.18)


@sfx("sfx_glutton_eat_resonant", 1, 3, mono=True)
def _(r, i):  # le resuena en los mofletes: campanitas y un hipo
    m = Mix(1.6).add(_nibble(r, 4, 17, 6), 0, -1).add(_gulp(r, 3), 0.24, -2)
    for j, n in enumerate((12, 16, 19, 24)):
        m.add(play(r, "chime", n, 1.1), 0.18 + 0.07 * j, -8 + j)
    return m.add(_eek(r, 10 + r.uniform(-1, 1), 0.1, -4, 7), 0.68, -3).done("hall", -15, 1.2, 0.45)


@sfx("sfx_glutton_eat_block", 1, 4, mono=True)
def _(r, i):  # ¡pop! al moflete, roe con la boca llena, "mmmm" y GLUP
    k = r.uniform(-1, 1)
    m = Mix(1.5).add(hit("kit/pop-large-in", -1 + k), 0, 0).add(sub(170, 80, 0.2, 0.03, 0.07), 0, -5)
    m.add(_nibble(r, 11, 18, 0 + k, 1.2), 0.1, 0, hi=5500)
    m.add(tremolo(_eek(r, -1 + k, 0.4, -2, 3), 18, 0.5, r), 0.42, -3, hi=2600)
    return m.add(_gulp(r, -4 + k), 0.9, 2).done("room", -14, 1.5, 0.3)


@sfx("sfx_glutton_eat_boulder", 1, 3, mono=True)
def _(r, i):  # no le cabe: se estira, ¡POP!, roe sin parar, traga con esfuerzo y suspira contento
    k = r.uniform(-0.8, 0.8)
    m = Mix(2.6).add(src("bb/091-slide-whistle", 0.1, 0.5, -3 + k), 0, -9).add(_eek(r, 2 + k, 0.24, -3, 5), 0.02, -5)
    m.add(hit("kit/pop-large-in", -5 + k), 0.24, 1).add(sub(130, 48, 0.4, 0.05, 0.14, 1.4), 0.24, -1)
    m.add(_nibble(r, 17, 19, -2 + k, 1.25), 0.36, 0, hi=5000)
    m.add(tremolo(_eek(r, -3 + k, 0.5, 2, -1), 20, 0.6, r), 0.7, -3, hi=2200)
    m.add(src("bb/092-slide-whistle", 0.1, 0.5, -5 + k), 1.42, -8).add(_gulp(r, -8 + k), 1.62, 3)
    return m.add(_eek(r, 4 + k, 0.34, 4, -2), 2.0, -4).done("hall", -15, 1.6, 0.5)


@sfx("sfx_glutton_open", 1, 4, mono=True)
def _(r, i):  # ¡iip, iiip!
    k = r.uniform(-1, 1.5)
    m = Mix(0.75).add(hit("kit/pop-small-bubble", 2 + k), 0, -8).add(_eek(r, 3 + k, 0.12, -1, 3), 0.02, -2)
    return m.add(_eek(r, 5 + k, 0.24, -3, 4), 0.2, 0).done("room", -17, 1.2, 0.2)


def _big_burp(r, i):
    """El eructo de una bolsa bien llena: varios encadenados, cada vez más graves, que hacen temblar el
    pecho, y las montañas lo devuelven."""
    k = (-3, -7)[i] + r.uniform(-0.8, 0.8)
    n, dur = (3, 5)[i], (2.6, 3.8)[i]
    m = Mix(dur)
    for j in range(n):
        x = bend(src("sp/misc_burp", 0, None, k - 0.8 * j), 1.0, -3.0)
        m.add(tremolo(x, 21 - 2 * j, 0.45, r), 0.3 * j, 0 - 0.6 * j, hi=5200)
        m.add(bend(src("sp/misc_burp", 0, None, k - 7 - j), 0.5, -2.0), 0.3 * j + 0.03, -5, hi=1400)
    m.add(sub(88, 40, 0.34 * n + 0.3, 0.3, 0.34 * n, 1.8), 0.02, -7)
    m.add(hit("kit/pop-large-out", k - 3), 0, -3)
    for j in range(3):
        m.add(_eek(r, 7 - j + r.uniform(-0.5, 0.5), 0.11, 3, -1), 0.36 * n + 0.5 + 0.15 * j, -9 - j)
    return m.done("valley", (-15, -12)[i], (1.6, 2.0)[i], 0.7)


@sfx("sfx_glutton_burp", 5, 3, mono=True)
def _(r, i):  # eructito de peluche; cuanto más ha comido, más largo, y se le escapa una risita
    if i > 2:
        return _big_burp(r, i - 3)
    k = (10, 6, 2)[i] + r.uniform(-1, 1)
    m = Mix((0.6, 1.1, 2.1)[i]).add(bend(src("sp/misc_burp", 0, None, k), 1.5, -2.5), 0.02, 0, hi=4500)
    m.add(hit("kit/pop-large-out", k - 2), 0, -6)
    t = (0.3, 0.42, 0.75)[i]
    for j in range((1, 2, 4)[i]):
        m.add(_eek(r, 8 - j + r.uniform(-0.5, 0.5), 0.1, 3, -1), t + 0.14 * j, -5 - j)
    if i == 2:
        for j in range(3):
            m.add(play(r, "chime", 19 + pick(r, PENTA), 0.9), 0.8 + 0.12 * j, -13)
    return m.done(("room", "room", "hall")[i], (-18, -16, -13)[i], 1.3, (0.12, 0.2, 0.5)[i])


@sfx("sfx_glutton_gulp", 2, 3, mono=True)
def _(r, i):  # aprieta los mofletes ("mmm"), GLUP gordo y el bulto cae en la panza: blup
    k = (1, -4)[i] + r.uniform(-1, 1)
    m = Mix((0.9, 1.3)[i]).add(tremolo(_eek(r, k, 0.24, -2, 1), 20, 0.5, r), 0, -7, hi=2000)
    m.add(_gulp(r, k - 1), 0.08, 1).add(hit("kit/pop-large-in", k - 3), 0.14, -4)
    m.add(bend(hit("kit/pop-large-out", k - 6), 3, -5), 0.4, -1).add(sub(150, 62, 0.3, 0.02, 0.1), 0.42, (-9, -4)[i])
    return m.add(hit("oga/bubbles-1", k - 3, 0.4), 0.46, -11, hi=1800).done("room", (-15, -13)[i], 1.4, 0.2)


@sfx("sfx_glutton_happy", 1, 4, mono=True)
def _(r, i):  # risita de contento: "ii-ii-iiip"
    k = r.uniform(-1, 1)
    m = Mix(1.0)
    for j, (n, d) in enumerate(((3, 0.1), (5, 0.1), (4, 0.24))):
        m.add(_eek(r, n + k, d, -1, 3), 0.13 * j, -3 + j)
    return m.done("room", -17, 1.2, 0.2)


@sfx("sfx_glutton_land", 1, 3, mono=True)
def _(r, i):  # culetazo blandito: pof
    k = r.uniform(-1, 1)
    m = Mix(0.7).add(sub(115, 48, 0.3, 0.02, 0.1, 1.2), 0, 0).add(hit("kit/pop-large-in", -9 + k), 0, -4, hi=1500)
    return m.add(hit(f"oga/squish-{pick(r, (1, 4, 5))}", -3 + k), 0.02, -9).done("room", -16, 1.3, 0.2)


@sfx("sfx_glutton_squirt", 3, 4, mono=True)
def _(r, i):  # el maná sale por la ventosa: plip, plup y chorrito de burbujas
    m = Mix((0.35, 0.5, 0.85)[i])
    for j in range((1, 3, 7)[i]):
        k = (7, 4, 1)[i] + 1.5 * j + r.uniform(-1, 1)
        m.add(bend(hit(f"kit/pop-{pick(r, ('small', 'medium'))}-bubble", k), -3, 5), 0.065 * j * r.uniform(0.9, 1.1), -j * 0.8)
    m.add(hit("bb/160-water-pour", (8, 5, 2)[i], (0.14, 0.25, 0.5)[i]), 0.02, -7)
    return m.add(hit(f"oga/squish-{pick(r, (1, 4, 5))}", (9, 6, 2)[i]), 0, -7).done("room", -17, 1.3, 0.12)


@bed("amb_glutton_belly_loop", 5, 0.6, mono=True)
def _(r, d):  # tripitas: burbujeo suave y algún "glu"
    m = Mix(d).add(tile(src("oga/bubbles-1", 0.2, 4.1, -2), d), 0, -2, hi=2600)
    for j in range(5):
        at = 0.35 + 0.9 * j + r.uniform(-0.15, 0.15)
        m.add(bend(hit("kit/pop-medium-bubble", r.uniform(-5, 2)), -2, 4), at, -8, hi=2000)
    return m.x


@sfx("sfx_tear_beat", 2, 2, mono=True)
def _(r, i):
    m = Mix(1.7).add(hit("oga/heartbeat-2", -4 + i), 0, 0).add(sub(75, 42, 0.4, 0.05, 0.12), 0.24, -3)
    return m.add(play(r, "warmbell", 9 - 5 * i, 1.2), 0.24, -10).done("cave", -12, 1.2, 0.5)


@sfx("sfx_tear_drop", 1)
def _(r, i):
    m = Mix(4.4).add(src("kit/props-drip", 0.3, None, -5), 0, -3).add(_chordhit(r, "glass", (9, 16, 21), 3.2, 0.12), 0.1, -3)
    return m.add(play(r, "violin", 9, 3.0), 0.1, -7).add(choir(r, 9, 3.4), 0.1, -8).add(boom(r, 0.4), 0.1, -7).done("sky", -7, 1.1, 1.6)


@sfx("sfx_tear_pickup", 1)
def _(r, i):
    m = Mix(5.0).add(gather(r, _chordhit(r, "glass", (9, 16), 0.8), 0.22), 0, -6)
    for j, n in enumerate((-3, 4, 9, 12, 16)):
        m.add(play(r, "violin", n, 3.4), 0.2 + 0.05 * j, -5 - j, 0.3 * (-1) ** j)
        m.add(play(r, "bell", n + 12, 2.4), 0.2 + 0.1 * j, -8, -0.3 * (-1) ** j)
    return m.add(boom(r, 0.6), 0.2, -4).add(choir(r, 9, 3.6) * np.linspace(1, 0, int(3.6 * SR))[:, None], 0.2, -6).done("sky", -8, 1.2, 1.6)


@sfx("sfx_tear_spend", 1, 2)
def _(r, i):
    m = Mix(3.9).add(ice_shatter(r, 0.4, 1.2), 0, -7).add(arc_bloom(r, 1.0, 2.8, -3), 0.03, -2).add(_chordhit(r, "bell", (-3, 4, 9, 16), 3.0, 0.09), 0.03, -4)
    return m.add(play(r, "cello", -15, 2.4), 0.03, -7).done("sky", -9, 1.2, 1.2)


# =================================================================== menús, guía y Grimorio
@sfx("sfx_ui_tick", 1, 5)
def _(r, i):
    m = Mix(0.2).add(hit(pick(r, ("kit/foley-wood-touch", "itf/tick_002", "kit/click-tap-soft", "itf/select_001")), r.uniform(-1, 2)), 0, 0)
    return m.add(modal(hz(31 + r.uniform(-0.3, 0.3)), 0.12, dec=0.02, r=r), 0, -12).done("room", -24, 1, 0.05)


@sfx("sfx_ui_deny", 1, 3)
def _(r, i):
    m = Mix(0.6).add(hit("hit/impactWood_heavy_001", -5), 0, -2).add(play(r, "piano", -14, 0.5), 0, -4).add(play(r, "piano", -15, 0.5), 0.09, -5).add(hit("hit/impactWood_heavy_003", -7), 0.09, -4)
    return m.done("room", -16, 1.1, 0.2)


@sfx("sfx_book_open", 1, 3)
def _(r, i):
    m = Mix(1.5).add(hit("rpg/bookOpen", r.uniform(-2, 0)), 0, 0).add(src(f"oga/page_turn-{pick(r, (1, 2, 4))}", 0, None, r.uniform(-2, 1)), 0.2, -3)
    return m.add(src("kit/shimmer-short-soft"), 0.25, -12).done("room", -15, 1, 0.4)


@sfx("sfx_book_close", 1, 3)
def _(r, i):
    m = Mix(1.4).add(src(f"rpg/bookFlip{int(r.integers(1, 4))}"), 0, -4).add(hit("rpg/bookClose", -3), 0.24, 0).add(hit(pick(r, PUNCH[5:]), -3), 0.25, -8)
    return m.done("room", -15, 1.1, 0.4)


@sfx("sfx_upgrade_buy", 1, 4)
def _(r, i):
    a = ((0, 7, 12), (4, 12, 16), (7, 12, 19), (0, 4, 12))[int(r.integers(4))]
    m = Mix(2.0).add(hit("rpg/handleCoins2", 2), 0, -12)
    for j, n in enumerate(a):
        m.add(play(r, "warmbell", n + 12, 1.5), 0.06 * j, -3, 0.3 * (j - 1)).add(play(r, "piano", n, 1.4), 0.06 * j, -8)
    return m.add(src("kit/shimmer-medium-sparkle"), 0.1, -10).add(sub(100, 55, 0.4, 0.05, 0.1), 0, -6).done("hall", -12, 1, 0.6)


@sfx("sfx_bag_full", 1, 3)
def _(r, i):
    m = Mix(1.2).add(hit("rpg/dropLeather", -2), 0, -1).add(hit("rpg/handleSmallLeather2"), 0.05, -6).add(hit(pick(r, GLASS_BIG), -2), 0.02, -7)
    return m.add(play(r, "piano", -5, 0.8), 0.03, -6).add(play(r, "piano", -8, 0.9), 0.16, -6).done("room", -14, 1.1, 0.4)


@sfx("sfx_guide_arrive", 1, 2)
def _(r, i):
    m = Mix(1.8).add(play(r, "chime", 12, 1.4), 0, -2).add(play(r, "chime", 19, 1.4), 0.1, -3).add(play(r, "chime", 24, 1.3), 0.2, -5)
    return m.done("sky", -11, 1, 0.7)


@sfx("sfx_guide_new", 1, 3)
def _(r, i):
    a = pick(r, ((7, 12, 16), (4, 7, 14), (7, 14, 19)))
    m = Mix(2.3)
    for j, n in enumerate(a):
        m.add(play(r, "warmbell", n + 12, 1.7), 0.12 * j, -3 - j).add(play(r, "piano", n, 1.5), 0.12 * j, -8)
    return m.done("hall", -11, 1, 0.8)


@sfx("sfx_sky_open", 1)
def _(r, i):
    m = Mix(5.4).add(swell(bend(wind_bed(r, 1.6), -5, 5)[: int(1.2 * SR)], 1.5), 0, -7).add(arc_bloom(r, 0.9, 3.4), 0.9, -3).add(boom(r, 0.4), 0.95, -7)
    return m.add(_starfall(r, 3.0), 0.9, -8).add(_chordhit(r, "violin", (0, 7, 14, 16), 3.6, 0.04), 0.9, -7).done("sky", -8, 1, 1.8)


@sfx("sfx_sky_close", 1, 2)
def _(r, i):
    m = Mix(2.0).add(gather(r, _chordhit(r, "chime", (12, 19, 28), 0.9), 0.3), 0, -4).add(gust(r, 0.4, 1.0), 0.15, -5).add(play(r, "warmbell", 0, 1.2), 0.27, -7)
    return m.done("sky", -13, 1, 0.6)


@sfx("sfx_sky_turn", 1, 4)
def _(r, i):
    m = Mix(1.8).add(gust(r, 0.3, 1.2), 0, -3)
    for j in range(3):
        m.add(play(r, "chime", 24 + pick(r, PENTA), 0.9), 0.1 + 0.11 * j, -11, r.uniform(-0.8, 0.8))
    return m.done("sky", -12, 1, 0.6)


@sfx("sfx_sky_wake", 1, 3)
def _(r, i):  # La: el Grimorio lo lleva a la nota de cada mejora
    m = Mix(4.2).add(gather(r, bell(r, 12, 0.7), 0.22), 0, -8).add(play(r, "warmbell", 12, 3.2), 0.2, -1).add(play(r, "bell", 24, 2.6), 0.22, -7).add(play(r, "choir", 12, 3.0), 0.2, -8)
    return m.add(src(pick(r, ("kit/shimmer-long-sparkle", "kit/shimmer-long-bright"))), 0.22, -10).add(sub(110, 55, 0.7, 0.06, 0.2), 0.2, -4).done("sky", -9, 1.1, 1.2)


@bed("amb_sky_loop", 24, 2.5)
def _(r, d):
    m = Mix(d)
    for j, ch in enumerate(((-12, -5, 4), (-15, -3, 4), (-10, -3, 2), (-12, -5, 7))):  # cuatro acordes que se funden
        for k, n in enumerate(ch):
            m.add(fade(norm(stretch(inst(r, "violin" if k else "cello", n, 2.2), 4.2, 0.35, j * 7 + k)), 2.4, 2.4), j * 6.2 - 0.6 * (j > 0), -4 - 2 * k, 0.4 * (k - 1))
    m.add(choir(r, 0, d, True), 0, -9)
    for _ in range(16):
        m.add(play(r, "chime", 24 + pick(r, PENTA) + 12 * int(r.integers(2)), 1.4), r.uniform(1, d - 2), -20 - r.uniform(0, 6), r.uniform(-0.9, 0.9))
    return verb(m.x, "sky", -6)[: len(m.x)]


@sfx("sfx_mirror_open", 1)
def _(r, i):
    m = Mix(3.3).add(glass_tone(r, 12, 2.6) * np.linspace(0.2, 1, int(2.6 * SR))[:, None] ** 0.7, 0, -8).add(arc_bloom(r, 0.7, 2.6), 0.15, -1).add(_chordhit(r, "glass", (0, 7, 14), 2.6, 0.1), 0.15, -4)
    return m.done("sky", -9, 1, 1.2)


@sfx("sfx_mirror_close", 1)
def _(r, i):
    m = Mix(2.4).add(gather(r, arc_bloom(r, 0.6, 1.2), 0.4), 0, -2).add(_chordhit(r, "glass", (14, 7, 0), 1.6, 0.09), 0.2, -4).add(sub(100, 45, 0.5, 0.05, 0.13), 0.38, -5)
    return m.done("sky", -12, 1, 0.8)


@bed("amb_mirror_hum_loop", 8, mono=True)
def _(r, d):
    return norm(glass_tone(r, 0, d) + choir(r, 7, d, True) * 0.7 + glass_tone(r, 12, d) * 0.3 * wobble(r, d, 0.7, 0.1))


# =================================================================== casucha, valle y ambiente
@sfx("sfx_door_open", 1)
def _(r, i):
    m = Mix(2.4).add(hit("rpg/metalLatch", -3), 0, -4).add(src("rpg/creak1", 0, None, -5), 0.18, -2).add(src("rpg/creak3", 0, None, -7), 0.6, -5).add(hit("rpg/doorOpen_1", -4), 0.12, -3)
    return m.add(fade(wind_bed(r, 1.6), 0.6, 0.8), 0.7, -14).done("room", -11, 1.2, 0.6)


@sfx("sfx_wind_gust", 1, 2)
def _(r, i):
    m = Mix(2.8).add(fade(wind_bed(r, 2.6), 0.8, 1.4), 0, 0).add(gust(r, 0.7, 1.6), 0.4, -3).add(fade(src("oga/leaves-4", 0, 2.0), 0.4, 0.8), 0.4, -10)
    return m.done("hall", -16, 1.1, 0.8)


@sfx("sfx_reveal", 1)
def _(r, i):
    """El valle por primera vez: la orquesta se abre."""
    m = Mix(9.4).add(swell(_chordhit(r, "cello", (-24, -12, -5), 2.4), 1.4), 0, -3).add(swell(src("sp/drum_roll", 0, 2.2), 1.6), 0, -9)
    m.add(boom(r, 0.8, 3.0), 2.1, -2).add(_chordhit(r, "horn", (-12, -5, 0, 4, 7), 4.0, 0.02), 2.1, -1).add(_chordhit(r, "violin", (4, 12, 16, 19), 4.5, 0.02), 2.1, -4)
    m.add(_chordhit(r, "horn", (-10, -3, 2, 5), 2.6, 0.02), 4.7, -5).add(_chordhit(r, "horn", (-12, -5, 0, 4, 12), 3.4, 0.02), 6.0, -3).add(_chordhit(r, "violin", (7, 12, 16, 24), 3.4, 0.02), 6.0, -5)
    for j, n in enumerate((12, 16, 19, 24, 28)):
        m.add(play(r, "bell", n, 2.6), 6.0 + 0.09 * j, -10, 0.4 * (-1) ** j)
    return m.done("hall", -8, 1.2, 2.2)


@bed("amb_hut_loop", 18, 2.0, mono=True)
def _(r, d):
    m = Mix(d).add(fire_bed(r, d), 0, -4).add(lp(wind_bed(r, d), 500), 0, -14).add(grains(r, EMBER, d, 6, (-4, 5), (-16, 0), glen=0.08), 0, -6)
    for _ in range(4):
        m.add(src(f"rpg/creak{int(r.integers(1, 4))}", 0, None, -7), r.uniform(1, d - 2), -24)
    return m.done("room", -12, 1, 0.0)


@bed("amb_valley_loop", 36, 3.0)
def _(r, d):
    """Día: brisa en la hierba, hojas y agua lejana (los pájaros los reparte `DayNight`)."""
    m = Mix(d).add(tile(lp(src("oga/wind-4", 0, 15), 900), d, 2.5), 0, -4).add(bp(noise(r, d, 1.1), 300, 3500) * wobble(r, d, 0.35, 0.12), 0, -5)
    m.add(tile(src("oga/forest-1", 0, 15), d, 3.0), 0, -14).add(lp(tile(src("oga/water_flow-3", 0.3, 6), d, 1.5), 1600), 0, -19, -0.6)
    for _ in range(9):
        m.add(fade(src(f"oga/leaves-{int(r.integers(1, 6))}", 0, None, r.uniform(-6, -1)), 0.2, 0.4), r.uniform(0.5, d - 2), -15 - r.uniform(0, 6), r.uniform(-0.9, 0.9))
    return m.x


@bed("amb_night_loop", 30, 3.0)
def _(r, d):
    m = Mix(d).add(tile(src("oga/crickets-1", 0, 12), d, 2.0), 0, -9, 0.4).add(tile(src("oga/crickets-2", 0, 15, -2), d, 2.5), 0, -14, -0.6).add(tile(src("oga/crickets-4", 0, 12), d, 2.0), 0, -12, -0.2)
    m.add(bp(noise(r, d, 1.3), 150, 1500) * wobble(r, d, 0.3, 0.2), 0, -9)
    for _ in range(4):
        m.add(src(f"oga/frog-{pick(r, (1, 2))}", 0, None, -3), r.uniform(1, d - 3), -24, r.uniform(-0.9, 0.9))
    return verb(m.x, "hall", -18)[: len(m.x)]


def _far(r, x, dur, lvl=-7):
    return Mix(dur).add(x, 0.02, 0, lo=300).done("valley", lvl, 1, 0.7)


@sfx("amb_bird_trill", 3, mono=True)
def _(r, i):
    a = (0.0, 1.6, 3.2)[i]
    return _far(r, fade(src("oga/bird-1", a, 1.6, r.uniform(-1, 2)), 0.05, 0.2), 3.0)


@sfx("amb_bird_warble", 3, mono=True)
def _(r, i):
    x = (("oga/bird-2", 0.4, 1.8), ("oga/bird-2", 2.6, 2.0), ("oga/bird-3", 0, None))[i]
    return _far(r, fade(hp(src(*x, r.uniform(-1, 1)), 900), 0.05, 0.25), 3.4)


@sfx("amb_bird_whistle", 3, mono=True)
def _(r, i):
    x = (("oga/bird-5", 0, 1.4), ("oga/bird-5", 1.3, 1.4), ("oga/bird-4", 0, None))[i]
    return _far(r, fade(hp(src(*x, (-7, -5, 1)[i]), 900), 0.05, 0.2), 3.0)


@sfx("amb_dove", 1, 2, mono=True)
def _(r, i):  # arrullo: silbo de tórtola modelado (no hay toma CC0 limpia)
    m = Mix(3.8)
    for a, d, f in ((0.0, 0.28, 470), (0.42, 0.75, 545), (1.35, 0.42, 470), (1.95, 0.42, 465)):
        t = taxis(d)
        g = f * (1 + 0.05 * np.sin(np.pi * t / d)) * r.uniform(0.99, 1.01)
        x = np.sin(2 * np.pi * np.cumsum(g) / SR) + 0.18 * np.sin(4 * np.pi * np.cumsum(g) / SR)
        m.add(st(x * np.sin(np.pi * t / d) ** 0.8 * (1 + 0.25 * np.sin(2 * np.pi * 24 * t))) + bp(noise(r, d), 400, 900) * 0.05, a, 0)
    return m.done("valley", -8, 1, 0.8)


def _hoot(r, notes, breath=0.1):
    """Ululato: soplo real (frasco) sobre un tono redondo que cae."""
    m = Mix(max(a + d for a, d, _ in notes) + 0.3)
    for a, d, f in notes:
        t = taxis(d)
        g = f * (1.03 - 0.06 * t / d) * (1 + 0.006 * np.sin(2 * np.pi * 6 * t))
        ph = 2 * np.pi * np.cumsum(g) / SR
        env = np.clip(t / 0.05, 0, 1) * np.clip((d - t) / 0.12, 0, 1)
        m.add(st((np.sin(ph) + 0.22 * np.sin(2 * ph) + 0.08 * np.sin(3 * ph)) * env) + bp(noise(r, d, 1), f * 0.8, f * 3) * breath * env[:, None], a, 0)
    return norm(m.x)


@sfx("amb_owl", 2, mono=True)
def _(r, i):
    f = (345, 300)[i]
    return _far(r, _hoot(r, ((0, 0.4, f), (0.75, 0.18, f), (1.0, 0.18, f * 1.01), (1.3, 0.75, f * 0.98))), 5.0, -6)


# =================================================================== criaturas que cruzan el cielo
def _song(notes, over=(1, 0.35, 0.16, 0.06)):
    """Canto que resbala de una nota a otra: (inicio, dura, de, a) en semitonos desde La3."""
    m = Mix(max(a + d for a, d, _, _ in notes) + 0.2)
    for a, d, p, q in notes:
        t = taxis(d) / d
        f = hz(p + (q - p) * (t * t * (3 - 2 * t))) * (1 + 0.007 * np.sin(2 * np.pi * 4.5 * d * t) * t)
        ph = 2 * np.pi * np.cumsum(f) / SR
        x = sum(k * np.sin((j + 1) * ph) for j, k in enumerate(over))
        m.add(st(x * np.sin(np.pi * t) ** 0.7), a, 0)
    return norm(m.x)


@sfx("amb_sky_whale", 1, 3, mono=True)
def _(r, i):
    """Ballena: canto larguísimo que baja y vuelve, con un coro grave dentro."""
    a = pick(r, (-12, -9, -14))
    song = _song(((0, 2.0, a, a + 7), (1.7, 2.4, a + 7, a - 5), (4.2, 1.7, a - 5, a + 2)))
    m = Mix(8.5).add(song, 0, 0).add(bend(fade(choir(r, a, 5.0, True), 0.8, 1.6), 1, -3), 0.3, -6)
    m.add(fade(rate(wind_bed(r, 5.0), -5), 1.0, 2.0), 0, -16)
    return m.done("valley", -5, 1, 2.0)


@sfx("amb_sky_dragon", 1, 3, mono=True)
def _(r, i):
    """Dragón de las nubes: un bramido amable, mitad trompa y mitad garganta."""
    a = pick(r, (-12, -10, -7))
    m = Mix(5.5).add(play(r, "horn", a, 2.4), 0, -3).add(play(r, "horn", a + 7, 2.0), 0.5, -6)
    m.add(fade(bend(src("oga/roar-2", 0, None, -3), 3, -4), 0.15, 0.6), 0.05, -9).add(_song(((0.1, 1.6, a + 12, a + 19), (1.5, 1.4, a + 19, a + 12))), 0, -9)
    return m.done("valley", -6, 1, 1.5)


@sfx("amb_sky_manta", 1, 3, mono=True)
def _(r, i):
    """Mantas: silbos cortos que se contestan, como copas frotadas."""
    m = Mix(5.0)
    for k in range(4):
        n = 12 + pick(r, PENTA)
        m.add(_song(((0, r.uniform(0.35, 0.7), n, n + pick(r, (3, 5, -4))),), (1, 0.12)), 0.45 * k + r.uniform(0, 0.15), -2 - 2 * (k % 2))
    m.add(fade(glass_tone(r, 12, 2.6), 0.4, 1.2), 0, -10).add(bend(src(pick(r, AIR), 0, None, -7), 3, -4), 0.1, -12)
    return m.done("valley", -5, 1, 1.4)


@sfx("amb_sky_phoenix", 1, 3, mono=True)
def _(r, i):
    """Fénix: grito limpio que cae, con brasas detrás."""
    a = pick(r, (24, 26, 21))
    m = Mix(4.5).add(_song(((0, 0.32, a - 3, a + 5), (0.27, 1.1, a + 5, a - 5)), (1, 0.4, 0.22, 0.1)), 0, 0)
    m.add(fade(src(f"oga/seagull-{int(r.integers(1, 4))}", 0, None, -4), 0.02, 0.2), 0.05, -11).add(play(r, "bell", a - 12, 1.8), 0.25, -10)
    return m.add(fade(fire_bed(r, 2.2), 0.3, 1.2), 0.1, -13).done("valley", -6, 1, 1.2)


@sfx("amb_sky_jelly", 1, 3, mono=True)
def _(r, i):
    """Medusas de luna: campanitas sueltas y una copa que zumba."""
    m = Mix(5.5).add(fade(glass_tone(r, pick(r, (12, 7)), 3.6), 0.9, 1.8), 0, -8).add(fade(choir(r, 12, 3.4), 1.0, 1.6), 0.1, -10)
    for k in range(5):
        m.add(play(r, "chime", 12 + pick(r, PENTA), 1.6), 0.5 * k + r.uniform(0, 0.25), -5 - r.uniform(0, 5))
    return m.done("valley", -5, 1, 1.5)


@sfx("amb_sky_ship", 1, 3, mono=True)
def _(r, i):
    """Navío volador: dos toques de campana, madera que cruje y lona al viento."""
    m = Mix(6.0)
    for t in (0.0, 0.42):
        m.add(bell(r, 9, 2.6, True), t, -1)
    for k in range(3):
        m.add(hit(f"rpg/creak{int(r.integers(1, 4))}", r.uniform(-7, -3)), 0.7 + 0.9 * k + r.uniform(0, 0.4), -9)
    return m.add(fade(wind_bed(r, 4.5), 0.8, 2.0), 0, -13).done("valley", -7, 1, 1.4)


# =================================================================== familiares
@sfx("sfx_familiar_hoot", 2, 3, mono=True)
def _(r, i):
    f = 440 * 2 ** ((0, -2)[i] / 12) * r.uniform(0.98, 1.03)
    return Mix(1.7).add(_hoot(r, ((0, 0.18, f), (0.26, 0.4, f * 0.94)), 0.14), 0, 0).add(play(r, "chime", 24, 0.9), 0.28, -17).done("plate", -13, 1, 0.5)


@sfx("sfx_familiar_chirp", 3, 3, mono=True)
def _(r, i):
    x = snap(src("oga/bird-4", (0.1, 0.5, 0.9)[i], 0.45, r.uniform(0, 4)))
    return Mix(0.9).add(bend(hp(x, 900), -2, 3), 0, 0).add(play(r, "chime", 28 + (0, 3, 8)[i], 0.6), 0.05, -14).done("plate", -15, 1, 0.3)


@sfx("sfx_familiar_flap", 2, 3, mono=True)
def _(r, i):
    m = Mix(0.7)
    for j in range(2 + i):
        m.add(hit("oga/wing_flap-2", r.uniform(-3, 2)), 0.13 * j, -2 * j).add(hit(f"rpg/cloth{int(r.integers(1, 5))}", 2, 0.12), 0.13 * j, -7)
    return m.done("room", -20, 1, 0.15)


@sfx("sfx_familiar_grab", 1, 4, mono=True)
def _(r, i):
    m = Mix(0.5).add(hit("kit/pop-small-in", r.uniform(-5, -2)), 0, -2, hi=2600).add(hit(pick(r, GLASS[:10]), -4), 0, -11, hi=2800)
    return m.done("room", -19, 1, 0.12)


@sfx("sfx_familiar_cast", 2, 3, mono=True)
def _(r, i):
    m = Mix(1.2).add(zap(r, True, 0.3), 0, -3).add(play(r, "bell", 19 + 5 * i, 0.9), 0.05, -5).add(bend(src(pick(r, AIR), 0, None, 5), 2, -5), 0.04, -5)
    return m.done("plate", -14, 1.1, 0.4)


@sfx("sfx_familiar_summon", 1)
def _(r, i):
    m = Mix(4.0)
    for j, n in enumerate((0, 4, 7, 12, 16, 19)):
        m.add(play(r, "warmbell", n + 12, 1.8), 0.13 * j, -5, 0.4 * (-1) ** j)
    m.add(arc_bloom(r, 0.8, 2.4), 0.7, -5)
    for j in range(5):
        m.add(hit("oga/wing_flap-2", r.uniform(-4, 1)), 1.1 + 0.12 * j, -6)
    return m.add(_hoot(r, ((0, 0.18, 440), (0.26, 0.45, 414)), 0.14), 1.9, -3).done("hall", -11, 1.1, 1.0)


# =================================================================== bichos
@sfx("sfx_critter_squeak", 4, 3, mono=True)
def _(r, i):
    x = (("oga/laugh-2", 0.1, 0.4), ("oga/seagull-4", 0, 0.45), ("oga/cat-2", 0, 0.5), ("oga/dog-4", 0, None))[i]
    x = snap(src(*x, (9, 3, 9, 13)[i] + r.uniform(-1.5, 1.5)))
    m = Mix(0.8).add(bend(x, -2, 5), 0, 0).add(hit("oga/sheep-2", 14, 0.5), 0, -10)
    return m.done("room", -17, 2.0, 0.15)


@sfx("sfx_critter_splorch", 4, 3, mono=True)
def _(r, i):
    m = Mix(1.5).add(hit(pick(r, PUNCH), -4), 0, -3)
    for j in range(3):
        m.add(hit(f"oga/squish-{int(r.integers(1, 6))}", r.uniform(-9, -1)), 0.02 * j, -1 - 2 * j)
    m.add(hit(f"oga/splash-{pick(r, (2, 4, 5))}", r.uniform(-6, -1)), 0.01, -3).add(hit("fsd/chop_food-5", -4), 0, -4).add(sub(220, 60, 0.35, 0.07, 0.1), 0, -4)
    return m.add(grains(r, ["oga/splash-4", "oga/bubbles-3", "oga/squish-5"], 1.0, 9, (0, 9), (-14, -2), lambda t: 1 - t, 0.12), 0.2, -8).done("room", -16, 1.4, 0.3)


@sfx("sfx_critter_boing", 2, 3, mono=True)
def _(r, i):
    a = (("bb/089-boing", 0, 1.1), ("bb/090-boing", 0, 1.1))[i]
    return Mix(1.3).add(bend(src(*a, r.uniform(0, 5)), 2, -1), 0, 0).add(hit(f"oga/spring-{pick(r, (2, 5))}", r.uniform(-3, 2)), 0, -7).done("room", -18, 1.1, 0.3)


@sfx("sfx_critter_kazoo", 3, 2, mono=True)
def _(r, i):
    x = (("bb/091-slide-whistle", 0, None), ("bb/092-slide-whistle", 0, None), ("bb/093-slide-whistle", 0, 1.5))[i]
    x = src(*x, r.uniform(-3, 2))
    return Mix(1.8).add(tremolo(sat(x, 2.5), 26, 0.25, r), 0, 0).add(hit("oga/bicycle_horn-1", 4 + 2 * i), 0.0, -9).done("room", -16, 1.2, 0.3)


@sfx("sfx_critter_inflate", 2, 3, mono=True)
def _(r, i):
    m = Mix(0.42).add(bend(src("oga/plastic-2", 0, 0.3, -4), -3, 10), 0, -3).add(swell(bend(src(f"oga/squish-{2 + i}", 0, 0.45, 2), -5, 11), 0.7), 0, -2)
    t = taxis(0.38)
    y = np.sin(2 * np.pi * np.cumsum(330 * 2 ** (1.5 * t / 0.38) * (1 + 0.03 * np.sin(2 * np.pi * 31 * t))) / SR)
    return m.add(swell(st(np.tanh(2 * y)), 0.6), 0, -8, hi=3500).done("room", -20, 1.2, 0.03)


@sfx("sfx_critter_boink", 2, 3, mono=True)
def _(r, i):
    m = Mix(0.45).add(hit(f"kit/pop-{('medium', 'large')[i]}-bubble", r.uniform(-2, 3)), 0, 0).add(hit("oga/drum-1", 6 + 3 * i, 0.2), 0, -6)
    return m.done("room", -18, 1.1, 0.1)


@sfx("sfx_critter_splat", 2, 4, mono=True)
def _(r, i):
    return Mix(0.5).add(hit(f"oga/squish-{pick(r, (1, 3, 4, 5))}", r.uniform(-4, 4)), 0, 0).add(hit("oga/splash-4", r.uniform(0, 7)), 0, -5).done("room", -18, 1.2, 0.12)


@sfx("sfx_critter_sneeze", 1, 3, mono=True)
def _(r, i):
    m = Mix(1.45).add(swell(bend(src("oga/breath-3", 0.1, 0.85, 7), 0, 5), 1.2), 0, -3).add(hit("oga/breath-2", 9), 0.66, 0).add(hit("oga/spray-1", -1), 0.66, -4)
    return m.add(hit("oga/dog-3", 15, 0.25), 0.65, -5).add(grains(r, ["oga/splash-4"], 0.4, 12, (3, 10), (-14, -4), glen=0.08), 0.71, -9).done("room", -16, 1.2, 0.3)


@sfx("sfx_critter_yawn", 1, 3, mono=True)
def _(r, i):
    return Mix(1.6).add(bend(src("oga/cat-3", 0.1, 1.9, 2 + r.uniform(-1, 2)), 3, -6), 0, 0).add(src("oga/breath-3", 0, 1.4, 4), 0, -9).done("room", -16, 1, 0.4)


@sfx("sfx_critter_giggle", 2, 3, mono=True)
def _(r, i):
    x = src(*(("oga/laugh-2", 0.2, 1.6), ("oga/laugh-1", 0.3, 1.5))[i], (7, 11)[i] + r.uniform(-1, 2))
    return Mix(1.2).add(fade(snap(x), 0.01, 0.2), 0, 0).done("room", -17, 1.1, 0.2)


@sfx("sfx_critter_blep", 1, 4, mono=True)
def _(r, i):
    return Mix(0.35).add(hit("kit/pop-medium-out", r.uniform(-2, 3)), 0, 0).add(hit("oga/squish-5", 5, 0.2), 0.01, -4).done("room", -20, 1.1, 0.08)


@sfx("sfx_critter_flatten", 1, 3, mono=True)
def _(r, i):
    m = Mix(1.4).add(bend(src("bb/092-slide-whistle", 0, 0.6), 5, -9), 0, -4).add(hit("oga/slap-1", -3), 0.5, 0).add(hit("oga/squish-1", -6), 0.5, -2)
    return m.add(hit(pick(r, PUNCH), -3), 0.5, -3).done("room", -15, 1.3, 0.3)


@sfx("sfx_critter_confetti", 2, 3, mono=True)
def _(r, i):
    m = Mix(2.0).add(hit(f"bb/18{1 + i}-party-popper", r.uniform(-2, 2)), 0, 0).add(src("kit/celebration-confetti", 0.1), 0.05, -8)
    for j in range(4):
        m.add(play(r, "chime", 19 + pick(r, PENTA), 0.8), 0.06 + 0.08 * j, -10)
    return m.done("room", -14, 1.1, 0.5)


@sfx("sfx_critter_zap", 1, 3, mono=True)
def _(r, i):
    return Mix(0.75).add(tremolo(src("oga/electric-1", r.uniform(0, 4), 0.6), 28, 0.8), 0, 0).add(tremolo(src("oga/laugh-2", 0.2, 0.7, 6), 28, 0.8), 0, -7).done("room", -18, 1.3, 0.15)


# =================================================================== la horda
# La voz de cada uno: capas (grabación, semitonos, giro del tono al final, dB, retraso). Dos tomas
# distintas de cada; `i` cambia de grabación cuando hay más de una donde elegir.
FOES = {
    "grumo": {  # Trasgo: carcajada de granuja con la nariz tapada.
        "call": ((("oga/laugh-1", "oga/laugh-2"), 4, -3, 0, 0), (("oga/zombie-3",), 7, 2, -7, 0.02)),
        "attack": ((("oga/zombie-4", "oga/zombie-5"), 6, 3, 0, 0), (("oga/dog-3", "oga/dog-1"), 2, 2, -4, 0.0)),
        "hurt": ((("oga/dog-4", "oga/cat-2"), 5, -5, 0, 0), (("oga/slap-1",), 2, 0, -8, 0)),
    },
    "carcoma": {  # Carcomas: chasquidos y siseos de bicho.
        "call": ((("oga/frog-3", "oga/frog-4"), 14, 3, 0, 0), (("oga/frog-4",), 17, 3, -3, 0.09), (("oga/frog-3",), 19, -2, -5, 0.17)),
        "attack": ((("oga/hiss-1", "oga/hiss-3"), 9, 4, 0, 0), (("oga/frog-4",), 12, 0, -2, 0.05)),
        "hurt": ((("oga/hiss-2", "oga/cat-1"), 12, 6, 0, 0), (("oga/squish-1",), 5, 0, -6, 0)),
    },
    "sapo": {  # Sapo: croar de barriga honda.
        "call": ((("oga/frog-1", "oga/frog-2"), -7, -3, 0, 0), (("sp/misc_burp",), -2, -3, -9, 0.05)),
        "attack": ((("oga/frog-2", "oga/frog-1"), -4, 5, 0, 0), (("oga/squish-2",), -3, 6, -4, 0.1)),
        "hurt": ((("oga/frog-3", "oga/frog-4"), -3, -5, 0, 0), (("oga/squish-3",), -4, 0, -6, 0)),
    },
    "ariete": {  # Carnero: balido con mala leche y bufido.
        "call": ((("oga/sheep-1", "oga/sheep-2"), -7, -3, 0, 0), (("oga/breath-2",), -4, 0, -5, 0.5)),
        "attack": ((("oga/sheep-3", "oga/sheep-1"), -9, 4, 0, 0), (("oga/breath-1",), -6, 0, -3, 0)),
        "hurt": ((("oga/sheep-2", "oga/sheep-3"), -4, -4, 0, 0), (("oga/chain-2",), -3, 0, -7, 0)),
    },
    "calabomba": {  # Calabomba: risilla histérica.
        "call": ((("oga/laugh-2",), 6, 4, 0, 0),),
        "attack": ((("oga/laugh-2", "oga/laugh-1"), 9, 8, 0, 0), (("oga/hiss-4", "oga/hiss-2"), 4, 7, -5, 0)),
        "hurt": ((("oga/zombie-5", "oga/zombie-4"), 9, -6, 0, 0),),
    },
    "murcigordo": {  # Murcigordo: chillido y aleteo.
        "call": ((("oga/seagull-4", "oga/cat-1"), 12, -4, 0, 0), (("oga/wing_flap-2",), -4, 0, -5, 0.12)),
        "attack": ((("oga/cat-1", "oga/seagull-4"), 10, -8, 0, 0), (("oga/hiss-1",), 7, -3, -6, 0)),
        "hurt": ((("oga/cat-2", "oga/dog-4"), 14, -5, 0, 0), (("oga/wing_flap-2",), 0, 0, -6, 0)),
    },
    "trol": {  # Trol: gruñido de montaña con resaca.
        "call": ((("oga/zombie-1", "oga/zombie-2"), -9, -3, 0, 0), (("oga/cow-1",), -14, -3, -4, 0.04)),
        "attack": ((("oga/roar-4", "oga/roar-5"), -7, -3, 0, 0), (("oga/zombie-2",), -7, 0, -4, 0)),
        "hurt": ((("oga/zombie-4", "oga/zombie-5"), -11, -4, 0, 0), (("oga/slap-1",), -8, 0, -8, 0)),
    },
    "gelaton": {  # Rey Gelatón: carcajada de gelatina, con sus burbujas.
        "call": ((("oga/laugh-1",), -10, -4, 0, 0), (("oga/roar-2", "oga/roar-1"), -9, -3, -4, 0.1), (("oga/squish-2",), -10, 4, -4, 0), (("oga/bubbles-3",), -8, 5, -5, 0.4)),
        "attack": ((("oga/roar-5", "oga/roar-4"), -9, 5, 0, 0), (("oga/squish-1", "oga/squish-2"), -9, 6, -2, 0.05)),
        "hurt": ((("oga/squish-3", "oga/squish-1"), -9, -4, 0, 0), (("oga/zombie-4",), -10, -4, -3, 0)),
    },
    "caracolosa": {  # Caracolosa: mugido de sirena de barco y piedra que cruje.
        "call": ((("oga/cow-1",), -17, -4, 0, 0), (("oga/roar-1", "oga/roar-2"), -14, -3, -4, 0.05), (("oga/chain-1",), -9, 0, -10, 0.1)),
        "attack": ((("oga/cow-1", "oga/frog-2"), -13, 4, 0, 0), (("oga/chain-3",), -7, 0, -6, 0)),
        "hurt": ((("oga/zombie-5", "oga/frog-3"), -15, -4, 0, 0), (("oga/squish-2",), -8, 0, -4, 0)),
    },
    "dragon": {  # Carbonilla: el rugido grande.
        "call": ((("oga/roar-3", "oga/roar-2"), -9, -5, 0, 0), (("oga/roar-1",), -13, -4, -2, 0.05), (("oga/hiss-4",), -12, -3, -8, 0.6)),
        "attack": ((("oga/roar-4", "oga/roar-5"), -7, 3, 0, 0), (("oga/hiss-3",), -9, 0, -4, 0.05)),
        "hurt": ((("oga/roar-5", "oga/roar-4"), -4, -7, 0, 0), (("oga/zombie-2",), -9, -3, -5, 0)),
    },
    "lobo": {  # Lobo: aullido corto y gruñido de perro grande.
        "call": ((("oga/dog-2", "oga/dog-1"), -6, 5, 0, 0), (("oga/cow-1",), 7, -5, -7, 0.1)),
        "attack": ((("oga/dog-3", "oga/dog-4"), -5, -3, 0, 0), (("oga/roar-2",), 3, -3, -6, 0.0)),
        "hurt": ((("oga/dog-4", "oga/dog-1"), 4, 6, 0, 0), (("oga/slap-1",), 0, 0, -9, 0)),
    },
    "chaman": {  # Chamán: letanía de garganta y huesos que chocan.
        "call": ((("oga/zombie-2", "oga/zombie-1"), 3, 4, 0, 0), (("oga/frog-1",), -9, 3, -6, 0.05), (("oga/chain-1",), 9, 0, -10, 0.2)),
        "attack": ((("oga/zombie-5", "oga/zombie-3"), 2, 6, 0, 0), (("oga/hiss-3",), -3, 5, -5, 0.05)),
        "hurt": ((("oga/zombie-4", "oga/zombie-5"), 3, -4, 0, 0), (("oga/chain-2",), 8, 0, -7, 0)),
    },
    "medusa": {  # Medusa: burbujas y un canto de ballena pequeña.
        "call": ((("oga/seagull-4", "oga/cow-1"), -9, 6, 0, 0), (("oga/bubbles-3",), 3, 4, -3, 0.1)),
        "attack": ((("oga/cat-1", "oga/seagull-4"), -7, 9, 0, 0), (("oga/bubbles-3",), 7, 7, -4, 0.0), (("oga/hiss-4",), 5, 0, -8, 0.1)),
        "hurt": ((("oga/squish-2", "oga/squish-3"), 5, 4, 0, 0), (("oga/seagull-4",), -4, -6, -4, 0)),
    },
    "erizo": {  # Erizo: bufido y chillido de roedor cabezota.
        "call": ((("oga/cat-2", "oga/cat-1"), 3, 3, 0, 0), (("oga/breath-2",), 5, 0, -5, 0.15)),
        "attack": ((("oga/hiss-2", "oga/hiss-3"), 3, -4, 0, 0), (("oga/dog-3",), 7, 3, -3, 0.0)),
        "hurt": ((("oga/cat-2", "oga/dog-4"), 7, -5, 0, 0), (("oga/slap-1",), 3, 0, -8, 0)),
    },
    "golem": {  # Gólem: piedra que se arrastra y un gruñido desde dentro de la montaña.
        "call": ((("oga/roar-1", "oga/roar-2"), -12, -2, 0, 0), (("oga/chain-3",), -14, 0, -4, 0.05)),
        "attack": ((("oga/roar-5", "oga/roar-4"), -12, 3, 0, 0), (("oga/drum-1",), -6, 0, -3, 0.1)),
        "hurt": ((("oga/zombie-5", "oga/zombie-4"), -14, -3, 0, 0), (("oga/chain-1",), -10, 0, -4, 0)),
    },
    "caballero": {  # Caballero: voz de lata vacía, cadenas y aire.
        "call": ((("oga/zombie-1", "oga/zombie-2"), -5, 2, 0, 0), (("oga/chain-1", "oga/chain-3"), -2, 0, -5, 0.05), (("oga/breath-2",), -7, 0, -6, 0.2)),
        "attack": ((("oga/zombie-3", "oga/zombie-5"), -6, 4, 0, 0), (("oga/chain-2",), 0, 0, -5, 0.0)),
        "hurt": ((("oga/chain-2", "oga/chain-1"), 2, -3, 0, 0), (("oga/zombie-4",), -6, -3, -3, 0)),
    },
}
GIANTS = ("gelaton", "caracolosa", "dragon")


def _cry(who, what):
    big = who in GIANTS

    def make(r, i):
        long = {"call": 3.4 if big else 1.3, "attack": 1.6 if big else 0.75, "hurt": 1.0 if big else 0.5}[what]
        m = Mix(long + 0.4)
        for names, semis, turn, gain, late in FOES[who][what]:
            x = fade(snap(src(names[i % len(names)], 0, None, semis + r.uniform(-1.2, 1.2))), 0.004, 0.08)
            x = bend(x, 0, turn)[: int(long * SR)]
            m.add(fade(sat(x, 1.8), 0.002, min(0.18, len(x) / SR / 3)), late, gain)
        if big and what != "hurt":
            m.add(boom(r, 0.5, 2.2), 0, -8).add(fade(rumble(r, long), 0.05, long * 0.6), 0, -9)
        return m.done("valley" if big else "room", -9 if big else -18, 1.5, 0.9 if big else 0.15)

    return make


for _who, _kinds in FOES.items():
    for _what in _kinds:
        sfx(f"sfx_foe_{_who}_{_what}", 2, mono=True, lvl="foe_boss" if _who in GIANTS else "foe_" + _what)(_cry(_who, _what))


@sfx("sfx_foe_step", 2, 3, mono=True, lvl="foe_step")
def _(r, i):
    """Pies descalzos por la hierba."""
    m = Mix(0.4).add(hit(f"hit/footstep_grass_00{int(r.integers(0, 5))}", r.uniform(-4, 1)), 0, 0)
    return m.add(hit("oga/drum-1", r.uniform(-3, 2), 0.12), 0, -9).done("room", -20, 1.2, 0.06)


@sfx("sfx_foe_stomp", 2, 3, mono=True, lvl="foe_stomp")
def _(r, i):
    """La pisada de un gigante: golpe hondo y tierra que salta."""
    m = Mix(1.6).add(boom(r, 0.6, 1.4), 0, 0).add(rock_slam(r, 0.6, 1.2), 0.01, -5).add(hit(pick(r, PUNCH), -9), 0, -2)
    return m.add(debris(r, 1.0, 14), 0.08, -12).done("valley", -15, 1.5, 0.4)


@sfx("sfx_ward_bounce", 3, lvl="ward")
def _(r, i):
    """El golpe que rebota en un escudo: cristal macizo, seco, sin cola."""
    m = Mix(0.7).add(play(r, "chime", 9 + 2 * i, 0.4), 0, -3).add(hit(pick(r, ICE), r.uniform(3, 6), 0.18), 0, -6)
    return m.add(bend(glass_tone(r, 14 + i, 0.4), 0, -5), 0, -8).done("room", -18, 1.4, 0.1)


@sfx("sfx_ward_crack", 3, lvl="ward")
def _(r, i):
    """El golpe acertado: el escudo se resquebraja, y cada vez más agudo."""
    m = Mix(1.0).add(hit(pick(r, ICE), r.uniform(-4, -1)), 0, 0).add(ice_creak(r, 0.35), 0.01, -5)
    return m.add(play(r, "bell", 12 + 3 * i, 0.7), 0.0, -7).add(hit(pick(r, PUNCH), -3), 0, -6).done("room", -15, 1.5, 0.25)


@sfx("sfx_ward_break", 3, lvl="ward_break")
def _(r, i):
    """El escudo se hace añicos: estallido de cristal, acorde que se abre y esquirlas que llueven."""
    m = Mix(2.6).add(boom(r, 0.35, 0.9), 0, -3).add(hit(pick(r, ICE), -7), 0, 0).add(hit(pick(r, ICE), 1), 0.03, -3)
    for j, n in enumerate((0, 7, 12, 16, 19)):
        m.add(play(r, "chime", n + 5 + r.uniform(-0.1, 0.1), 1.2), 0.03 * j, -7 - j, 0.4 * (-1) ** j)
    for j in range(8):
        m.add(hit(pick(r, ICE), r.uniform(6, 13), 0.2), 0.12 + 0.09 * j + r.uniform(0, 0.05), -11 - 1.4 * j, r.uniform(-0.6, 0.6))
    return m.done("plate", -13, 1.4, 0.8)


@sfx("sfx_ward_up", 1, lvl="ward")
def _(r, i):
    """El chamán levanta un escudo: un acorde de cristal que sube y se cierra."""
    m = Mix(1.8).add(swell(glass_tone(r, 7, 0.9), 0.7), 0, -4)
    for j, n in enumerate((0, 5, 12, 17)):
        m.add(play(r, "chime", n + 4, 0.9), 0.12 * j, -6)
    return m.add(sub(60, 120, 0.7, 0.2, 0.2), 0, -8).done("plate", -12, 1.3, 0.6)


@sfx("sfx_mage_hurt", 1, 4, lvl="foe_mage")
def _(r, i):
    """El golpe en el mago: puñetazo, tela y el aire que se le va."""
    m = Mix(0.8).add(hit(pick(r, PUNCH), r.uniform(-4, -1)), 0, 0).add(hit(f"rpg/cloth{int(r.integers(1, 5))}", -2, 0.25), 0.01, -5)
    return m.add(hit("oga/breath-2", -5), 0.05, -4).add(sub(150, 50, 0.3, 0.05, 0.1), 0, -5).done("room", -18, 1.5, 0.15)


@sfx("sfx_mage_daze", 1, 2, lvl="foe_daze")
def _(r, i):
    """Pajaritos: campanillas que dan vueltas y se van cayendo."""
    m = Mix(2.4)
    for k in range(9):
        m.add(play(r, "chime", 26 - k + 3 * (k % 2), 0.9), 0.17 * k, -3 - k, 0.7 * (-1) ** k)
    m.add(tremolo(glass_tone(r, 2, 2.0), 5.0, 0.6), 0, -11)
    return m.add(bend(src("oga/bird-4", 0.1, 0.45, 2), 0, -4), 0.3, -13).done("plate", -12, 1.0, 0.8)


# =================================================================== rangos y final
RANK_ROOTS = (-12, -10, -8, -5, 0)


@sfx("sfx_rank_up", 5)
def _(r, i):
    """Cada rango, más orquesta: trompas; +violonchelos; +trombones; +violines; y tutti con coro."""
    dur = 6.2 + 0.4 * i
    m = Mix(dur).add(swell(src("sp/drum_roll", 0, 1.0), 1.5), 0, -10 + i)
    fan = ((-12, 0.0, 0.25), (-5, 0.25, 0.25), (0, 0.5, 0.45), (4, 0.95, 0.35))
    for n, a, d in fan:
        m.add(play(r, "horn", n, d + 0.35), a, -4).add(play(r, "timp", -12, 0.8), a, -9)
        if i >= 2:
            m.add(play(r, "bone", n - 12, d + 0.35), a, -7)
    t = 1.35
    top = (-12, -5, 0, 4, 7)
    m.add(_chordhit(r, "horn", top, dur - 2.2, 0.015), t, -1).add(boom(r, 0.6 + 0.1 * i, 3.0), t, -3)
    if i >= 1:
        m.add(_chordhit(r, "cello", (-24, -12, -5), dur - 2.2, 0.02), t, -6)
    if i >= 2:
        m.add(_chordhit(r, "bone", (-24, -12, 0), dur - 2.4, 0.02), t, -5)
    if i >= 3:
        m.add(_chordhit(r, "violin", (4, 12, 16, 19), dur - 2.0, 0.02), t, -5)
    if i >= 4:
        m.add(choir(r, 12, dur - 2.0) * np.linspace(1, 0, int((dur - 2.0) * SR))[:, None], t, -5).add(boom(r, 1.0), t + 0.5, -4)
    for j, n in enumerate((12, 16, 19, 24, 28)[: 3 + i]):
        m.add(play(r, "bell", n, 2.2), t + 0.1 * j, -9, 0.4 * (-1) ** j)
    return m.done("hall", -9, 1.3, 1.8)


@bed("amb_core_hum_loop", 10, 1.5, mono=True)
def _(r, d):
    return norm(arc_bed(r, d, -12) + rumble(r, d, 28, 110) * 0.8 + glass_tone(r, 9, d) * wobble(r, d, 0.8, 0.0) * 0.4)


@sfx("sfx_core_crack", 1)
def _(r, i):
    m = Mix(6.8).add(fade(rate(ice_creak(r, 1.6), -9), 0.3), 0, -3).add(swell(rumble(r, 1.8), 1.5), 0, -4)
    for j in range(9):
        m.add(hit(pick(r, ICE), r.uniform(-9, -2)), 1.7 * (1 - 0.8**j) + 0.1, -7 + 0.6 * j, 0.6 * (-1) ** j)
    m.add(boom(r, 1.0, 4.0), 1.75, 0).add(ice_shatter(r, 1.0, 3.6), 1.75, 0).add(ice_shatter(r, 1.0, 3.0), 1.95, -3, 0.4).add(debris(r, 4.0, 28), 2.0, -8)
    return m.add(_chordhit(r, "bone", (-24, -18, -12), 3.4), 1.75, -5).add(decay(rumble(r, 4.8), 1.8, 0.6), 1.8, -4).done("valley", -10, 1.6, 1.8)


@sfx("sfx_core_peel", 3, 2, mono=True)
def _(r, i):
    m = Mix(3.0).add(ice_creak(r, 0.8), 0, -5).add(rock_slam(r, 0.6, 1.4), 0.01, -2).add(ice_shatter(r, 0.8, 2.0), 0.02, -1).add(away(src("oga/whoosh-3", 1.4, 1.6, -4), 3, -9, 0.6), 0.15, -8)
    return m.done("valley", -14, 1.4, 0.9)


@sfx("sfx_core_bounce", 2, 3, mono=True)
def _(r, i):
    m = Mix(2.9).add(bend(play(r, "metal", 0 + 2 * i, 2.2), 1, -5), 0, -1).add(play(r, "glass", 12 + 4 * i, 1.6), 0, -4).add(boom(r, 0.4, 1.8), 0, -3)
    return m.add(bend(tuned("sci/forceField_000", -5), 4, -7), 0, -6).done("cave", -10, 1.3, 0.9)


_CONV = (("fire", 0), ("ice", 2), ("bolt", 4), ("rock", 7), ("arcane", 9))


@sfx("sfx_convergence_note", 5)
def _(r, i):
    """Cada elemento se suma a los anteriores: su golpe, su nota y la orquesta que crece."""
    m = Mix(4.2 + i * 0.25)
    m.add(BODY[_CONV[i][0]](r, 0.6 + 0.1 * i, 1.8), 0, -3)
    for j in range(i + 1):
        n = _CONV[j][1]
        m.add(play(r, "horn", n - 12, 2.4), 0.015 * j, -3 - 1.2 * (i - j), 0.3 * (-1) ** j).add(play(r, "bell", n + 12, 2.6), 0.03 * j, -8 - (i - j), -0.3 * (-1) ** j)
    m.add(boom(r, 0.4 + 0.15 * i, 2.6), 0, -4)
    if i == 4:
        m.add(_chordhit(r, "violin", (0, 7, 12, 16), 3.4), 0, -5).add(choir(r, 12, 3.4) * np.linspace(1, 0, int(3.4 * SR))[:, None], 0, -5).add(_chordhit(r, "bone", (-24, -12, -5), 3.0), 0, -4)
    return m.done("hall", -8, 1.3, 1.4)


@bed("amb_convergence_charge_loop", 10, 1.5)
def _(r, d):
    return norm(arc_bed(r, d, 0) + _twister(r, d) * 0.6 + rumble(r, d) * 0.6 + bolt_bed(r, d) * 0.25 + fire_bed(r, d) * 0.3)


@sfx("sfx_convergence_release", 1)
def _(r, i):
    m = Mix(5.8)
    for f in BODY.values():
        m.add(f(r, 1.0, 2.2), 0.01 + r.uniform(0, 0.05), -5, r.uniform(-0.6, 0.6))
    m.add(boom(r, 1.0, 3.6), 0.01, 0).add(_chordhit(r, "horn", (-12, -5, 0, 4, 7, 12), 3.8), 0.02, -3).add(bend(_twister(r, 3.6), 6, -9), 0.02, -6)
    return m.add(decay(rumble(r, 5), 1.8, 0.6), 0.01, -4).done("valley", -10, 1.6, 1.6)


@sfx("sfx_convergence_fizzle", 1, 2)
def _(r, i):
    m = Mix(2.8).add(down(bend(arc_bed(r, 2.0, 0), 1, -14)), 0, -1).add(decay(hit("oga/hiss-3", -7), 0.4), 0.1, -4).add(bend(play(r, "horn", 0, 1.4), 0, -8), 0, -8)
    return m.add(grains(r, GLASS[:10], 1.6, 14, (0, 9), (-16, -2), lambda t: 1 - t), 0.1, -8).done("hall", -11, 1.1, 0.9)


@sfx("sfx_core_explosion", 1)
def _(r, i):
    m = Mix(11.0)
    a = 0.01  # justo con el destello
    m.add(boom(r, 1.0, 5.0), a, 0).add(ice_shatter(r, 1.0, 5.0), a, -1).add(fire_burst(r, 1.0, 4.0), a, -2).add(_thunder(r, 1.0, 6.0), a, -3).add(rock_slam(r, 1.0, 2.8), a, -2)
    m.add(boom(r, 1.0, 4.0), a + 0.45, -2).add(ice_shatter(r, 1.0, 4.0), a + 0.5, -4).add(decay(src("sp/misc_cineboom", 1.3), 2.8, 0.8), a, 0)
    m.add(decay(rumble(r, 9.5, 25, 180), 3.0, 1.0), a, -2).add(_chordhit(r, "horn", (-24, -12, -5, 0, 4), 5.0), a + 0.02, -5)
    for j in range(16):
        m.add(play(r, "bell", 12 * int(r.integers(1, 3)) + pick(r, PENTA), 2.4), a + 1.4 + 0.33 * j, -13 - 0.4 * j, r.uniform(-0.9, 0.9))
    return m.add(choir(r, 12, 7.0) * np.sin(np.linspace(0, np.pi, int(7 * SR)))[:, None], a + 1.2, -9).done("valley", -9, 1.8, 3.0)


@sfx("sfx_mana_column", 1)
def _(r, i):
    m = Mix(8.8).add(swell(_twister(r, 0.9, 3), 1.4), 0, -3).add(boom(r, 0.9, 3.6), 0.8, -1).add(fade(norm(_twister(r, 7.0) + arc_bed(r, 7.0, 0)), 0.05, 4.0), 0.8, -1)
    m.add(_chordhit(r, "horn", (-12, -5, 0, 4), 4.2, 0.03), 0.8, -4).add(_chordhit(r, "violin", (7, 12, 16, 19), 4.8, 0.05), 2.0, -6)
    return m.add(choir(r, 12, 6.0) * np.sin(np.linspace(0.2, np.pi, int(6 * SR)))[:, None], 1.4, -5).add(_starfall(r, 5.0), 1.6, -11).done("valley", -9, 1.3, 2.4)


# DOOM: los momentos son los de `Doom` (ending/doom/doom.gd)
def _hum(r, dur):
    """El agujero negro respira: coro grave, viento que da vueltas y suelo temblando."""
    parts = lp(choir(r, -24, dur, True), 700), lp(_twister(r, dur * 1.6, -7), 1400) * 0.7, rumble(r, dur, 22, 120) * 0.9
    x = norm(sum(fit(p, dur) for p in parts))
    return x * (0.75 + 0.25 * np.sin(2 * np.pi * 0.45 * np.arange(len(x)) / SR))[:, None]


def _endless(r, dur, octave=9.0, down=True):
    """Glissando sin fin (Risset): siempre cae y nunca llega. Es la voz del agujero negro."""
    t = np.arange(int(dur * SR)) / SR
    y = np.zeros((len(t), 2))
    for ch in range(2):
        for k in range(9):
            at = (k + (-t if down else t) / octave + 0.013 * ch) % 9
            f = 24 * 2**at * (1 + 0.004 * np.sin(2 * np.pi * (0.23 + 0.07 * k) * t + ch))
            ph = 2 * np.pi * np.cumsum(f) / SR + r.uniform(0, 6.28)
            loud = np.exp(-(((at - 2.7) / 1.5) ** 2))
            y[:, ch] += loud * (np.sin(ph) + 0.5 * np.sin(2 * ph + 1) + 0.3 * np.sin(3 * ph) + 0.35 * np.sin(1.4983 * ph))
    return norm(sat(norm(y), 2.2))


def _throb(dur, a, b, depth=0.8, curve=2.0):
    """Latido que se acelera de `a` a `b` golpes por segundo, de un oído al otro."""
    u = np.linspace(0, 1, int(dur * SR))
    ph = 2 * np.pi * np.cumsum(a * (b / a) ** (u**curve)) / SR
    return 1 - depth * (0.5 + 0.5 * np.stack([np.sin(ph), np.sin(ph + 0.9)], 1)) ** 1.5


def _tear(r, dur, p=0):
    """Metal enorme que se dobla: cuerdas y campanas estiradas, hacia atrás y con distorsión."""
    x = rev(_chordhit(r, "metal", (-31 + p, -24 + p, -18 + p), dur))
    y = bend(_chordhit(r, "cello", (-24 + p, -23 + p, -18 + p, -17 + p), dur * 1.3), 3, -9)
    return norm(sat(norm(fit(norm(x), dur) + fit(norm(y), dur) * 0.9), 3.5))


def _rise(n, a=0.0, power=1.0):
    return (a + (1 - a) * np.linspace(0, 1, int(n * SR)) ** power)[:, None]


def _conjure(r):
    """El valle (0 a 8,5 s): tres sellos, las palmas, el salto. Acaba cortado en seco."""
    seals, clap, jump, end = (1.1, 2.3, 3.3), 4.4, 5.5, 8.5
    m = Mix(end)
    m.add(gather(r, _chordhit(r, "bone", (-24, -23, -12), 1.2), 1.0), 0, -7)
    for j, a in enumerate(seals):
        c = (-36 + j, -24 + j, -17 + j, -12 + j)
        m.add(boom(r, 0.7 + 0.12 * j, 3.6), a, -1).add(_chordhit(r, "horn", c, 3.0), a, -3).add(play(r, "metal", -23 + j, 3.4), a, -4)
        m.add(bolt_crack(r, 0.8, 1.8), a, -7, (-0.5, 0.5, 0)[j]).add(swell(bend(gust(r, 0.8, 1.0), -4, 8), 2), a - 0.7, -6)
    n = end - seals[0]
    m.add(fit(_hum(r, n), n) * _rise(n, 0.15), seals[0], -3).add(fit(_endless(r, n, 5.0, False), n) * _rise(n, 0.0, 1.8), seals[0], -5)
    m.add(swell(fit(choir(r, 0, n, True), n), 1.6), seals[0], -4).add(fit(stone_bed(r, n), n) * _rise(n, 0, 1.6), seals[0], -7)
    # las palmas se juntan: un golpe seco y todo contiene la respiración
    m.add(rev(boom(r, 0.8, 1.2)), clap - 1.2, -5).add(drum(r, -3, 1.6), clap, 0).add(_chordhit(r, "bone", (-24, -18, -12, -11), 1.2), clap, -2).add(play(r, "warmbell", -12, 2.0), clap, -5)
    m.x[int((jump - 0.22) * SR) : int(jump * SR)] *= 0.12
    # el salto
    m.add(boom(r, 1.0, 4.0), jump, 2).add(_thunder(r, 1.0, 3.0), jump, -1).add(rock_slam(r, 1.0, 2.6), jump, -2).add(_chordhit(r, "horn", (-24, -12, -5, 0, 7), 3.0), jump, -1)
    n = end - jump
    m.add(swell(fit(bend(_twister(r, n * 1.5), -7, 12), n), 1.3), jump, 1).add(swell(fit(choir(r, 7, n), n), 1.5), jump, -3)
    for a in (6.15, 6.65, 7.05, 7.4, 7.7, 7.95, 8.15, 8.3):
        m.add(drum(r, 0, 0.9), a, -3).add(swell(bend(gust(r, 0.8, 0.5), 0, 9), 1.5), a - 0.3, -5)
    return m.done("valley", -10, 1.5, 0.03)


def _summon(r):
    """El espacio, del primer sello al nacimiento (12,4 a 18 s): tan cerca que suena dentro de ti."""
    n = 5.6
    m = Mix(n)
    for j, a in enumerate((0.0, 1.4, 2.7)):
        c = tuple(x + (0, 1, 3)[j] for x in (-36, -24, -17, -12))
        m.add(sub(120, 28, 2.6, 0.12, 0.9, 1.8), a, 0).add(play(r, "metal", c[1], 4.0), a, -2).add(_chordhit(r, "bone", c, 3.2), a + 0.02, -4)
        m.add(glass_tone(r, 12 + (0, 1, 6)[j], 3.0), a + 0.05, -10, (-0.5, 0.5, 0)[j]).add(boom(r, 0.6, 2.4), a, -5)
        left = n - a
        m.add(choir(r, (-12, -11, -6)[j], left, True) * _rise(left, 0.2)[: int(left * SR)], a, -8 + j)
    # apretar: todo sube y se cierra
    s = 1.75
    at = n - s
    m.add(swell(fit(_endless(r, s, 0.9, False), s), 1.8), at, 0).add(swell(fit(bend(_twister(r, s * 1.5), -3, 14), s), 2.2), at, -2)
    m.add(swell(fit(tremolo(bend(arc_bed(r, s * 1.4, 0), -5, 12), 17, 0.8), s), 2.0), at, -4)
    for j in range(12):
        m.add(drum(r, -4 + 0.6 * j, 0.7), at + s * (1 - (1 - j / 12) ** 0.6), -8 + 0.6 * j)
    return m.done("hall", -13, 1.5, 0.02)


def _devour(r):
    """El agujero negro (18,2 a 33 s): nace, se come la Tierra, rompe los sellos y te traga."""
    n, snap_at, plunge = 14.8, 8.4, 10.4
    m = Mix(n)
    # nace
    m.add(sub(170, 22, 5.0, 0.2, 2.2, 2.2), 0, 3).add(boom(r, 1.0, 5.5), 0, 2).add(decay(src("sp/misc_cineboom", 1.3), 3.0, 0.8), 0, 2).add(bolt_crack(r, 1.0, 2.6), 0, -4)
    m.add(_chordhit(r, "horn", (-36, -24, -18, -12, -11), 5.0), 0.02, -1).add(rev(ice_shatter(r, 1.0, 2.6)), 0.4, -7)
    # su voz: cae sin parar y late cada vez más deprisa
    voice = fit(_endless(r, n, 7.0), n) * _throb(n, 0.7, 15.0, 0.75, 2.4) * _rise(n, 0.35, 1.2)
    m.add(voice, 0.15, 4).add(lp(fit(_hum(r, n), n), 900) * _rise(n, 0.4), 0.15, -2)
    m.add(fit(tremolo(bp(noise(r, n, 1.2), 60, 700), 5, 0.6, r), n) * _rise(n, 0.15, 1.6), 0.15, -5)
    # tirones de la Tierra al romperse
    for j, a in enumerate((1.3, 2.9, 4.1, 5.0, 5.9, 6.7, 7.4)):
        d = 2.4 - 0.12 * j
        m.add(_tear(r, d, (0, -2, 1, -4, 2, -1, 3)[j]), a - 0.4, -5 + 0.4 * j, r.uniform(-0.6, 0.6)).add(rock_slam(r, 0.9, 2.4), a, -4, -0.4).add(boom(r, 0.6 + 0.05 * j, 2.6), a, -3)
        m.add(rev(gust(r, 0.8, 1.1)), a + 0.3, -7, 0.3)
    m.add(fit(debris(r, 7.0), 7.0) * _rise(7.0, 0.2), 1.2, -8, -0.3).add(fit(lava_bed(r, 7.0), 7.0) * _rise(7.0, 0.1), 1.2, -8)
    # el coro crece debajo, a contrapelo
    m.add(swell(fit(choir(r, -12, n, True), n), 1.2), 0.5, -3).add(swell(fit(choir(r, 0, n), n), 2.0), 0.5, -4).add(swell(fit(choir(r, 1, n), n), 3.0), 0.5, -7)
    for j, (a, c) in enumerate(((2.9, (-24, -12, -5, 0)), (5.0, (-28, -16, -9, -4, 0)), (6.7, (-26, -14, -7, -2, 3)))):
        m.add(_chordhit(r, "horn", c, 3.4), a, -3 + 0.8 * j).add(_chordhit(r, "violin", tuple(x + 24 for x in c), 3.0), a, -8 + j)
    # se rompen los sellos, uno a uno
    for j in range(4):
        a = snap_at + 0.28 * j
        m.add(ice_shatter(r, 1.0, 2.6), a, -3, (-0.6, 0.6, -0.3, 0)[j]).add(boom(r, 0.9, 3.0), a, -1).add(play(r, "metal", -18 - 3 * j, 3.0), a, -3)
    # te traga: todo se estira y acelera hasta el corte
    s = n - plunge
    m.add(swell(fit(bend(_twister(r, s * 1.6), -5, 14), s), 1.6), plunge, 1).add(swell(fit(_endless(r, s, 1.3), s), 1.8), plunge, 1).add(swell(fit(choir(r, 13, s), s), 2.4), plunge, -5)
    m.add(swell(fit(_tear(r, s, 5), s), 2.0), plunge, -3)
    for j in range(16):
        m.add(drum(r, -5 + 0.4 * j, 1.0), plunge + s * (1 - (1 - j / 16) ** 0.55), -5 + 0.3 * j)
    # respira: baja tras nacer para oír su voz, sube con el banquete y lo más fuerte es el final
    arc = np.interp(np.arange(len(m.x)) / SR, (0, 0.9, 2.4, 5.0, snap_at, 9.6, plunge + 0.6, n), (1, 0.85, 0.42, 0.6, 0.85, 0.6, 0.8, 2.1))
    m.x *= arc[:, None]
    return m.done("valley", -11, 1.8, 0.02)


@sfx("sfx_doom", 1)
def _(r, i):
    # Entre el salto y el primer sello no hay ni una muestra: es el vacío. También antes de nacer.
    x = np.zeros((int(41.0 * SR), 2))
    for at, part, lvl in ((0.0, _conjure(r), -0.5), (12.4, _summon(r), -3.5), (18.2, _devour(r), 0.0)):
        a = int(at * SR)
        x[a : a + len(part)] += norm(part) * db(lvl)
    # la energía para renacer: un latido y una campana, muy lejos
    q = Mix(41.0)
    q.add(play(r, "warmbell", -12, 4.5), 35.2, -15).add(fade(choir(r, 0, 5.0), 1.6, 3.0), 35.2, -21).add(play(r, "warmbell", -5, 4.0), 36.6, -19)
    for a in (34.4, 35.7, 37.0, 38.3):
        q.add(sub(52, 38, 0.7, 0.05, 0.22), a, -17).add(sub(52, 38, 0.6, 0.05, 0.18), a + 0.28, -20)
    y = q.done("hall", -9, 0, 1.0)
    y[: int(34 * SR)] = 0
    return x + y


@sfx("sfx_doom_hold", 1)
def _(r, i):
    d = 2.6
    m = Mix(d).add(swell(fit(_hum(r, d), d), 1.2), 0, -2).add(swell(fit(bend(choir(r, -12, d * 1.4, True), 0, 7), d), 1.6), 0, -3).add(swell(fit(bend(_twister(r, d * 1.4), -5, 7), d), 2.0), 0, -3)
    for j in range(9):
        m.add(drum(r, -8, 0.8), d * (1 - (1 - j / 9) ** 0.65), -9 + 0.8 * j)
    return fade(fit(m.done("hall", -14, 1.4, 0.05), d), 0.02, 0.03)


@sfx("sfx_doom_scroll_fall", 1, mono=True)
def _(r, i):
    m = Mix(3.0).add(gather(r, _chordhit(r, "bone", (-12, -11, 0), 1.2), 1.0), 0, -5).add(tremolo(gust(r, 0.6, 2.4), 7, 0.6), 0.2, -4)
    return m.add(choir(r, -12, 2.6, True) * np.sin(np.linspace(0, np.pi, int(2.6 * SR)))[:, None], 0.2, -5).done("valley", -12, 1.1, 0.8)


@sfx("sfx_doom_scroll_open", 1, mono=True)
def _(r, i):
    m = Mix(4.0).add(boom(r, 0.6, 2.6), 0, -2).add(rock_slam(r, 0.4, 1.4), 0, -7).add(_chordhit(r, "horn", (-24, -18, -12), 3.0), 0.05, -4)
    m.add(tremolo(gust(r, 0.5, 0.9), 16, 0.8), 0.15, -5).add(play(r, "metal", -23, 3.6), 0.4, -6)
    return m.add(choir(r, -12, 3.0, True) * np.linspace(1, 0, int(3 * SR))[:, None], 0.3, -6).done("valley", -10, 1.3, 1.6)


@sfx("sfx_doom_scroll_take", 1)
def _(r, i):
    m = Mix(5.0).add(gather(r, _chordhit(r, "bone", (-24, -12, -11), 0.9), 0.7), 0, -5).add(boom(r, 0.9, 3.6), 0.7, 0).add(_chordhit(r, "horn", (-24, -18, -12, -11), 3.8), 0.7, -2)
    m.add(fire_burst(r, 0.6, 1.8), 0.7, -7).add(play(r, "metal", -24, 4.0), 0.72, -4)
    return m.add(choir(r, -12, 3.6, True) * np.linspace(1, 0, int(3.6 * SR))[:, None], 0.8, -4).done("valley", -10, 1.4, 1.6)


@sfx("sfx_firework_launch", 1, 3, mono=True)
def _(r, i):
    m = Mix(1.5).add(hit(pick(r, GUN), -5, 0.5), 0, -9).add(fade(bend(src("oga/whoosh-1", 0.1, 1.4, -3), -4, 6), 0.02, 0.4), 0, -3)
    t = taxis(1.1)
    w = np.sin(2 * np.pi * np.cumsum(np.linspace(1100, 2300, len(t)) * (1 + 0.01 * np.sin(2 * np.pi * 17 * t))) / SR)
    return m.add(fade(st(w) + bp(noise(r, 1.1), 1200, 4000) * 0.8, 0.1, 0.5), 0.05, -13).done("valley", -14, 1.1, 0.4)


@sfx("sfx_firework_pop", 3, 2, mono=True)
def _(r, i):
    m = Mix(4.4).add(hit(pick(r, BLAST[:2]), -4 - 2 * i), 0, 0).add(boom(r, 0.5, 1.8), 0, -3).add(hit(pick(r, GUN), -3, 1.2), 0, -4)
    m.add(grains(r, EMBER + ["itf/scratch_003"], 1.8, 46, (3, 12), (-16, 0), lambda t: np.sin(np.pi * min(1, t * 1.4)), 0.05), 0.35 + 0.15 * i, -7)
    return m.add(play(r, "chime", 24 + pick(r, PENTA), 1.6), 0.05, -14).done("valley", -8, 1.4, 1.4)


@sfx("sfx_bells_peal", 1)
def _(r, i):
    m = Mix(10.8)
    t = 0.0
    seq = (16, 14, 12, 7, 16, 12, 14, 7, 4, 12, 16, 19)
    for j, n in enumerate(seq):
        m.add(play(r, "metal", n - 12, 3.6), t, -4, 0.6 * np.sin(j)).add(play(r, "warmbell", n, 3.2), t + r.uniform(0, 0.02), -5, 0.6 * np.sin(j))
        t += 0.52 + r.uniform(-0.04, 0.05)
    for j in range(5):
        m.add(play(r, "metal", -24 + 12, 4.0), 1.56 * j, -5)
    return m.done("valley", -7, 1.1, 3.0)


@sfx("sfx_choir_celebrate", 1)
def _(r, i):
    m = Mix(9.8)
    prog = ((-12, 0, 4, 7), (-7, 2, 5, 9), (-5, -1, 2, 7), (-12, 0, 7, 12, 16))
    for j, ch in enumerate(prog):
        d = 2.5 if j < 3 else 4.2
        for k, n in enumerate(ch):
            m.add(fade(choir(r, n + 12, d), 0.25, d * 0.45), 1.9 * j, -3 - k, 0.45 * (k - 1.5))
        m.add(_chordhit(r, "violin", ch, d, 0.02), 1.9 * j, -7).add(play(r, "timp", ch[0], 1.4), 1.9 * j, -8)
    return m.done("hall", -6, 1.1, 2.4)


@sfx("sfx_ending_fanfare", 1)
def _(r, i):
    m = Mix(9.6).add(swell(src("sp/drum_roll", 0, 0.8), 1.4), 0, -9)
    for a, d, n in ((0.0, 0.22, -5), (0.22, 0.22, -5), (0.44, 0.22, -5), (0.66, 0.7, 0), (1.36, 0.35, 4), (1.71, 0.35, 2), (2.06, 0.9, 7), (2.96, 0.45, 4)):
        m.add(play(r, "horn", n, d + 0.4), a, -2).add(play(r, "bone", n - 12, d + 0.4), a, -5).add(play(r, "timp", -12 if n != 7 else -5, 0.8), a, -9)
    t = 3.45
    m.add(_chordhit(r, "horn", (-12, -5, 0, 4, 7, 12), 5.0), t, 0).add(_chordhit(r, "bone", (-24, -12, -5), 4.6), t, -4).add(_chordhit(r, "violin", (4, 12, 16, 19, 24), 5.4), t, -4).add(_chordhit(r, "cello", (-24, -12), 5.0), t, -6)
    m.add(boom(r, 0.9, 3.6), t, -1).add(choir(r, 12, 5.4) * np.linspace(1, 0, int(5.4 * SR))[:, None], t, -5)
    for j, n in enumerate((12, 16, 19, 24, 28, 31)):
        m.add(play(r, "bell", n, 2.8), t + 0.12 * j, -9, 0.4 * (-1) ** j)
    return m.done("hall", -8, 1.3, 2.6)


@bed("amb_fire_crackle_loop", 8)
def _(r, d):
    return fire_bed(r, d)
