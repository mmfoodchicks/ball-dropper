#!/usr/bin/env python3
"""Generate the fight music loop: "Ember Drive".

Plays during waves (the calm "Lantern Glow" loop, tools/make_music.py, keeps
the menus, the shop and the Sieve). 132 BPM in D minor, 16 bars:
Dm - Bb - C - A twice. Drums and a syncopated bass from the start, offbeat
chord stabs from bar 5, a sixteenth-note arpeggio and a lead melody over the
second half, with a snare fill and a riser into it. Kick-ducked so it pumps.
It loops seamlessly: every note's tail past the loop end wraps back to the
start. Replace assets/audio/music_fight.ogg with real music any time (same
path, any length, Ogg Vorbis).

Needs numpy and ffmpeg (with libvorbis):  python3 tools/make_fight_music.py
"""

import os
import subprocess
import tempfile
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio", "music_fight.ogg")
SR = 32000
BPM = 132.0
BEAT = 60.0 / BPM
BAR = 4 * BEAT
BARS = 16
LENGTH = int(round(BARS * BAR * SR))
STEP = BEAT / 4  # a sixteenth
rng = np.random.default_rng(11)

# Two bars a chord: Dm, Bb, C, A (the A's C# pulls back to D).
CHORDS = [[62, 65, 69], [58, 62, 65], [60, 64, 67], [57, 61, 64]]
ROOTS = [38, 34, 36, 33]


def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def add(buf, start, sig):
    """Mix sig (2 x n) into buf at sample start, wrapping past the end."""
    i = int(start) % LENGTH
    total = sig.shape[1]
    n = total
    while n > 0:
        take = min(n, LENGTH - i)
        buf[:, i:i + take] += sig[:, total - n:total - n + take]
        n -= take
        i = 0


def stereo(x, pan=0.0):
    return np.vstack([x * (1 - pan), x * (1 + pan)])


def t_of(dur):
    return np.arange(int(dur * SR)) / SR


def env(n, attack, decay):
    """Fast attack, exponential decay (seconds)."""
    t = np.arange(n) / SR
    e = np.exp(-t / max(decay, 1e-4))
    a = int(attack * SR)
    if a > 0:
        e[:a] *= np.linspace(0, 1, a)
    return e


def saw(f, dur, harmonics=10, detune=0.0):
    """A band-limited saw: few harmonics, so it is soft by construction."""
    t = t_of(dur)
    out = np.zeros_like(t)
    for h in range(1, harmonics + 1):
        if f * h > SR / 2 - 500:
            break
        out += np.sin(2 * np.pi * f * h * (1 + detune) * t + rng.uniform(0, 6.28)) / h
    return out


def pulse(f, dur, vibrato=0.0):
    """A soft square-ish lead: odd harmonics strong, evens faint."""
    t = t_of(dur)
    wob = 1 + vibrato * np.sin(2 * np.pi * 5.5 * t) * np.clip(t / 0.25, 0, 1)
    phase = 2 * np.pi * f * np.cumsum(wob) / SR
    out = np.zeros_like(t)
    for h in range(1, 9):
        if f * h > SR / 2 - 500:
            break
        amp = 1.0 / h if h % 2 else 0.35 / h
        out += amp * np.sin(h * phase)
    return out


def kick():
    t = t_of(0.32)
    f = 46 + 110 * np.exp(-t / 0.035)
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.14)
    click = rng.normal(0, 1, len(t)) * np.exp(-t / 0.004) * 0.12
    return body + click


def snare(level=1.0):
    t = t_of(0.22)
    noise = rng.normal(0, 1, len(t))
    noise = noise - np.convolve(noise, np.ones(6) / 6, mode="same")  # crude high-pass
    tone = np.sin(2 * np.pi * 186 * t) * np.exp(-t / 0.05)
    return (noise * np.exp(-t / 0.07) * 0.7 + tone * 0.6) * level


def hat(open_=False):
    t = t_of(0.18 if open_ else 0.05)
    noise = rng.normal(0, 1, len(t))
    for _ in range(2):
        noise = noise - np.convolve(noise, np.ones(3) / 3, mode="same")
    return noise * np.exp(-t / (0.06 if open_ else 0.012)) * 0.5


def chord_at(bar):
    return (bar // 2) % 4


def main():
    drums = np.zeros((2, LENGTH))
    tonal = np.zeros((2, LENGTH))  # ducked by the kick
    lead = np.zeros((2, LENGTH))
    duck = np.ones(LENGTH)
    k = kick()
    for bar in range(BARS):
        b0 = bar * BAR * SR
        fill = bar in (7, 15)
        for beat in range(4):
            s = b0 + beat * BEAT * SR
            if not (fill and beat == 3):
                add(drums, s, stereo(k * 0.9))
                n = int(0.22 * SR)
                i = int(s) % LENGTH
                d = 1 - 0.55 * np.exp(-np.arange(n) / (0.09 * SR))
                for j in range(n):
                    duck[(i + j) % LENGTH] = min(duck[(i + j) % LENGTH], d[j])
            if beat in (1, 3) and not (fill and beat == 3):
                add(drums, s, stereo(snare(0.42), 0.05))
            # Hats: offbeat eighths; sixteenths in the second half.
            add(drums, s + 0.5 * BEAT * SR, stereo(hat(open_=beat == 3) * 0.22, 0.25))
            if bar >= 8:
                for q in (1, 3):
                    add(drums, s + q * STEP * SR, stereo(hat() * 0.1, -0.25))
        if fill:
            # A sixteenth-note snare roll into the next section.
            for q in range(4):
                add(drums, b0 + (3 * BEAT + q * STEP) * SR, stereo(snare(0.25 + 0.12 * q)))
        c = chord_at(bar)
        root = hz(ROOTS[c])
        # Bass: syncopated sixteenths, root and octave, with a sub.
        for step, octave in ((0, 1), (3, 1), (6, 2), (8, 1), (11, 1), (14, 2)):
            f = root * octave
            n = saw(f, 0.24, harmonics=7) * env(int(0.24 * SR), 0.004, 0.11)
            sub = np.sin(2 * np.pi * root * t_of(0.24)) * env(int(0.24 * SR), 0.004, 0.14)
            add(tonal, b0 + step * STEP * SR, stereo(n * 0.2 + sub * 0.3))
        # Offbeat chord stabs from bar 5.
        if bar >= 4:
            for beat in range(4):
                for j, note in enumerate(CHORDS[c]):
                    v = saw(hz(note), 0.2, harmonics=6, detune=0.003 * (j - 1))
                    v *= env(len(v), 0.005, 0.08) * 0.1
                    add(tonal, b0 + (beat + 0.5) * BEAT * SR, stereo(v, (j - 1) * 0.35))
        # A sixteenth arpeggio over the second half, ping-pong panned.
        if bar >= 8:
            tones = CHORDS[c] + [CHORDS[c][0] + 12]
            for q in range(16):
                note = tones[[0, 1, 2, 3, 2, 1, 2, 3][q % 8]] + 12
                v = pulse(hz(note), 0.12) * env(int(0.12 * SR), 0.002, 0.05) * 0.065
                add(tonal, b0 + q * STEP * SR, stereo(v, 0.45 if q % 2 else -0.45))
    # A riser into bar 9: noise swelling over bar 8.
    n = int(BAR * SR)
    swell = rng.normal(0, 1, n)
    swell = swell - np.convolve(swell, np.ones(4) / 4, mode="same")
    swell *= np.linspace(0, 1, n) ** 2.2 * 0.12
    add(drums, 7 * BAR * SR, stereo(swell))
    # The lead over the second half: (start, length) in eighths, MIDI note.
    melody = [
        (0, 2, 74), (2, 1, 77), (3, 1, 76), (4, 2, 74), (6, 2, 72), (8, 3, 69), (11, 1, 72),
        (12, 4, 74),
        (16, 2, 74), (18, 1, 77), (19, 1, 79), (20, 2, 81), (22, 2, 79), (24, 3, 77),
        (27, 1, 74), (28, 4, 77),
        (32, 2, 76), (34, 1, 79), (35, 1, 81), (36, 2, 84), (38, 2, 81), (40, 3, 79),
        (43, 1, 76), (44, 4, 79),
        (48, 2, 81), (50, 1, 79), (51, 1, 77), (52, 2, 76), (54, 2, 73), (56, 4, 76),
        (60, 2, 73), (62, 2, 69),
    ]
    eighth = BEAT / 2
    for start, length, note in melody:
        dur = length * eighth
        v = pulse(hz(note), dur + 0.15, vibrato=0.006)
        e = np.ones(len(v))
        a, r = int(0.01 * SR), int(0.12 * SR)
        e[:a] = np.linspace(0, 1, a)
        e[-r:] *= np.linspace(1, 0, r)
        v *= e * 0.11
        at = 8 * BAR * SR + start * eighth * SR
        add(lead, at, stereo(v, -0.1))
        for k_ in (1, 2):  # a dotted-eighth echo
            add(lead, at + k_ * 0.75 * BEAT * SR, stereo(v * 0.28 ** k_, 0.3 if k_ % 2 else -0.3))
    mix = drums + tonal * duck + lead * (0.6 + 0.4 * duck)
    mix = np.tanh(mix * 1.4) / np.tanh(1.4)
    mix /= np.max(np.abs(mix)) / 0.6
    pcm = (mix.T * 32767).astype(np.int16)
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, "fight.wav")
        with wave.open(wav_path, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        os.makedirs(os.path.dirname(OUT), exist_ok=True)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis", "-q:a", "3", OUT],
            check=True,
        )
    print("wrote", OUT, "%.1fs" % (LENGTH / SR), os.path.getsize(OUT), "bytes")


if __name__ == "__main__":
    main()
