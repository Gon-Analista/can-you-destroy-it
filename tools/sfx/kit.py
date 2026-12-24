"""Taller de sonido: cortar, afinar, estirar, filtrar, dar espacio y juntar capas.

Todo va en estéreo a 44,1 kHz, `float64` de forma (n, 2). `src()` y `hit()` traen una grabación
con el pico a 0 dB, así los dB de cada capa se leen como un volumen de mezcla.
"""
import json
import zlib
from functools import lru_cache

import numpy as np
import soundfile as sf
from scipy.ndimage import map_coordinates
from scipy.signal import butter, fftconvolve, sosfilt, sosfiltfilt

import sources

SR = 44100


def db(x):
    return 10.0 ** (x / 20.0)


def rng_for(*key):
    return np.random.default_rng(zlib.crc32("|".join(map(str, key)).encode()))


def pick(r, seq):
    return seq[int(r.integers(len(seq)))]


def st(x):
    """A estéreo."""
    x = np.asarray(x, float)
    return np.repeat(x[:, None], 2, 1) if x.ndim == 1 else x


def norm(x):
    p = np.abs(x).max() if len(x) else 0
    return x / p if p > 1e-9 else x


# ------------------------------------------------------------------ grabaciones
@lru_cache(256)
def _load(name):
    x, sr = sf.read(sources.find(name), always_2d=True)
    x = x[:, :2] if x.shape[1] > 1 else np.repeat(x, 2, 1)
    x = x - x.mean(0)
    if sr != SR:
        x = _rate(x, sr / SR)
    x.setflags(write=False)
    return x


def _rate(x, r):
    if r > 1.02:
        x = lp(x, 0.46 * SR / r, 4)
    pos = np.arange(0, len(x) - 1, r)
    return np.stack([map_coordinates(x[:, c], [pos], order=3, mode="nearest") for c in range(2)], 1)


def rate(x, semis):
    """Cambia de tono como una cinta: más grave = más largo."""
    return x if abs(semis) < 1e-3 else _rate(st(x), 2 ** (semis / 12))


def bend(x, a, b, curve=1.0):
    """Tono que se desliza de `a` a `b` semitonos a lo largo del sonido (Doppler, subidas)."""
    x = st(x)
    k = np.linspace(0, 1, len(x) * 3) ** curve
    pos = np.cumsum(2 ** ((a + (b - a) * k) / 12))
    pos = pos[pos < len(x) - 1]
    return np.stack([map_coordinates(x[:, c], [pos], order=3, mode="nearest") for c in range(2)], 1)


def src(name, t0=0.0, dur=None, p=0.0):
    x = _load(name)
    a = int(t0 * SR)
    x = x[a : a + int(dur * SR)] if dur else x[a:]
    return norm(rate(fade(x, 0.002 if t0 else 0, 0.01), p))


def hit(name, p=0.0, dur=None):
    """Una toma de golpe recortada en su ataque."""
    x = _load(name)
    e = np.abs(x).max(1)
    a = max(0, int(np.argmax(e > 0.12 * e.max())) - 40)
    x = x[a : a + int(dur * SR)] if dur else x[a:]
    return norm(rate(fade(x, 0.0005, 0.02 if dur else 0.005), p))


# ------------------------------------------------------------------ filtros y envolventes
def _f(kind, f, order):
    f = np.clip(np.asarray(f, float), 10, SR * 0.49)
    return butter(order, f, kind, fs=SR, output="sos")


def lp(x, f, order=2):
    return sosfilt(_f("low", f, order), x, axis=0)


def hp(x, f, order=2):
    return sosfilt(_f("high", f, order), x, axis=0)


def bp(x, lo, hi, order=2):
    return sosfilt(_f("band", (lo, hi), order), x, axis=0)


def shelf(x, f, gain_db):
    """Sube o baja lo que queda por encima de `f` (sin fase rara)."""
    low = sosfiltfilt(_f("low", f, 1), x, axis=0)
    return low + (x - low) * db(gain_db)


def taxis(dur):
    return np.arange(int(dur * SR)) / SR


def fade(x, a=0.0, b=0.0):
    x = np.array(x, float)
    na, nb = min(int(a * SR), len(x)), min(int(b * SR), len(x))
    sh = (-1,) + (1,) * (x.ndim - 1)
    if na:
        x[:na] *= np.sin(np.linspace(0, np.pi / 2, na)).reshape(sh) ** 2
    if nb:
        x[-nb:] *= np.cos(np.linspace(0, np.pi / 2, nb)).reshape(sh) ** 2
    return x


def decay(x, tau, hold=0.0):
    t = np.arange(len(x)) / SR
    return fade(x * np.exp(-np.clip(t - hold, 0, None) / tau)[:, None], 0, 0.06)


def swell(x, power=2.0):
    """Crece desde nada hasta el final."""
    return x * (np.linspace(0, 1, len(x)) ** power)[:, None]


def rev(x):
    return x[::-1]


def fit(x, dur):
    n = int(dur * SR)
    return x[:n] if len(x) >= n else np.pad(x, ((0, n - len(x)), (0, 0)))


def sat(x, drive=1.5):
    return np.tanh(x * drive) / np.tanh(drive)


def tremolo(x, hz, depth, r=None):
    t = np.arange(len(x)) / SR
    ph = r.uniform(0, 6.28) if r is not None else 0
    return x * (1 - depth * (0.5 + 0.5 * np.sin(2 * np.pi * hz * t + ph)))[:, None]


def pan(x, p):
    a = (np.clip(p, -1, 1) + 1) * np.pi / 4
    return x * np.array([np.cos(a), np.sin(a)]) * np.sqrt(2)


def sweep_pan(x, a, b):
    ang = (np.linspace(a, b, len(x)) + 1) * np.pi / 4
    return x * np.stack([np.cos(ang), np.sin(ang)], 1) * np.sqrt(2)


def wide(x, amount=0.5, seed=0):
    """Ensancha una toma mono con dos versiones algo desfasadas (los graves se quedan al centro)."""
    x = st(x)
    low = lp(x, 180, 2)
    h = x - low
    d = int((0.009 + 0.004 * (seed % 3)) * SR)
    late = np.pad(h, ((d, 0), (0, 0)))[: len(h)]
    side = (late * amount) * np.array([1.0, -1.0])
    return low + h + side


def stretch(x, factor, win=0.22, seed=1):
    """Estira muchísimo una toma sin cambiar el tono (Paulstretch): de un golpe sale un coro."""
    x = st(x)
    n = int(win * SR) // 2 * 2
    if len(x) < n:
        x = np.pad(x, ((0, n - len(x)), (0, 0)))
    w = np.hanning(n)[:, None]
    r = np.random.default_rng(seed)
    hop = n // 2
    total = int(len(x) * factor)
    out = np.zeros((total + n, 2))
    span = max(len(x) - n, 1)
    for i in range(0, total, hop):
        a = int(min(i / max(total, 1), 1.0) * span)
        s = np.abs(np.fft.rfft(x[a : a + n] * w, axis=0))
        ph = np.exp(2j * np.pi * r.random((len(s), 2)))
        out[i : i + n] += np.fft.irfft(s * ph, n, axis=0) * w
    return norm(out[:total])


def loop(x, xf=0.6):
    """Bucle sin costura: el final se funde con el principio."""
    n = int(xf * SR)
    body = np.array(x[: len(x) - n])
    k = np.linspace(0, np.pi / 2, n)[:, None]
    body[:n] = body[:n] * np.sin(k) + x[len(x) - n :] * np.cos(k)
    return body


def tile(x, dur, xf=0.4):
    """Repite una toma corta fundiendo los empalmes hasta llenar `dur`."""
    n, f = int(dur * SR), min(int(xf * SR), len(x) // 3)
    x = np.array(x)
    k = np.sin(np.linspace(0, np.pi / 2, f))[:, None]
    seg = x.copy()
    seg[:f] *= k
    seg[-f:] *= k[::-1]
    out = np.zeros((n + len(x), 2))
    i = 0
    while i < n:
        out[i : i + len(seg)] += seg
        i += len(seg) - f
    out[:f] += x[:f] * (1 - k)  # sin hueco al empezar
    return out[:n]


# ------------------------------------------------------------------ síntesis de apoyo
def sub(f0, f1, dur, tau=0.05, dec=None, drive=1.0):
    """Golpe subgrave que cae de f0 a f1."""
    t = taxis(dur)
    f = f1 + (f0 - f1) * np.exp(-t / tau)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / (dec or dur / 3))
    return st(fade(sat(x, drive) if drive > 1 else x, 0.002, 0.03))


def noise(r, dur, color=0.0):
    """Ruido estéreo; color 1 = rosa, 2 = marrón."""
    n = int(dur * SR)
    s = np.fft.rfft(r.standard_normal((n, 2)), axis=0)
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 20)[:, None]
    return norm(np.fft.irfft(s * f ** (-color / 2), n, axis=0))


def wobble(r, dur, hz=0.6, lo=0.3, hi=1.0):
    """Curva lenta y aleatoria (rachas)."""
    n = max(4, int(dur * hz * 4) + 4)
    pts = r.uniform(lo, hi, n)
    return np.interp(np.linspace(0, n - 1, int(dur * SR)), np.arange(n), pts)[:, None]


def modal(f, dur, partials=((1, 1, 1), (2.76, 0.5, 0.6), (5.4, 0.25, 0.35), (8.9, 0.12, 0.2)), dec=0.8, r=None):
    """Cristal o campana: modos (razón, nivel, duración relativa) con batido estéreo."""
    t = taxis(dur)
    out = np.zeros((len(t), 2))
    for q, a, d in partials:
        if f * q > 17000:
            continue
        for c in range(2):
            det = 1 + (0.0008 if c else -0.0008) + (r.uniform(-0.0006, 0.0006) if r is not None else 0)
            out[:, c] += a * np.sin(2 * np.pi * f * q * det * t) * np.exp(-t / (dec * d))
    return norm(fade(out, 0.001, dur * 0.3))


def grains(r, names, dur, rate_hz, p=(-3, 3), lvl=(-18, 0), dens=None, glen=0.3):
    """Lluvia de tomas sueltas (esquirlas, piedras, brasas). `dens(t 0..1)` reparte la densidad."""
    out = np.zeros((int(dur * SR) + SR, 2))
    for _ in range(r.poisson(dur * rate_hz)):
        t = r.random()
        if dens is not None and r.random() > dens(t):
            continue
        g = pan(decay(hit(pick(r, names), r.uniform(*p), glen), glen * 0.5), r.uniform(-0.8, 0.8)) * db(r.uniform(*lvl))
        a = int(t * dur * SR)
        g = g[: len(out) - a]
        out[a : a + len(g)] += g
    return norm(out[: int(dur * SR)])


def echoes(x, dt, n, gain_db=-6.0, semis=0.0, bright=5000):
    """Repeticiones que se alejan: más flojas, más oscuras y a los lados."""
    x = st(x)
    out = np.pad(x, ((0, int(dt * n * SR) + 1), (0, 0)))
    for i in range(1, n + 1):
        y = pan(lp(rate(x, semis * i), bright / (1 + 0.5 * i), 1), 0.7 * (-1) ** i) * db(gain_db * i)
        a = int(dt * i * SR)
        y = y[: len(out) - a]
        out[a : a + len(y)] += y
    return out


# ------------------------------------------------------------------ espacios
SPACES = {  # segundos de cola en graves y en agudos, retardo inicial (s), brillo (Hz)
    "room": (0.45, 0.25, 0.004, 9000),
    "plate": (1.5, 1.1, 0.008, 12000),
    "hall": (2.8, 1.5, 0.022, 8000),
    "cave": (3.4, 0.9, 0.03, 4500),
    "valley": (4.2, 1.2, 0.06, 5000),
    "sky": (4.5, 3.6, 0.03, 14000),
}


@lru_cache(None)
def impulse(space):
    lo, hi, pre, bright = SPACES[space]
    r = rng_for("ir", space)
    dur = max(lo, hi) * 1.3
    t = taxis(dur)[:, None]
    out = np.zeros((len(t), 2))
    edges = (60, 250, 800, 2500, 7000, 16000)
    for i in range(5):
        k = i / 4
        rt = lo * (1 - k) + hi * k
        out += bp(r.standard_normal((len(t), 2)), edges[i], edges[i + 1], 2) * 10 ** (-3 * t / rt)
    out = lp(out, bright, 1) * np.clip(t / 0.012, 0, 1)
    for _ in range(9):  # primeras reflexiones
        a = int(r.uniform(0.004, 0.07) * SR)
        out[a, int(r.integers(2))] += r.uniform(-1, 1) * np.abs(out).max() * 1.5
    if space == "valley":  # las montañas devuelven el golpe
        for at, g in ((0.34, 0.5), (0.72, 0.3), (1.15, 0.16)):
            a = int(at * SR)
            out[a:] += lp(out[: len(out) - a], 1800, 1) * g
    out = np.pad(out, ((int(pre * SR), 0), (0, 0)))
    return out / np.sqrt((out**2).sum(0).mean())


def verb(x, space, wet_db, lowcut=160):
    ir = impulse(space)
    send = hp(x, lowcut, 2)
    wet = np.stack([fftconvolve(send[:, c], ir[:, c]) for c in range(2)], 1)
    dry = np.pad(x, ((0, len(wet) - len(x)), (0, 0)))
    return dry + wet * db(wet_db)


# ------------------------------------------------------------------ mezcla
class Mix:
    def __init__(self, dur):
        self.x = np.zeros((int(dur * SR), 2))

    def add(self, x, at=0.0, lvl=0.0, p=0.0, lo=None, hi=None):
        """Capa en `at` s, a `lvl` dB, paneo `p`; `lo`/`hi`: corta por debajo / por encima (Hz)."""
        x = st(x)
        if lo:
            x = hp(x, lo)
        if hi:
            x = lp(x, hi)
        if p:
            x = pan(x, p)
        a = int(at * SR)
        if a < 0:
            x, a = x[-a:], 0
        room = max(0, len(self.x) - a)
        if len(x) > room:  # no cabe entera: se apaga en vez de cortarse
            x = fade(x[:room], 0, min(0.12, room / SR / 2))
        self.x[a : a + len(x)] += x * db(lvl)
        return self

    def done(self, space=None, wet=-14.0, drive=1.0, out=0.25):
        """Espacio, un poco de cinta caliente y final limpio."""
        x = self.x
        n = len(x)
        if space:
            x = verb(x, space, wet)[:n]
        x = hp(x, 24, 2)
        if drive > 1:
            x = sat(norm(x), drive)
        return fade(x, 0.0, out)


# ------------------------------------------------------------------ instrumentos (VSCO 2 y VCSL)
FAMILIES = {
    "horn": ("vs1", "vs2", "MOHorn_sus_"),
    "bone": ("vs1", "vs2", "tenortbn_sus_"),
    "tuba": ("vs1", "vs2", "Tuba3_sus_"),
    "cello": ("vs1", "vs2", "susvib_"),
    "spic": ("vs1", "vs2", "spic_"),
    "violin": ("vs1", "vs2", "VlnEns_susVib_"),
    "piano": ("vs1", "vs2", "Player_dyn2_"),
    "timp": ("vs1", "vs2", "Timpani"),
}


def f0_of(x, lo=30.0, hi=1200.0):
    """Tono de una nota: autocorrelación con preferencia por el periodo más corto que encaja."""
    a = int(0.12 * SR)
    m = x[a : a + int(0.7 * SR)].mean(1)
    if len(m) < 4000:
        m = x.mean(1)
    m = lp(m, min(hi * 4, 9000), 2)
    n = len(m)
    s = np.fft.rfft(m * np.hanning(n), 2 * n)
    ac = np.fft.irfft(np.abs(s) ** 2)[: n // 2]
    ac = ac / np.maximum(1 - np.arange(len(ac)) / n, 0.2)
    i0, i1 = int(SR / hi), min(int(SR / lo), len(ac) - 2)
    seg = ac[i0:i1]
    top = seg.max()
    for i in range(1, len(seg) - 1):
        if seg[i] > 0.86 * top and seg[i] >= seg[i - 1] and seg[i] >= seg[i + 1]:
            return SR / (i + i0)
    return SR / (int(seg.argmax()) + i0)


@lru_cache(None)
def tuning():
    """Tono de cada nota grabada (se mide una vez y se guarda junto a las grabaciones)."""
    cache = sources.ROOT / "tuning.json"
    if cache.exists():
        return json.loads(cache.read_text())
    out = {}
    for fam, (a, b, stem) in FAMILIES.items():
        out[fam] = {}
        for name in sources.index():
            pre, base = name.split("/", 1)
            if pre in (a, b) and base.startswith(stem):
                if fam == "piano" and not 2 <= int(base[-3:]) <= 32:
                    continue  # los extremos del teclado no se afinan bien
                if fam == "timp":  # el parche suena una octava por encima de su periodo
                    out[fam][name] = 2 * float(f0_of(_load(name), 25))
                else:
                    lo, hi = (150, 2500) if fam == "violin" else (25, 1200)
                    out[fam][name] = float(f0_of(_load(name), lo, hi))
    cache.write_text(json.dumps(out, indent=1))
    return out


def hz(semis):
    """Semitonos desde La3 (220 Hz)."""
    return 220.0 * 2 ** (semis / 12)


def inst(r, fam, semis, dur, att=0.01, rel=0.3):
    """Nota de un instrumento real (la grabación más cercana, afinada)."""
    f = hz(semis)
    table = tuning()[fam]
    ranked = sorted(table, key=lambda n: abs(np.log2(table[n] / f)))
    best = abs(np.log2(table[ranked[0]] / f))
    near = [n for n in ranked[:5] if abs(np.log2(table[n] / f)) < best + 0.03]
    name = pick(r, near)
    x = _load(name)
    e = np.abs(x).max(1)
    x = x[max(0, int(np.argmax(e > 0.05 * e.max())) - 60) :]
    x = rate(x, 12 * np.log2(f / table[name]))
    x = x[: int(dur * SR)]
    return norm(fade(x, att, min(rel, len(x) / SR * 0.6)))


def tuned(name, semis, dur=None, base=None):
    """Afina a la nota pedida la parcial más fuerte de una toma suelta (campana, vaso, tabla)."""
    x = _load(name)
    f = base or _peak(name)
    k = 12 * np.log2(hz(semis) / f)
    return hit(name, k, dur * 2 ** (k / 12) if dur else None)


@lru_cache(None)
def _peak(name):
    m = _load(name).mean(1)[: SR * 2]
    s = np.abs(np.fft.rfft(m * np.hanning(len(m)), 4 * SR))
    f = np.fft.rfftfreq(4 * SR, 1 / SR)
    s[f < 60] = 0
    return float(f[s.argmax()])


# ------------------------------------------------------------------ nivel
def loudness(x):
    """Sonoridad momentánea máxima (ponderación K, ventana de 0,3 s), en dB."""
    k = hp(shelf(x, 1500, 4.0), 60, 2)
    p = (k**2).sum(1)
    w = int(0.3 * SR)
    c = np.cumsum(np.concatenate([np.zeros(w), p]))
    return float(10 * np.log10((c[w:] - c[:-w]).max() / w + 1e-12))


def limit(x, ceil_db=-1.0):
    """Limitador con anticipación: recorta sólo los picos."""
    c = db(ceil_db)
    peak = np.abs(x).max(1)
    if peak.max() <= c:
        return x
    need = np.minimum(1, c / np.maximum(peak, 1e-9))
    w = int(0.004 * SR)
    from scipy.ndimage import minimum_filter1d, uniform_filter1d

    g = uniform_filter1d(minimum_filter1d(need, 2 * w + 1), w)
    rel = np.exp(-1 / (0.08 * SR))
    # Suelta despacio (en bloques, para no recorrer muestra a muestra).
    b = 32
    gb = np.array([g[i : i + b].min() for i in range(0, len(g), b)])
    k = rel**b
    for i in range(1, len(gb)):
        gb[i] = min(gb[i], 1 - (1 - gb[i - 1]) * k)
    slow = np.interp(np.arange(len(g)), np.arange(len(gb)) * b + b / 2, gb)
    return np.clip(x * np.minimum(g, slow)[:, None], -c, c)
