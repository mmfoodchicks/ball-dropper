#!/usr/bin/env python3
"""Generate each hero's shot sound: assets/audio/shot_HERO_N.wav.

    python3 tools/make_shots.py

The rules of an old console's sound chip: square waves of three widths, a
triangle, noise from a shift register, and pitch and volume that move in
steps. What makes a shot land is three parts: a click, a falling tone and a
low thump. Every hero has a few takes, so fast fire doesn't sound like a
machine (src/autoload/sfx.gd picks them). Needs numpy.
"""

import os
import wave

import numpy as np

import synth

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
SR = 32000
OVER = 4  # drawn four times finer, then filtered: no whistling
TICK = 1 / 120.0  # pitch and volume change this often
TAKES = 4
# How loud each one is to the ear (dB). Fast guns are softer per shot.
LOUD = {"ranger": -18.0, "ember": -18.0, "fern": -18.5, "blitz": -20.0, "bastion": -16.5}
LOUD |= {"jinx": -19.0, "volt": -18.5}


def ticks(dur):
    return np.arange(int(dur * SR * OVER)) / (SR * OVER)


def steps(t, tick=TICK):
    return np.floor(t / tick) * tick


def slide(t, start, end, fast):
    """A pitch that falls (or rises) in steps, quickly at first."""
    return end + (start - end) * np.exp(-steps(t) / fast)


def fade(t, decay, hold=0.0):
    """Volume in sixteen steps, as the chip had."""
    e = np.exp(-np.maximum(steps(t) - hold, 0) / decay)
    return np.round(e * 15) / 15


def square(f, width):
    phase = np.cumsum(np.broadcast_to(f, f.shape) / (SR * OVER)) % 1.0
    return np.where(phase < width, 1.0, -1.0) - (2 * width - 1)


def triangle(f):
    phase = np.cumsum(f / (SR * OVER)) % 1.0
    return np.round((4 * np.abs(phase - 0.5) - 1) * 7.5) / 7.5


def noise(f, seed):
    """The shift register's hiss: a new random value `f` times a second."""
    rng = np.random.default_rng(seed)
    at = np.floor(np.cumsum(f / (SR * OVER))).astype(int)
    return rng.choice([-1.0, 1.0], at[-1] + 1)[at]


def ranger(k, seed):
    """A blaster: a clean falling zap with a kick behind it."""
    t = ticks(0.15)
    v = 0.75 * square(slide(t, 1500 * k, 260 * k, 0.026), 0.25) * fade(t, 0.034)
    v += 0.9 * triangle(slide(t, 300 * k, 70, 0.03)) * fade(t, 0.04)
    return v + 0.6 * noise(np.full_like(t, 11000), seed) * fade(t, 0.007)


def ember(k, seed):
    """A fireball: a whoosh that sinks, over a low flutter."""
    t = ticks(0.22)
    v = 0.8 * noise(slide(t, 9000 * k, 1300, 0.05), seed) * fade(t, 0.055, 0.012)
    flutter = 1 + 0.25 * np.sign(np.sin(2 * np.pi * 38 * t))
    v += 0.6 * square(slide(t, 420 * k, 105, 0.05) * flutter, 0.5) * fade(t, 0.05)
    return v + 0.7 * triangle(slide(t, 260, 60, 0.04)) * fade(t, 0.05)


def fern(k, seed):
    """A seed pod: a hollow pop that springs up, then a leaf's rustle."""
    t = ticks(0.14)
    hop = np.where(t < 0.018, 330, np.where(t < 0.04, 660, 495)) * k
    v = 1.2 * triangle(hop * (1 + 0.5 * np.exp(-t / 0.006))) * fade(t, 0.04, 0.01)
    v += 0.28 * square(hop * 2.0, 0.5) * fade(t, 0.018)
    late = np.where(t > 0.03, 1.0, 0.0)
    return v + 0.22 * noise(np.full_like(t, 14000), seed) * fade(t, 0.03) * late


def blitz(k, seed):
    """A machine gun: a dry tick with teeth."""
    t = ticks(0.075)
    v = 0.9 * noise(slide(t, 13000 * k, 3500, 0.012), seed) * fade(t, 0.012)
    v += 0.7 * square(slide(t, 900 * k, 170, 0.012), 0.125) * fade(t, 0.018)
    return v + 1.0 * triangle(slide(t, 380 * k, 95, 0.014)) * fade(t, 0.02)


def bastion(k, seed):
    """A cannon: a hard knock and a boom that rolls off."""
    t = ticks(0.3)
    v = 1.3 * triangle(slide(t, 260 * k, 46 * k, 0.034)) * fade(t, 0.09, 0.02)
    v += 0.55 * square(slide(t, 210 * k, 58 * k, 0.03), 0.5) * fade(t, 0.05)
    v += 0.8 * noise(slide(t, 6500 * k, 900, 0.03), seed) * fade(t, 0.045)
    return v + 0.7 * noise(np.full_like(t, 12000), seed + 9) * fade(t, 0.006)


def jinx(k, seed):
    """Dice and a coin: a click, then two quick notes that never agree."""
    t = ticks(0.15)
    jump = (1.5, 1.335, 1.682, 1.26)[seed % 4]
    f = np.where(t < 0.028, 620.0, 620.0 * jump) * k
    v = 0.6 * square(f, 0.125) * fade(np.where(t < 0.028, t, t - 0.028), 0.032)
    v += 0.8 * triangle(f / 2) * fade(t, 0.045)
    return v + 0.7 * noise(np.full_like(t, 9000), seed) * fade(t, 0.006)


def volt(k, seed):
    """An arc: a pitch that jumps about as it dies, buzzing."""
    t = ticks(0.17)
    rng = np.random.default_rng(seed + 40)
    jumps = rng.uniform(0.55, 1.7, 64)[(t / 0.0075).astype(int)]
    f = slide(t, 1250 * k, 330 * k, 0.05) * jumps
    buzz = np.where((t * 118) % 1.0 < 0.62, 1.0, 0.25)
    v = 0.8 * square(f, 0.25) * fade(t, 0.05) * buzz
    v += 0.35 * noise(f * 9, seed) * fade(t, 0.03) * buzz
    return v + 0.8 * triangle(slide(t, 240, 80, 0.03)) * fade(t, 0.04)


HEROES = {"ranger": ranger, "ember": ember, "fern": fern, "blitz": blitz}
HEROES |= {"bastion": bastion, "jinx": jinx, "volt": volt}


def ear(x):
    """Loudness as the ear weighs it (A curve), over a tenth of a second."""
    n = SR
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1) ** 2
    w = 12194**2 * f**2 / ((f + 20.6**2) * (f + 12194**2))
    w /= np.sqrt((f + 107.7**2) * (f + 737.9**2)) / 1.2589
    power = np.sum((np.abs(np.fft.rfft(x, n)) * w) ** 2) * 2 / n / (0.1 * SR)
    return 10 * np.log10(power)


def render(hero, take):
    # The takes sit within a semitone of each other.
    x = HEROES[hero](2 ** ((take - 1.5) * 0.28 / 12), 100 * take + take)
    x = np.concatenate([x, np.zeros(1024)])
    x = synth.band(x, 0, SR * OVER * 0.45 / OVER / 1.05, 6)
    f = np.fft.rfft(x)
    x = np.fft.irfft(f[: len(x) // OVER // 2 + 1], len(x) // OVER) / OVER
    x = x[: len(x) - 64]
    x -= np.mean(x)
    x[-160:] *= np.linspace(1, 0, 160)
    x *= 10 ** ((LOUD[hero] - ear(x)) / 20)
    return synth.soft(x, 0.95)


def main():
    for hero in HEROES:
        for take in range(TAKES):
            x = render(hero, take)
            path = os.path.join(OUT, "shot_%s_%d.wav" % (hero, take + 1))
            with wave.open(path, "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(SR)
                w.writeframes((x * 32767).astype(np.int16).tobytes())
        print("%-8s %.0f ms, ear %.1f dB, peak %.2f" % (hero, len(x) / SR * 1000, ear(x), np.max(np.abs(x))))


if __name__ == "__main__":
    main()
