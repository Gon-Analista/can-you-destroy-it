"""Los sonidos de cada combinación: cada hechizo tiene su propia voz.

Por hechizo salen: el arranque al juntar las manos, un golpe por cada círculo mágico (cinco, que
suben por una melodía propia), la potencia completa, el bucle de la carga, el lanzamiento y el
impacto. `VOICES` dice de qué está hecha cada voz; el resto del módulo la toca.
"""
from dataclasses import dataclass, field

from elements import *  # noqa: F403

# Todo en la pentatónica de La mayor (0 = La3), como la música y el "tink" del cristal.


@dataclass
class Voice:
    lead: str  # instrumento de los círculos
    tunes: tuple  # dos melodías de cinco notas; cada círculo elige una al azar en el juego
    chord: tuple  # acorde de la potencia completa
    accent: object  # (r, e) -> golpe del elemento en cada círculo
    bed: object  # (r, dur) -> textura del bucle
    cast: object  # (r) -> lanzamiento
    impact: object  # (r) -> impacto
    lock: object = None  # (r, e) -> el "clac" con el que encaja el círculo
    space: str = "hall"
    drone: tuple = (-24, -12)  # notas pedal del bucle
    pulse: float = 2.0  # latidos por segundo del bucle
    second: str = ""  # segundo instrumento (acompaña desde el tercer círculo)
    lead_db: float = -4.0
    accent_db: float = -3.0
    echo: float = 0.0  # segundos entre ecos (los Ecos repiten cada círculo)
    tags: dict = field(default_factory=dict)


def play(r, name, semis, dur, e=0.6):
    """Una nota con el instrumento pedido, real o mágico, que se apaga sola."""
    return fade(_note(r, name, semis, dur, e), 0, dur * 0.25)


def _note(r, name, semis, dur, e):
    if name == "bell":
        return bell(r, semis, dur)
    if name == "warmbell":
        return bell(r, semis, dur, True)
    if name == "choir":
        return fade(choir(r, semis, dur), 0.03, dur * 0.5)
    if name == "glass":
        x = norm(tuned(pick(r, GLASS_BIG[:5]), semis) * 1.0)
        return norm(Mix(dur).add(decay(glass_tone(r, semis, dur), dur / 3)).add(modal(hz(semis), dur, dec=dur / 4, r=r), 0, -3).add(x, 0, -6).x)
    if name == "chime":
        return norm(Mix(dur).add(modal(hz(semis), dur, ((1, 1, 1), (3.0, 0.35, 0.4), (6.2, 0.15, 0.2)), dur / 4, r)).add(hit("sp/elec_chime", semis - 24), 0, -12).x)
    if name == "force":
        x = tuned(f"sci/forceField_00{int(r.integers(5))}", semis)
        saw = sum(np.sin(2 * np.pi * hz(semis) * k * taxis(dur) + k) / k for k in range(1, 9))
        return norm(Mix(dur).add(decay(wide(saw, 0.6), dur / 3.5), 0, -5, hi=2600).add(x, 0, -2).x)
    if name == "tabla":
        return norm(Mix(dur).add(tuned(f"sp/tabla_tun{int(r.integers(1, 4))}", semis)).add(tuned("sp/tabla_ghe5", -24 + semis % 12), 0.0, -4).x)
    if name == "metal":
        x = tuned(f"hit/impactBell_heavy_00{int(r.integers(4))}", semis)
        return norm(Mix(dur).add(x).add(hit(pick(r, METAL), -5), 0, -6).add(modal(hz(semis), dur, ((1, 1, 1), (2.32, 0.6, 0.8), (4.25, 0.4, 0.5), (6.63, 0.2, 0.3)), dur / 3, r), 0, -6).x)
    if name == "piano":
        return decay(inst(r, "piano", semis, dur, 0.002, 0.4), dur)
    if name == "timp":
        return inst(r, "timp", semis, dur, 0.001, 0.3)
    if name == "spic":  # cuatro arcos rápidos y a tresillo: tensión
        m = Mix(dur)
        gap = 0.105 - 0.03 * e
        for i in range(4):
            m.add(inst(r, "spic", semis, 0.5, 0.001, 0.1), i * gap, -7 + 2.3 * i, 0.3 * (-1) ** i)
        return norm(m.x)
    if name in ("horn", "bone", "tuba"):
        return fade(inst(r, name, semis, dur, 0.004, dur * 0.55), 0.004, dur * 0.4)
    return fade(inst(r, name, semis, dur, 0.03, dur * 0.5), 0.02, dur * 0.4)


# ------------------------------------------------------------------ carga
def charge_start(v, r, k):
    """Juntar las manos: los dos elementos se aspiran y prenden."""
    m = Mix(1.9)
    at = 0.42
    m.add(gather(r, v.accent(r, 0.5), at + 0.02), 0, -6)
    m.add(v.accent(r, 0.35), at, -6)
    m.add(play(r, v.lead, v.tunes[k % 2][0] - 12 if v.tunes[k % 2][0] >= 0 else v.tunes[k % 2][0], 1.3, 0.3), at, -4)
    m.add(sub(60, 95, 1.0, 0.4, 0.4), at, -9)
    return m.done(v.space, -13, 1.2, 0.5)


def charge_ring(v, r, i, k):
    """Se abre el círculo `i` (0..4): cada uno más alto, más ancho y más pesado."""
    e = 0.25 + 0.17 * i
    n = v.tunes[k % 2][i]
    dur = 1.5 + 0.12 * i
    m = Mix(dur + 0.5)
    body = Mix(dur + 0.5)
    body.add(play(r, v.lead, n, dur, e), 0.0, v.lead_db)
    if i >= 2 and v.second:
        body.add(play(r, v.second, n - 12 if n > -6 else n, dur * 0.9, e), 0.01, v.lead_db - 5)
    if i >= 3:  # quinta abierta en los dos últimos
        body.add(play(r, v.lead, n + (7 if (n % 12) in (0, 2, 9) else 12), dur * 0.8, e), 0.03, v.lead_db - 6, 0.35)
    body.add(v.accent(r, e), 0.0, v.accent_db - 3 + 3 * e)
    x = body.x
    if v.echo:
        x = echoes(x[: int(dur * SR)], v.echo, 3, -7.5)
    m.add(x)
    # El círculo gira al abrirse: un soplo corto que cruza, de tono distinto en cada uno.
    side = 1 if (i + k) % 2 else -1
    m.add(sweep_pan(bend(src(pick(r, AIR), 0, None, -2 + 1.5 * i), -5, 4), -0.8 * side, 0.8 * side), 0, -17)
    lock = v.lock(r, e) if v.lock else hit(pick(r, PUNCH), r.uniform(-5, -1))
    m.add(lock, 0, -9 + 4 * e)
    m.add(sub(95 - 6 * i, 40, 0.6 + 0.1 * i, 0.05, 0.1 + 0.05 * i), 0, -8 + 1.2 * i)
    return m.done(v.space, -14 + 0.8 * i, 1.25, 0.6)


def charge_full(v, r, k):
    """Potencia completa: el acorde entero, el elemento desatado y el suelo que tiembla."""
    m = Mix(3.6)
    order = list(v.chord)
    if k % 2:
        order = order[::-1]
    for j, n in enumerate(order):
        x = play(r, v.lead, n, 2.4, 1.0)
        m.add(x, 0.02 * j, v.lead_db - 2 - 1.2 * j, (-0.5, 0.5, -0.25, 0.25, 0)[j % 5])
    if v.second:
        for j, n in enumerate(v.chord[:3]):
            m.add(play(r, v.second, n - 12 if n > -2 else n, 2.2, 1.0), 0.02, v.lead_db - 6 - j, 0.3 * (-1) ** j)
    burst = v.accent(r, 1.0)
    m.add(echoes(burst, v.echo, 4, -6) if v.echo else burst, 0, v.accent_db)
    m.add(boom(r, 0.55, 2.2), 0, -5)
    m.add(src("kit/shimmer-long-sparkle", 0, None, pick(r, (-3, 0, 2))), 0.04, -15)
    return m.done(v.space, -9, 1.4, 1.0)


def charge_loop(v, r, dur=8.0):
    """La carga mientras se mantiene: textura del elemento, pedal del instrumento y un latido."""
    xf = 1.0
    n = dur + xf
    m = Mix(n)
    m.add(v.bed(r, n), 0, -3)
    for j, d in enumerate(v.drone):
        fam = v.tags.get("drone", "choir")
        if fam == "choir":
            x = choir(r, d + 12, n, True)
        else:
            x = fit(stretch(inst(r, fam, d, 1.6, 0.05, 0.05), n / 1.5 + 0.1, 0.3, int(r.integers(999))), n)
        m.add(norm(x) * wobble(r, n, 0.5, 0.55), 0, -7 - 2 * j)
    # Latido: golpes flojos que nunca caen con la misma fuerza (en `dur` cabe un número entero).
    beats = max(1, round(dur * v.pulse))
    for b in range(beats + 1):
        a = b * dur / beats
        m.add(sub(75, 44, 0.35, 0.05, 0.09), a, -11 + r.uniform(-3, 0))
    x = m.x + verb(m.x, "hall", -8)[: len(m.x)] * 0.35
    return loop(hp(x, 26, 2), xf)


# ------------------------------------------------------------------ piezas de los lanzamientos
def launch(r, body, air_p=-5.0, kick=0.6, space="hall", dur=2.0, tail=None, wet=-13):
    """Sale de las manos: golpe de aire, cuerpo del elemento y cola que se aleja."""
    m = Mix(dur)
    m.add(body, 0, 0)
    m.add(bend(src(pick(r, AIR), 0, None, air_p), 4, -5), 0, -6)
    m.add(sub(150, 48, 0.8, 0.05, 0.1 + 0.2 * kick, 1.3), 0, -5 + 3 * kick)
    m.add(hit(pick(r, PUNCH), r.uniform(-6, -2)), 0, -8)
    if tail is not None:
        m.add(tail, 0.05, -8)
    return m.done(space, wet, 1.45, 0.6)


def away(x, a=2, b=-9, tau=0.5):
    """Algo que se aleja volando (baja de tono y se apaga)."""
    return decay(bend(x, a, b), tau, 0.05)


def strike(r, body, e=0.8, space="valley", dur=3.4, extra=(), wet=-13):
    """Impacto: cuerpo del elemento, estruendo y lo que el valle devuelve."""
    m = Mix(dur)
    m.add(boom(r, e, dur * 0.8), 0, -4)
    m.add(body, 0, -1)
    for x, at, lvl in extra:
        m.add(x, at, lvl)
    return m.done(space, wet, 1.6, 0.9)


def _thunder(r, e=1.0, dur=5.0):
    m = Mix(dur)
    m.add(bolt_crack(r, e, 2.0), 0, 0)
    m.add(bolt_crack(r, 0.5, 1.2), r.uniform(0.09, 0.16), -5, 0.4)
    m.add(decay(src("oga/thunder-1", 0.55, None, r.uniform(-4, -1)), 1.3, 0.4), 0.04, -2)
    m.add(decay(src("kit/cinematic-thunder-massive", 0, None, r.uniform(-2, 1)), 1.4, 0.5), 0.02, -3)
    m.add(decay(rumble(r, dur - 0.5), 1.4, 0.5), 0.2, -7)
    return norm(m.done("valley", -14, 1.5, 1.2))


def _twister(r, dur, p=0):
    """Remolino: el viento da vueltas a la cabeza."""
    x = wind_bed(r, dur)
    t = np.arange(len(x)) / SR
    a = np.sin(2 * np.pi * (1.1 * t + 0.5 * t * t / dur))
    ang = (a * 0.8 + 1) * np.pi / 4
    x = x * np.stack([np.cos(ang), np.sin(ang)], 1) * (0.65 + 0.35 * np.cos(2 * np.pi * (1.1 * t + 0.5 * t * t / dur)))[:, None]
    return norm(rate(x, p))


def _chordhit(r, name, notes, dur, spread=0.025):
    m = Mix(dur)
    for j, n in enumerate(notes):
        m.add(play(r, name, n, dur, 1.0), j * spread, -2.0 * j, 0.4 * (-1) ** j if j else 0)
    return norm(m.x)


def _falling(r, dur=2.0, base="sp/ambi_dark_woosh"):
    """Algo enorme que cae del cielo."""
    m = Mix(dur)
    m.add(swell(fit(bend(rumble(r, dur * 1.4), 5, -4), dur), 1.5), 0, -4)
    m.add(swell(fit(bend(src("oga/airplane-1", 2, dur * 1.6, 4), 7, -6), dur), 1.6), 0, 0)
    m.add(fit(src(base, 0, None, 2), dur), 0, -4)
    return norm(m.done("valley", -14, 1.3, 0.25))


UP, DOWN = (0, 2, 4, 7, 9), (12, 9, 7, 4, 2)

VOICES: dict[str, Voice] = {
    "fireball": Voice(
        "bone", ((-12, -8, -5, -3, 0), (-12, -10, -5, -3, 0)), (-12, -5, 0, 4),
        lambda r, e: fire_burst(r, e), fire_bed,
        lambda r: launch(r, fire_burst(r, 0.8), -6, 0.8, tail=away(fire_bed(r, 1.4))),
        lambda r: strike(r, fire_burst(r, 1.0, 2.6), 0.85, extra=[(decay(fire_bed(r, 2.4), 0.8), 0.15, -9), (debris(r, 1.6), 0.2, -14)]),
        second="tuba", tags={"drone": "tuba"},
    ),
    "thermal_shock": Voice(
        "piano", ((-12, 0, -5, 7, 12), (-12, -3, 0, 4, 12)), (-12, 0, 4, 11),
        lambda r, e: norm(fire_burst(r, e, 1.2) * 0.7 + fit(ice_shatter(r, e * 0.8, 1.2), 1.2) * 0.8),
        lambda r, d: norm(fire_bed(r, d) * 0.7 + frost_bed(r, d)),
        lambda r: launch(r, norm(Mix(1.6).add(fire_burst(r, 0.6)).add(ice_shatter(r, 0.4), 0.06, -2).x), -3),
        lambda r: strike(r, norm(Mix(2.6).add(ice_shatter(r, 1.0, 2.2)).add(fire_burst(r, 0.7), 0.05, -3).x), 0.7,
                         extra=[(decay(hp(src("oga/hiss-4", 0, None, -5), 1200), 0.5), 0.06, -5), (decay(src("oga/spray-2", 0, None, -4), 0.6), 0.1, -9)]),
        second="glass", space="plate",
    ),
    "ice_lance": Voice(
        "glass", ((12, 14, 16, 19, 21), (12, 16, 19, 16, 24)), (12, 16, 19, 24),
        lambda r, e: norm(Mix(1.2).add(ice_creak(r, 0.7)).add(ice_shatter(r, e * 0.4, 1.0), 0.02, -7).x), frost_bed,
        lambda r: launch(r, norm(Mix(1.4).add(hit(f"rpg/drawKnife{int(r.integers(1, 4))}", -2)).add(ice_shatter(r, 0.3, 0.9), 0.02, -4).add(away(glass_tone(r, 24, 1.2), 3, -10, 0.3), 0, -5).x), 3, 0.35, "plate"),
        lambda r: strike(r, ice_shatter(r, 1.0, 2.4), 0.45, "hall", 2.8, extra=[(play(r, "glass", 24, 1.6), 0.01, -9)]),
        lock=lambda r, e: hit(pick(r, GLASS_BIG), r.uniform(-8, -4)), second="violin", space="sky", pulse=1.0, accent_db=-2,
        tags={"drone": "violin"}, drone=(-0, 7),
    ),
    "thunder": Voice(
        "timp", ((-15, -15, -12, -8, -5), (-15, -12, -12, -5, -3)), (-15, -12, -8, -5),
        lambda r, e: bolt_crack(r, e * 0.7), lambda r, d: norm(bolt_bed(r, d) + rumble(r, d) * 0.8),
        lambda r: _thunder(r, 1.0, 5.0),
        lambda r: strike(r, bolt_crack(r, 1.0, 2.4), 0.8, dur=3.8, extra=[(decay(src("bb/146-thunder", 0, 4), 1.0), 0.05, -3)]),
        second="horn", space="valley", pulse=3.0, tags={"drone": "tuba"},
    ),
    "meteor": Voice(
        "tuba", ((-24, -20, -17, -15, -12), (-24, -22, -17, -12, -8)), (-24, -17, -12, -8),
        lambda r, e: norm(Mix(1.8).add(rock_slam(r, e)).add(fire_burst(r, e), 0.02, -4).x), lambda r, d: norm(rumble(r, d) + fire_bed(r, d) * 0.5),
        lambda r: _falling(r, 1.6),
        lambda r: strike(r, norm(Mix(3).add(rock_slam(r, 1.0, 2.4)).add(fire_burst(r, 1.0, 2.6), 0.01, -2).x), 1.0, dur=4.5),
        lock=lambda r, e: drum(r, -6), second="horn", space="valley", pulse=1.5, tags={"drone": "tuba"},
    ),
    "stalactites": Voice(
        "piano", ((24, 21, 19, 16, 12), (21, 19, 16, 14, 12)), (0, 7, 12, 16),
        lambda r, e: norm(Mix(1.4).add(ice_creak(r, 0.9)).add(debris(r, 1.2), 0, -9).add(ice_shatter(r, e * 0.5), 0.05, -8).x),
        lambda r, d: norm(frost_bed(r, d) + stone_bed(r, d) * 0.35),
        lambda r: launch(r, norm(Mix(1.8).add(ice_creak(r, 1.0)).add(away(src("oga/whoosh-1", 0.2, 1.4), 6, -8), 0, -5).x), 0, 0.4, "cave"),
        lambda r: strike(r, norm(Mix(2.4).add(ice_shatter(r, 0.8, 2.0)).add(ice_shatter(r, 0.5, 1.4), 0.12, -4, 0.5).add(rock_slam(r, 0.4), 0, -6).x), 0.55, "cave"),
        lock=lambda r, e: hit(pick(r, STONE), -4), second="glass", space="cave", pulse=1.0, lead_db=-3,
    ),
    "plasma": Voice(
        "force", ((-12, -10, -8, -5, -3), (-12, -5, -8, -3, 0)), (-12, -5, 0, 4),
        lambda r, e: norm(Mix(1.0).add(zap(r, True, 0.5)).add(bolt_crack(r, e * 0.4, 1.0), 0, -6).x), lambda r, d: norm(bolt_bed(r, d) + norm(tile(src("sci/engineCircular_002"), d)) * 0.6),
        lambda r: launch(r, norm(Mix(1.4).add(zap(r, False, 0.8)).add(hit(f"sci/laserLarge_00{int(r.integers(5))}", -4), 0, -2).x), 0, 0.7),
        lambda r: strike(r, norm(Mix(2).add(bolt_crack(r, 0.7)).add(fire_burst(r, 0.6), 0, -3).x), 0.5, "hall", 2.6),
        lock=lambda r, e: hit(f"sci/laserSmall_00{int(r.integers(5))}", -9), second="bone", space="plate", pulse=4.0, lead_db=-5,
    ),
    "charged_lance": Voice(
        "violin", ((7, 9, 12, 14, 16), (4, 7, 9, 14, 19)), (4, 7, 12, 16),
        lambda r, e: norm(Mix(1.2).add(hit(f"rpg/drawKnife{int(r.integers(1, 4))}", r.uniform(-5, 1))).add(zap(r, True, 0.45), 0.02, -4).x),
        lambda r, d: norm(bolt_bed(r, d) * 0.7 + frost_bed(r, d) * 0.8),
        lambda r: launch(r, norm(Mix(1.5).add(bolt_crack(r, 0.45)).add(away(glass_tone(r, 19, 1.2), 5, -9, 0.3), 0, -5).add(hit("rpg/knifeSlice2", -4), 0, -5).x), 2, 0.5, "plate"),
        lambda r: strike(r, norm(Mix(2.4).add(ice_shatter(r, 0.8, 2)).add(bolt_crack(r, 0.8, 1.8), 0, -1).x), 0.55, "hall", 3.0),
        lock=lambda r, e: hit(pick(r, METAL), 2), second="glass", space="plate", pulse=3.0, tags={"drone": "violin"}, drone=(0, 4),
    ),
    "earthquake": Voice(
        "tuba", ((-24, -24, -20, -17, -12), (-24, -22, -24, -17, -15)), (-24, -17, -12),
        lambda r, e: rock_slam(r, e), stone_bed,
        lambda r: launch(r, norm(Mix(3.0).add(rock_slam(r, 1.0, 2.0)).add(rock_slam(r, 0.6), 0.18, -4, 0.4).add(decay(rumble(r, 3.0), 1.0, 0.4), 0, -3).add(debris(r, 2.5), 0.1, -7).x), -9, 1.0, "valley", 3.4),
        lambda r: strike(r, norm(Mix(3).add(rock_slam(r, 1.0, 2.4)).add(debris(r, 2.8, 36), 0.06, -5).x), 0.9),
        lock=lambda r, e: drum(r, -8), space="cave", pulse=2.5, lead_db=-6, accent_db=-1, tags={"drone": "tuba"},
    ),
    "magnetism": Voice(
        "metal", ((-12, -5, 0, 2, 7), (-10, -5, -3, 4, 9)), (-12, -5, 2, 7),
        lambda r, e: norm(Mix(1.1).add(gather(r, hit(pick(r, METAL), -6), 0.16)).add(hit(pick(r, METAL), r.uniform(-9, -3)), 0.15, 0).add(zap(r, True, 0.35), 0, -9).x),
        lambda r, d: norm(norm(tile(src("sci/engineCircular_001"), d)) + bolt_bed(r, d) * 0.4 + norm(stretch(src("bb/180-gong"), d + 0.3, 0.3))[: int(d * SR)] * 0.5),
        lambda r: launch(r, norm(Mix(1.8).add(zap(r, True, 0.7)).add(norm(bend(src("sci/engineCircular_003", 0, 1.6), -10, 12)), 0, -4).x), -8, 0.7),
        lambda r: strike(r, norm(Mix(2.4).add(rock_slam(r, 0.9)).add(hit(pick(r, METAL), -9), 0, -2).add(tuned("hit/impactBell_heavy_001", -12), 0, -5).x), 0.7, "hall", 3.0),
        lock=lambda r, e: hit(pick(r, PLATE), -6), second="force", space="plate", pulse=2.0,
    ),
    "echo_fire": Voice(
        "choir", ((0, 4, 7, 9, 12), (0, 2, 7, 4, 12)), (0, 7, 12, 16),
        lambda r, e: fire_burst(r, e, 0.9), lambda r, d: norm(arc_bed(r, d) + fire_bed(r, d) * 0.45),
        lambda r: launch(r, echoes(norm(fire_burst(r, 0.6, 1.0) + arc_bloom(r, 0.6, 1.0) * 0.6), 0.2, 3, -5), -6, 0.6, "plate", 2.4),
        lambda r: strike(r, echoes(fire_burst(r, 0.9, 1.4), 0.19, 4, -5), 0.6, "hall", 3.2, extra=[(arc_bloom(r, 0.8), 0, -5)]),
        second="bone", echo=0.17, space="plate",
    ),
    "echo_ice": Voice(
        "glass", ((7, 12, 16, 14, 19), (9, 12, 14, 19, 24)), (7, 12, 16, 24),
        lambda r, e: norm(Mix(0.8).add(hit(pick(r, GLASS_BIG), -3)).add(ice_creak(r, 0.5), 0, -6).x), lambda r, d: norm(arc_bed(r, d, 0) * 0.7 + frost_bed(r, d)),
        lambda r: launch(r, echoes(norm(Mix(1.0).add(ice_shatter(r, 0.3, 0.8)).add(glass_tone(r, 19, 0.9), 0, -5).x), 0.21, 3, -5, 1), 2, 0.3, "sky", 2.4),
        lambda r: strike(r, echoes(ice_shatter(r, 0.8, 1.2), 0.18, 4, -5), 0.4, "sky", 3.0, extra=[(arc_bloom(r, 0.6), 0, -7)]),
        second="choir", echo=0.21, space="sky", pulse=1.0,
    ),
    "orbital_cannon": Voice(
        "horn", ((-12, -12, -5, 0, 4), (-12, -8, -5, 2, 7)), (-12, -5, 0, 7),
        lambda r, e: norm(Mix(1.4).add(hit(pick(r, PLATE), -8)).add(hit("kit/mechanical-lock-heavy", -7), 0.03, -2).add(zap(r, True, 0.6), 0.04, -8).x),
        lambda r, d: norm(norm(tile(src("sci/spaceEngineLarge_002"), d)) + bolt_bed(r, d) * 0.45 + norm(tile(src("sci/computerNoise_001", 0, 5, -12), d)) * 0.08),
        lambda r: launch(r, norm(Mix(2.2).add(norm(bend(src("sci/engineCircular_004", 0, 2.2), -12, 14))).add(boom(r, 0.6), 0, -4).x), -8, 0.9, "valley", 2.8),
        lambda r: strike(r, norm(Mix(3.2).add(_thunder(r, 1.0, 3.2)).add(hit("sci/laserLarge_002", -12), 0, -2).x), 1.0, dur=4.4),
        lock=lambda r, e: hit("kit/mechanical-latch-heavy", -8), second="metal", space="valley", pulse=2.0, tags={"drone": "horn"}, drone=(-12, -5),
    ),
    "gravity": Voice(
        "choir", ((12, 9, 4, 0, -5), (7, 4, 2, -3, -5)), (-12, -5, 0),
        lambda r, e: norm(Mix(1.4).add(bend(norm(rev(verb(drum(r, 0, 0.8), "cave", -6))[: int(0.9 * SR)]), 5, -9)).add(sub(180, 32, 1.1, 0.25, 0.4), 0, -2).x),
        lambda r, d: norm(arc_bed(r, d, -12) + norm(fit(stretch(src("sp/ambi_haunted_hum"), d / 9.7 + 0.1, 0.4), d)) + rumble(r, d) * 0.6),
        lambda r: launch(r, norm(Mix(3.2).add(bend(norm(wind_bed(r, 2.6)), 6, -14), 0, -4).add(sub(220, 26, 2.8, 0.6, 1.2, 1.5), 0, 0).add(arc_bloom(r, 0.9, 2.4, -12), 0, -3).x), -11, 0.9, "cave", 4.0),
        lambda r: strike(r, norm(Mix(2.6).add(gather(r, boom(r, 0.5), 0.35), 0, -6).add(boom(r, 1.0), 0.33, 0).add(arc_bloom(r, 1.0, 2, -12), 0.33, -4).x), 0.4, "cave"),
        second="tuba", space="cave", pulse=1.0, accent_db=-4,
    ),
    "resonance": Voice(
        "bell", ((0, 7, 12, 16, 19), (4, 7, 12, 14, 24)), (0, 4, 7, 12, 16),
        lambda r, e: norm(Mix(1.6).add(src("kit/shimmer-medium-soft")).add(glass_tone(r, 12, 1.4), 0, -6).x), lambda r, d: norm(arc_bed(r, d) * 0.6 + norm(fit(src("sp/ambi_glass_hum"), d))),
        lambda r: launch(r, norm(Mix(5).add(_chordhit(r, "bell", (-12, 0, 4, 7, 12, 16), 4.6, 0.05)).add(choir(r, 12, 4.0) * np.linspace(1, 0, int(4 * SR))[:, None], 0.05, -8).x), 0, 0.5, "sky", 5.4, wet=-8),
        lambda r: strike(r, _chordhit(r, "bell", pick(r, ((0, 7, 16), (4, 12, 19), (7, 12, 16))), 2.4, 0.02), 0.35, "sky", 3.0),
        lock=lambda r, e: hit("sp/perc_bell", -14), second="choir", space="sky", pulse=0.5, lead_db=-2,
    ),
    "tornado": Voice(
        "spic", ((-12, -10, -8, -5, 0), (-12, -8, -5, -3, 2)), (-12, -5, 0, 4),
        lambda r, e: gust(r, e), lambda r, d: _twister(r, d),
        lambda r: launch(r, norm(Mix(3).add(_twister(r, 2.8) * np.linspace(1, 0.1, int(2.8 * SR))[:, None]).add(gust(r, 1.0), 0, -2).x), -8, 0.7, "valley", 3.4),
        lambda r: strike(r, norm(Mix(2).add(gust(r, 1.0, 1.6)).add(debris(r, 1.6, 14), 0.05, -8).x), 0.45, dur=2.8),
        lock=lambda r, e: tuned("sp/tabla_ghe5", -24), second="cello", pulse=3.0, tags={"drone": "cello"},
    ),
    "firestorm": Voice(
        "spic", ((-12, -5, -8, -3, 0), (-12, -10, -5, 0, 4)), (-12, -8, -5, 0),
        lambda r, e: norm(Mix(1.5).add(fire_burst(r, e)).add(gust(r, e), 0, -2).x), lambda r, d: norm(_twister(r, d) + fire_bed(r, d)),
        lambda r: launch(r, norm(Mix(3).add(_twister(r, 2.6) * np.linspace(1, 0.1, int(2.6 * SR))[:, None], 0, -3).add(fire_burst(r, 1.0, 2.2)).x), -7, 0.9, "valley", 3.2),
        lambda r: strike(r, norm(Mix(2.4).add(fire_burst(r, 1.0, 2.2)).add(gust(r, 0.9), 0.03, -3).x), 0.7),
        lock=lambda r, e: hit(pick(r, TOM[:3]), -4), second="bone", pulse=3.0, tags={"drone": "bone"},
    ),
    "blizzard": Voice(
        "violin", ((12, 9, 14, 16, 19), (12, 14, 9, 19, 21)), (7, 12, 14, 19),
        lambda r, e: norm(Mix(1.4).add(gust(r, e)).add(grains(r, GLASS, 1.2, 24, (4, 14), (-20, 0), glen=0.2), 0, -5, lo=1500).x),
        lambda r, d: norm(_twister(r, d) + frost_bed(r, d) * 0.8),
        lambda r: launch(r, norm(Mix(2.6).add(gust(r, 1.0, 1.8)).add(frost_bed(r, 2.4) * np.linspace(1, 0, int(2.4 * SR))[:, None], 0, -3).x), -2, 0.4, "sky", 3.0),
        lambda r: strike(r, norm(Mix(2).add(ice_shatter(r, 0.5, 1.6)).add(gust(r, 0.6), 0, -4).x), 0.3, "sky", 2.4),
        lock=lambda r, e: hit("oga/ice-2", 3, 0.5), second="glass", space="sky", pulse=1.5, tags={"drone": "violin"}, drone=(0, 7),
    ),
    "tempest": Voice(
        "timp", ((-12, -15, -8, -12, -5), (-15, -8, -12, -5, -3)), (-15, -8, -5, -3),
        lambda r, e: norm(Mix(1.6).add(bolt_crack(r, e * 0.6)).add(gust(r, e), 0, -3).x), lambda r, d: norm(_twister(r, d) + bolt_bed(r, d) * 0.6 + norm(tile(src("oga/rain-2", 0, 9), d)) * 0.4),
        lambda r: _thunder(r, 0.8, 4.4),
        lambda r: strike(r, norm(Mix(2.2).add(bolt_crack(r, 0.9, 2)).add(gust(r, 0.8), 0, -5).x), 0.65),
        second="spic", space="valley", pulse=4.0, tags={"drone": "cello"},
    ),
    "sandstorm": Voice(
        "tabla", ((0, 2, 7, 4, 9), (0, 7, 4, 9, 12)), (0, 7, 12),
        lambda r, e: norm(Mix(1.4).add(fade(sand_bed(r, 1.0), 0.03, 0.7)).add(gust(r, e), 0, -5).add(debris(r, 1.0, 18), 0, -8).x), sand_bed,
        lambda r: launch(r, norm(Mix(2.6).add(fade(sand_bed(r, 2.4), 0.02, 1.8)).add(gust(r, 1.0), 0, -2).x), -4, 0.5, "hall", 2.8),
        lambda r: strike(r, norm(Mix(2).add(rock_slam(r, 0.5)).add(fade(sand_bed(r, 1.6), 0.005, 1.4), 0, -2).x), 0.4, "hall", 2.4),
        lock=lambda r, e: hit(pick(r, ("sp/tabla_ghe2", "sp/tabla_ghe4", "sp/tabla_ghe7")), -3), second="cello", pulse=3.0, lead_db=-2, tags={"drone": "cello"},
    ),
    "echo_wind": Voice(
        "choir", ((7, 12, 9, 14, 16), (4, 9, 12, 16, 14)), (4, 7, 12, 19),
        lambda r, e: gust(r, e, 0.8), lambda r, d: norm(arc_bed(r, d, 4) * 0.8 + _twister(r, d) * 0.8),
        lambda r: launch(r, echoes(norm(gust(r, 0.8, 1.0) + arc_bloom(r, 0.5, 1.0) * 0.6), 0.23, 3, -5, 1), -2, 0.3, "sky", 2.6),
        lambda r: strike(r, echoes(gust(r, 0.9, 1.1), 0.2, 4, -5), 0.3, "sky", 2.8, extra=[(arc_bloom(r, 0.6, 1.6, 4), 0, -6)]),
        second="violin", echo=0.23, space="sky", pulse=1.5,
    ),
    "elemental_storm": Voice(
        "horn", ((-12, -8, -5, 0, 4), (-12, -5, -3, 2, 7)), (-12, -5, 0, 4, 7),
        lambda r, e: norm(Mix(1.8).add(pick(r, (bolt_crack, fire_burst, ice_shatter))(r, e)).add(gust(r, e), 0.02, -4).add(rock_slam(r, e * 0.5), 0, -7).x),
        lambda r, d: norm(_twister(r, d) + bolt_bed(r, d) * 0.6 + rumble(r, d) * 0.7),
        lambda r: _thunder(r, 1.0, 4.4),
        lambda r: strike(r, _thunder(r, 0.9, 3.4), 0.7, dur=4.0),
        lock=lambda r, e: drum(r, -4), second="timp", space="valley", pulse=3.0, tags={"drone": "horn"}, drone=(-24 + 12, -5),
    ),
    "thunder_glacier": Voice(
        "metal", ((-12, -8, -5, 0, 7), (-12, -10, -3, 0, 4)), (-12, -5, 0, 7),
        lambda r, e: norm(Mix(1.8).add(ice_creak(r, 1.0), 0, 0).add(ice_shatter(r, e), 0.03, -3).add(bolt_crack(r, e * 0.5), 0.02, -5).x),
        lambda r, d: norm(frost_bed(r, d) + rumble(r, d) + bolt_bed(r, d) * 0.4),
        lambda r: norm(Mix(1.8).add(_falling(r, 1.8)).add(ice_creak(r, 1.5), 0, -3).x),
        lambda r: strike(r, norm(Mix(4).add(ice_shatter(r, 1.0, 3.0)).add(_thunder(r, 0.9, 4.0), 0.03, -2).add(ice_creak(r, 1.6), 0.4, -7).x), 1.0, dur=5.2),
        lock=lambda r, e: drum(r, -6), second="glass", space="cave", pulse=1.5, tags={"drone": "tuba"},
    ),
    "supernova": Voice(
        "violin", ((0, 4, 7, 12, 16), (0, 7, 9, 14, 19)), (0, 7, 12, 16, 19),
        lambda r, e: norm(Mix(1.5).add(gather(r, bell(r, 12, 0.8), 0.3)).add(arc_bloom(r, e), 0.28, 0).x),
        lambda r, d: norm(arc_bed(r, d) + fire_bed(r, d) * 0.4 + norm(glass_tone(r, 19, d)) * 0.3),
        lambda r: launch(r, norm(Mix(2.2).add(arc_bloom(r, 1.0, 2.0)).add(gather(r, boom(r, 0.6), 0.9), 0, -3).x), -5, 0.8, "sky", 2.6),
        lambda r: strike(r, norm(Mix(5).add(boom(r, 1.0, 3.5)).add(_chordhit(r, "bell", (0, 7, 12, 16, 19), 4.0, 0.03), 0.02, -4).add(fire_burst(r, 1.0, 2.6), 0, -2).add(decay(rumble(r, 4.5), 1.6, 0.6), 0, -5).x), 1.0, "sky", 7.0, wet=-9),
        lock=lambda r, e: hit("sp/bass_hit_c", -3), second="choir", space="sky", pulse=1.0, tags={"drone": "violin"}, drone=(0, 7),
    ),
    "star_rain": Voice(
        "chime", ((24, 28, 31, 26, 36), (19, 24, 28, 33, 31)), (12, 19, 24, 28),
        lambda r, e: norm(Mix(1.4).add(src(pick(r, ("kit/shimmer-long-sparkle", "kit/shimmer-medium-sparkle")), 0, None, r.uniform(-3, 2))).add(away(src("oga/whoosh-1", 0.2, 0.9, 5), 4, -10, 0.3), 0, -6).x),
        lambda r, d: norm(arc_bed(r, d, 7) + norm(grains(r, SPARKLE, d, 14, (4, 16), (-20, 0), glen=0.4)) * 0.5),
        lambda r: launch(r, _starfall(r, 3.0), 4, 0.35, "sky", 3.8, wet=-9),
        lambda r: strike(r, norm(Mix(2).add(_chordhit(r, "chime", [pick(r, PENTA) + 12 * j for j in (1, 2)], 1.8, 0.03)).add(arc_bloom(r, 0.6), 0, -2).x), 0.35, "sky", 2.6),
        lock=lambda r, e: hit("sp/elec_soft_kick", 0), second="warmbell", space="sky", pulse=1.0, lead_db=-3, accent_db=-6, tags={"drone": "violin"}, drone=(7, 12),
    ),
    "eruption": Voice(
        "bone", ((-24, -17, -20, -12, -8), (-24, -20, -15, -12, -5)), (-24, -17, -12, -8),
        lambda r, e: norm(Mix(1.8).add(fire_burst(r, e)).add(rock_slam(r, e), 0, -2).add(lp(src("oga/bubbles-1", 2.8, 1.5, -10), 900), 0, -4).x), lava_bed,
        lambda r: launch(r, norm(Mix(3).add(rock_slam(r, 1.0, 2.0)).add(lava_bed(r, 2.6) * np.linspace(1, 0, int(2.6 * SR))[:, None], 0.05, -3).x), -9, 1.0, "cave", 3.4),
        lambda r: strike(r, norm(Mix(4).add(fire_burst(r, 1.0, 3.0)).add(rock_slam(r, 1.0, 2.4), 0, -1).add(debris(r, 3.4, 30), 0.3, -6).add(lava_bed(r, 3.6) * np.linspace(1, 0, int(3.6 * SR))[:, None], 0.1, -6).x), 1.0, dur=5.4),
        lock=lambda r, e: drum(r, -7), second="tuba", space="cave", pulse=2.0, tags={"drone": "tuba"},
    ),
}


def _starfall(r, dur):
    """Estrellas que caen, cada una con su nota."""
    m = Mix(dur)
    for i in range(9):
        a = i * dur / 11 + r.uniform(0, 0.08)
        m.add(modal(hz(12 * int(r.integers(1, 4)) + pick(r, PENTA)), 1.0, dec=0.3, r=r), a, -5 - r.uniform(0, 5), r.uniform(-0.9, 0.9))
        m.add(away(src(pick(r, AIR), 0, None, r.uniform(2, 8)), 5, -9, 0.25), a, -10, r.uniform(-0.9, 0.9))
    return norm(m.x)


def jobs():
    """(nombre, función(r), opciones) de cada archivo de los hechizos."""
    out = []
    for sid, v in VOICES.items():
        for k in range(2):
            t = "" if k == 0 else "_b"
            out.append((f"sfx_charge_{sid}_start_01{t}", lambda r, v=v, k=k: charge_start(v, r, k), {"lvl": "charge_start"}))
            out.append((f"sfx_charge_{sid}_full_01{t}", lambda r, v=v, k=k: charge_full(v, r, k), {"lvl": "charge_full"}))
            for i in range(5):
                out.append((f"sfx_charge_{sid}_ring_{i + 1:02d}{t}", lambda r, v=v, i=i, k=k: charge_ring(v, r, i, k), {"lvl": "charge_ring", "up": 0.6 * i}))
        out.append((f"amb_charge_{sid}_loop", lambda r, v=v: charge_loop(v, r), {"lvl": "charge_loop"}))
        for i in range(3):
            out.append((f"sfx_{sid}_cast_{i + 1:02d}", lambda r, v=v: v.cast(r), {"lvl": "cast_" + sid}))
            if sid != "meteor":  # su golpe es el estruendo de MeteorRock (`sfx_meteor_boom_01`)
                out.append((f"sfx_{sid}_impact_{i + 1:02d}", lambda r, v=v: v.impact(r), {"lvl": "impact_" + sid}))
    return out
