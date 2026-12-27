#!/usr/bin/env python3
"""The sound of the story: python3 tools/story_audio.py voice.mp3 music.mp3 [preview.wav]

Cuts the narrator's recording into data/story.json's pages, lengthens the music along its bars,
and builds the effects of every page out of the game's own sounds and a few drawn ones.
Writes assets/audio/Story/{music,<page>,<page>-fx}.ogg and the timing into data/story.json.
"""
import json, os, subprocess, sys
import numpy as np
from scipy.signal import butter, fftconvolve, resample_poly, sosfilt
from fractions import Fraction

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/audio/Story")
SFX = os.path.join(ROOT, "assets/audio/SFX")
rng = np.random.default_rng(7)

# --- the music ---------------------------------------------------------------------------------
BAR = 8 * 60 / 140
FIRST = 5.90                      # a downbeat of the recording
bar = lambda n: FIRST + n * BAR
# From bar to bar of the recording: up to the drums, the drums twice, the tense part again,
# the finale with two of its bars repeated, the last drums and the final stroke.
PARTS = [(0.0, bar(21)), (bar(19), bar(21)), (bar(6), bar(11)), (bar(21), bar(27)), (bar(25), bar(29)), (bar(29), 117.5)]

# --- the voice: page -> from, to in the recording ------------------------------------------------
VOICE = {
    "world": (0.0, 4.6), "guardians": (5.10, 9.5), "gift": (9.90, 12.5), "crowd": (12.86, 16.4),
    "touch": (16.72, 20.4), "doubt": (20.84, 25.75), "gaze": (26.16, 30.0), "reach": (30.30, 34.05),
    "absorb": (34.40, 38.25), "sunder": (38.57, 41.4), "ruin": (41.83, 45.95), "claim": (46.24, 49.45),
    "refuse": (49.85, 55.0), "turn": (55.35, 59.9), "forge": (60.55, 66.1), "throne": (66.46, 70.6),
    "shards": (70.95, 73.85), "love": (74.14, 77.0), "curious": (77.22, 79.05), "strong": (79.24, 81.0),
    "forever": (81.21, 82.9), "gate-stands": (83.18, 86.7), "gate-falls": (86.93, 91.3), "taken": (91.56, 94.95),
    "altar": (95.21, 99.0), "rise": (99.24, 104.2), "free": (104.42, 107.85), "last": (108.13, 113.5),
    "gate": (113.71, 118.7),
}
# Seconds of a page beyond its voice, and what a picture needs in any case.
LEAST = {"burst": 3.4, "turn": 5.4, "love": 5.6, "curious": 3.7, "strong": 3.6, "forever": 3.6,
         "gate-falls": 5.9, "free": 4.8, "rise": 5.6}
LEAD = 0.45
# These pages start on a stroke of the music (seconds of the finished track).
ANCHORS = {"burst": bar(11), "forge": bar(19), "gate-stands": bar(21) + 7 * BAR, "": bar(21) + 19 * BAR}


def load(path, stereo=False):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "2" if stereo else "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    a = np.frombuffer(raw, np.float32).astype(float)
    return a.reshape(-1, 2) if stereo else a


def save(name, a, quality):
    channels = 1 if a.ndim == 1 else 2
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(channels), "-i", "-",
                    "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", str(quality), os.path.join(OUT, name)],
                   input=np.clip(a, -1, 1).astype(np.float32).tobytes(), check=True)


def band(x, kind, f, order=2):
    return sosfilt(butter(order, f, kind, fs=SR, output="sos"), x)


T = lambda s: np.arange(int(s * SR)) / SR
noise = lambda s: rng.standard_normal(int(s * SR))
level = lambda x, peak=1.0: x * (peak / (np.abs(x).max() + 1e-9))


def env(s, up, down, power=2.0):
    t = T(s)
    return np.clip(t / max(up, 1e-4), 0, 1) ** 1.5 * np.exp(-np.maximum(t - up, 0) * power / down)


def hall(sec, seed=1):
    r = np.random.default_rng(seed)
    n = int(sec * 1.2 * SR)
    t = np.arange(n) / SR
    tail = band(r.standard_normal(n), "low", 1100) * 2 * np.exp(-6.9 * t / sec) + band(r.standard_normal(n), "low", 5000) * np.exp(-14 * t / sec)
    h = np.concatenate([np.zeros(int(0.02 * SR)), tail])
    return h / np.sqrt((h ** 2).sum())


def game(name, slow=1.0):
    """A sound of the pack, played slower and so lower by this much."""
    group = {"combat": "Combat", "creatures": "Creatures", "magic": "Magic", "world_traps": "World_Traps"}[name.rsplit("_", 1)[0] if name.count("_") < 2 else "world_traps"]
    path = next(f for f in sorted(os.listdir(os.path.join(SFX, group))) if f.startswith(name) and f.endswith(".ogg"))
    a = load(os.path.join(SFX, group, path))
    k = Fraction(slow).limit_denominator(20)
    a = resample_poly(a, k.numerator, k.denominator)
    # The pack is crisp and small: without its highest edge it sits in a hall.
    return level(band(a, "low", 7000))


def boom(s=3.0, start=95.0, end=28.0):
    t = T(s)
    f = end + (start - end) * np.exp(-t * 7)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 2.2)
    crack = band(noise(s), "low", 2600) * np.exp(-t * 6) * 0.9 + band(noise(s), "low", 420) * np.exp(-t * 1.7) * 1.5
    return level(np.tanh(2.2 * (body + crack * 0.6)))


def hit(s=1.2):
    t = T(s)
    return level(np.sin(2 * np.pi * (52 * t + 34 * (1 - np.exp(-t * 18)) / 18 * 2)) * np.exp(-t * 5) + band(noise(s), "low", 900) * np.exp(-t * 28) * 0.6)


def whoosh(s=0.9, low=250, high=2200, at=0.5):
    n = noise(s); t = T(s); peak = np.exp(-((t - s * at) / (s * 0.2)) ** 2)
    out = np.zeros_like(n)
    for i, f in enumerate(np.geomspace(low, high, 6)):
        out += band(n, "band", [f * 0.8, f * 1.25]) * np.exp(-((t - s * at - (i - 2.5) * 0.02) / (s * (0.24 - i * 0.02))) ** 2)
    return level(out * (0.3 + peak))


def wings(beats=2, gap=0.42):
    out = np.zeros(int((beats * gap + 0.8) * SR))
    for i in range(beats):
        w = whoosh(0.62, 90, 900, 0.4) + 0.35 * whoosh(0.62, 1500, 4000, 0.35)
        a = int(i * gap * SR); out[a:a + len(w)] += w * (1 - 0.15 * i)
    return level(out)


def heart(beats=3, gap=0.95):
    out = np.zeros(int((beats * gap + 0.5) * SR))
    for i in range(beats):
        for d, v in ((0, 1.0), (0.24, 0.7)):
            t = T(0.4); x = np.sin(2 * np.pi * (48 * t + 1.1 * (1 - np.exp(-t * 30)))) * np.exp(-t * 13) * np.clip(t / 0.006, 0, 1)
            x += band(x ** 3, "high", 90) * 0.8     # so that a phone's speaker has something to say
            a = int((i * gap + d) * SR); out[a:a + len(x)] += x * v
    return level(out)


def ring(partials, s, decay, seed=0):
    """Glass and steel: partials that belong to no chord."""
    t = T(s); r = np.random.default_rng(seed); out = 0
    for i, f in enumerate(partials):
        out = out + np.sin(2 * np.pi * f * t + r.uniform(0, 6)) * np.exp(-t * decay * (1 + i * 0.35)) / (1 + i * 0.4)
    return level(out * np.clip(t / 0.002, 0, 1))


def blade(s=1.4): return level(ring([1840, 2770, 4130, 5290, 6720], s, 3.2, 3) * 0.7 + 0.5 * np.pad(whoosh(0.35, 1500, 6000, 0.3), (0, int(s * SR) - int(0.35 * SR))))
def clang(s=1.6): return level(ring([410, 1030, 1610, 2390, 3570], s, 4.0, 5) + 0.5 * np.pad(hit(0.5), (0, int(s * SR) - int(0.5 * SR))))


def shimmer(s=3.0, base=587.33, rise=False):
    """The Heart: a slow glassy chord of the music's own key, beating with itself."""
    t = T(s); out = 0
    for i, k in enumerate([1, 1.5, 2, 3, 4]):
        f = base * k * (1 + (0.12 * t / s if rise else 0))
        out = out + sum(np.sin(2 * np.pi * np.cumsum(np.broadcast_to(f * d, t.shape)) / SR) for d in (0.997, 1.003)) * (0.6 + 0.4 * np.sin(2 * np.pi * (0.7 + i * 0.31) * t + i)) / (1 + i)
    return level(out * np.sin(np.pi * np.clip(t / s, 0, 1)) ** 0.8)


def glass(s=1.6, count=26):
    out = np.zeros(int(s * SR))
    for i in range(count):
        a = int(abs(rng.normal(0, 0.28)) * SR); g = ring(list(rng.uniform(1700, 7500, 3)), 0.5, 13, i) * rng.uniform(0.2, 1)
        if a + len(g) < len(out): out[a:a + len(g)] += g
    x = band(noise(0.12), "high", 2500) * np.exp(-T(0.12) * 40)
    out[:len(x)] += x * 1.2
    return level(out)


def riser(s=3.0):
    t = T(s); n = noise(s); out = np.zeros_like(n)
    for i, f in enumerate(np.geomspace(180, 5000, 9)):
        out += band(n, "band", [f * 0.85, f * 1.18]) * np.clip((t / s * 1.5 - i / 9), 0, 1) ** 2
    tone = np.sin(2 * np.pi * np.cumsum(70 * 2 ** (t / s * 2)) / SR) * (t / s) ** 2
    return level((out * 0.5 + tone) * (t / s) ** 1.6)


def rumble(s=3.0):
    return level(band(noise(s), "low", 130) * np.sin(np.pi * np.clip(T(s) / s, 0, 1)) ** 0.7 + 0.25 * band(noise(s), "band", [150, 480]) * np.abs(band(noise(s), "low", 9)) * 40 * np.sin(np.pi * T(s) / s))


def rocks(s=2.4, count=16):
    out = np.zeros(int(s * SR))
    for i in range(count):
        g = game("world_traps_08", rng.uniform(0.9, 2.6)) * rng.uniform(0.2, 0.8)
        a = int(rng.uniform(0, s * 0.6) ** 1.0 * SR); g = g[:len(out) - a]; out[a:a + len(g)] += g
    return level(out)


def crowd(voice, s=3.4, count=60, shouts=True):
    """A mob out of the narrator's own syllables, no two at one pitch, none to be understood."""
    out = np.zeros(int(s * SR))
    for i in range(count):
        a = int(rng.uniform(0, len(voice) - SR)); g = voice[a:a + int(rng.uniform(0.25, 0.7) * SR)]
        k = Fraction(1 / rng.uniform(1.15, 2.3)).limit_denominator(24)
        g = resample_poly(g, k.numerator, k.denominator); g = g * np.hanning(len(g))
        if rng.random() < 0.5: g = g[::-1]
        at = int(rng.uniform(0, s - 0.8) * SR); g = g[:len(out) - at]; out[at:at + len(g)] += g * rng.uniform(0.3, 1)
    out = np.tanh(level(out) * 2.4)
    if shouts:
        for at in np.linspace(0.5, s - 1.0, 5):
            g = game(rng.choice(["creatures_01", "creatures_08", "creatures_02"]), rng.uniform(1.3, 2.4)); a = int((at + rng.uniform(-.2, .2)) * SR); g = g[:len(out) - a]; out[a:a + len(g)] += g * 0.5
    return level(band(out, "high", 170) * np.sin(np.pi * np.clip(T(s) / s, 0, 1)) ** 0.5)


def march(s=3.6, gap=0.5):
    out = np.zeros(int((s + 0.8) * SR))
    for i in range(int(s / gap)):
        for j in range(4):
            g = (hit(0.5) * 0.8 + 0.3 * np.pad(band(noise(0.12), "band", [500, 2500]) * np.exp(-T(0.12) * 30), (0, int(0.38 * SR)))) * rng.uniform(0.4, 1)
            a = int((i * gap + rng.uniform(0, 0.05)) * SR); out[a:a + len(g)] += g
    return level(out)


def shout(slow=1.9, name="creatures_09"):
    x = game(name, slow); return level(np.tanh(2 * band(x, "high", 140)))


def cues(voice):
    """page -> [(second of the page, sound, loudness, side -1..1, share of the hall)]"""
    v = LEAD
    whisper = voice[int(24.80 * SR):int(25.65 * SR)][::-1]
    whisper = level(band(whisper, "high", 500))
    swordfall = [(0.0, whoosh(0.5, 900, 5000, 0.4), .5, -.3, .3)]
    return {
        "world": [(0.1, shimmer(4.8), .34, 0, .6), (0.0, rumble(4.5), .22, 0, .2)],
        "guardians": [(v + 1.95, blade(), .42, -.5, .5), (v + 3.0, wings(2), .75, .5, .4), (v + 3.2, shimmer(2.0, 880), .16, .4, .7)],
        "gift": [(0.3, shimmer(3.0, 440, True), .3, 0, .7)],
        "crowd": [(0.2, crowd(voice, 4.6), .62, 0, .45), (2.2, march(1.8, 0.34), .38, 0, .3), (2.0, game("world_traps_11", 2.0), .3, .5, .3)],
        "touch": [(0.0, crowd(voice, 1.6), .35, 0, .5), (v + .5, whoosh(0.5, 300, 3000), .5, -.4, .3), (v + .75, clang(), .7, -.2, .5), (v + 2.15, glass(1.4, 12), .5, .3, .6), (v + 2.2, game("magic_10", 2.2), .4, .3, .6)],
        "doubt": [(v + 2.9, whisper, .3, -.7, .8), (v + 4.5, whisper, .22, .7, .9), (v + 2.6, heart(3, .9), .55, 0, .1)],
        "gaze": [(0.2, heart(5, .92), .6, 0, .1), (1.6, shimmer(3.2, 293.66), .22, .3, .6)],
        "reach": [(v + .5, whoosh(1.0, 200, 3000, .6), .5, 0, .4), (v + 1.0, game("magic_09", 2.2), .5, .2, .6), (v + 2.35, shout(1.25), .34, .7, .95)],
        "absorb": [(0.0, riser(5.0), .75, 0, .2), (0.6, game("world_traps_09", 2.4), .4, -.4, .4), (2.2, game("world_traps_09", 1.8), .5, .4, .4), (2.9, shout(1.7), .5, -.2, .7)],
        "burst": [(0.0, boom(3.4), 1.0, 0, .55), (0.0, game("combat_03", 3.0), .8, 0, .4), (0.04, glass(2.2, 60), .6, .2, .6), (0.35, boom(2.6, 60, 24), .6, 0, .5), (0.5, rocks(3.0, 18), .5, -.1, .5)],
        "sunder": [(0.0, rocks(3.4, 22), .75, 0, .5), (0.2, rumble(3.4), .7, 0, .2), (v + .8, hit(1.2), .7, 0, .5)],
        "ruin": [(0.2, rocks(2.0, 6), .3, -.5, .6), (0.5, game("creatures_01", 3.0), .3, -.3, .8), (v + 2.9, ring([1210, 1930, 3110, 4620], 1.6, 4, 9), .55, .4, .7), (v + 2.9, hit(.7), .4, .4, .4)],
        "claim": [(v + .35, hit(1.2), .9, 0, .4), (v + .4, shout(2.0), .6, 0, .7), (v + .5, game("magic_10", 2.6), .25, 0, .6), (v + 1.75, heart(2, .85), .8, 0, .1)],
        "refuse": [(0.3, shimmer(3.0, 220), .3, -.3, .6), (v + 2.4, rumble(3.0), .5, 0, .3), (v + 2.5, game("magic_11", 3.0), .4, 0, .7)],
        "turn": [(0.6, riser(1.75), .4, 0, .4), (2.35, boom(2.2, 80, 40), .55, 0, .6), (2.35, game("magic_12", 2.4), .35, 0, .8), (2.9, wings(3, .5), .8, 0, .5), (2.4, shimmer(2.9, 880), .14, 0, .8)],
        "forge": [(.83 + i * 1.333, level(clang(1.2) + .5 * np.pad(game("combat_17", 1.6), (0, 99999))[:int(1.2 * SR)]), .6, -.2, .55) for i in range(4)],
        "throne": [(0.0, boom(2.4, 60, 30), .7, 0, .6), (v + 2.4, heart(2, .9), .6, 0, .1), (v + 1.0, game("magic_11", 3.2), .3, 0, .7)],
        "shards": [(a, whoosh(.9, 300, 4500, .75), .45, s, .4) for a, s in ((0.1, -.6), (.9, .5), (1.7, -.1))] + [(a, boom(1.4, 80, 38), .55, s, .5) for a, s in ((.85, -.6), (1.65, .5), (2.45, -.1))],
        "love": [(1.3, riser(.95), .35, .3, .4), (2.2, game("magic_09", 2.4), .5, .2, .6), (2.6, hit(1.2), .6, 0, .5), (3.15, level(np.tanh(3 * game("creatures_10", 2.2))), .75, .1, .55)],
        "curious": [(0.1, level(band(game("world_traps_06_kroky".rsplit("_", 1)[0], 1.0), "high", 1200)), .16, -.4, .5), (.3, whoosh(.5, 1500, 7000), .22, -.4, .3), (1.0, game("magic_01", 2.4), .22, 0, .7), (1.75, hit(1.1), .6, 0, .5), (1.8, game("creatures_06", 1.8), .5, .2, .8)],
        "strong": [(0.1, level(band(noise(2.6), "low", 600) * np.sin(np.pi * T(2.6) / 2.6)), .1, 0, .3), (1.0, game("magic_01", 2.8), .18, 0, .7), (1.75, boom(1.6, 70, 32), .55, 0, .5), (1.85, level(np.tanh(3 * band(game("creatures_10", 3.0), "low", 1500))), .75, 0, .6)],
        "forever": [(0.1, level(band(noise(2.8), "high", 3500) * np.sin(np.pi * T(2.8) / 2.8)), .1, .3, .2), (1.0, game("magic_01", 2.6), .18, 0, .7), (1.75, hit(1.1), .6, 0, .5), (1.8, game("magic_10", 3.0), .6, 0, .8)],
        "gate-stands": [(0.0, march(4.4, BAR / 8), .7, 0, .3), (0.5, game("creatures_07", 2.4), .4, -.7, .5), (1.3, game("creatures_02", 2.8), .5, .7, .5), (v + 2.15, blade(), .4, .1, .5), (v + 2.45, blade(), .35, -.2, .5)],
        "gate-falls": [(.65, whoosh(.4, 900, 5000), .55, -.3, .2), (.88, clang(), .7, -.2, .4), (.95, shout(1.5), .7, -.2, .6), (1.35, hit(1.0), .6, -.2, .4), (1.7, shimmer(1.4, 440, True), .3, .2, .6), (1.95, riser(.95), .5, .1, .3), (2.875, boom(3.0), .95, 0, .55), (2.95, glass(1.6, 24), .35, 0, .6), (3.2, game("creatures_08", 2.4), .5, -.6, .7), (3.4, game("creatures_07", 1.8), .45, .6, .7)],
        "taken": [(0.0, heart(4, .8), .6, 0, .1), (.6, game("magic_11", 3.4), .45, 0, .7), (v + 2.0, level(np.tanh(4 * game("creatures_10", 2.6))), .8, 0, .6)],
        "altar": [(v + .2, wings(3, .55), .42, .4, .5), (v + .8, shimmer(3.0, 880), .24, 0, .8), (v + 1.9, game("magic_12", 2.0), .25, -.3, .8)],
        "rise": [(0.1, riser(1.0), .3, 0, .5), (1.0, game("magic_03", 2.6), .45, 0, .8)] + [(1.0 + i * .3, hit(.8), .4, (-1) ** i * .5, .5) for i in range(5)] + [(v + 3.3, whoosh(.8, 600, 5000, .8), .4, 0, .4), (v + 4.05, shimmer(1.5, 880), .25, 0, .8)],
        "free": [(.2, whoosh(.35, 900, 5500), .5, -.4, .2), (.42, clang(.9), .55, -.3, .3), (.8, whoosh(.35, 900, 5500), .5, .4, .2), (1.02, clang(.9), .6, .3, .3), (1.1, level(np.tanh(3 * game("creatures_10", 1.8))), .5, .2, .6), (1.9, game("magic_12", 2.2), .3, 0, .8), (2.0, shimmer(2.8, 587.33, True), .16, 0, .8), (v + 2.5, ring([1568, 2349, 3136, 4699], 1.6, 3, 2), .4, .2, .7)],
        "last": [(0.0, boom(2.6, 60, 28), .6, 0, .6), (v + .8, shimmer(2.2, 220), .25, 0, .6), (v + 2.8, rumble(3.4), .8, 0, .3), (v + 4.4, rocks(1.6, 7), .4, 0, .6)],
        "gate": [(v + i * .2143, hit(1.0), .55, -.6 + i * .24, .45) for i in range(6)] + [(v + 2.25, heart(1), .8, 0, .2), (3.0, level(np.tanh(2 * game("world_traps_01", 5.0))), .4, 0, .6)],
    }


def stem(parts):
    n = max(int((at + len(x) / SR + 0.1) * SR) for at, x, *_ in parts)
    dry = np.zeros((n, 2)); wet = np.zeros((n, 2))
    for at, x, loud, side, share in parts:
        a = int(at * SR); pan = np.array([np.cos((side + 1) * np.pi / 4), np.sin((side + 1) * np.pi / 4)])
        dry[a:a + len(x)] += x[:, None] * pan * loud * (1 - share * .5)
        wet[a:a + len(x)] += x[:, None] * (pan * .5 + .35) * loud * share
    tail = 2.2
    out = np.zeros((n + int(tail * SR), 2)); out[:n] = dry
    for c in 0, 1:
        w = fftconvolve(band(wet[:, c], "high", 90), hall(2.6, 11 + c))[:len(out)]
        out[:len(w), c] += w * .8
    out = np.tanh(out * .95)
    edge = np.abs(out).max(1); last = np.nonzero(edge > .004)[0][-1] + 1
    out = out[:min(last + 2000, len(out))]; k = min(len(out), SR // 3); out[-k:] *= np.linspace(1, 0, k)[:, None]
    return out


def even(x):
    """Every line as loud as the next, a whisper too, with room above for the strongest syllable."""
    r = np.sqrt(np.convolve(band(x, "high", 120) ** 2, np.ones(SR // 5) / (SR // 5), "same"))
    said = np.sqrt((r[r > r.max() * .3] ** 2).mean())
    x = x * np.clip(.125 / said, .7, 2.6)
    return np.where(np.abs(x) > .7, np.sign(x) * (.7 + .25 * np.tanh((np.abs(x) - .7) / .25)), x)


def under(fx, words):
    """The effects bow to the voice: under words their middle steps far back, their depth a little."""
    loud = np.sqrt(np.convolve(words ** 2, np.ones(SR // 20) / (SR // 20), "same"))
    said = np.zeros(len(fx)); a = int(LEAD * SR); on = (loud > .012).astype(float); g = on[:max(0, len(fx) - a)]
    said[a:a + len(g)] = g
    # Down a moment before a word, up again in any pause.
    said = np.convolve(np.pad(said, (0, SR // 20))[SR // 20:], np.hanning(SR // 6) / np.hanning(SR // 6).sum(), "same")[:, None]
    deep = np.stack([band(fx[:, c], "low", 220, 1) for c in (0, 1)], 1)
    return deep * (1 - .35 * said) + (fx - deep) * (1 - .8 * said)


def main():
    voice, music = load(sys.argv[1]), load(sys.argv[2], True)
    os.makedirs(OUT, exist_ok=True)
    # The recording ends a little before a bar and starts the next part there, both under a short blend.
    x = int(.05 * SR); bed = music[:int(PARTS[0][1] * SR)].copy()
    for a, b in PARTS[1:]:
        a, b = int(a * SR), int(b * SR); fade = np.linspace(0, np.pi / 2, x)[:, None]
        bed[-x:] = bed[-x:] * np.cos(fade) + music[a - x:a] * np.sin(fade)
        bed = np.concatenate([bed, music[a:b]])
    k = 3 * SR; bed[-k:] *= np.linspace(1, 0, k)[:, None] ** 1.5
    save("music.ogg", bed * .9, 4)

    path = os.path.join(ROOT, "data/story.json"); story = json.load(open(path)); pages = story["pages"]
    ids = [p["id"] for p in pages]; spoken = {k: b - a for k, (a, b) in VOICE.items()}
    stops = [0.0] + [ANCHORS[k] for k in ANCHORS]; marks = [0] + [ids.index(k) for k in ANCHORS if k] + [len(ids)]
    at = 0.0; plan = {}
    for i in range(len(marks) - 1):
        group = ids[marks[i]:marks[i + 1]]; room = stops[i + 1] - stops[i]
        need = {k: LEAD + spoken.get(k, 0) for k in group}
        low, high = 0.0, 4.0
        for _ in range(50):
            m = (low + high) / 2; total = sum(max(need[k] + (m if k in spoken else 0), LEAST.get(k, 0)) for k in group)
            low, high = (m, high) if total < room else (low, m)
        at = stops[i]; print(f"{group[0]}..{group[-1]}: {room:.2f}s, a breath of {low:.2f}s after each line")
        for k in group:
            plan[k] = (at, max(need[k] + (low if k in spoken else 0), LEAST.get(k, 0))); at += plan[k][1]
    effects = cues(voice); mix = np.zeros((int((stops[-1] + 5) * SR), 2)); talk = np.zeros(len(mix))
    for p in pages:
        k = p["id"]; start, length = plan[k]
        p["seconds"] = round(length, 3); p["music"] = round(start, 3)
        for old in ("sound", "sound_at", "sound_every"): p.pop(old, None)
        s = int(start * SR)
        if k in VOICE:
            a, b = VOICE[k]; x = voice[int(a * SR):int(b * SR)].copy(); e = int(.03 * SR)
            x[:e] *= np.linspace(0, 1, e); x[-4 * e:] *= np.linspace(1, 0, 4 * e)
            x = even(x)
            save(k + ".ogg", x, 4); p["voice"] = LEAD; q = s + int(LEAD * SR); mix[q:q + len(x)] += x[:, None]; talk[q:q + len(x)] = 1
        f = stem(effects[k])
        if k in VOICE: f = under(f, x)
        save(k + "-fx.ogg", f, 3); f = f[:len(mix) - s]; loud = .95 if k == "burst" else .5; mix[s:s + len(f)] += f * loud
    open(path, "w").write('{"pages": [\n' + ",\n".join("\t" + json.dumps(p, ensure_ascii=False) for p in pages) + "\n]}\n")
    print("ends at", round(stops[-1], 2), "music", round(len(bed) / SR, 2))
    if len(sys.argv) > 3:
        duck = np.convolve(talk, np.ones(SR // 3) / (SR // 3), "same"); n = min(len(bed), len(mix))
        mix[:n] += bed[:n] * (.62 - .42 * duck[:n, None])
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-af", "alimiter=limit=0.9", sys.argv[3]], input=mix.astype(np.float32).tobytes(), check=True)


main()
