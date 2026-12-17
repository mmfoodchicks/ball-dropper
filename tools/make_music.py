"""Generate the menu/game music loop: "Lantern Glow".

A quiet ambient loop in D minor: a slow detuned pad (Dm - Bb - F - C), a
soft bass, a sparse plucked motif with echo, and a little wind. It loops
seamlessly: every note's tail past the loop end wraps back to the start.
Kept deliberately low-key; replace assets/audio/music_lantern.ogg with real
music any time (same path, any length, Ogg Vorbis).

Needs numpy and ffmpeg (with libvorbis):  python3 tools/make_music.py
"""

import os
import subprocess
import tempfile
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio", "music_lantern.ogg")
SR = 32000
BPM = 64.0
BEAT = 60.0 / BPM
BAR = 4 * BEAT
BARS = 8
LENGTH = int(round(BARS * BAR * SR))
rng = np.random.default_rng(5)


def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def add(buf, start, sig):
    """Mix sig into buf at sample start, wrapping past the end (seamless)."""
    i = int(start) % LENGTH
    total = sig.shape[1]
    n = total
    while n > 0:
        take = min(n, LENGTH - i)
        buf[:, i:i + take] += sig[:, total - n:total - n + take]
        n -= take
        i = 0


def lowpass(x, cutoff):
    a = np.exp(-2.0 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y


def pad_voice(f, dur, detune):
    t = np.arange(int(dur * SR)) / SR
    sig = np.zeros_like(t)
    for h, amp in [(1, 1.0), (2, 0.42), (3, 0.2), (4, 0.1)]:
        for d in (-detune, detune):
            ph = rng.uniform(0, 2 * np.pi)
            sig += amp * np.sin(2 * np.pi * f * h * (1 + d) * t + ph)
    return sig / 4.0


def envelope(n, attack, release):
    env = np.ones(n)
    a = int(attack * SR)
    r = int(release * SR)
    env[:a] = np.linspace(0, 1, a) ** 1.5
    env[-r:] *= np.linspace(1, 0, r) ** 1.5
    return env


def pluck(f, dur=2.2):
    """Karplus-Strong string."""
    n = int(dur * SR)
    period = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, period)
    out = np.empty(n)
    for i in range(n):
        out[i] = buf[i % period]
        buf[i % period] = 0.5 * (buf[i % period] + buf[(i + 1) % period]) * 0.996
    return lowpass(out, 3200.0) * np.exp(-np.arange(n) / (SR * 0.9))


def main():
    mix = np.zeros((2, LENGTH))
    # Dm, Bb, F, C; two bars each. Voicings kept low and close.
    chords = [[50, 57, 62, 65], [46, 53, 58, 62], [41, 48, 53, 57], [48, 55, 60, 64]]
    roots = [38, 34, 41, 36]
    chord_len = 2 * BAR
    for k, chord in enumerate(chords):
        start = k * chord_len * SR
        dur = chord_len + 1.6  # overlap into the next chord
        for j, note in enumerate(chord):
            v = pad_voice(hz(note), dur, 0.0035 + 0.001 * j)
            v = lowpass(v, 900.0) * envelope(len(v), 1.4, 1.8) * 0.11
            pan = (j - 1.5) / 3.0
            add(mix, start, np.vstack([v * (1 - pan) * 0.8, v * (1 + pan) * 0.8]))
        t = np.arange(int(dur * SR)) / SR
        bass = np.sin(2 * np.pi * hz(roots[k]) * t) * envelope(len(t), 0.6, 1.4) * 0.16
        add(mix, start, np.vstack([bass, bass]))
    # Sparse motif on D minor pentatonic, on eighth-note slots.
    motif = [
        (0, 74), (3, 77), (6, 76), (12, 72), (19, 69), (22, 72), (28, 74),
        (35, 77), (38, 81), (44, 79), (51, 77), (54, 76), (60, 74),
    ]
    eighth = BEAT / 2
    for slot, note in motif:
        p = pluck(hz(note)) * 0.18
        pan = rng.uniform(-0.4, 0.4)
        sig = np.vstack([p * (1 - pan), p * (1 + pan)])
        start = slot * eighth * SR
        add(mix, start, sig)
        for e in range(1, 4):  # echo, 3/8 beat apart, ping-pong
            echo = sig[::-1] if e % 2 else sig
            add(mix, start + e * 0.75 * BEAT * SR, echo * (0.32 ** e))
    # Wind: slow-swelling filtered noise.
    noise = lowpass(rng.normal(0, 1, LENGTH), 500.0)
    swell = 0.5 + 0.5 * np.sin(2 * np.pi * np.arange(LENGTH) / LENGTH * 2)
    mix += np.vstack([noise, np.roll(noise, 3000)]) * swell * 0.03
    mix /= np.max(np.abs(mix)) / 0.55
    pcm = (mix.T * 32767).astype(np.int16)
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, "music.wav")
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
