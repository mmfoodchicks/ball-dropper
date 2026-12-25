#!/usr/bin/env python3
"""Generate the music that follows the fight, the boss's and the Sieve's.

    python3 tools/make_score.py [fight] [boss] [sieve]

- assets/audio/music_fight_2.ogg, music_fight_3.ogg: two layers over
  "Ember Drive" (music_fight.ogg, tools/make_fight_music.py), which stays as
  it is. Layer 2 comes in as the hero's health falls, layer 3 when it is low.
- assets/audio/music_boss.ogg, _2, _3: the boss's own loop, 144 BPM in E
  minor (Phrygian), 24 bars: riff, theme, a dark half-time part with choir
  and bells. Its layers work the same way.
- assets/audio/music_sieve.ogg: marimba, music box and plucked bass, 108 BPM
  in F, swung. A note that bounces out like a dropped ball ends every fourth
  bar.

The layers of a loop have its tempo, chords and exact length, and play locked
to it (src/autoload/music.gd), so they fade in and out without a cut. To put
real music in, replace the .ogg files; a loop without its _2 and _3 files
plays alone.

Needs numpy and ffmpeg (with libvorbis).
"""

import os
import sys

import numpy as np

import synth
from synth import Track, band, level, soft

# The last layers leave the deepest lows to the loop they lie on.
LOW_CUT = 75.0
AUDIO = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")


def out(x, name, quality=3):
    path = os.path.join(AUDIO, "music_%s.ogg" % name)
    synth.save(x, path, quality)
    print(
        "%-8s %.2f s, %.1f dB, peak %.2f, %d KB"
        % (
            name,
            x.shape[1] / synth.SR,
            synth.db(synth.rms(x)),
            np.max(np.abs(x)),
            os.path.getsize(path) // 1024,
        )
    )


# ---------------------------------------------------------------- the fight

# Two bars a chord, as in Ember Drive: root (octave 3), and what the string
# figure plays over it, in semitones from the root, an eighth each.
FIGHT = [
    (50, [0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 3, 2, 0, 0, -1, 0]),  # Dm
    (46, [0, 0, -1, 0, 0, 0, -1, 0, 0, 0, 4, 2, 0, 0, -1, 0]),  # Bb
    (48, [0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 4, 2, 0, 0, -2, 0]),  # C
    (45, [0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 4, 1, 0, 0, -2, 0]),  # A
]
HIGH = [(77, 81), (77, 82), (76, 79), (73, 81)]


def fight():
    k = Track(132, 16, 21)
    # Layer 2: a restless string figure, shaker, low drums, a high tremolo.
    figure, air, drums = k.buf(), k.buf(), k.buf()
    for part in range(8):
        at = part * 32
        root, notes = FIGHT[part % 4]
        for i, off in enumerate(notes):
            g = (1.0 if i % 8 == 0 else 0.62) * (1.25 if off != 0 else 1.0) * k.human()
            k.put(figure, at + i * 2, k.strings(root + off), g, -0.2)
            k.put(figure, at + i * 2, k.strings(root + off + 12), g * 0.55, 0.3)
        for note in HIGH[part % 4]:
            v = k.ensemble(note, 32 * k.step_s + 0.3, 3.5, 1.2, 0.5)
            t = np.arange(len(v)) / synth.SR
            v = v * (0.55 + 0.45 * np.cos(2 * np.pi * t / k.step_s / 1.0))
            k.put(air, at, v * np.linspace(0.45, 1.0, len(v)), 0.5, 0.25 if note > 78 else -0.25)
        k.put(drums, at, k.tom(52, 0.4), 1.0)
        for step, low, g in ((14, 74, 0.5), (15, 74, 0.7), (28, 92, 0.5), (30, 74, 0.65), (31, 62, 0.8)):
            k.put(drums, at + step, k.tom(low), g * k.human(), -0.15)
        for q in range(32):
            g = (0.5, 0.2, 0.34, 0.24)[q % 4] * k.human(0.15)
            k.put(drums, at + q, k.hiss(0.02, 5200, q % 3), g * 0.55, 0.35)
    two = level(figure, -21.0) + level(band(air, 500, 5200), -30.0) + level(drums, -25.5)
    two = k.room(two, 0.9, 0.22)
    # Layer 3: double time. A sixteenth bass, snares between the beats, an
    # alarm on two neighbouring notes, brass that swells into each chord.
    bass, drums, alarm, brass, noise = k.buf(), k.buf(), k.buf(), k.buf(), k.buf()
    for part in range(8):
        at = part * 32
        root = FIGHT[part % 4][0]
        for q in range(32):
            g = (1.0, 0.55, 0.75, 0.6)[q % 4] * k.human()
            up = 12 if q % 8 in (3, 6) else 0
            k.put(bass, at + q, k.bass(root - 12 + up, 0.12, 0.07), g)
            if q % 4 == 2:
                k.put(drums, at + q, k.snare(0.06, q % 3), 0.62 * k.human(), 0.05)
            if q % 8 in (3, 7):
                k.put(drums, at + q, k.kick(), 0.6)
            k.put(drums, at + q, k.hiss(0.013, 7000, q % 4), 0.32 * (1 if q % 2 else 0.6), -0.3)
            # Three, three and two; quieter where Ember Drive has its lead.
            hit = q % 8 in (0, 3, 6)
            note = 81 if q % 16 < 8 else 82
            quiet = 0.55 if part >= 4 else 1.0
            g = (1.0 if hit else 0.4) * quiet * k.human()
            k.put(alarm, at + q, k.blip(note, 0.11, 0.045), g, 0.4 if q % 2 else -0.4)
        for off, pan in ((0, -0.2), (7, 0.2), (12, 0.0)):
            v = k.brass(root - 12 + off, 31 * k.step_s, 26 * k.step_s, 0.12, 1.3)
            k.put(brass, at, v, 0.6, pan)
        for step in range(28, 32):
            k.put(drums, at + step, k.tom(110 - (step - 28) * 14), 0.6 + 0.1 * (step - 28))
        if part % 2:
            k.put(noise, at, k.rise(32), 1.0)
    three = (
        level(bass, -20.5)
        + level(drums, -20.5)
        + level(alarm, -27.0)
        + level(brass, -23.5)
        + level(noise, -33.0)
    )
    three = k.room(three, 0.7, 0.14)
    out(soft(two, 0.5), "fight_2")
    out(soft(band(three, LOW_CUT), 0.6), "fight_3")


# ---------------------------------------------------------------- the boss

E, F, C, A, B = (40, 7, 8), (41, 7, 9), (36, 7, 9), (45, 7, 8), (35, 7, 8)
# A bar each: root, fifth and the note above it. Riff, theme, dark part.
BOSS = [E, E, F, E, E, C, A, B] + [E, E, C, C, A, A, B, B] + [E, E, F, F, C, C, B, B]
# (step, length, note), a bar a line.
RIFF = [
    [(0, 6, 52), (6, 2, 53), (8, 4, 52), (12, 4, 47)],
    [(0, 6, 52), (6, 2, 55), (8, 4, 53), (12, 4, 52)],
    [(0, 6, 53), (6, 2, 55), (8, 4, 53), (12, 4, 48)],
    [(0, 12, 52), (12, 4, 47)],
    [(0, 6, 52), (6, 2, 55), (8, 4, 58), (12, 4, 57)],
    [(0, 6, 55), (6, 2, 52), (8, 8, 48)],
    [(0, 6, 57), (6, 2, 55), (8, 4, 52), (12, 4, 48)],
    [(0, 8, 54), (8, 8, 51)],
]
THEME = [
    [(0, 8, 71), (8, 4, 76), (12, 4, 74)],
    [(0, 6, 72), (6, 2, 71), (8, 8, 67)],
    [(0, 8, 67), (8, 4, 72), (12, 4, 71)],
    [(0, 6, 69), (6, 2, 67), (8, 8, 64)],
    [(0, 8, 69), (8, 4, 76), (12, 4, 74)],
    [(0, 4, 72), (4, 4, 71), (8, 8, 69)],
    [(0, 6, 71), (6, 2, 72), (8, 8, 71)],
    [(0, 8, 75), (8, 8, 78)],
]
# The second layer's choir: one note for two bars.
PEDAL = [64, 65, 64, 64, 64, 67, 64, 66, 64, 65, 67, 66]
CHOIR = [(52, 59, 64, 67), (53, 60, 65, 69), (48, 55, 64, 67), (47, 54, 63, 66)]


def boss():
    k = Track(144, 24, 31)
    bass, drums, brass, theme, choir, bells = (k.buf() for _ in range(6))
    for bar in range(24):
        at, dark = bar * 16, bar >= 16
        root = BOSS[bar][0]
        for beat in range(4):  # the gallop
            for step, g in ((0, 1.0), (2, 0.6), (3, 0.75)):
                g *= (0.6 if dark else 1.0) * k.human()
                k.put(bass, at + beat * 4 + step, k.bass(root, 0.16, 0.1, 12), g)
        if not dark:
            for step in (0, 3, 8, 11) if bar % 2 else (0, 6, 8, 14):
                k.put(drums, at + step, k.kick(44, 130, 0.16), 1.0 if step % 8 == 0 else 0.75)
            for step in (4, 12):
                k.put(drums, at + step, k.snare(0.1), 0.8, 0.04)
                k.put(drums, at + step, k.tom(120, 0.12), 0.45)
            for step in range(0, 16, 2 if bar < 8 else 1):
                g = 0.3 if step % 4 == 2 else 0.16
                k.put(drums, at + step, k.hiss(0.02, 6500, step % 3), g * k.human(), 0.3)
        else:
            for step, g in ((0, 1.0), (6, 0.6), (10, 0.75)):
                k.put(drums, at + step, k.tom(50, 0.45), g, -0.1)
                k.put(drums, at + step, k.kick(44, 130, 0.16), g * 0.7)
            k.put(drums, at + 8, k.snare(0.14), 0.9)
            k.put(drums, at + 8, k.tom(82, 0.3), 0.7, 0.15)
        if bar in (3, 7, 11, 15):  # toms down into the next line
            for i, step in enumerate(range(10, 16)):
                k.put(drums, at + step, k.tom(150 - i * 16, 0.16), 0.55 + i * 0.07, 0.4 - i * 0.16)
        if bar in (0, 8, 16):
            k.put(drums, at, k.hiss(0.55, 3800), 0.5, -0.2)
        if bar == 22:  # and back up into the riff
            k.put(drums, at, k.rise(32), 0.5)
            for i in range(24):
                step = i if i < 8 else 8 + (i - 8)
                k.put(drums, at + 8 + step, k.snare(0.05, i % 3), 0.16 + i * 0.024, 0.05)
        if bar < 8:
            for step, length, note in RIFF[bar]:
                dur = length * k.step_s * 0.94
                k.put(brass, at + step, k.brass(note, dur, 0.02, 0.05, 1.5), 1.0, -0.12)
                k.put(brass, at + step, k.brass(note - 12, dur, 0.02, 0.05, 1.8), 0.8, 0.12)
        elif bar < 16:
            for step, length, note in THEME[bar - 8]:
                dur = length * k.step_s
                v = k.ensemble(note, dur + 0.12, 7.0, 0.04, 0.12)
                k.put(theme, at + step, v, 1.0, 0.15)
                k.put(theme, at + step, k.brass(note - 12, dur, 0.03, 0.07, 1.4), 0.55, -0.15)
            for step in (0, 6, 12):  # stabs under it
                fifth = BOSS[bar][1]
                for off in (12, 12 + fifth, 24):
                    k.put(brass, at + step, k.brass(root + off, 0.16, 0.01, 0.06, 1.3), 0.32)
    for part in range(4):
        at = 256 + part * 32
        for i, note in enumerate(CHOIR[part]):
            v = k.choir(note, 32 * k.step_s + 0.5, 0.35, 0.6)
            k.put(choir, at, v, 1.0 if i else 0.8, (i - 1.5) * 0.25)
        k.put(bells, at, k.bell(CHOIR[part][2]), 1.0, 0.2)
        k.put(bells, at + 24, k.bell(CHOIR[part][1]), 0.5, -0.2)
    k.put(bells, 0, k.bell(64), 0.9, 0.2)
    one = (
        level(bass, -19.5)
        + level(drums, -18.0)
        + level(brass, -20.5)
        + level(theme, -21.0)
        + level(choir, -23.5)
        + level(bells, -28.0)
    )
    one = soft(k.room(one, 1.4, 0.2), 0.75)
    # Layer 2: racing strings, sixteenth hats, big low drums, a choir note.
    figure, drums, choir = k.buf(), k.buf(), k.buf()
    for bar in range(24):
        at = bar * 16
        root, fifth, above = BOSS[bar]
        base = root + 24 if root < 40 else root + 12
        line = [0, 12, fifth, 12, 0, 12, above, 12, 0, 12, fifth, 12, 3 if root in (40, 45) else 4]
        line += [12, above, fifth]
        for q, off in enumerate(line):
            g = (1.0 if q % 4 == 0 else 0.6) * k.human()
            k.put(figure, at + q, k.strings(base + off, 0.14, 0.06), g, 0.25 if q % 2 else -0.25)
            k.put(drums, at + q, k.hiss(0.014, 7000, q % 4), (0.3, 0.14, 0.24, 0.18)[q % 4], 0.35)
        for step, g in ((0, 0.9), (3, 0.5), (6, 0.7), (11, 0.5), (14, 0.7)):
            k.put(drums, at + step, k.tom(58, 0.3), g * k.human(), -0.2)
        if bar % 2 == 0:
            v = k.choir(PEDAL[bar // 2], 32 * k.step_s, 0.8, 0.4)
            k.put(choir, at, v * np.linspace(0.4, 1.0, len(v)), 1.0, -0.1)
    two = level(figure, -20.5) + level(drums, -22.0) + level(choir, -27.0)
    two = k.room(two, 1.0, 0.2)
    # Layer 3: double kicks, snares between the beats, shrill strings on two
    # neighbouring notes, brass hits in threes.
    drums, shrill, brass, bass, noise = (k.buf() for _ in range(5))
    for bar in range(24):
        at = bar * 16
        root, fifth, _above = BOSS[bar]
        for q in range(16):
            k.put(drums, at + q, k.kick(48, 120, 0.07), (0.9, 0.5, 0.6, 0.55)[q % 4] * k.human())
            if q % 4 == 2:
                k.put(drums, at + q, k.snare(0.07, q % 3), 0.8 * k.human(), 0.05)
            k.put(bass, at + q, k.bass(root + 12, 0.1, 0.06, 14), (1.0, 0.6, 0.8, 0.6)[q % 4])
            high = (83 if root in (40, 36, 35) else 81) + (1 if q % 16 >= 8 else 0)
            hit = 1.0 if q % 8 in (0, 3, 6) else 0.45
            k.put(shrill, at + q, k.strings(high, 0.12, 0.05), hit * k.human(), 0.35)
            k.put(shrill, at + q, k.strings(high - 12, 0.12, 0.05), hit * 0.8, -0.35)
        for step in (0, 3, 6) if bar % 2 == 0 else (0, 3, 6, 10, 12, 14):
            for off, g in ((0, 0.8), (12, 1.0), (12 + fifth, 0.8), (24, 0.7)):
                k.put(brass, at + step, k.brass(root + off, 0.17, 0.008, 0.06, 2.0), g)
        if bar % 4 == 2:
            k.put(noise, at, k.rise(32), 1.0)
            k.put(noise, at + 32, k.hiss(0.5, 3500), 0.9)
    three = (
        level(drums, -19.0)
        + level(bass, -22.5)
        + level(shrill, -23.0)
        + level(brass, -21.5)
        + level(noise, -30.0)
    )
    three = k.room(three, 0.9, 0.14)
    # Louder than the fight, but not by much.
    out(one * 0.76, "boss")
    out(soft(two, 0.5) * 0.82, "boss_2")
    out(soft(band(three, LOW_CUT), 0.6) * 0.78, "boss_3")


# ---------------------------------------------------------------- the Sieve

SIEVE = [
    (41, (60, 65, 69, 72)),  # F
    (38, (60, 62, 65, 69)),  # Dm7
    (43, (58, 62, 65, 67)),  # Gm7
    (36, (58, 60, 64, 67)),  # C7
    (41, (60, 65, 69, 72)),
    (45, (60, 64, 67, 69)),  # Am7
    (46, (58, 62, 65, 70)),  # Bb
    (36, (58, 60, 64, 67)),
    (38, (60, 62, 65, 69)),
    (46, (58, 62, 65, 70)),
    (41, (60, 65, 69, 72)),
    (36, (58, 60, 64, 67)),
    (43, (58, 62, 65, 67)),
    (46, (58, 61, 65, 67)),  # Bbm6
    (45, (60, 65, 69, 72)),  # F over A
    (36, (58, 60, 64, 67)),
]
# From bar 5 on: (eighth, note), a bar a line.
TUNE = [
    [(0, 72), (2, 77), (3, 76), (5, 72)],
    [(0, 69), (3, 72), (4, 76)],
    [(0, 74), (2, 77), (3, 74), (5, 70)],
    [(0, 72), (4, 67), (6, 70)],
    [(0, 69), (2, 74), (3, 72), (5, 69)],
    [(0, 70), (3, 74), (4, 77)],
    [(0, 81), (2, 79), (3, 77), (5, 72)],
    [(0, 76), (4, 72)],
    [(0, 74), (2, 77), (3, 79), (5, 77)],
    [(0, 73), (3, 77), (4, 79)],
    [(0, 81), (2, 77), (3, 72), (5, 69)],
    [(0, 70), (4, 67), (6, 64)],
]
# A dropped ball: when it lands, in beats.
BOUNCE = (0.0, 0.62, 1.1, 1.46, 1.73, 1.92, 2.06, 2.16)


def sieve():
    k = Track(108, 16, 41)

    def eighth(i):
        return (i // 2) * 4 + (2.5 if i % 2 else 0.0)  # swung

    bars, tune, bass, drums, pad = (k.buf() for _ in range(5))
    for bar in range(16):
        at = bar * 16
        root, tones = SIEVE[bar]
        line = (0, 2, 3, 2, 1, 3, 2, None) if bar % 2 == 0 else (0, 3, 2, 1, None, 2, 3, 1)
        for i, tone in enumerate(line):
            if tone is not None:
                g = (1.0 if i % 4 == 0 else 0.66) * k.human()
                k.put(bars, at + eighth(i), k.marimba(tones[tone]), g, (i % 4 - 1.5) * 0.2)
        nxt = SIEVE[(bar + 1) % 16][0]
        for step, note, g in ((0, root, 1.0), (8, root + 7, 0.8), (14.5, nxt + 1, 0.5)):
            k.put(bass, at + step, k.bass(note, 0.4, 0.17, 4.0), g)
        for note in tones:
            v = k.ensemble(note, 16 * k.step_s + 0.5, 2.2, 0.5, 0.6)
            k.put(pad, at, v, 1.0, (note % 5 - 2) * 0.15)
        for step, g in ((0, 1.0), (8, 0.8), (10.5, 0.35)):
            k.put(drums, at + step, k.kick(52, 60, 0.1), g * 0.8)
        for step in (4, 12):
            k.put(drums, at + step, k.wood(79 if step == 4 else 84), 0.4, 0.25)
            k.put(drums, at + step, k.snare(0.03), 0.16)
        for i in range(8):
            g = (0.3 if i % 2 else 0.16) * k.human(0.2)
            k.put(drums, at + eighth(i), k.hiss(0.025, 6000, i % 3), g, -0.3)
        if bar >= 4:
            for i, note in TUNE[bar - 4]:
                k.put(tune, at + eighth(i), k.musicbox(note), k.human(), 0.12)
                k.put(tune, at + eighth(i) + 6, k.musicbox(note), 0.22, -0.35)
        if bar % 4 == 3:
            for i, beat in enumerate(BOUNCE):
                note = (84, 79, 84, 76)[bar // 4]
                g = 0.62 * 0.84**i
                k.put(bars, at + 6 + beat * 4, k.marimba(note), g, 0.45 - i * 0.1)
    x = (
        level(bars, -21.0)
        + level(tune, -23.0)
        + level(bass, -20.5)
        + level(drums, -25.0)
        + level(pad, -29.0)
    )
    # Between the menu's loop and the fight's.
    out(soft(k.room(x, 1.1, 0.2), 0.6) * 0.66, "sieve")


def together(name):
    """The peak of a fight's layers all at once. A run plays music at half
    level at most (RUN_MUSIC in src/autoload/sfx.gd), so 2.0 would clip."""
    files = ["music_%s%s.ogg" % (name, n) for n in ("", "_2", "_3")]
    x = sum(synth.load(os.path.join(AUDIO, f)) for f in files)
    peak = np.max(np.abs(x))
    print("%s, all layers: peak %.2f" % (name, peak))
    assert peak < 1.8, "too loud together"


if __name__ == "__main__":
    for name in sys.argv[1:] or ["fight", "boss", "sieve"]:
        {"fight": fight, "boss": boss, "sieve": sieve}[name]()
        if name != "sieve":
            together(name)
